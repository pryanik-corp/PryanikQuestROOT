#!/system/bin/sh
# One-shot root session for the Quest 3S local privilege escalation.
#
# What this does, in order:
#   1. writes its log through files the host one-click pre-created as the
#      shell user, so logging never depends on any capability set
#   2. starts and verifies the uid-0 fallback daemon FIRST, so root exists even
#      if every later Magisk step fails (or if adbd restarts during the run)
#   3. bootstraps /data/adb when a clean device has none
#   4. runs the Singularity Magisk payload (runtime-only: /data + tmpfs) and
#      re-verifies that SELinux stays permissive afterwards
#   5. builds an in-memory bind-mount mirror of /system/bin on a tmpfs and
#      binds the *exact magisk64 inode* in as `su`, so the daemon's is_client()
#      check accepts app UIDs
#   6. verifies su from init, zygote and a real app UID
#
# It NEVER writes to /system, /system_ext, /vendor, /product, /odm or any
# block device. The only /system/bin change is a non-persistent bind mount that
# disappears on umount/reboot. The payload itself aborts if a system partition
# is not read-only.
set -u

# /data/local/tmp is 0771 shell:shell.  The host one-click pre-creates the log
# files as the shell user with mode 0666, so logging never depends on the root
# process's capability set or filesystem ownership. Only fall back to the
# fixdir shim if the host-side preparation was skipped.
LOG=/data/local/tmp/session.log
if [ ! -w "$LOG" ]; then
  /data/local/tmp/fixdir /data/local/tmp 0777 >/dev/null 2>&1 || true
  [ -w "$LOG" ] || LOG=/debug_ramdisk/rootbeer_session.log
fi
exec >"$LOG" 2>&1
echo "===== session $(date) ====="
id
grep -E -e '^Uid' -e '^Cap' /proc/self/status
echo "enforce=$(cat /sys/fs/selinux/enforce 2>/dev/null)"

# The runtime exploit installs a fake cred with CAP_FULL, so the usual
# root bits are present. Keep this diagnostic for the fallback case where fewer
# capabilities land: Magisk can still be bootstrapped through the /data owner.
CAPS=$(grep '^CapEff:' /proc/self/status 2>/dev/null | awk '{print $2}')
echo "capeff=$CAPS"
if [ -n "$CAPS" ] && [ $((0x$CAPS & 0x2)) -eq 0 ]; then
  echo "CAPS_LIMITED: CapEff=$CAPS has no CAP_DAC_OVERRIDE;" \
       "using CAP_SETUID for /data"
fi

# The exploit's process launch keeps this session in u:r:kernel:s0. servicemanager
# cached enforcing=1 at boot and was never notified when the exploit flipped
# the kernel flag by a memory write, so it still refuses package-service and
# activity-service lookups (pm/am) from kernel domain even though getenforce
# reports Permissive. Magisk's su re-enters in u:r:magisk:s0, where those
# services are allowed. Use it for pm/am once magiskd is reachable; callers
# pass only fixed, space-free package names and flags.
SU_SVC_BIN=
SU_SVC_OK=unknown
su_svc_ready() {
  if [ "$SU_SVC_OK" = unknown ]; then
    SU_SVC_OK=no
    for c in /debug_ramdisk/su /system/bin/su; do
      if [ -x "$c" ] && timeout -k 2 8 "$c" -c 'id -u' 2>/dev/null | grep -qx 0; then
        SU_SVC_BIN=$c
        SU_SVC_OK=yes
        break
      fi
    done
  fi
  [ "$SU_SVC_OK" = yes ]
}
pm() {
  if su_svc_ready; then
    timeout -k 2 120 "$SU_SVC_BIN" -c "pm $*"
  else
    /system/bin/pm "$@"
  fi
}
am() {
  if su_svc_ready; then
    timeout -k 2 30 "$SU_SVC_BIN" -c "am $*"
  else
    /system/bin/am "$@"
  fi
}

echo "===== partition safety precheck ====="
for p in /system /system_ext /vendor /product /odm; do
  line=$(awk -v m="$p" '$2 == m {print; exit}' /proc/mounts 2>/dev/null)
  [ -n "$line" ] && echo "$line"
done

# --- uid-0 daemon: always start it first -------------------------------------
# This is the guaranteed backend. It is started before the Magisk payload,
# before any /system/bin mount, and before any privileged command that can
# destabilise adbd. rb_daemon itself walks the writable filesystem sockets and
# then the abstract socket. Do NOT force RB_SOCK here: a daemon launched with
# only RB_SOCK=@rootbeer_daemon has no fallback if SELinux denies the abstract
# bind, which is how the enforcing Quest 3S ended up with no backend at all.
DAEMON=/data/local/tmp/rb_daemon
RBSU=/data/local/tmp/rb_su
DLOG=/data/local/tmp/rootbeer_daemon.log
FALLBACK=none
DAEMON_STARTED=no
DAEMON_ROOT=no
DAEMON_GUARD=no

