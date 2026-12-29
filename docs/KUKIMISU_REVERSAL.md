# KukiMisu Q3S — Full Reversal

**APK:** `KukiMisuQ3s.apk`  
**Package:** `com.kuki.kukimisu`  
**Size:** 12,642,593 bytes  
**SHA-256:** `bdb8983b3a2ad67262a2b358b31d9d9b6121a11d0a0fdf4f19fda64509bbb99b`  
**Signed:** `META-INF/BRICKTAG.RSA` (alias "BRICKTAG")  
**Min SDK:** 29 (Android 10)  
**Target SDK:** 34 (Android 14)  
**Internal brand:** "BUFFTER"  
**Target device:** Quest 3S (codename "panther") — HARD-LOCKED, single device only  
**Analysis date:** 2026-12-28

---

## 00 — Executive Summary

KukiMisu is a single-purpose runtime rooting tool for the Meta Quest 3S headset. It is a **complete architectural rewrite** of the RASPSU root flow, replacing RASPSU's encrypted vault + JNI native execution model with a **Wireless ADB (WADB) delivery mechanism**. The app pairs with the headset over Wi-Fi using mDNS-discovered ADB, stages 13 payload files to `/data/local/tmp/`, then orchestrates the identical kprobe KASLR leak → SO_REUSEPORT UAF exploit chain that RASPSU uses — but driven entirely through shell commands over the ADB bridge instead of from native code.

The exploit binaries (`wq7x_kprobe`, `wq7x_run`) and the entire RootBeer persistence layer (`rb_daemon`, `rb_su`, `guard.sh`, `session.sh`, `singularity_magisk.sh`) are **shared components from the RASPSU project**, repackaged without encryption. The payloads are stored as plaintext assets in `assets/payload/` — no AES-256-GCM vault, no decryption keys, no native JNI loader.

**Key architectural differences from RASPSU:**

| Dimension | RASPSU v1.7.9 / v1.8.1 | KukiMisu |
|---|---|---|
| Payload storage | AES-256-GCM encrypted vault (32-33 slots) | Plaintext `assets/payload/` |
| Delivery | In-process JNI native code execution | Wireless ADB shell commands |
| Device support | Quest 3S, Quest 3, Quest 2 (multi-route) | Quest 3S ONLY (panther) |
| Exploit routes | RaspsuFlow, Fugu/DirtyFrag, Mochi/Kugel, Reuseport | Single route: kprobe + SO_REUSEPORT |
| Language | Java + Kotlin + native C/Rust | Kotlin app + shell scripts + same native binaries |
| Boot lock | None (unlimited retries) | One attempt per boot (boot marker) |
| Integrity check | None on payloads | SHA-256 hash of all 13 staged files |
| Connection | Local-only | Wi-Fi mDNS pairing (SPAKE2 + Curve25519) |
| UI framework | XML layouts | Fully programmatic (no XML) |

**Evidence grading** (per BYTE Engineering §07.5):
- **Observed:** N/A (no device execution in this analysis)
- **Read:** All findings below are from direct inspection of decompiled source and binary artifacts
- **Inferred:** Noted where applicable
- **Hypothesised:** Noted where applicable

---

## 01 — APK Structure

```
KukiMisuQ3s.apk (12,642,593 bytes)
├── AndroidManifest.xml (binary XML)
├── META-INF/
│   ├── BRICKTAG.RSA          ← signing certificate
│   ├── BRICKTAG.SF
│   └── MANIFEST.MF
├── classes.dex                ← 489 classes (Kotlin + WADB library)
├── assets/
│   ├── kukimisu_banner.webp   ← branding
│   ├── kukimisu_icon.webp     ← splash icon
│   └── payload/               ← 13 plaintext payload files
│       ├── wq7x_kprobe       ← KASLR leak binary (38 KB, C/Clang)
│       ├── wq7x_run           ← SO_REUSEPORT exploit (648 KB, Rust)
│       ├── buffter_payload.sh ← uid-0 bridge script
│       ├── session.sh         ← root session orchestrator (655 lines)
│       ├── singularity_magisk.sh ← Magisk installer (813 lines)
│       ├── guard.sh           ← 12-hour root supervisor (441 lines)
│       ├── librootbeer_su.so  ← LD_PRELOAD FIFO shim (7 KB)
│       ├── singularity-Magisk.apk ← Magisk v30.7 fork (6 MB)
│       ├── asuid              ← UID-drop-and-exec binary (2.2 MB)
│       ├── submount           ← bind-mount mirror builder (2.2 MB)
│       ├── fixdir             ← directory permission fixer (2.2 MB)
│       ├── rb_daemon          ← uid-0 root daemon (2.2 MB)
│       └── rb_su              ← rb_daemon client (2.2 MB)
├── lib/arm64-v8a/             ← native WADB libraries
│   ├── libbcprov-jdk18on.so
│   ├── libkotlinx-io-jvm.so
│   ├── libnative-wadb-jvm.so
│   └── [3 more .so files]
├── res/                       ← minimal (no layouts)
└── kotlin/                    ← Kotlin metadata
```

