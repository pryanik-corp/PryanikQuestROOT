#!/usr/bin/env python3
"""Мок adbd (plain ADB over TCP) для проверки iOS-клиента без шлема.

Слушает 127.0.0.1:<port>, выполняет ту же ролевую модель, что adbd:
CNXN → AUTH TOKEN → AUTH SIGNATURE → AUTH RSAPUBLICKEY → проверка RSA-подписи
и структуры adb-ключа → CNXN. Затем обслуживает OPEN/OKAY/WRTE/CLSE:
  shell,v2,raw:<cmd>  — команды цепочки root (как fake-adb);
  sync:               — SEND/DATA/DONE (запись файлов payload).
Печатает отчёт в stdout.
"""
import base64
import hashlib
import os
import random
import re
import socket
import ssl
import struct
import sys
import threading
import time
from pathlib import Path

STLS = 0x534c5453
STLS_VERSION = 0x01000000
CNXN = 0x4e584e43
AUTH = 0x48545541
OPEN = 0x4e45504f
OKAY = 0x59414b4f
CLSE = 0x45534c43
WRTE = 0x45545257
VERSION = 0x01000001
MAX_DATA = 262144

BOOT_ID = "11111111-2222-3333-4444-555555555555"
KERNEL = "5.10.252-ge3ce31dc3774"
BUILD = "4183210031400610"
SLIDE = 0x600000
X28 = 0xFFFFFFC009EDF178 + SLIDE

DEVICE_FILES = [
    "wq7x_run", "wq7x_kprobe", "cranberry_payload.sh", "session.sh", "singularity_magisk.sh",
    "guard.sh", "librootbeer_su.so", "singularity-Magisk.apk", "asuid", "submount", "fixdir",
    "rb_daemon", "rb_su",
]

STATE_DIR = Path(sys.argv[2]) if len(sys.argv) > 2 else Path("/tmp/pq-mock-state")
MODE = os.environ.get("FAKE_MODE", "normal")
TLS_MODE = os.environ.get("PQ_MOCK_TLS", "") == "1"
TLS_CERT = os.environ.get("PQ_MOCK_TLS_CERT", "")
TLS_KEY = os.environ.get("PQ_MOCK_TLS_KEY", "")


def tmpdir() -> Path:
    d = STATE_DIR / "data" / "local" / "tmp"
    d.mkdir(parents=True, exist_ok=True)
    return d


# ------------------------------------------------------------------ adb wire

def pack(cmd, a0, a1, data=b""):
    hdr = struct.pack("<IIIIII", cmd, a0, a1, len(data), sum(data) & 0xFFFFFFFF, (~cmd) & 0xFFFFFFFF)
    return hdr + data


class Conn:
    def __init__(self, sock: socket.socket):
        self.sock = sock
        self.buf = b""

    def read_exact(self, n):
        while len(self.buf) < n:
            chunk = self.sock.recv(65536)
            if not chunk:
                raise EOFError()
            self.buf += chunk
        out, self.buf = self.buf[:n], self.buf[n:]
        return out

    def read_packet(self):
        h = self.read_exact(24)
        cmd, a0, a1, ln, crc, magic = struct.unpack("<IIIIII", h)
        if magic != (~cmd) & 0xFFFFFFFF:
            raise ValueError("bad magic")
        data = self.read_exact(ln) if ln else b""
        return cmd, a0, a1, data

    def send(self, cmd, a0, a1, data=b""):
        self.sock.sendall(pack(cmd, a0, a1, data))


# ------------------------------------------------------------------ RSA проверка