probe_daemon() {
  i=0
  while [ "$i" -lt 40 ]; do
    if "$RBSU" -c 'id -u' 2>/dev/null | grep -qx 0; then
      DAEMON_ROOT=yes
      return 0
    fi
    sleep 0.2 2>/dev/null || sleep 1
    i=$((i + 1))
  done
  return 1
}

stop_stale_daemon() {
  for p in $(pidof rb_daemon 2>/dev/null); do
    kill -9 "$p" 2>/dev/null
  done
  rm -f /data/local/tmp/rootbeer_daemon.sock \
        /data/local/tmp/rb/rootbeer_daemon.sock \
        /dev/rootbeer_daemon.sock 2>/dev/null
}

DAEMON_SOCK=auto
if [ -x "$DAEMON" ] && [ -x "$RBSU" ]; then
  : > "$DLOG" 2>/dev/null
  chmod 666 "$DLOG" 2>/dev/null
  # A previous attempt can leave a shell-owned daemon behind. It answers
  # locally but cannot return uid 0, so it must not make the new daemon exit.
  stop_stale_daemon
  # rb_daemon double-forks and calls setsid() itself, so no outer setsid is
  # needed. Clear LD_PRELOAD so the su-prompt shim is not loaded into it.
  LD_PRELOAD= "$DAEMON" >>"$DLOG" 2>&1 < /dev/null &
  DAEMON_STARTED=yes
  probe_daemon || true
  if [ "$DAEMON_ROOT" != yes ]; then
    echo "daemon probe failed; retrying with /data/local/tmp/rb socket"
    stop_stale_daemon
    RB_SOCK=/data/local/tmp/rb/rootbeer_daemon.sock LD_PRELOAD= "$DAEMON" \
      >>"$DLOG" 2>&1 < /dev/null &
    probe_daemon || true
  fi
else
  echo "WARNING: fallback daemon binaries are missing or not executable"
  ls -l "$DAEMON" "$RBSU" 2>&1
fi
DAEMON_SOCK=$(sed -n 's/^rb_daemon: listening on //p' "$DLOG" 2>/dev/null | tail -n 1)
[ -n "$DAEMON_SOCK" ] || DAEMON_SOCK=none
echo "daemon_sock=$DAEMON_SOCK"
echo "daemon_start=$DAEMON_STARTED"
echo "daemon_probe=$DAEMON_ROOT"
if [ "$DAEMON_ROOT" != yes ]; then
  echo "----- rootbeer_daemon.log (early) -----"
  cat "$DLOG" 2>/dev/null
  echo "----- daemon paths -----"
  ls -l "$DAEMON" "$RBSU" 2>&1
  ls -l /data/local/tmp/rootbeer_daemon.sock /data/local/tmp/rb/rootbeer_daemon.sock \
    /dev/rootbeer_daemon.sock 2>&1
  echo "----- daemon pids -----"
  pidof rb_daemon 2>&1
fi

# The detached guard is started at the end of the session (see below). Keeping
# it out of the bootstrap window means it can never race the Magisk payload by
# restarting magiskd while the payload is still installing.

# Magisk needs SELinux permissive: it writes /data/adb/magisk, starts
# magiskd, and creates its /debug_ramdisk mount. On a headset where the
# exploit could not clear enforce, every one of those steps is denied, so do
# not waste the session (or risk a zygote/adbd crash) on it.
ENF=$(cat /sys/fs/selinux/enforce 2>/dev/null)
if [ "$ENF" != "0" ]; then
  # The caps path clears selinux_state directly, but on a kernel whose slide
  # could not be verified this is the remaining chance to get permissive
  # without an image write. It is harmless when SELinux denies it.
  echo "SELinux enforce=$ENF; trying setenforce 0 with the landed capabilities"
  setenforce 0 2>&1 || true
  [ -w /sys/fs/selinux/enforce ] && echo 0 > /sys/fs/selinux/enforce 2>/dev/null || true
  ENF=$(cat /sys/fs/selinux/enforce 2>/dev/null)
fi
MAGISK_ATTEMPT=yes
if [ "$ENF" != "0" ]; then
  echo "SELinux enforce=$ENF: skipping the Magisk bootstrap (requires permissive)"
  MAGISK_ATTEMPT=no
fi
echo "magisk_attempt=$MAGISK_ATTEMPT"

