import Foundation
import Security

/// RSA-2048 ключ хоста для ADB-авторизации (AUTH TOKEN / SIGNATURE / RSAPUBLICKEY).
enum AdbIdentity {
    static let displayName = "PryanikQuestROOT"
    private static let service = "com.pryanik.questroot.ios"
    private static let account = "adb-rsa-key"
    private static let lock = NSLock()
    private static var cachedKey: SecKey?
    private static var cachedPayload: Data?

    // MARK: - ключ

    static func privateKey() throws -> SecKey {
        lock.lock()
        defer { lock.unlock() }
        if let k = cachedKey { return k }
        if let data = loadStoredKey(),
           let k = SecKeyCreateWithData(data as CFData, [
               kSecAttrKeyType as String: kSecAttrKeyTypeRSA,
               kSecAttrKeyClass as String: kSecAttrKeyClassPrivate,
           ] as CFDictionary, nil) {
            cachedKey = k
            return k
        }
        var err: Unmanaged<CFError>?
        let attrs: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeRSA,
            kSecAttrKeySizeInBits as String: 2048,
        ]
        guard let key = SecKeyCreateRandomKey(attrs as CFDictionary, &err) else {
            throw AdbError.auth("Не удалось создать RSA-ключ: \(err?.takeRetainedValue().localizedDescription ?? "ошибка")")
        }
        if let repr = SecKeyCopyExternalRepresentation(key, &err) as Data? {
            storeKey(repr)
        }
        cachedKey = key
        return key
    }

    /// Сброс кэша (для тестов).
    static func resetCache() {
        lock.lock()
        cachedKey = nil
        cachedPayload = nil
        lock.unlock()
    }

    // MARK: - подпись токена

    /// Подписывает 20-байтовый TOKEN от adbd (PKCS#1 v1.5, SHA-1 DigestInfo — как делает adb).
    static func signToken(_ token: Data) throws -> Data {
        let key = try privateKey()
        var err: Unmanaged<CFError>?
        guard let sig = SecKeyCreateSignature(key, .rsaSignatureDigestPKCS1v15SHA1, token as CFData, &err) as Data? else {
            throw AdbError.auth("Не удалось подписать ADB-токен: \(err?.takeRetainedValue().localizedDescription ?? "ошибка")")
        }
        return sig
    }

    // MARK: - публичный ключ в формате adb

    /// Возвращает payload для AUTH(RSAPUBLICKEY): base64(RSAPublicKey struct) + " " + name + NUL.
    static func publicKeyPayload() throws -> Data {
        lock.lock()
        if let p = cachedPayload {
            lock.unlock()
            return p
        }
        lock.unlock()

        let key = try privateKey()
        guard let pub = SecKeyCopyPublicKey(key) else {
            throw AdbError.auth("Не удалось получить публичный RSA-ключ")
        }
        var err: Unmanaged<CFError>?
        guard let der = SecKeyCopyExternalRepresentation(pub, &err) as Data? else {
            throw AdbError.auth("Не удалось экспортировать публичный RSA-ключ")
        }
        let (modulus, exponent) = try parsePKCS1PublicKey(der)
        let payload = buildPublicKeyPayload(modulusBE: modulus, exponent: exponent)

        lock.lock()
        cachedPayload = payload
        lock.unlock()
        return payload
    }

    /// Собирает 524-байтовую структуру RSAPublicKey (little-endian) и кодирует как в AdbPublicKey.java.
    static func buildPublicKeyPayload(modulusBE: [UInt8], exponent: UInt32) -> Data {
        var nBE = modulusBE
        while nBE.count < 256 { nBE.insert(0, at: 0) }
        if nBE.count > 256 { nBE.removeFirst(nBE.count - 256) }
        let nLE = Array(nBE.reversed())

        let n0 = UInt32(nLE[0]) | (UInt32(nLE[1]) << 8) | (UInt32(nLE[2]) << 16) | (UInt32(nLE[3]) << 24)
        var inv: UInt32 = 1
        for _ in 0..<5 { inv = inv &* (2 &- n0 &* inv) }
        let n0inv = 0 &- inv
        let rrLE = rrModN(nBE: nBE)

        var out = Data(capacity: 524)
        out.appendLE(64)
        out.appendLE(n0inv)
        out.append(contentsOf: nLE)
        out.append(contentsOf: rrLE)
        out.appendLE(exponent)
        return Data((out.base64EncodedString() + " " + displayName + "\u{0}").utf8)
    }

    /// rr = 2^4096 mod n (little-endian, 256 байт).
    static func rrModN(nBE: [UInt8]) -> [UInt8] {
        let n = nBE
        var rem = [UInt8](repeating: 0, count: 256)
        rem[255] = 1
        for _ in 0..<4096 {
            var carry: UInt8 = 0
            var idx = 255
            while idx >= 0 {
                let v = (Int(rem[idx]) << 1) | Int(carry)
                rem[idx] = UInt8(v & 0xFF)
                carry = UInt8(v >> 8)
                idx -= 1
            }
            // старший бит мог выйти за 256 байт: тогда результат заведомо >= n
            if carry != 0 || ge(rem, n) {
                var borrow = 0
                var j = 255
                while j >= 0 {
                    let d = Int(rem[j]) - Int(n[j]) - borrow
                    if d < 0 {
                        rem[j] = UInt8(d + 256)
                        borrow = 1
                    } else {
                        rem[j] = UInt8(d)
                        borrow = 0
                    }
                    j -= 1
                }
            }
        }
        return Array(rem.reversed())
    }

    private static func ge(_ a: [UInt8], _ b: [UInt8]) -> Bool {
        var i = 0
        while i < a.count {
            if a[i] != b[i] { return a[i] > b[i] }
            i += 1
        }
        return true
    }

    // MARK: - DER

    private struct DERReader {
        let bytes: [UInt8]
        var pos = 0

        mutating func readTLV() throws -> (tag: UInt8, value: [UInt8]) {
            guard pos + 2 <= bytes.count else { throw AdbError.auth("Некорректный DER ключа") }
            let tag = bytes[pos]
            pos += 1
            var len = Int(bytes[pos])
            pos += 1
            if len & 0x80 != 0 {
                let n = len & 0x7F
                guard n > 0, n <= 4, pos + n <= bytes.count else { throw AdbError.auth("Некорректная длина DER") }
                len = 0
                for _ in 0..<n {
                    len = (len << 8) | Int(bytes[pos])
                    pos += 1
                }
            }
            guard pos + len <= bytes.count else { throw AdbError.auth("DER обрезан") }
            let value = Array(bytes[pos..<(pos + len)])
            pos += len
            return (tag, value)
        }
    }

    static func parsePKCS1PublicKey(_ der: Data) throws -> (modulus: [UInt8], exponent: UInt32) {
        var top = DERReader(bytes: Array(der))
        let seq = try top.readTLV()
        guard seq.tag == 0x30 else { throw AdbError.auth("Ожидалась последовательность DER") }
        var inner = DERReader(bytes: seq.value)
        let n = try inner.readTLV()
        let e = try inner.readTLV()
        guard n.tag == 0x02, e.tag == 0x02 else { throw AdbError.auth("Ожидались INTEGER в DER ключа") }
        var mod = n.value
        while mod.count > 1 && mod[0] == 0 { mod.removeFirst() }
        var exp: UInt32 = 0
        for b in e.value.prefix(4) { exp = (exp << 8) | UInt32(b) }
        return (mod, exp)
    }

    // MARK: - хранилище ключа

    private static var testKeyFile: String? {
        ProcessInfo.processInfo.environment["PQ_KEY_FILE"]
    }

    private static func fallbackKeyURL() -> URL? {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        return dir.appendingPathComponent("PryanikQuestROOT/adb-rsa-key.bin")
    }

    private static func loadStoredKey() -> Data? {
        if let f = testKeyFile {
            return FileManager.default.contents(atPath: f)
        }
        if let d = keychainLoad() { return d }
        if let u = fallbackKeyURL(), let d = try? Data(contentsOf: u) { return d }
        return nil
    }

    private static func storeKey(_ data: Data) {
        if let f = testKeyFile {
            let u = URL(fileURLWithPath: f)
            try? FileManager.default.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: u, options: .atomic)
            return
        }
        if keychainStore(data) { return }
        if let u = fallbackKeyURL() {
            try? FileManager.default.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: u, options: .atomic)
        }
    }

    private static func keychainLoad() -> Data? {
        #if os(iOS)
        let q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data, !d.isEmpty else { return nil }
        return d
        #else
        return nil
        #endif
    }

    private static func keychainStore(_ data: Data) -> Bool {
        #if os(iOS)
        let del: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(del as CFDictionary)
        let add: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
        #else
        return false
        #endif
    }
}