def der_int(v: int) -> bytes:
    b = v.to_bytes((v.bit_length() + 7) // 8 or 1, "big")
    if b[0] & 0x80:
        b = b"\x00" + b
    return b"\x02" + bytes([len(b)]) + b


def verify_pubkey(pub_payload: bytes):
    """pub_payload = base64(524) + ' ' + name + NUL. Возвращает (n, e) или бросает."""
    text = pub_payload.rstrip(b"\x00").decode("utf-8", "replace")
    b64 = text.split(" ", 1)[0]
    raw = base64.b64decode(b64)
    assert len(raw) == 524, f"pubkey length {len(raw)} != 524"
    length, n0inv = struct.unpack_from("<II", raw, 0)
    assert length == 64, f"RSAPublicKey.len {length} != 64"
    n_le = raw[8:264]
    rr_le = raw[264:520]
    e = struct.unpack_from("<I", raw, 520)[0]
    n = int.from_bytes(n_le, "little")
    rr = int.from_bytes(rr_le, "little")
    assert n.bit_length() == 2048 and n & 1 == 1, "modulus not 2048-bit odd"
    inv = pow(n & 0xFFFFFFFF, -1, 1 << 32)
    assert n0inv == ((1 << 32) - inv) & 0xFFFFFFFF, "n0inv mismatch"
    assert rr == pow(2, 4096, n), "rr mismatch"
    assert e > 1 and e < (1 << 31) and e & 1 == 1, f"bad exponent {e}"
    return n, e


def verify_signature(n: int, e: int, token: bytes, sig: bytes) -> bool:
    if len(sig) != 256:
        return False
    m = pow(int.from_bytes(sig, "big"), e, n)
    block = m.to_bytes(256, "big")
    digestinfo = bytes.fromhex("3021300906052b0e03021a05000414") + token
    return block.endswith(digestinfo) and block.startswith(b"\x00\x01")


# ------------------------------------------------------------------ команды устройства

def kernel_log():
    stamp = time.strftime("%m-%d %H:%M:%S")
    return (
        f"{stamp} ------------[ cut here ]------------\n"
        f"{stamp} WARNING: CPU: 1 PID: 4242 at kernel/sched/core.c:1 process_preds+0x6c8/0x80\n"
        f"{stamp} CPU: 1 PID: 4242 Comm: wq7x_kprobe Tainted: G        W\n"
        f"{stamp} x28: {X28:016x} x27: 0000000000000000\n"
        f"{stamp} ---[ end trace 0000000000000001 ]---\n"
    )


def exploit_log():
    return (
        f"BOOT_ID actual={BOOT_ID}\nKASLR_LOGCAT ...\nKASLR slide={SLIDE:x}\nSTAGE1_HIT\n"
        f"STAGE1_LEAK\nSTAGE2_PREP_HIT\nSTAGE2_FINAL_ARMED\nSTAGE2_FINAL_HIT\nROOT_RESULT=1\n"
        f"===== buffter payload bridge =====\nBUFFTER_PAYLOAD_START\nBRIDGE_PID=1234\n"
        f"uid=0(root) gid=0(root) context=u:r:su:s0\nCapEff:\t000001ffffffffff\n"
        f"BRIDGE_ENFORCE_RAW=0\nBRIDGE_GETENFORCE=Permissive\nBRIDGE_CONTEXT=u:r:su:s0\n"
        f"SESSION_RC=0\nBRIDGE_ENFORCE_AFTER_RAW=0\nBRIDGE_GETENFORCE_AFTER=Permissive\n"
        f"BUFFTER_PAYLOAD_DONE rc=0\nEXPLOIT_RC=0\n"
    )


def read_marker():
    p = tmpdir() / "buffter_app_boot_marker"
    return p.read_text().strip() if p.exists() else ""


def prev_boot():
    p = tmpdir() / "buffter_exploit.log"
    if p.exists():
        ls = p.read_text().splitlines()
        return ls[0] if ls else ""
    return ""


def is_root():
    return MODE == "rootactive" or (STATE_DIR / "rooted").exists()


def run_shell(cmd: str):
    """Возвращает (stdout:str, stderr:str, exit_code:int)."""
    cmd = cmd.replace("\r\n", "\n").replace("\r", "\n")

    # collectInfo из QuestModel.swift
    if "echo BATT=" in cmd and "echo WLAN=" in cmd:
        kernel = KERNEL if MODE != "badversion" else "5.10.999-other"
        lines_out = [
            f"BOOT_ID={BOOT_ID}", "MODEL=panther", f"KERNEL={kernel}", f"BUILD={BUILD}",
            "BATT=87", "ENFORCE=" + ("Permissive" if is_root() else "Enforcing"),
            "ID=" + ("uid=0(root) gid=0(root)" if is_root() else "uid=2000(shell) gid=2000(shell)"),
            "SU=" + ("uid=0(root) gid=0(root)" if is_root() else ""),
            "WLAN=192.168.1.50/24",
        ]
        return "\n".join(lines_out) + "\n", "", 0

    if "echo PROCS_BEGIN" in cmd:
        kernel = KERNEL if MODE != "badversion" else "5.10.999-other"
        marker = BOOT_ID if MODE == "marker" else read_marker()
        out = [
            f"BOOT_ID={BOOT_ID}", "DEVICE=panther", f"KERNEL={kernel}", f"BUILD={BUILD}",
            "SHELL_ID=" + ("uid=0(root) gid=0(root)" if is_root() else "uid=2000(shell) gid=2000(shell) context=u:r:shell:s0"),
            "ENFORCE=" + ("Permissive" if is_root() else "Enforcing"),
            "ENFORCE_RAW=" + ("0" if is_root() else "1"),
            "SU_ID=" + ("uid=0(root) gid=0(root)" if is_root() else ""),
            "PREV_BOOT=" + prev_boot(),
            "APP_BOOT_MARKER=" + marker,
            "PROCS_BEGIN", "PID  ARGS", "  1  init", "PROCS_END",
        ]
        return "\n".join(out) + "\n", "", 0

    if "STAGE_DONE" in cmd:
        d = tmpdir()
        out = []
        for name in DEVICE_FILES:
            p = d / name
            if p.exists():
                out.append(f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {name}")
        out.append("STAGE_DONE")
        return "\n".join(out) + "\n", "", 0

    if "BOOT_MARKER_SET" in cmd:
        m = re.search(r"printf '%s\\n' '([^']+)' > /data/local/tmp/buffter_app_boot_marker", cmd)
        if not m:
            return "", "bad marker cmd\n", 1
        (tmpdir() / "buffter_app_boot_marker").write_text(m.group(1) + "\n")
        return "BOOT_MARKER_SET\n", "", 0

    if "echo ===KERNEL_TAIL===" in cmd:
        rc = 1 if MODE == "probefail" else 0
        out = "PROBE_START=" + time.strftime("%m-%d %H:%M:%S") + f"\nFILTERPROBE_RC={rc}\n===KERNEL_TAIL===\n" + kernel_log()
        return out, "", 0

    if "EXPLOIT_STARTED" in cmd:
        (tmpdir() / "buffter_exploit.log").write_text(exploit_log())
        (STATE_DIR / "rooted").write_text("1")
        return "EXPLOIT_STARTED=4242\n", "", 0

    if "cat /data/local/tmp/buffter_exploit.log" in cmd:
        p = tmpdir() / "buffter_exploit.log"
        return (p.read_text() if p.exists() else ""), "", 0

    if "echo MAGISKD=" in cmd:
        return (f"BOOT_ID={BOOT_ID}\nENFORCE=Permissive\nENFORCE_RAW=0\nMAGISKD=777\n"
                "lrwxrwxrwx 1 root root 10 2026-01-01 00:00 /system/bin/su -> magisk\nROOTBEER_RESULT=1\n"), "", 0

    if cmd.strip() == "su -c id":
        return "uid=0(root) gid=0(root) context=u:r:su:s0\n", "", 0

    if "ip -f inet addr show wlan0" in cmd:
        return "27: wlan0: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500\n    inet 192.168.1.50/24 brd 192.168.1.255 scope global wlan0\n", "", 0

    if cmd.strip().startswith("sha256sum "):
        name = cmd.strip().split()[-1]
        p = tmpdir() / Path(name).name
        if p.exists():
            return f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {Path(name).name}\n", "", 0
        return "", f"sha256sum: {name}: No such file or directory\n", 1

    return "", f"sh: unknown command: {cmd[:80]}\n", 1


# ------------------------------------------------------------------ соединение

class StreamCtx:
    def __init__(self, host_local, dev_local, service, cmd=None):
        self.host_local = host_local
        self.dev_local = dev_local
        self.service = service
        self.cmd = cmd
        self.sync_buf = b""
        self.sync_path = None
        self.sync_data = bytearray()
        self.done = False


def handle_client(conn: Conn, addr):
    print(f"MOCK: client {addr}", flush=True)
    try:
        # ожидаем CNXN
        cmd, a0, a1, data = conn.read_packet()
        if cmd != CNXN:
            print(f"MOCK: expected CNXN, got 0x{cmd:x}", flush=True)
            return
        print(f"MOCK: CNXN version=0x{a0:x} maxdata={a1} banner={data.rstrip(bytes([0])).decode('utf-8', 'replace')}", flush=True)

        if TLS_MODE:
            # STLS: шлем предлагает TLS, ждёт ответный STLS, затем TLS 1.3 handshake.
            conn.send(STLS, STLS_VERSION, 0, b"")
            c2, a02, a12, d2 = conn.read_packet()
            if c2 != STLS:
                print(f"MOCK: expected STLS, got 0x{c2:x}", flush=True)
                return
            print(f"MOCK: client STLS arg0=0x{a02:x}", flush=True)
            ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
            ctx.minimum_version = ssl.TLSVersion.TLSv1_3
            ctx.maximum_version = ssl.TLSVersion.TLSv1_3
            ctx.load_cert_chain(certfile=TLS_CERT, keyfile=TLS_KEY)
            ctx.verify_mode = ssl.CERT_NONE
            conn.sock = ctx.wrap_socket(conn.sock, server_side=True)
            conn.buf = b""
            print(f"MOCK: TLS 1.3 handshake OK, cipher={conn.sock.cipher()}", flush=True)
            # Как настоящий adbd (adbd_wifi_secure_connect -> send_connect): после TLS
            # рукопожатия шлем сам присылает CNXN-баннер, хост ничего не отправляет.
            banner = ("device::ro.product.name=panther;ro.product.model=Quest 3S;ro.product.device=panther;"
                      "features=shell_v2,cmd,stat_v2\0")
            conn.send(CNXN, VERSION, MAX_DATA, banner.encode())
            print("MOCK: TLS CNXN banner sent by device (speaks first)", flush=True)
        else:
            token = bytes(random.getrandbits(8) for _ in range(20))
            conn.send(AUTH, 1, 0, token)
            sig = None
            pubkey = None
            while True:
                cmd, a0, a1, data = conn.read_packet()
                if cmd == AUTH and a0 == 2:
                    sig = data
                    print(f"MOCK: AUTH SIGNATURE len={len(data)}", flush=True)
                    conn.send(AUTH, 3, 0, b"")
                elif cmd == AUTH and a0 == 3:
                    pubkey = data
                    print(f"MOCK: AUTH RSAPUBLICKEY len={len(data)}", flush=True)
                    try:
                        n, e = verify_pubkey(pubkey)
                        ok = sig is not None and verify_signature(n, e, token, sig)
                        print(f"MOCK: pubkey verified (n0inv, rr OK), signature_ok={ok}", flush=True)
                    except Exception as ex:
                        print(f"MOCK: pubkey/signature check FAILED: {ex}", flush=True)
                        ok = False
                    if not ok:
                        print("MOCK: auth rejected", flush=True)
                        return
                    banner = ("device::ro.product.name=panther;ro.product.model=Quest 3S;ro.product.device=panther;"
                              "features=shell_v2,cmd,stat_v2\0")
                    conn.send(CNXN, VERSION, MAX_DATA, banner.encode())
                    break
                else:
                    print(f"MOCK: unexpected packet 0x{cmd:x} a0={a0}", flush=True)
                    return

        streams = {}
        next_dev = 1000

        def send_shell_result(st: StreamCtx):
            out, err, rc = run_shell(st.cmd)
            for ch, payload in ((1, out.encode()), (2, err.encode())):
                if payload:
                    conn.send(WRTE, st.dev_local, st.host_local, struct.pack("<BI", ch, len(payload)) + payload)
            conn.send(WRTE, st.dev_local, st.host_local, struct.pack("<BI", 3, 1) + bytes([rc & 0xFF]))
            conn.send(CLSE, st.dev_local, st.host_local)

        while True:
            try:
                cmd, a0, a1, data = conn.read_packet()
            except EOFError:
                break
            if cmd == OPEN:
                host_local = a0
                service = data.rstrip(b"\x00").decode("utf-8", "replace")
                next_dev += 1
                dev_local = next_dev
                print(f"MOCK: OPEN local={host_local} service={service[:60]!r}", flush=True)
                if service.startswith("shell,v2,raw:"):
                    st = StreamCtx(host_local, dev_local, "shell", service[len("shell,v2,raw:"):])
                    streams[host_local] = st
                    conn.send(OKAY, dev_local, host_local)
                elif service == "sync:":
                    st = StreamCtx(host_local, dev_local, "sync")
                    streams[host_local] = st
                    conn.send(OKAY, dev_local, host_local)
                else:
                    print(f"MOCK: unknown service {service!r}", flush=True)
                    conn.send(CLSE, 0, host_local)
            elif cmd == WRTE:
                st = streams.get(a0)
                if st is None:
                    continue
                conn.send(OKAY, st.dev_local, st.host_local)
                if st.service == "shell":
                    # shell-v2 stdin: ищем CLOSE_STDIN (id=4)
                    if len(data) >= 5 and data[0] == 4 and not st.done:
                        st.done = True
                        send_shell_result(st)
                else:
                    st.sync_buf += data
                    while len(st.sync_buf) >= 8:
                        ident = st.sync_buf[:4]
                        if ident == b"SEND":
                            ln = struct.unpack_from("<I", st.sync_buf, 4)[0]
                            if len(st.sync_buf) < 8 + ln:
                                break
                            spec = st.sync_buf[8:8 + ln].decode()
                            st.sync_buf = st.sync_buf[8 + ln:]
                            st.sync_path = spec.rsplit(",", 1)[0]
                            st.sync_data = bytearray()
                        elif ident == b"DATA":
                            ln = struct.unpack_from("<I", st.sync_buf, 4)[0]
                            if len(st.sync_buf) < 8 + ln:
                                break
                            st.sync_data += st.sync_buf[8:8 + ln]
                            st.sync_buf = st.sync_buf[8 + ln:]
                        elif ident == b"DONE":
                            if len(st.sync_buf) < 8:
                                break
                            st.sync_buf = st.sync_buf[8:]
                            dst = STATE_DIR / st.sync_path.lstrip("/")
                            dst.parent.mkdir(parents=True, exist_ok=True)
                            dst.write_bytes(bytes(st.sync_data))
                            print(f"MOCK: sync SEND {st.sync_path} ({len(st.sync_data)} bytes)", flush=True)
                            conn.send(WRTE, st.dev_local, st.host_local, b"OKAY" + b"\x00" * 4)
                        elif ident == b"QUIT":
                            st.sync_buf = st.sync_buf[4:]
                        else:
                            print(f"MOCK: unknown sync id {ident!r}", flush=True)
                            st.sync_buf = b""
                            break
            elif cmd == CLSE:
                streams.pop(a0, None)
            elif cmd == OKAY:
                pass
            else:
                print(f"MOCK: unhandled 0x{cmd:x}", flush=True)
    except Exception as e:
        print(f"MOCK: connection error: {e}", flush=True)
    finally:
        try:
            conn.sock.close()
        except Exception:
            pass


def main():
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 15555
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    bind_host = os.environ.get("PQ_MOCK_BIND", "127.0.0.1")
    s.bind((bind_host, port))
    s.listen(5)
    print(f"MOCK: adbd listening on {bind_host}:{port}, state={STATE_DIR}", flush=True)
    while True:
        c, a = s.accept()
        threading.Thread(target=handle_client, args=(Conn(c), a), daemon=True).start()


if __name__ == "__main__":
    main()