PAYLOAD_RC=skip
APPUID=""
if [ "$MAGISK_ATTEMPT" = yes ]; then
  # A previous crash can leave Magisk's /debug_ramdisk tmpfs populated while
  # magiskd is dead. The payload refuses to mount over live content, so tear
  # the stale tmpfs down first. This is non-persistent; the real directory is
  # revealed again after the unmount.
  if ! pidof magiskd >/dev/null 2>&1; then
    if grep -q ' /debug_ramdisk ' /proc/mounts 2>/dev/null; then
      echo "cleaning stale /debug_ramdisk tmpfs (magiskd is not running)"
      umount -l /debug_ramdisk 2>/dev/null
    fi
    rm -rf /debug_ramdisk/.magisk 2>/dev/null
    rm -f /debug_ramdisk/magisk /debug_ramdisk/magisk32 /debug_ramdisk/magisk64 \
      /debug_ramdisk/magiskpolicy /debug_ramdisk/resetprop /debug_ramdisk/su \
      /debug_ramdisk/supolicy 2>/dev/null
  fi

  # /data/adb is created by a Magisk install. A clean headset has no such
  # directory, and /data is 0771 system:system. The fake cred carries
  # CAP_DAC_OVERRIDE, but keep the fallback path: if fewer capabilities land,
  # create the parent as the /data owner (uid 1000) with mode 0773 so the
  # uid-0 payload can traverse it and create children. Magisk's own chmod 0700
  # is best-effort (`log_ok()`) and may be skipped.
  ADB_USABLE=no
  if [ -d /data/adb ]; then
    if ( : > /data/adb/.rootbeer_write_probe ) 2>/dev/null; then
      rm -f /data/adb/.rootbeer_write_probe 2>/dev/null
      ADB_USABLE=yes
    fi
  else
    DATA_UID=$(stat -c %u /data 2>/dev/null)
    [ -n "$DATA_UID" ] || DATA_UID=1000
    echo "creating /data/adb via asuid $DATA_UID (CAP_SETUID)"
    if /data/local/tmp/asuid "$DATA_UID" /system/bin/mkdir -m 0773 /data/adb 2>&1; then
      ADB_USABLE=yes
      echo "/data/adb created: $(stat -c '%a %u:%g' /data/adb 2>/dev/null)"
    else
      echo "WARNING: could not create /data/adb"
    fi
  fi

  # A previous runtime Magisk can leave /data/adb root:root 0700. The current
  # fake cred carries full capabilities, but if a capability-limited root
  # cannot create /data/adb/magisk, mount a private tmpfs over it so the
  # payload still has a fresh directory. The original contents are hidden only
  # until reboot; mounting is skipped while magiskd is already alive so a
  # working install is never covered.
  if [ "$ADB_USABLE" != yes ] && [ -d /data/adb ] && ! pidof magiskd >/dev/null 2>&1; then
    echo "WARNING: /data/adb is not writable by uid 0 (owner $(stat -c '%a %u:%g' /data/adb 2>/dev/null)); mounting a private tmpfs for this boot"
    if mount -t tmpfs -o mode=0700,size=256m tmpfs /data/adb 2>&1; then
      ADB_USABLE=yes
      echo "adb_tmpfs=1 (the previous /data/adb is hidden until reboot)"
    else
      echo "WARNING: could not mount tmpfs on /data/adb; the Magisk bootstrap will fail"
    fi
  fi
  if [ "$ADB_USABLE" = yes ]; then
    mkdir -p /data/adb/magisk 2>/dev/null || true
    echo "adb_usable=1 mode=$(stat -c '%a %u:%g' /data/adb 2>/dev/null)"
  fi

  echo "===== payload ====="
  # Load the su-prompt FIFO shim into magiskd (and its helpers). The shim only
  # touches paths containing "su_request_"; everything else passes through.
  SHIM=/data/local/tmp/librootbeer_su.so
  if [ -f "$SHIM" ] && [ -r "$SHIM" ]; then
    export LD_PRELOAD="$SHIM"
    echo "su-prompt shim: $SHIM"
  else
    echo "WARNING: su-prompt shim missing; new su requests may be silently denied"
  fi
  export IONSTACK_APK=/data/local/tmp/singularity-Magisk.apk
  export SL_RESTART_ZYGOTE=0
  # Keep the payload's own stage result so a failure is diagnosable on devices
  # where Magisk cannot bootstrap.
  export IONSTACK_PAYLOAD_RESULT=/data/local/tmp/rootbeer_payload_result
  : > "$IONSTACK_PAYLOAD_RESULT" 2>/dev/null
  chmod 666 "$IONSTACK_PAYLOAD_RESULT" 2>/dev/null
  sh /data/local/tmp/singularity_magisk.sh
  PAYLOAD_RC=$?
  echo "payload_rc=$PAYLOAD_RC"
  unset LD_PRELOAD

  echo "===== state ====="
  echo "enforce=$(cat /sys/fs/selinux/enforce 2>/dev/null) getenforce=$(getenforce 2>/dev/null)"
  # Loading the live sepolicy must not flip the kernel back to enforcing.
  if [ "$(cat /sys/fs/selinux/enforce 2>/dev/null)" != "0" ]; then
    echo "WARNING: SELinux is not permissive after the Magisk payload; restoring setenforce 0"
    setenforce 0 2>&1 || true
    echo 0 > /sys/fs/selinux/enforce 2>/dev/null || true
    echo "enforce_after_payload=$(cat /sys/fs/selinux/enforce 2>/dev/null) getenforce=$(getenforce 2>/dev/null)"
  fi
  echo "magiskd=$(pidof magiskd)"
  ls -ld /debug_ramdisk /debug_ramdisk/.magisk /debug_ramdisk/magisk64 2>&1
  # pidof returns every zygote thread/process; nsenter needs exactly one PID.
  ZY=$(pidof zygote64 2>/dev/null | awk '{print $1}')
  echo "zygote64=$ZY"

  # Build the mirror in a writable directory. Earlier capability-limited
  # plants could not mkdir under /dev; /data/local/tmp is widened to 0777 by
  # the host one-click.
  CLONE=/data/local/tmp/suclone
  # The payload extracts magisk64 to /debug_ramdisk, but if a stale tmpfs had
  # to be cleaned above the binary is still in /data/adb/magisk.
  MAGISK64=/debug_ramdisk/magisk64
  [ -x "$MAGISK64" ] || MAGISK64=/data/adb/magisk/magisk64
  echo "===== inject /system/bin mirror (in-memory only) ====="
  # `su --version` exits 0 even when magiskd is dead, so it cannot be used to
  # decide that a mirror is healthy. A mirror is only healthy when magiskd is
  # alive AND /system/bin/magisk is the exact same inode as the running
  # magiskd executable: Magisk's is_client() check rejects a non-root caller
  # (the app) when a previous tmpfs left an older magisk64 behind. Root su
  # would keep working, which makes the old check a false positive.
  MAGISK_PID=$(pidof magiskd 2>/dev/null | awk '{print $1}')
  MIRROR_ACTIVE=no
  if [ -n "$MAGISK_PID" ] && [ -e /system/bin/su ] && [ -e /system/bin/magisk ]; then
    MIRROR_ID=$(stat -Lc '%d:%i' /system/bin/magisk 2>/dev/null)
    DAEMON_ID=$(stat -Lc '%d:%i' "/proc/$MAGISK_PID/exe" 2>/dev/null)
    if [ -n "$MIRROR_ID" ] && [ "$MIRROR_ID" = "$DAEMON_ID" ]; then
      if timeout -k 2 8 /system/bin/su -c 'id -u' 2>/dev/null | grep -qx 0; then
        MIRROR_ACTIVE=yes
      fi
    else
      echo "stale mirror: /system/bin/magisk=$MIRROR_ID magiskd=$DAEMON_ID"
    fi
  fi
  if [ "$MIRROR_ACTIVE" = yes ]; then
    echo "mirror already active; skipping rebuild"
    submount_rc=0
  else
    # Tear down a previous mirror first. A plain umount of the clone leaves
    # the nested `su` bind mount behind, which makes the builder abort with
    # EEXIST and leaves /system/bin unusable. `rollback` detaches the mirror
    # from /system/bin and restores the real system directory. Repeated runs
    # can stack tmpfs layers, so detach until the real directory is exposed.
    # This only runs when magiskd is not answering, so a working mount is
    # never lost.
    i=0
    while [ "$i" -lt 4 ] && grep -q ' /system/bin tmpfs ' /proc/mounts 2>/dev/null; do
      /data/local/tmp/submount rollback "$CLONE" >/dev/null 2>&1
      i=$((i + 1))
    done
    umount -l "$CLONE" 2>/dev/null
    rm -rf "$CLONE" 2>/dev/null
    mkdir -p "$CLONE" 2>/dev/null
    echo "magisk64=$MAGISK64"
    /data/local/tmp/submount build "$CLONE" "$MAGISK64"
    submount_rc=$?
  fi
  echo "submount_rc=$submount_rc"
  ls -l /system/bin/su 2>&1
  # Exercise the exact path an app uses: drop to the Magisk manager's app uid
  # and ask su for root. Root-only `su -c id` passes even with a stale magisk64
  # inode, so this is the check that catches a broken mirror before the flow
  # reports success. The manager package is installed by singularity_magisk.sh
  # just above, so no separate app is required on the device.
  APPUID=$(pm list packages -U com.singularity.magisk 2>/dev/null |
    sed -n 's/.*uid:\([0-9]*\).*/\1/p' | head -n 1)
  if [ -n "$APPUID" ]; then
    # Allow the manager's own UID before asking su as that UID. Otherwise the
    # unrenderable VR prompt blocks this verification and the whole session
    # hangs here, even though magiskd is healthy.
    if [ -x /debug_ramdisk/magisk64 ]; then
      timeout -k 2 10 /debug_ramdisk/magisk64 --sqlite \
        "INSERT OR REPLACE INTO policies(uid,policy,until,logging,notification) VALUES($APPUID,2,0,1,0)" \
        >/dev/null 2>&1
    fi
    app_out=$(timeout -k 2 10 /data/local/tmp/asuid "$APPUID" /system/bin/su -c 'id -u' 2>&1)
    app_rc=$?
    app_out=$(printf '%s' "$app_out" | tr -d '\r')
    echo "app_uid=$APPUID"
    echo "app_uid_su=$app_out"
    echo "app_uid_su_rc=$app_rc"
  else
    echo "WARNING: Magisk manager package com.singularity.magisk not found; cannot run app-UID su verification"
  fi
  timeout -k 2 15 /system/bin/su -c 'id' 2>&1
  echo "init_su_rc=$?"

  echo "===== verify (zygote ns) ====="
  if [ -n "$ZY" ]; then
    /data/adb/magisk/busybox nsenter -t "$ZY" -m -- sh -c '
      echo "ns=$(readlink /proc/self/ns/mnt)"
      ls -l /system/bin/su 2>&1
      timeout -k 2 15 /system/bin/su -c id 2>&1
      echo "zygote_su_rc=$?"
    ' 2>&1
  fi

  echo "===== verify mirror visibility (no su prompt) ====="
  # Use the installed Magisk manager: while it is running, check that
  # /system/bin/su is visible inside its mount namespace without invoking su
  # there (invoking su would open a prompt). App-UID su itself was already
  # verified from the init namespace above via asuid.
  APP_PKG=com.singularity.magisk
  app_pid=$(pidof "$APP_PKG" 2>/dev/null | awk '{print $1}')
  app_uid=$(pm list packages -U "$APP_PKG" 2>/dev/null | tr ' ' '\n' |
    sed -n 's/^uid://p' | head -n 1)
  echo "app: pkg=$APP_PKG pid=${app_pid:-none} uid=${app_uid:-none}"
  if [ -n "$app_pid" ] && [ -n "$app_uid" ]; then
    /data/adb/magisk/busybox nsenter -t "$app_pid" -m -- /data/local/tmp/asuid "$app_uid" sh -c '
      id
      ls -l /system/bin/su 2>&1
    ' 2>&1
  else
    echo "manager process not running; app-UID su was verified in the init namespace"
  fi

  echo "===== magisk db ====="
  timeout -k 2 10 /debug_ramdisk/magisk64 --sqlite 'SELECT uid,policy,until,logging,notification FROM policies ORDER BY uid' 2>&1
  timeout -k 2 10 /debug_ramdisk/magisk64 --sqlite 'SELECT * FROM settings' 2>&1

  echo "===== final mounts under /system/bin ====="
  grep ' /system/bin ' /proc/self/mountinfo 2>&1
