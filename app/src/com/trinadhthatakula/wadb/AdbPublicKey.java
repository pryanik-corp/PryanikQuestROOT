package com.trinadhthatakula.wadb;

import java.math.BigInteger;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.security.interfaces.RSAPublicKey;
import java.util.Arrays;
import java.util.Base64;
import kotlin.Metadata;
import kotlin.collections.ArraysKt;
import kotlin.io.ConstantsKt;
import kotlin.jvm.internal.Intrinsics;
import kotlin.text.Charsets;
import kotlin.text.StringsKt;

/* compiled from: AdbPublicKey.kt */
@Metadata(d1 = {"\u00006\n\u0002\u0018\u0002\n\u0002\u0010\u0000\n\u0002\b\u0003\n\u0002\u0010\b\n\u0002\b\u0002\n\u0002\u0018\u0002\n\u0002\b\u0002\n\u0002\u0010\u0002\n\u0000\n\u0002\u0010\u000e\n\u0000\n\u0002\u0010\u0012\n\u0000\n\u0002\u0018\u0002\n\u0002\b\u0003\bÀ\u0002\u0018\u00002\u00020\u0001B\t\b\u0002¢\u0006\u0004\b\u0002\u0010\u0003J\u000e\u0010\n\u001a\u00020\u000b2\u0006\u0010\f\u001a\u00020\rJ\u0016\u0010\u000e\u001a\u00020\u000f2\u0006\u0010\u0010\u001a\u00020\u00112\u0006\u0010\f\u001a\u00020\rJ\u0010\u0010\u0012\u001a\u00020\u000f2\u0006\u0010\u0013\u001a\u00020\bH\u0002R\u000e\u0010\u0004\u001a\u00020\u0005X\u0082T¢\u0006\u0002\n\u0000R\u000e\u0010\u0006\u001a\u00020\u0005X\u0082T¢\u0006\u0002\n\u0000R\u0016\u0010\u0007\u001a\n \t*\u0004\u0018\u00010\b0\bX\u0082\u0004¢\u0006\u0002\n\u0000¨\u0006\u0014"}, d2 = {"Lcom/trinadhthatakula/wadb/AdbPublicKey;", "", "<init>", "()V", "MODULUS_BYTES", "", "KEY_BYTES", "wordRange", "Ljava/math/BigInteger;", "kotlin.jvm.PlatformType", "validateDisplayName", "", "displayName", "", "encode", "", "key", "Ljava/security/interfaces/RSAPublicKey;", "littleEndian", "value", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
/* loaded from: classes.dex */
public final class AdbPublicKey {
    private static final int KEY_BYTES = 524;
    private static final int MODULUS_BYTES = 256;
    public static final AdbPublicKey INSTANCE = new AdbPublicKey();
    private static final BigInteger wordRange = BigInteger.ONE.shiftLeft(32);

    private AdbPublicKey() {
    }

    public final void validateDisplayName(String displayName) {
        Intrinsics.checkNotNullParameter(displayName, "displayName");
        String str = displayName;
        if (!StringsKt.isBlank(str)) {
            int i = 0;
            while (true) {
                if (i < str.length()) {
                    if (Character.isISOControl(str.charAt(i))) {
                        break;
                    } else {
                        i++;
                    }
                } else {
                    byte[] bytes = displayName.getBytes(Charsets.UTF_8);
                    Intrinsics.checkNotNullExpressionValue(bytes, "getBytes(...)");
                    if (bytes.length <= 128) {
                        return;
                    }
                }
            }
        }
        throw new IllegalArgumentException("Choose a display name of up to 128 UTF-8 bytes without control characters.".toString());
    }

    public final byte[] encode(RSAPublicKey key, String displayName) {
        Intrinsics.checkNotNullParameter(key, "key");
        Intrinsics.checkNotNullParameter(displayName, "displayName");
        validateDisplayName(displayName);
        BigInteger modulus = key.getModulus();
        if (modulus.signum() <= 0 || modulus.bitLength() != 2048 || !modulus.testBit(0)) {
            throw new IllegalArgumentException("ADB pairing requires a 2048-bit RSA public key.".toString());
        }
        if (key.getPublicExponent().signum() <= 0 || key.getPublicExponent().bitLength() > 31) {
            throw new IllegalArgumentException("Unsupported ADB public-key exponent.".toString());
        }
        BigInteger bigInteger = wordRange;
        BigInteger modInverse = modulus.mod(bigInteger).modInverse(bigInteger);
        BigInteger mod = BigInteger.ONE.shiftLeft(ConstantsKt.DEFAULT_BLOCK_SIZE).mod(modulus);
        ByteBuffer putInt = ByteBuffer.allocate(KEY_BYTES).order(ByteOrder.LITTLE_ENDIAN).putInt(64).putInt(bigInteger.subtract(modInverse).intValue());
        Intrinsics.checkNotNull(modulus);
        ByteBuffer put = putInt.put(littleEndian(modulus));
        Intrinsics.checkNotNull(mod);
        byte[] bytes = (Base64.getEncoder().encodeToString(put.put(littleEndian(mod)).putInt(key.getPublicExponent().intValue()).array()) + " " + displayName + "\u0000").getBytes(Charsets.UTF_8);
        Intrinsics.checkNotNullExpressionValue(bytes, "getBytes(...)");
        return bytes;
    }

    private final byte[] littleEndian(BigInteger value) {
        byte[] byteArray = value.toByteArray();
        Intrinsics.checkNotNullExpressionValue(byteArray, "toByteArray(...)");
        byte[] copyOf = Arrays.copyOf(ArraysKt.reversedArray(byteArray), MODULUS_BYTES);
        Intrinsics.checkNotNullExpressionValue(copyOf, "copyOf(...)");
        return copyOf;
    }
}
