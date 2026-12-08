#!/bin/sh
# Offline tests for the lock launcher and watchdog: debug-only environment is
# removed before qs runs, the runtime dir follows the shell.qml rules, scratch
# state is private and removed on exit, and nothing is written under /tmp.
# Only fake qs and id binaries run; no real lock, qs, hyprctl, PAM or hypridle.
set -eu
umask 077
root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
helper="$root/config/quickshell/LerpLock/lock-via-ipc.sh"
watchdog="$root/config/quickshell/LerpLock/lock-watchdog.sh"
real_id=$(command -v id)
uid=$(id -u)

tmp=$(mktemp -d "${TMPDIR:-/tmp}/lock-hardening.XXXXXX")
trap 'rm -rf "$tmp"' EXIT INT TERM
export HOME="$tmp/home"
export XDG_CONFIG_HOME="$tmp/config" XDG_DATA_HOME="$tmp/data"
export TMPDIR="$tmp/tmpdir"
mkdir -p "$HOME" "$TMPDIR" "$tmp/bin"
unset XDG_RUNTIME_DIR XDG_STATE_HOME HYPRLAND_INSTANCE_SIGNATURE

fail() {
    echo "lock-hardening: $*" >&2
    exit 1
}

debug_names='LERP_LOCK_DEBUG LERP_LOCK_PREVIEW LERP_LOCK_DAEMON LERP_LOCK_PREVIEW_KB LERP_LOCK_TEST_MORPH LERP_LOCK_CLOCK LERP_LOCK_NP LERP_LOCK_ART'
scrub_re='^LERP_LOCK_(DEBUG|PREVIEW|DAEMON|PREVIEW_KB|TEST_MORPH|CLOCK|NP|ART)='

# Fake qs: records its argv and environment, answers the lockscreen IPC from
# $FAKE_STATE, and behaves as a locker otherwise (sleeps, removes the sentinel).
cat >"$tmp/bin/qs" <<'SH'
#!/bin/sh
{ printf '== qs %s\n' "$*"; env; } >>"$ENV_LOG"
for d in "$SCRATCH_ROOT"/lerp-lock-*; do
    [ -d "$d" ] || continue
    printf 'scratch %s %s\n' "$(basename "$d")" "$(stat -c %a "$d")" >>"$EVENT_LOG"
done
case "$*" in
*"ipc call lockscreen state"*)
    printf 'probe\n' >>"$EVENT_LOG"
    if [ -f "$FAKE_STATE" ]; then cat "$FAKE_STATE"; fi
    exit 0
    ;;
*"ipc call lockscreen"*) exit 0 ;;
esac
sentinel=${SENTINEL_PATH:-}
if [ -n "$sentinel" ] && [ -e "$sentinel" ]; then
    printf 'locker-start sentinel=%s dir=%s\n' "$(stat -c %a "$sentinel")" \
        "$(stat -c %a "$(dirname "$sentinel")")" >>"$EVENT_LOG"
else
    printf 'locker-start sentinel=absent\n' >>"$EVENT_LOG"
fi
sleep "${LOCKER_SLEEP:-0}"
[ -z "$sentinel" ] || rm -f "$sentinel"
exit 0
SH
chmod +x "$tmp/bin/qs"

export ENV_LOG="$tmp/env.log" EVENT_LOG="$tmp/events.log"
export FAKE_STATE="$tmp/fake-state"
export PATH="$tmp/bin:$PATH"

reset_logs() {
    : >"$ENV_LOG"
    : >"$EVENT_LOG"
}

# ── debug-only variables never reach qs (launcher and watchdog) ───────────
run=$tmp/scrub-run
mkdir -p "$run"
printf 'busy\n' >"$FAKE_STATE"
reset_logs
(
    for v in $debug_names; do export "$v=1"; done
    export XDG_RUNTIME_DIR="$run" XDG_STATE_HOME="$tmp/scrub-state" SCRATCH_ROOT="$run"
    rc=0
    sh "$helper" || rc=$?
    [ "$rc" -eq 0 ] || fail "launcher exited $rc with a busy lock"
)
grep -q '^== qs -c LerpLock ipc call lockscreen state$' "$ENV_LOG" \
    || fail "launcher made no qs call to inspect"