**Notable:** The 5 "RootBeer" utilities (`rb_daemon`, `rb_su`, `asuid`, `submount`, `fixdir`) are all ~2.2 MB each. They are native C binaries statically linked against Android Bionic libc (AOSP NDK), compiled with:
- Android Clang 18.0.0 (build 11368308, +pgo +bolt +lto +mlgo, based on r510928)
- Android Clang 18.0.1 (build 12027248, based on r522817)

The exploit binary `wq7x_run` (648 KB) is a Rust binary compiled with:
- `rustc 58cf8f9c35b355199727627d07ae34a4e2846d67` (nightly toolchain)
- Crates: `aes-0.8.4`, `fips203-0.4.3`, `fips204-0.4.6`, `keccak-0.1.6`, `block-buffer-0.10.4`, `miniz_oxide-0.9.1`, `gimli-0.34.0`, `addr2line-0.27.1`
- Source files: `src/q7k.rs`, `src/q7x.rs`, `src/q7v.rs`

The KASLR probe `wq7x_kprobe` (38 KB) is a small C binary compiled with Clang 22.1.8. String analysis shows: `spray made=`, `filterprobe2 done`, `spray_unix`, `sys_socket`, `target`, `ioctl_basics`, `sys_ioctl`.

---

## 02 — Application Architecture

### 2.1 Java/Kotlin Source (5 app-specific classes)

**`com.kuki.kukimisu.MainActivity`** (1419 lines)
The single activity. No XML layout files — the entire UI is built programmatically in `onCreate()`:

- Dark gradient background (0xFF0A0A1A → 0xFF0D0D2A)
- Three swappable color themes stored in SharedPreferences "kukimisu_prefs"
- Card 1: "Wireless ADB" — Enable Wireless ADB, Start Pairing, 6-digit code entry, Pair, Reconnect, Forget
- Card 2: "Root this headset" — ROOT NOW button
- Live scrolling log panel (240-line ring buffer), saved to `/sdcard/Download/KukiMisu/kukimisu_app_log.txt`
- Hardcoded text: "Quest 3S (panther) · build 4183210031400610 / Kernel 5.10.252-ge3ce31dc3774"
- Footer: "Runtime-only root. No partition is written."

`onRootClicked()` flow:
1. Checks ADB is connected via `ConnectionManager`
2. Calls `prepareStage()` — copies all 13 `RootFlow.ASSET_NAMES` from `assets/payload/` to external files dir `stage/`
3. Tests if ADB shell can read the staged files (`shellCanRead`)
4. Falls back to `stageToDownloads()` (MediaStore API → `/sdcard/Download/BUFFTER/`) if the external files dir is not shell-readable
5. Creates `RootFlow` with shell and log callbacks → `rootFlow.run(stagePath)`
6. Worker thread named `"buffter-root-flow"`

**`com.kuki.kukimisu.ConnectionManager`** (854 lines)
Manages the entire wireless ADB lifecycle:

- Identity: `"buffter-root"`, display name: `"BUFFTER temp root"`
- Thread: `"buffter-adb"`
- Uses the `com.trinadhthatakula.wadb` library for all ADB operations
- mDNS discovery for pairing port and connection port
- SPAKE2 + Curve25519 key exchange during pairing (6-digit code)
- Persistent pairing identity saved across app restarts
- Shell command execution with 3x retry and automatic reconnection on IOException
- ADB bridge command limit: 4000 bytes per command

**`com.kuki.kukimisu.RootFlow`** (728 lines)
The exploit orchestrator. This is the core logic class.

**`com.kuki.kukimisu.FlowResult`** (202 lines)
Sealed result class: `Success(proof)`, `AlreadyRoot(identity)`, `Failure(message, rebootRequired, deviceTail)`

**`com.kuki.kukimisu.KukiSplash`** (17 lines)
Trivial 1.5-second splash screen animation.

### 2.2 WADB Library (21 classes)

The `com.trinadhthatakula.wadb` package provides a full wireless ADB implementation:

- mDNS service discovery (`_adb-tls-pairing._tcp` and `_adb-tls-connect._tcp`)
- SPAKE2+ key exchange with Curve25519 for pairing
- TLS 1.3 encrypted transport
- ADB wire protocol (CNXN, AUTH, OPEN, WRTE, CLSE messages)
- Shell command execution via ADB shell service
- Identity management (save/forget pairing keys)

This is the open-source WADB library by Trinadh Thatakula, adapted for the headset rooting use case.

---

## 03 — The Root Flow (RootFlow.java)

### 3.1 Hard-coded Target Lock

```java
DEVICE_NAME   = "panther"                     // Quest 3S ONLY
DEVICE_BUILD  = "4183210031400610"             // specific OTA build
DEVICE_KERNEL = "5.10.252-ge3ce31dc3774"       // kernel version
STATIC_CTYPE  = 0xffffffc009edf178L            // _ctype symbol in this exact kernel
MAX_SLIDE     = 0x3f0000000000L                // max KASLR slide
SLIDE_MASK    = 0x1fffffL                       // 2 MiB alignment
```

The flow **refuses to run** if any of these preconditions fail. This is a build-pinned exploit — a single OTA update renders it inoperable.

### 3.2 Payload Integrity

All 13 payload files have SHA-256 hashes hardcoded in `EXPECTED_HASHES`:

```java
"wq7x_run"              → "b90a37f7ffed05..."
"wq7x_kprobe"           → "bd9d2a6fb31b34..."
"buffter_payload.sh"     → "5b1dac61f42ca0..."
"session.sh"            → "c20f459e554389..."
"singularity_magisk.sh" → "d8e96ebb31b03f..."
"guard.sh"              → "5cfad13d1e73f2..."
"librootbeer_su.so"     → "d12a4b1e5b2a28..."
"singularity-Magisk.apk"→ "bbf0a5ffa7f170..."
"asuid"                 → "0a44b65b7b3ad7..."
"submount"              → "af44a9fbd0d8ba..."
"fixdir"                → "b59e6b1db7f3e3..."
"rb_daemon"             → "cd1ee5d5ff8c82..."
"rb_su"                 → "eb8f7a68aa0a69..."
```

After staging to `/data/local/tmp/`, the flow runs `sha256sum` on each file and compares. Any mismatch aborts.

### 3.3 Boot Marker (One-Attempt-Per-Boot)

Before exploiting, the flow reads the kernel boot ID from `/proc/sys/kernel/random/boot_id` and writes it to `/data/local/tmp/buffter_app_boot_marker`. On subsequent attempts within the same boot, the marker is detected and the flow refuses to continue. This prevents repeated exploit attempts that could destabilize the kernel — the user must reboot to try again.

### 3.4 Exploit Chain

**Phase 1: KASLR Leak via kprobe**

```
wq7x_kprobe → triggers process_preds+0x6c8 WARNING in dmesg
            → x28 register value leaked in WARNING block
            → slide = x28 - STATIC_CTYPE (0xffffffc009edf178)
            → validated: 2 MiB aligned, within MAX_SLIDE, timestamp fresh
```

The flow runs `wq7x_kprobe` with a 30-second timeout, then parses `/proc/kmsg` (kernel log) for a WARNING block containing:
- `process_preds+0x6c8` as the faulting location
- `Comm: wq7x_kprobe` confirming the trigger source
- `x28 : 0x...` containing the leaked `_ctype` address

The KASLR slide is derived as `x28_value - STATIC_CTYPE`. It is validated for:
- 2 MiB alignment (bottom 21 bits must be zero)
- Plausible range (non-zero, within `MAX_SLIDE`)
- Freshness (WARNING timestamp must be after the probe was started)

**Phase 2: SO_REUSEPORT Use-After-Free**

```
wq7x_run <17 numeric params> <hex_slide>
  → creates SO_REUSEPORT timer sockets
  → races timer expiry with socket close to trigger UAF
  → overwrites freed slab object to gain kernel write
  → installs fake credentials (full capabilities + uid 0)
  → executes buffter_payload.sh as uid 0
```

The 17 numeric parameters are hardcoded:
```
16000 600 100 30000 200 20000 5000 100000 200 1 auto auto 1 1 64 1 5
```

The exploit runs in background (`setsid sh -c '...'`) and writes progress to `/data/local/tmp/buffter_exploit.log`. The flow polls this log with a **900-second (15-minute) timeout** looking for:
- `BUFFTER_PAYLOAD_DONE` with `rc=0`
- `SESSION_RC=0`
- `STAGE1_LEAK` and `STAGE2_FINAL_ARMED` markers
- Correct KASLR slide in the log
- `CapEff=000001ffffffffff` (full capabilities)
- `BRIDGE_ENFORCE_RAW=0` (SELinux permissive)
- `BRIDGE_GETENFORCE_AFTER=Permissive`