fi

# --- final backend -----------------------------------------------------------
# Magisk's su is preferred when it actually answers. Otherwise the uid-0
# daemon that was started at the top is the backend. The daemon stays running
# as a hot spare even when Magisk wins, so root survives a later magiskd death
# or zygote restart.
if [ -x /system/bin/su ] && timeout -k 2 10 /system/bin/su -c 'id -u' 2>/dev/null | grep -qx 0; then
  FALLBACK=magisk
elif [ "$DAEMON_ROOT" = yes ]; then
  echo "Magisk su is not usable; using the uid-0 fallback daemon"
  FALLBACK=daemon
elif [ "$DAEMON_STARTED" = yes ]; then
  echo "WARNING: fallback daemon did not answer"
  # One last synchronous probe before giving up. The guard may have started a
  # daemon after the early probe, and a socket can take a moment to appear.
  sleep 1
  if "$RBSU" -c 'id -u' 2>/dev/null | grep -qx 0; then
    DAEMON_ROOT=yes
    echo "Magisk su is not usable; using the uid-0 fallback daemon"
    FALLBACK=daemon
  else
    echo "----- rootbeer_daemon.log -----"
    cat "$DLOG" 2>/dev/null
    echo "----- daemon paths -----"
    ls -l "$DAEMON" "$RBSU" 2>&1
    echo "----- daemon pids -----"
    pidof rb_daemon 2>&1
  fi
