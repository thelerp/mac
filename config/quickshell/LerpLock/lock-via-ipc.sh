#!/bin/sh
# Request a LerpLock screen lock; start the watchdog if no lock process answers.
# Usage: lock-via-ipc.sh [--wait]

script_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
if [ -r "$script_dir/_common.sh" ]; then
    # shellcheck source=_common.sh
    . "$script_dir/_common.sh"
    resolve_runtime_dir
else
    unset LERP_LOCK_DEBUG LERP_LOCK_PREVIEW LERP_LOCK_DAEMON LERP_LOCK_PREVIEW_KB \
        LERP_LOCK_TEST_MORPH LERP_LOCK_CLOCK LERP_LOCK_NP LERP_LOCK_ART
    runtime_dir=${XDG_RUNTIME_DIR:-}
    state_dir=${XDG_STATE_HOME:-${HOME:+$HOME/.local/state}}
    state_dir=${state_dir:+$state_dir/lerp}
fi

wait_for_lock=0
for arg in "$@"; do
    case $arg in
        --wait) wait_for_lock=1 ;;
        -h | --help) printf 'usage: lock-via-ipc.sh [--wait]\n'; exit 0 ;;
        *) printf 'lock-via-ipc.sh: unknown option: %s\n' "$arg" >&2; exit 2 ;;
    esac
done

json_lock_ready() {
    if command -v jq >/dev/null 2>&1; then
        printf '%s' "$1" | jq -e 'if has("rendered") then .rendered == true elif has("clientLocked") then .clientLocked == true else .locked == true end' >/dev/null 2>&1
        return $?
    fi
    compact=$(printf '%s' "$1" | tr -d '[:space:]')
    case "$compact" in
        *'"rendered":true'*) return 0 ;;
        *'"rendered":'*) return 1 ;;
        *'"clientLocked":true'*) return 0 ;;
        *'"clientLocked":'*) return 1 ;;
        *'"locked":true'*) return 0 ;;
        *) return 1 ;;
    esac
}

compositor_lock_ready() {
    lock_json=$(hyprctl -j locked 2>/dev/null) || lock_json=
    case "$lock_json" in
        *'{'*) json_lock_ready "$lock_json"; return $? ;;
    esac
    [ "$(hyprctl locked 2>/dev/null | head -n 1)" = true ]
}

# Prefer hyprlerp's compositor-owned private socketpair locker when supported.
if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1; then
    comp_reply=$(hyprctl dispatch locksession 2>/dev/null | head -n 1) || comp_reply=
    if [ "$comp_reply" = ok ]; then
        if [ "$wait_for_lock" -eq 1 ]; then
            tries=0
            while [ "$tries" -lt 40 ]; do
                if compositor_lock_ready; then
                    exit 0
                fi
                sleep 0.1
                tries=$((tries + 1))
            done
            printf 'Compositor did not report a rendered lock session within 4 seconds.\n' >&2
            exit 1
        fi
        exit 0
    fi
fi

case ${LERP_LOCK_IPC_TIMEOUT:-} in
    '' | *[!0-9]*) timeout=3 ;;
    *) timeout=$LERP_LOCK_IPC_TIMEOUT ;;
esac

if [ -n "$runtime_dir" ]; then
    scratch_root=$runtime_dir
else
    printf '[lock] no safe runtime dir: crash recovery disabled\n' >&2
    scratch_root=$state_dir
    [ -z "$scratch_root" ] || mkdir -p "$scratch_root" 2>/dev/null || true
fi

scratch=
if [ -n "$scratch_root" ]; then
    scratch=$(mktemp -d "$scratch_root/lerp-lock-ipc.XXXXXX" 2>/dev/null) || scratch=
fi
out=$scratch/out
rcf=$scratch/rc
pidf=$scratch/pid
[ -z "$scratch" ] || trap 'rm -rf "$scratch"' EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