if grep -E "$scrub_re" "$ENV_LOG" >/dev/null; then
    grep -E "$scrub_re" "$ENV_LOG" >&2
    fail "launcher passed debug-only variables to qs"
fi

reset_logs
rm -f "$run/lerp-lock/locked"
(
    for v in $debug_names; do export "$v=1"; done
    export LERP_LOCK_WATCHDOG_CHECK_INTERVAL=1
    export XDG_RUNTIME_DIR="$run" XDG_STATE_HOME="$tmp/scrub-state" SCRATCH_ROOT="$run"
    export SENTINEL_PATH="$run/lerp-lock/locked" LOCKER_SLEEP=1.2
    rc=0
    timeout 15 sh "$watchdog" || rc=$?
    [ "$rc" -eq 0 ] || fail "watchdog exited $rc after a clean unlock"
)
grep -qx '== qs -c LerpLock' "$ENV_LOG" || fail "watchdog did not start the locker"
# The probe is only reached after LERP_LOCK_WATCHDOG_CHECK_INTERVAL=1 (5 polls)
# and the locker runs for 1.2 s, so its presence shows the tuning variable works.
grep -qx '== qs -c LerpLock ipc call lockscreen state' "$ENV_LOG" \
    || fail "watchdog probe did not run with LERP_LOCK_WATCHDOG_CHECK_INTERVAL"
if grep -E "$scrub_re" "$ENV_LOG" >/dev/null; then
    grep -E "$scrub_re" "$ENV_LOG" >&2
    fail "watchdog passed debug-only variables to the locker or probe"
fi

# ── valid runtime dir: private lock dir, 0600 sentinel, private scratch ───
grep -qx 'locker-start sentinel=600 dir=700' "$EVENT_LOG" \
    || fail "sentinel or lerp-lock dir has the wrong mode: $(cat "$EVENT_LOG")"
grep -q '^scratch lerp-lock-watchdog\.[A-Za-z0-9]* 700$' "$EVENT_LOG" \
    || fail "watchdog scratch dir is not private (mode 700)"
grep -q '^scratch lerp-lock-ipc' "$EVENT_LOG" && fail "launcher scratch leaked into the watchdog run"
[ -z "$(ls -A "$run" | grep '^lerp-lock-')" ] || fail "scratch dirs were left in the runtime dir"
[ ! -e "$run/lerp-lock/watchdog.pid" ] || fail "watchdog left its pidfile behind"
[ ! -e "$run/lerp-lock/locked" ] || fail "clean unlock left the sentinel"

reset_logs
printf 'busy\n' >"$FAKE_STATE"
(
    export XDG_RUNTIME_DIR="$run" XDG_STATE_HOME="$tmp/scrub-state" SCRATCH_ROOT="$run"
    sh "$helper"
)
grep -q '^scratch lerp-lock-ipc\.[A-Za-z0-9]* 700$' "$EVENT_LOG" \
    || fail "launcher scratch dir is not private (mode 700)"
[ -z "$(ls -A "$run" | grep '^lerp-lock-ipc')" ] || fail "launcher left its scratch dir behind"

# ── invalid XDG_RUNTIME_DIR (mode 0777) is skipped for the next candidate ─
# The next candidate is /run/user/<uid>. Using it would write into the live
# session's runtime dir, so this case runs only where that path is absent.
if [ -e "/run/user/$uid" ]; then
    echo "lock-hardening: skipped the 0777 runtime cascade: /run/user/$uid exists" >&2
else
    bad=$tmp/cascade-xdg
    mkdir -p "$bad" "$tmp/cascade-state"
    chmod 777 "$bad"
    reset_logs
    rc=0
    (
        export XDG_RUNTIME_DIR="$bad" XDG_STATE_HOME="$tmp/cascade-state" SCRATCH_ROOT="$tmp/cascade-state/lerp/run"
        export SENTINEL_PATH="$tmp/cascade-state/lerp/run/lerp-lock/locked" LOCKER_SLEEP=0
        timeout 15 sh "$watchdog" || rc=$?
        [ "$rc" -eq 0 ] || fail "cascade watchdog exited $rc"
    )
    [ ! -e "$bad/lerp-lock" ] || fail "a 0777 XDG_RUNTIME_DIR was used"
    grep -qx 'locker-start sentinel=600 dir=700' "$EVENT_LOG" \
        || fail "0777 XDG_RUNTIME_DIR did not fall through to the state candidate"
    [ "$(stat -c %a "$tmp/cascade-state/lerp/run")" = 700 ] || fail "state run dir is not mode 700"