fi
echo "root_backend=$FALLBACK"
[ "$DAEMON_STARTED" = yes ] && echo "daemon_spare=started"

# --- Magisk Superuser list ---------------------------------------------------
# The su prompt activity cannot render on this VR headset: it opens as a 1x1
# panel and the request FIFO blocks, so an unlisted app's su call deadlocks.
# Seed the Magisk policy table with every user app as Deny instead. Magisk's
# Superuser screen is a normal 2D panel, so the user can grant root there.
# Existing rows (allowed apps, the manager) are preserved.
if [ "$FALLBACK" = magisk ]; then
  POLICY_SQL=/data/local/tmp/rootbeer_policy.sql
  : > "$POLICY_SQL"
  MGR_PKG=$(pm list packages 2>/dev/null | sed -n 's/^package://p' |
    grep -i magisk | head -n 1)
  MGR_UID=
  if [ -n "$MGR_PKG" ]; then
    MGR_UID=$(pm list packages -U "$MGR_PKG" 2>/dev/null |
      sed -n 's/.*uid:\([0-9]*\).*/\1/p' | head -n 1)
  fi
  OWN_UID=$MGR_UID
  # The manager needs root itself; keep it allowed.
  for u in "$MGR_UID" "$OWN_UID"; do
    [ -n "$u" ] &&
      echo "INSERT OR REPLACE INTO policies(uid,policy,until,logging,notification) VALUES($u,2,0,1,0);" >> "$POLICY_SQL"
  done
  SKIP=" 0 1000 2000 $OWN_UID $MGR_UID "
  if [ "${RB_SEED_DENY:-1}" = 1 ]; then
    pm list packages -3 -U 2>/dev/null | while read -r pkg uidf; do
      u=${uidf#uid:}
      case "$u" in ''|*[!0-9]*) continue ;; esac
      case "$SKIP" in *" $u "*) continue ;; esac
      echo "INSERT OR IGNORE INTO policies(uid,policy,until,logging,notification) VALUES($u,1,0,1,0);" >> "$POLICY_SQL"
    done
  fi
  if [ -s "$POLICY_SQL" ]; then
    timeout -k 2 15 /debug_ramdisk/magisk64 --sqlite "$(cat "$POLICY_SQL")" 2>&1
    echo "magisk_policies=$(timeout -k 2 10 /debug_ramdisk/magisk64 --sqlite 'SELECT count(*) FROM policies' 2>/dev/null)"
  fi
  # Magisk Manager caches Info.env / root status at process startup. If it was
  # already running in the background before magiskd came up, bringing it to the
  # foreground shows Superuser and Modules greyed out even though su works.
  # Force-stop it once here so the next launch cold-starts against live magiskd.
  if [ "${RB_RESET_MAGISK_UI:-1}" = 1 ] && [ -n "$MGR_PKG" ]; then
    am force-stop "$MGR_PKG" 2>/dev/null || true
    echo "magisk_mgr_reset=$MGR_PKG"
  fi