### 3.5 Post-Exploit Verification (22 Proof Prefixes)

The flow filters exploit output for 22 specific log prefixes to build a proof string:

```
STAGE1_LEAK, STAGE2_FINAL_ARMED, BRIDGE_ID, BRIDGE_CAP,
BRIDGE_ENFORCE, BRIDGE_ENFORCE_RAW, BRIDGE_GETENFORCE_BEFORE,
BRIDGE_GETENFORCE_AFTER, SESSION_RC, BUFFTER_PAYLOAD_DONE,
VERIFY_BOOTID, VERIFY_ENFORCE, VERIFY_GETENFORCE,
VERIFY_SU_EXISTS, VERIFY_MAGISK_EXISTS, VERIFY_SU_UID,
VERIFY_SU_CONTEXT, VERIFY_MAGISKD, VERIFY_MAGISK_VERSION,
VERIFY_MANAGER_INSTALLED, VERIFY_MANAGER_APK_SHA256,
VERIFY_APP_UID_SU
```

Additionally verifies:
- Boot ID unchanged (kernel didn't panic/reboot)
- SELinux is Permissive
- `/system/bin/su` and `/system/bin/magisk` exist
- `su -c id` returns `uid=0` with context `u:r:magisk:s0`
- `magiskd` is running
- Magisk version contains `"1db2ceaf"` (Singularity fork tag)
- Manager package installed with versionCode ≥ 30700
- Manager APK SHA-256 matches `APK_SHA256` constant
- App-UID su works (via `asuid`)

---

## 04 — Payload Scripts

### 4.1 buffter_payload.sh (33 lines)

The bridge script — executed by the exploit as uid 0 after the fake credential is planted:

1. Logs identity (`id`), capabilities (`cat /proc/self/status | grep Cap`), SELinux state
2. Runs `session.sh` and reports `SESSION_RC`
3. Reports SELinux state before and after session
4. Writes `BUFFTER_PAYLOAD_DONE rc=<n>` for the polling flow to detect

### 4.2 session.sh (655 lines)

The main root session orchestrator, running as uid 0:

| Phase | Action |
|---|---|
| 1. uid-0 daemon | Starts `rb_daemon` FIRST as guaranteed root backend; probes with `rb_su` |
| 2. Partition safety | Verifies /system, /system_ext, /vendor, /product, /odm are **read-only**; NEVER writes partitions |
| 3. SELinux | Runs `setenforce 0` if still Enforcing |
| 4. /data/adb bootstrap | Creates `/data/adb` if missing; mounts tmpfs over non-writable `/data/adb` |
| 5. Magisk payload | Sets `LD_PRELOAD=librootbeer_su.so`, exports `IONSTACK_APK` and `SL_RESTART_ZYGOTE=0`, runs `singularity_magisk.sh` |
| 6. /system/bin mirror | Builds in-memory bind-mount via `submount build` — clones /system/bin to tmpfs, plants magisk64 inode as `su` |
| 7. Verification | App-UID su test via `asuid $APPUID /system/bin/su -c 'id -u'`; init su; zygote namespace su (nsenter) |
| 8. Policy seeding | Manager UID → Allow, all third-party apps → Deny (INSERT OR IGNORE); force-stops Magisk Manager |
| 9. tmp-su rule | Creates `/data/local/tmp/su` symlink to `/system/bin/su` for compatibility |
| 10. LED permissions | Relaxes `/sys/class/leds/{red,green,blue}/brightness` to 0666 for root LED scripts |
| 11. Guard startup | Launches `guard.sh` as detached process for 12 hours |
| 12. Result file | Writes `rootbeer_result` with all state variables |
| 13. Final SELinux | Ensures permissive at session end |

**Critical design constraint:** The kernel:s0 SELinux domain (where the exploit lands) **cannot access the package service** because Android's servicemanager caches `enforcing=1` even after `setenforce 0`. All `pm`/`am` commands are routed through Magisk's `su`, which re-enters as `u:r:magisk:s0` — a domain the live policy does permit.

### 4.3 singularity_magisk.sh (813 lines)

Singularity Magisk fork (v30.7) installer — runtime injection via tmpfs, NO boot image patching:

| Stage | Detail |
|---|---|
| Prerequisites | Verifies unzip exists, /data mounted, APK staged, all system partitions read-only, no fastboot on PATH |
| Safety guard | Refuses to run if ANY system partition is writable; refuses if `fastboot` is on PATH |
| Idempotency | If magiskd already running AND healthy (tmpfs present, DB writable, manager installed, shim loaded), returns early |
| Binary extraction | Unzips magisk64, magisk32, magiskboot, magiskinit, magiskpolicy, busybox, stub.apk from singularity-Magisk.apk into `/data/adb/magisk/` |
| Tmpfs setup | Mounts tmpfs at `/debug_ramdisk` (refuses to hide non-empty live content); places magisk64, magisk32, magiskpolicy, stub.apk on it; creates symlinks for su, resetprop, supolicy |
| Worker tmpfs | Creates `/debug_ramdisk/.magisk/worker` as PRIVATE mount (module staging area) |
| Preinit device | Runs `magisk64 --preinit-device` to find/create sepolicy rules device |
| SELinux policy | Loads precompiled_sepolicy with `magiskpolicy --live --magisk` to create the `magisk` SELinux domain; ensures enforce stays 0 afterward |
| Boot stages | Drives `--post-fs-data`, `--service`, `--boot-complete` on magiskd |
| Zygisk | Honors `zygisk` toggle in magisk.db; arms native-bridge property for next zygote; reports active/armed/stale state |
| DB writable probe | Tests actual write round-trip (INSERT + SELECT + DELETE sentinel row); if read-only handle detected, restarts magiskd |
| Policy seed | Shell UID 2000 gets Allow; Global mount namespace mode (mnt_ns=0) |
| Manager install | `ensure_manager()` installs/updates com.singularity.magisk with version-gated logic |
| Cleanup | Removes 23 temp files from `/data/local/tmp/` |

**Key safety features:**
- `assert_partitions_ro()`: Checks every read-only partition (/, /system, /system_ext, /vendor, /product, /odm, /oem, plus 8 vendor-specific partitions). Dies immediately if any is writable.
- fastboot-on-PATH guard: Refuses to run alongside a flashing tool
- stub.apk staging: Required for Magisk's signature verification; without it, the manager self-destructs on launch ("APK signature mismatch")
- `restage_stub_apk()`: Re-stages stub.apk after every magiskd restart (preserve_stub_apk REMOVES the file)

### 4.4 guard.sh (441 lines)

Root supervisor daemon — runs for 12 hours (default) with 45-second check intervals:

| Responsibility | Detail |
|---|---|
| rb_daemon health | Monitors RootBeer daemon; restarts if 3 consecutive probes fail; kills non-uid-0 or wedged instances |
| magiskd health | Restarts magiskd if dead (max 5 restarts, then uid-0 daemon fallback); health-checks via SQLite write round-trip; kills wedged magiskd after 2 consecutive probe failures |
| Mirror health | Checks /system/bin/magisk inode vs magiskd's /proc/PID/exe; rebuilds via `submount build` if mismatch; rate-limited to once per 10 minutes |
| Policy seeding | Every 16 ticks (~12 minutes): manager UID → Allow, all third-party → Deny (INSERT OR IGNORE) |
| tmp-su symlink | Maintains `/data/local/tmp/su → /system/bin/su` for Quest Tools / native root tools |
| magisk.db repair | Fixes mode 0000 (Magisk's restorecon artifact) back to 0600 |
| Legacy cleanup | Kills `rootbeer_daemon_guard.sh` from pre-1.27 builds |
| Log management | Bounded to 256 KB |

**Why policy seeding is critical on Quest:** VR headsets cannot render the Magisk su consent prompt (it requires a 2D activity overlay). The guard pre-seeds the Magisk policy database to auto-allow the manager and auto-deny everything else, making root usable without user interaction. The policy is periodically refreshed because Magisk's restorecon can reset permissions.

---

## 05 — Binary Triage

### 5.1 wq7x_kprobe (38,336 bytes)

- **Language:** C (Clang 22.1.8)
- **Purpose:** Triggers `process_preds+0x6c8` kernel WARNING to leak KASLR slide
- **Key strings:** `spray made=`, `filterprobe2 done`, `spray_unix`, `sys_socket`, `target`, `ioctl_basics`, `sys_ioctl`, `fail=`
- **Mechanism:** [Read] Creates a spray of Unix domain sockets, then triggers an ioctl path that hits the kprobe filter warning. The WARNING handler prints register state including x28, which contains the address of `_ctype` — a known symbol whose static address in this kernel build is `0xffffffc009edf178`.

### 5.2 wq7x_run (647,824 bytes)

- **Language:** Rust (nightly, commit 58cf8f9c)
- **Source files:** `src/q7k.rs`, `src/q7x.rs`, `src/q7v.rs`
- **Dependencies:** aes-0.8.4, fips203-0.4.3, fips204-0.4.6, keccak-0.1.6, block-buffer-0.10.4, miniz_oxide-0.9.1
- **Purpose:** SO_REUSEPORT timer-based Use-After-Free exploit
- **Key behavior:** [Read from RootFlow.java] Accepts 17 numeric parameters controlling spray sizes, timing, and retry counts, plus the KASLR slide in hex. Writes progress to `buffter_exploit.log`. On success, plants a fake credential with full capabilities (CapEff=000001ffffffffff) and uid 0, then executes the payload script.
- **Crypto crates present:** AES-0.8.4, FIPS-203 (ML-KEM), FIPS-204 (ML-DSA) — [Inferred] likely used for internal exploit integrity verification or secure communication with the payload, not for vault encryption.

### 5.3 rb_daemon (2,237,232 bytes)

- **Language:** C (Android NDK, Bionic libc)
- **Compiler:** Android Clang 18.0.0 / 18.0.1
- **Purpose:** uid-0 root daemon — the guaranteed fallback backend
- **Key strings:**
  - `rb_daemon: listening on %s` — socket server
  - `rb_daemon: cannot bind %s: %s` — bind error
  - `rb_daemon: permission denied` — auth check
  - `@rootbeer_daemon` — abstract socket name
  - `/data/local/tmp/rootbeer_daemon.sock` — filesystem socket
  - `/data/local/tmp/rb/rootbeer_daemon.sock` — alternative socket in `rb/` subdir
  - `/dev/rootbeer_daemon.sock`, `/dev/rootbeer_daemon.pid` — dev paths
  - `/data/local/tmp/rootbeer_daemon.pid` — PID file
  - `/data/local/tmp/rb/rootbeer_daemon.pid` — alternative PID file
  - `__RB_EXIT__:%d` — exit marker
  - `RB_SOCK` — socket environment variable
  - `SocketImpl`, `DatagramSocketImpl` — socket abstractions
  - `/system/bin/sh` — shell for command execution

### 5.4 rb_su (2,222,056 bytes)

- **Language:** C (Android NDK, Bionic libc)
- **Purpose:** Client binary that communicates with rb_daemon
- **Key strings:**
  - `usage: rb_su -c command` — usage message
  - `rb_su: cannot connect to %s: %s` — connection error
  - `rb_su: send failed: %s` — send error
  - `@rootbeer_daemon` — abstract socket
  - `/data/local/tmp/rootbeer_daemon.sock` — filesystem socket
  - `/data/local/tmp/rb/rootbeer_daemon.sock` — rb subdir socket
  - `__RB_EXIT__:` — exit marker
  - `RB_SOCK` — socket env var

### 5.5 asuid (2,219,768 bytes)

- **Language:** C (Android NDK, Bionic libc)
- **Purpose:** Drop to a specific UID and exec a command — used for app-UID su verification
- **Key string:** `usage: asuid UID CMD [ARGS...]`
- **Behavior:** [Read from session.sh] Used as `asuid $APPUID /system/bin/su -c 'id -u'` to test that an app-level UID can successfully invoke su and get uid 0 back.

### 5.6 submount (2,240,008 bytes)

- **Language:** C (Android NDK, Bionic libc)
- **Purpose:** Builds an in-memory bind-mount mirror of /system/bin on tmpfs
- **Key strings:**
  - `usage: %s build|buildonly|rollback <clone_dir> [<magisk64>]` — three operations
  - `bind file %s: %s`, `bind dir %s: %s`, `bind %s -> %s: %s` — bind mount operations
  - `ABORT: su is not a regular root-owned file` — safety check
  - `ABORT: final bind onto %s failed: %s` — mount failure
  - `ABORT: could not bind su: %s` — su injection failure
  - `ABORT: incomplete mirror, not mounting` — integrity check
  - `rollback umount %s: %s` — rollback
  - `note: label clone root: %s` — SELinux label cloning
  - `/debug_ramdisk/magisk64` — Magisk binary location
  - `/system/bin`, `/system/bin/su` — target paths
  - `./magisk`, `./magiskpolicy` — relative references to Magisk binaries

### 5.7 fixdir (2,227,296 bytes)

- **Language:** C (Android NDK, Bionic libc)
- **Purpose:** Fixes directory permissions
- **Key strings:**
  - `chmod %s %04o rc=%d` — chmod operation
  - `chmod as fsuid 2000: %s` — permission fix as shell UID
  - `/data/local/tmp` — working directory

### 5.8 librootbeer_su.so (7,176 bytes)

- **Language:** C (Android Clang 18.0.1)
- **Source:** `librootbeer_su.c`
- **Purpose:** LD_PRELOAD shim that makes `su_request_*` FIFOs world-readable/writable
- **Key strings:** `/.magisk/worker`, `su_request_`
- **Why it exists:** Magisk's su uses named pipes (FIFOs) in `/.magisk/worker/` for its prompt UI. On a VR headset, the 2D su consent dialog cannot render. This shim intercepts FIFO creation and relaxes permissions so the daemon can auto-answer prompts without user interaction.

---

## 06 — WADB Connection Architecture

KukiMisu's most distinctive architectural choice is using **wireless ADB** as the delivery mechanism instead of in-process native code:

```
┌──────────────┐     Wi-Fi (mDNS discovery)      ┌──────────────┐
│   KukiMisu   │◄────────────────────────────────►│   Quest 3S   │
│   Android    │   SPAKE2+Curve25519 pairing      │   (panther)  │
│   app        │   TLS 1.3 encrypted transport    │              │
│              │   ADB wire protocol              │              │
│  RootFlow ───┤──► shell commands ──────────────►├── /data/     │
│              │       (4000 byte limit)          │   local/tmp/ │
│  stage files─┤──► adb push ────────────────────►├── payload    │
│              │                                  │   files      │
└──────────────┘                                  └──────────────┘
```

**Connection flow:**
1. User enables Wireless ADB on Quest 3S (via Settings or adb shell)
2. App discovers pairing service via mDNS (`_adb-tls-pairing._tcp`)
3. User enters 6-digit pairing code displayed on headset
4. SPAKE2+ key exchange establishes shared secret
5. Curve25519 derives encryption keys
6. TLS 1.3 connection established
7. ADB CNXN/AUTH handshake
8. Pairing identity saved for reconnection

**Shell execution model:**
- All shell commands go through `ConnectionManager.shell(command, timeoutMs, retryable)`
- Maximum command length: 4000 bytes (ADB bridge limit, enforced in `RootFlow.exec()`)
- Automatic retry (3 attempts) for retryable commands
- Automatic reconnection on IOException
- Session multiplexing via WADB library

**Implications:**
- No JNI required — the app is pure Kotlin/Java
- No root-level native code runs in the app process
- The exploit runs entirely on the headset's side of the ADB connection
- File staging uses standard ADB push semantics
- All verification uses shell commands (`sha256sum`, `cat /proc/...`, etc.)
- The 4000-byte command limit constrains complex shell pipelines

---

## 07 — Comparison with RASPSU

### Shared Components (identical or near-identical)

| Component | Evidence |
|---|---|
| wq7x_kprobe | Same KASLR leak mechanism targeting `process_preds+0x6c8` |
| wq7x_run | Same Rust SO_REUSEPORT exploit, same source structure (q7k.rs, q7x.rs, q7v.rs) |
| session.sh | Same 13-phase root session orchestrator |
| singularity_magisk.sh | Same Singularity Magisk v30.7 fork installer |
| guard.sh | Same 12-hour root supervisor daemon |
| buffter_payload.sh | Same bridge script pattern (compare RASPSU's `cranberry_payload.sh`) |
| librootbeer_su.so | Same LD_PRELOAD FIFO shim |
| singularity-Magisk.apk | Same Magisk fork (SHA-256 verified in both) |
| rb_daemon / rb_su | Same RootBeer daemon/client architecture |
| asuid / submount / fixdir | Same utility binaries |

### Removed from RASPSU

| Feature | RASPSU | KukiMisu |
|---|---|---|
| AES-256-GCM vault | 32-33 encrypted payload slots | None — plaintext assets |
| Multi-device support | Quest 3S + Quest 3 + Quest 2 | Quest 3S only |
| Multi-route selection | RaspsuFlow, Fugu/DirtyFrag, Mochi/Kugel, Reuseport | Single route only |
| Native JNI loader | libraspsu_root_engine.so | None |
| Java root engine | RootEngine.java | Replaced by RootFlow.java |
| Tiramisu protocol | Fugu/DirtyFrag root-stage protocol | Absent |
| Update manager | UpdateManager with server checks | None |
| Vault decryption | Hardware-bound AES key derivation | N/A |
| Frida injection | rasp.js AppSafety bypass agent | None |
| App icons / resources | XML layouts, vector drawables | Programmatic UI only |
| Quest 2 GPU exploit | /dev/kgsl-3d0 Adreno driver exploit | Absent |

### Added in KukiMisu

| Feature | Detail |
|---|---|
| Wireless ADB delivery | WADB library (SPAKE2 + Curve25519 + TLS 1.3) |
| Payload integrity | SHA-256 hash verification of all 13 staged files |
| Boot marker | One-attempt-per-boot safety mechanism |
| Programmatic UI | No XML layouts; 3 swappable color themes |
| "BUFFTER" branding | Internal codename used throughout |
| 900s exploit timeout | Much longer than RASPSU's timeout |
| 22-point verification | Extensive post-exploit proof collection |

### Rename Map

| RASPSU name | KukiMisu name |
|---|---|
| `cranberry_payload.sh` | `buffter_payload.sh` (renamed to `cranberry_payload.sh` on device) |
| RootEngine | RootFlow |
| libraspsu_root_engine.so | (removed — no JNI) |
| `raspsu_prefs` | `kukimisu_prefs` |
| "RASPSU" branding | "BUFFTER" / "KukiMisu" |

---

## 08 — Security Properties

### 8.1 Partition Safety

Both `session.sh` and `singularity_magisk.sh` include aggressive read-only partition checks:
- 17 partition mount points checked (/, /system, /system_ext, /vendor, /product, /odm, /oem, plus vendor-specific)
- Immediate abort if ANY partition is writable
- fastboot-on-PATH guard in `singularity_magisk.sh`
- Footer explicitly states: "Runtime-only root. No partition is written."

### 8.2 SELinux Model

The exploit lands in `kernel:s0` domain with `setenforce 0` (Permissive). Magisk's `magiskpolicy --live --magisk` injects the `magisk` domain into the live policy. The session ensures SELinux stays permissive, with explicit checks and corrections at multiple points. The guard.sh daemon does not attempt to restore Enforcing mode.

### 8.3 Persistence Model

**Runtime-only.** No boot image is patched. No system partition is modified. All Magisk components live on tmpfs mounts that disappear on reboot:
- `/debug_ramdisk` — Magisk tmpfs (binaries, su, resetprop)
- `/debug_ramdisk/.magisk/worker` — private module staging tmpfs
- `/data/adb` — may have tmpfs overlay if not writable
- `/system/bin` mirror — tmpfs bind-mount via submount

The only persistent artifact is `/data/adb/` (Magisk's data directory) if the filesystem was writable. The guard.sh daemon runs for 12 hours and then exits. A reboot returns the device to stock.

### 8.4 Payload Protection

Unlike RASPSU which encrypts all payloads with AES-256-GCM and hardware-bound keys, KukiMisu stores everything in plaintext. The only protection is SHA-256 integrity checking after staging. This means:
- Payloads can be trivially extracted and analyzed (as done here)
- No binding to a specific device instance
- No protection against payload tampering before staging (though hash verification catches post-staging tampering)

---

## 09 — Known Limitations and Unknowns

### Confirmed limitations [Read]
- Quest 3S (panther) ONLY — hard-locked to device codename, build number, and kernel version
- Single OTA update renders the exploit inoperable (kernel version pinned)
- One exploit attempt per boot (boot marker)
- 4000-byte ADB command limit
- Wireless ADB must be enabled on the headset before the app can connect
- No Quest 3 (eureka) support despite RASPSU supporting it
- No Quest 2 support (no Mochi/Kugel/KGSL routes)
- 15-minute exploit timeout — if the UAF race doesn't win, the user must reboot

### Unconfirmed [Hypothesised]
- Whether the FIPS-203 (ML-KEM) and FIPS-204 (ML-DSA) crates in wq7x_run are used for exploit integrity or are dead code from a shared library
- Whether the specific exploit parameters (the 17 numeric arguments) differ from RASPSU's equivalent
- Whether the same wq7x_run binary would work with RASPSU's RaspsuFlow route or if it's a KukiMisu-specific build
- The exact relationship between the "BRICKTAG" signing identity and the RASPSU project

---

## 10 — Verdict

KukiMisu is a **redistribution and architectural simplification** of the RASPSU root chain. The core exploit (`wq7x_kprobe` + `wq7x_run`) and the entire persistence layer (RootBeer + Singularity Magisk) are functionally identical. What changed is the wrapper:

1. **Delivery mechanism:** From in-process encrypted vault + JNI to wireless ADB + plaintext assets
2. **Scope:** From multi-device universal tool to single-build-pinned Quest 3S utility
3. **Safety:** Added SHA-256 integrity checks and one-attempt-per-boot guard
4. **Branding:** New identity ("BUFFTER" / "KukiMisu" / "BRICKTAG") distinct from RASPSU

The app is well-engineered within its narrow scope. The programmatic UI, WADB integration, 22-point verification, and boot marker show deliberate design. The partition safety guards and runtime-only model are carried over from RASPSU and remain robust.

---

**BYTE Engineering — https://discord.gg/xbyte**

absolute BYTE.