# Runs one lockscreen IPC call into $out; returns qs status or 124 on timeout.
call_ipc() {
    rm -f "$out" "$rcf" "$pidf"
    (
        qs -c LerpLock ipc call lockscreen "$1" <&0 >"$out" 2>/dev/null &
        printf '%s\n' "$!" >"$pidf"
        wait "$!"
        printf '%s\n' "$?" >"$rcf"
    ) >/dev/null 2>&1 &
    polls=0
    while :; do
        sleep 0.1
        polls=$((polls + 1))
        [ -s "$rcf" ] && break
        if [ "$polls" -ge $((timeout * 10)) ]; then
            pid=$(cat "$pidf" 2>/dev/null)
            [ -n "$pid" ] && kill "$pid" 2>/dev/null
            n=0
            while [ ! -s "$rcf" ] && [ "$n" -lt 20 ]; do
                sleep 0.1
                n=$((n + 1))
            done
            [ -s "$rcf" ] || [ -z "$pid" ] || kill -9 "$pid" 2>/dev/null
            rm -f "$rcf" "$pidf"
            return 124
        fi
    done
    status=$(cat "$rcf" 2>/dev/null)
    case $status in '' | *[!0-9]*) status=1 ;; esac
    rm -f "$rcf" "$pidf"
    return "$status"
}

read_state() {
    state=''
    call_ipc state || return $?
    state=$(head -n 1 "$out" 2>/dev/null) || true
}

send_lock() {
    status=0
    call_ipc lock || status=$?
    [ "$status" -eq 0 ] && return 0
    if [ "$status" -eq 124 ]; then
        printf 'LerpLock did not answer the lock request within %s seconds.\n' "$timeout" >&2
    else
        printf 'LerpLock did not accept the lock request.\n' >&2
    fi
    return 1
}

start_watchdog() {
    if command -v setsid >/dev/null 2>&1; then
        setsid sh "$script_dir/lock-watchdog.sh" >/dev/null 2>&1 <&0 &
    else
        nohup sh "$script_dir/lock-watchdog.sh" >/dev/null 2>&1 <&0 &
    fi
}

wait_busy() {
    tries=0
    while [ "$tries" -lt 60 ]; do
        read_state || return 1
        [ "$state" = busy ] && return 0
        sleep 0.1
        tries=$((tries + 1))
    done
    printf 'LerpLock did not report a locked session within 6 seconds.\n' >&2
    return 1
}

wait_out_stopping() {
    tries=0
    while [ "$state" = stopping ]; do
        if [ "$tries" -ge 60 ] || ! { sleep 0.1; read_state; }; then
            printf 'LerpLock is still shutting down; try the lock key again in a moment.\n' >&2
            exit 1
        fi
        tries=$((tries + 1))
    done
}

# Without a scratch dir no IPC call can be made; let the watchdog launch the locker.
[ -n "$scratch" ] || { start_watchdog; exit 0; }

status=0
read_state || status=$?
if [ "$status" -eq 124 ]; then
    start_watchdog
    if [ "$wait_for_lock" -eq 1 ]; then
        wait_busy || exit 1
    fi
    exit 0
fi

lock_and_wait() {
    send_lock || exit 1
    if [ "$wait_for_lock" -eq 1 ]; then
        wait_busy || exit 1
    fi
    exit 0
}

if [ "$status" -eq 0 ]; then
    [ "$state" != stopping ] || wait_out_stopping
    case $state in
        ready) lock_and_wait ;;
        busy) exit 0 ;;
    esac
fi

start_watchdog
tries=0
while [ "$tries" -lt 60 ]; do
    read_state || break
    case $state in
        ready) lock_and_wait ;;
        busy) exit 0 ;;
    esac
    sleep 0.1
    tries=$((tries + 1))
done
printf 'LerpLock IPC did not become ready. Check that Quickshell can load the LerpLock config.\n' >&2
exit 1