fi

# --- native root-tool compatibility -----------------------------------------
# Some on-device root tools (Quest Tools, several patchers) look for
# /data/local/tmp/su specifically instead of resolving `su` from PATH. When
# that path is missing they run their file operations as their own app UID,
# which cannot read another app's private native libraries in
# /data/app/.../lib/<abi>/, so a patch fails with
#   cp: .../libmain.so: Permission denied
# Publish the verified Magisk su there. Nothing in this block executes the
# file: /data/local/tmp is world-writable, so a planted binary must never be
# run as this app's UID. Only a byte-identical copy of Magisk's su is replaced
# (a copy fails Magisk's is_client() check for app UIDs); anything else is left
# alone.
# BEGIN tmp-su rule
# Native root tools (Quest Tools and several patchers) hard-code this path.
# Nothing here executes the file: /data/local/tmp is world-writable, so a
# planted binary must never be run by the guard. Only a byte-identical copy of
# Magisk's su is replaced (a copy fails Magisk's is_client() for app UIDs);
# anything else is left alone.
TMP_SU=/data/local/tmp/su
SU_BIN=/system/bin/su
tmp_su_is_link() { [ -L "$TMP_SU" ] && [ "$(readlink "$TMP_SU")" = "$SU_BIN" ]; }
tmp_su_is_copy() { [ -f "$TMP_SU" ] && [ ! -L "$TMP_SU" ] && cmp -s "$TMP_SU" "$SU_BIN"; }
tmp_su_link_atomic() {
  rm -f "$TMP_SU.rootbeer-new" 2>/dev/null
  ln -s "$SU_BIN" "$TMP_SU.rootbeer-new" 2>/dev/null || return 1
  mv -f "$TMP_SU.rootbeer-new" "$TMP_SU" 2>/dev/null || {
    rm -f "$TMP_SU.rootbeer-new" 2>/dev/null
    return 1
  }
}
ensure_tmp_su() {
  if [ -L "$TMP_SU" ]; then
    if tmp_su_is_link; then
      echo "tmp_su=kept"
    else
      echo "tmp_su=kept (foreign symlink $(readlink "$TMP_SU" 2>/dev/null))"
    fi
    return 0
  fi
  if [ -e "$TMP_SU" ]; then
    if tmp_su_is_copy; then
      if mv -f "$TMP_SU" "$TMP_SU.rootbeer-bak" 2>/dev/null && tmp_su_link_atomic; then
        echo "tmp_su=replaced (copy of Magisk su, backup kept)"
        return 0
      fi
      if [ -e "$TMP_SU.rootbeer-bak" ] && [ ! -e "$TMP_SU" ] &&
        mv -f "$TMP_SU.rootbeer-bak" "$TMP_SU" 2>/dev/null; then
        echo "tmp_su=restored (replace failed)"
      else
        echo "tmp_su=replace_failed"
      fi
      return 1
    fi
    echo "tmp_su=kept (foreign file)"
    return 0
  fi
  if tmp_su_link_atomic; then
    echo "tmp_su=created"
  else
    echo "tmp_su=create_failed"
    return 1
  fi
}
# END tmp-su rule
# Re-probe immediately before publishing: magiskd can restart between the
# earlier check and here, leaving a mirror that answers root but rejects the
# app UID through is_client(). Only then is the compatibility link safe.
LINK_SU_OK=no
if [ -n "${APPUID:-}" ]; then
  link_out=$(timeout -k 2 10 /data/local/tmp/asuid "$APPUID" /system/bin/su -c 'id -u' 2>&1)
  link_rc=$?
  link_out=$(printf '%s' "$link_out" | tr -d '\r')
  echo "app_uid_su_link=$link_out"
  echo "app_uid_su_link_rc=$link_rc"
  [ "$link_rc" -eq 0 ] && [ "$link_out" = 0 ] && LINK_SU_OK=yes
fi
if [ "${RB_PUBLISH_TMP_SU:-1}" != 1 ]; then
  echo "tmp_su=disabled (setting)"
elif [ "$FALLBACK" = magisk ] && [ "$LINK_SU_OK" = yes ]; then
  ensure_tmp_su
else
  echo "tmp_su=skipped (Magisk mirror not app-UID verified)"
fi