fi

# ── no safe runtime dir: still locks, no sentinel or pidfile, one log line ─
# A fake id that owns nothing makes every candidate unsafe, including the
# state dir, so this is the "none valid" cascade on any host.
if [ -e /run/user/4242 ]; then
    echo "lock-hardening: skipped the no-runtime cascade: /run/user/4242 exists" >&2
else
    # Fake id: a uid that owns nothing, so no runtime candidate is safe.
    cat >"$tmp/bin/id" <<SH
#!/bin/sh
if [ "\$1" = -u ] && [ "\$#" -eq 1 ]; then echo 4242; exit 0; fi
exec "$real_id" "\$@"
SH
    chmod +x "$tmp/bin/id"
    none_xdg=$tmp/none-xdg
    none_state=$tmp/none-state
    mkdir -p "$none_xdg" "$none_state"
    chmod 700 "$none_xdg"
    reset_logs
    rc=0
    (
        export XDG_RUNTIME_DIR="$none_xdg" XDG_STATE_HOME="$none_state" SCRATCH_ROOT="$none_state/lerp"
        export SENTINEL_PATH="$none_state/lerp/lock-never/locked" LOCKER_SLEEP=0
        timeout 15 sh "$watchdog" || rc=$?
        [ "$rc" -eq 0 ] || fail "no-runtime watchdog exited $rc"
    )
    grep -qx 'locker-start sentinel=absent' "$EVENT_LOG" \
        || fail "no-runtime watchdog did not start the locker"
    grep -q '\[lock\] no safe runtime dir: crash recovery disabled' "$none_state/lerp/lock.log" \
        || fail "no-runtime watchdog did not log the cascade result"
    [ -z "$(find "$none_xdg" "$none_state" -name locked -o -name watchdog.pid -o -name lerp-lock 2>/dev/null)" ] \
        || fail "no-runtime watchdog wrote a sentinel or pidfile"
    [ -z "$(ls -A "$none_state/lerp" | grep -v '^lock\.log$')" ] \
        || fail "no-runtime watchdog left scratch files: $(ls -A "$none_state/lerp")"

    reset_logs
    printf 'busy\n' >"$FAKE_STATE"
    rc=0
    (
        export XDG_RUNTIME_DIR="$none_xdg" XDG_STATE_HOME="$none_state" SCRATCH_ROOT="$none_state/lerp"
        sh "$helper" 2>"$tmp/none-launcher.err" || rc=$?
        [ "$rc" -eq 0 ] || fail "no-runtime launcher exited $rc"
    )
    grep -qx '\[lock\] no safe runtime dir: crash recovery disabled' "$tmp/none-launcher.err" \
        || fail "no-runtime launcher did not log one line"
    [ "$(wc -l <"$tmp/none-launcher.err")" -eq 1 ] || fail "no-runtime launcher logged more than one line"
    grep -q '^scratch lerp-lock-ipc' "$EVENT_LOG" \
        || fail "no-runtime launcher made no private scratch dir"
    [ -z "$(ls -A "$none_state/lerp" | grep '^lerp-lock-ipc')" ] \
        || fail "no-runtime launcher left its scratch dir behind"
    rm -f "$tmp/bin/id"
fi

# ── nothing is written under /tmp by the scripts ──────────────────────────
! grep -n '/tmp' "$helper" "$watchdog" || fail "a script names /tmp"
! grep -nE 'lerp-lock-ipc\.\$\$|\$\$\.(out|rc|pid)' "$helper" "$watchdog" \
    || fail "a script uses a predictable scratch name"
tmp_before=$(ls -A /tmp 2>/dev/null | grep '^lerp-lock' || true)
printf 'busy\n' >"$FAKE_STATE"
(
    export XDG_RUNTIME_DIR="$run" XDG_STATE_HOME="$tmp/scrub-state" SCRATCH_ROOT="$run"
    sh "$helper"
)
tmp_after=$(ls -A /tmp 2>/dev/null | grep '^lerp-lock' || true)
[ "$tmp_before" = "$tmp_after" ] || fail "a script created files under /tmp"

echo "lock-hardening: ok"