# --- LED permissions ---------------------------------------------------------
# /sys/class/leds/{red,green,blue}/brightness is owned by system:system with
# mode 0640. The current fake cred carries full capabilities,
# but drop to uid 1000 (which owns the files) for the chmod so the block still
# works on a capability-limited root. Root scripts such as the Rainbow LED
# module or an LED helper can then write the attributes. The vendor light HAL
# keeps its own open fds and is unaffected; mode is restored to 0640 by the
# kernel on the next boot.
if [ "${RB_RELAX_LEDS:-1}" = 1 ] && [ "$FALLBACK" = magisk ]; then
  for led in red green blue; do
    timeout -k 2 8 /data/local/tmp/asuid 1000 /system/bin/chmod 666 "/sys/class/leds/$led/brightness" 2>/dev/null ||
      timeout -k 2 8 /system/bin/su 1000 -c "chmod 666 /sys/class/leds/$led/brightness" 2>/dev/null
  done
  echo "led_perm=$(ls -l /sys/class/leds/red/brightness 2>/dev/null | awk '{print $1}')"
fi

# --- root supervisor ---------------------------------------------------------
# magiskd can die later (zygote restart, OOM), and a restarted daemon lives at
# a new inode, which invalidates the in-memory /system/bin/su mirror. A newly
# installed app also has no policy row and would block on the VR prompt that
# cannot render. The guard repairs all three for 12 hours without another run
# of the exploit. It only rebuilds the mirror while magiskd is alive.
if [ "${RB_ENABLE_GUARD:-1}" != 1 ]; then
  echo "daemon_guard=disabled (setting)"
elif [ "$DAEMON_STARTED" = yes ] || [ "$FALLBACK" = magisk ]; then
  # The APK pushes this asset as guard.sh (RootSession keeps the asset name).
  GUARD=/data/local/tmp/guard.sh
  GUARD_DUR=$(( ${RB_GUARD_HOURS:-12} * 3600 ))
  if [ -x "$GUARD" ]; then
    setsid "$GUARD" "$GUARD_DUR" >/dev/null 2>&1 < /dev/null &
    DAEMON_GUARD=yes
    echo "daemon_guard=started (${RB_GUARD_HOURS:-12}h)"
  else
    echo "daemon_guard=missing (asset not staged)"
  fi
fi

RESULT=/data/local/tmp/rootbeer_result
# Carry the payload's Zygisk runtime state forward for diagnostics.
ZYG_RESULT=""
if [ "$MAGISK_ATTEMPT" = yes ] && [ -n "${IONSTACK_PAYLOAD_RESULT:-}" ]; then
  ZYG_RESULT=$(grep -h '^sl_magisk_zygisk=' "$IONSTACK_PAYLOAD_RESULT" 2>/dev/null | tail -n 1)
fi
mgr=$(pm list packages 2>/dev/null | sed -n 's/^package://p' | grep -i magisk | head -n 1)
[ -n "$mgr" ] || mgr=missing
{
  echo "ROOTBEER_RESULT=1"
  echo "payload_rc=$PAYLOAD_RC"
  echo "magiskd=$(pidof magiskd 2>/dev/null | awk '{print $1}')"
  echo "enforce=$(cat /sys/fs/selinux/enforce 2>/dev/null)"
  echo "su_path=$(test -e /system/bin/su && echo present || echo missing)"
  echo "root_backend=$FALLBACK"
  echo "tmp_su=$(ls -ld "$TMP_SU" 2>/dev/null | awk '{print $1, $NF}')"
  echo "daemon_sock=$DAEMON_SOCK"
  echo "daemon_start=$DAEMON_STARTED"
  echo "daemon_probe=$DAEMON_ROOT"
  echo "daemon_guard=$DAEMON_GUARD"
  echo "magisk_attempt=$MAGISK_ATTEMPT"
  echo "manager=$mgr"
  [ -n "$ZYG_RESULT" ] && echo "$ZYG_RESULT"
} > "$RESULT" 2>/dev/null
chmod 666 "$RESULT" 2>/dev/null
echo "result written: $RESULT"

# The final stage-2 callback decrements the packed word at selinux_state+0
# from 0x01010001 to 0x01010000 (enforcing byte cleared). It never restores
# enforcing. Re-check at the end so the final state is known to be permissive
# after every Magisk step. Restart zygote only when the framework is absent.
ENF_FINAL=$(cat /sys/fs/selinux/enforce 2>/dev/null)
if [ "$ENF_FINAL" != "0" ]; then
  echo "WARNING: SELinux enforce=$ENF_FINAL at session end; keeping it permissive"
  setenforce 0 2>&1 || true
  echo 0 > /sys/fs/selinux/enforce 2>/dev/null || true
  ENF_FINAL=$(cat /sys/fs/selinux/enforce 2>/dev/null)
fi
echo "enforce_final=$ENF_FINAL getenforce=$(getenforce 2>/dev/null)"
echo "enforce_final=$ENF_FINAL" >> "$RESULT" 2>/dev/null
if ! pidof system_server >/dev/null 2>&1; then
  echo "system_server absent after root; restarting zygote to restore the UI"
  setprop ctl.restart zygote 2>&1
  echo "zygote_restarted=1" >> "$RESULT" 2>/dev/null
  echo "zygote restart requested"
fi

echo "FINAL_ENFORCE=$(getenforce 2>/dev/null) raw=$(cat /sys/fs/selinux/enforce 2>/dev/null)"

# --- grant WRITE_SECURE_SETTINGS to PryanikQuestROOT APK ---------------------
# Android resets this development permission when the APK is reinstalled.
# After the first successful root, grant it via the working Magisk su so the
# app can request wireless debugging on later boots without a PC.
if [ "$FALLBACK" = magisk ] && [ "$ENF_FINAL" = "0" ] && pidof magiskd >/dev/null 2>&1; then
  GRANT_OUT=$(pm grant com.pryanik.questroot android.permission.WRITE_SECURE_SETTINGS 2>&1)
  GRANT_RC=$?
  echo "pm_grant=$GRANT_RC out=${GRANT_OUT:-ok}"
else
  echo "pm_grant=skipped (root not confirmed)"
fi

# --- green LED indication after successful root -------------------------------
# Runs detached so SESSION_DONE is not delayed. Every RGB LED group found in
# /sys/class/leds blinks green for RB_LED_BLINK_SECONDS (default 10), then
# stays solid green for RB_LED_GREEN_SECONDS (default 15) and turns off.
# Only starts when root is actually working (Magisk backend, Permissive, magiskd).
if [ "$FALLBACK" = magisk ] && [ "$ENF_FINAL" = "0" ] && pidof magiskd >/dev/null 2>&1; then
  LED_SCRIPT=/data/local/tmp/rootbeer_led.sh
  cat > "$LED_SCRIPT" <<'LED_GREEN_EOF'
#!/system/bin/sh
# After-root indicator: blink green BLINK sec, solid green GREEN sec, then off.
LED_ROOT="${LED_ROOT:-/sys/class/leds}"
BLINK="${RB_LED_BLINK_SECONDS:-10}"
GREEN="${RB_LED_GREEN_SECONDS:-15}"
PIDFILE=/data/local/tmp/rootbeer_led.pid
echo $$ > "$PIDFILE" 2>/dev/null

channels() {
  want="$1"
  for d in "$LED_ROOT"/*; do
    [ -e "$d/brightness" ] || continue
    lc=$(printf '%s' "${d##*/}" | tr '[:upper:]' '[:lower:]')
    case "$lc" in
      red|*:red|*_red|*-red)         [ "$want" = red ] && printf '%s\n' "$d" ;;
      green|*:green|*_green|*-green) [ "$want" = green ] && printf '%s\n' "$d" ;;
      blue|*:blue|*_blue|*-blue)     [ "$want" = blue ] && printf '%s\n' "$d" ;;
    esac
  done
}

write_ch() {
  for d in $(channels "$1"); do
    m=255
    if [ -r "$d/max_brightness" ]; then
      read -r m < "$d/max_brightness" 2>/dev/null || m=255
    fi
    case "$m" in ''|*[!0-9]*) m=255 ;; esac
    [ "$m" -gt 0 ] 2>/dev/null || m=255
    echo $(( $2 * m / 255 )) > "$d/brightness" 2>/dev/null || true
  done
}

green_on() {
  write_ch red 0
  write_ch blue 0
  write_ch green 255
}

all_off() {
  write_ch red 0
  write_ch green 0
  write_ch blue 0
}

cleanup() {
  all_off
  rm -f "$PIDFILE" 2>/dev/null
  exit 0
}
trap cleanup INT TERM HUP

# Indicate only if at least one green LED channel is present.
if [ -z "$(channels green)" ]; then
  cleanup
fi

# 1) Blink green: 0.5 s on / 0.5 s off = 1 s per cycle.
i=0
while [ "$i" -lt "${BLINK:-0}" ]; do
  green_on
  sleep 0.5
  write_ch green 0
  sleep 0.5
  i=$((i + 1))
done

# 2) Solid green.
green_on
i=0
while [ "$i" -lt "${GREEN:-0}" ]; do
  sleep 1
  i=$((i + 1))
done

cleanup
LED_GREEN_EOF
  chmod 755 "$LED_SCRIPT" 2>/dev/null || true
  for pf in /data/local/tmp/rootbeer_led.pid /data/local/tmp/rootbeer_led_blue.pid; do
    OLD_LED=$(cat "$pf" 2>/dev/null)
    [ -n "$OLD_LED" ] && kill "$OLD_LED" 2>/dev/null || true
    rm -f "$pf" 2>/dev/null
  done
  RB_LED_BLINK_SECONDS="${RB_LED_BLINK_SECONDS:-10}" RB_LED_GREEN_SECONDS="${RB_LED_GREEN_SECONDS:-15}" setsid sh "$LED_SCRIPT" >/dev/null 2>&1 </dev/null &
  echo "led_green=started(blink ${RB_LED_BLINK_SECONDS:-10}s + green ${RB_LED_GREEN_SECONDS:-15}s)"
else
  echo "led_green=skipped (root not confirmed)"
fi

echo SESSION_DONE
chmod 666 "$LOG" 2>/dev/null || true
