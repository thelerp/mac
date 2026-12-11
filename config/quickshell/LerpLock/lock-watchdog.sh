#!/bin/sh
# Supervises the one-shot LerpLock locker while the lock sentinel exists.

script_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
_bin_home=${XDG_BIN_HOME:-$HOME/.local/bin}
_rt_path=""
for _rt_bin in \
    "${LERP_RUNTIME_PREFIX:+$LERP_RUNTIME_PREFIX/bin}" \
    "/usr/lib/quicklerp/bin" \
    "/opt/lerp/current/bin"; do
    [ -n "$_rt_bin" ] && [ -d "$_rt_bin" ] && _rt_path="${_rt_path:+$_rt_path:}$_rt_bin"
done
case ":${PATH:-}:" in
    *":$_bin_home:"*) [ -n "$_rt_path" ] && PATH="$_bin_home:$_rt_path:${PATH:-/usr/local/bin:/usr/bin:/bin}" ;;
    *) PATH="$_bin_home:${_rt_path:+$_rt_path:}${PATH:-/usr/local/bin:/usr/bin:/bin}" ;;
esac
export PATH
QSG_DISTANCEFIELD_ANTIALIASING=${QSG_DISTANCEFIELD_ANTIALIASING:-gray}
export QSG_DISTANCEFIELD_ANTIALIASING
QSG_RENDER_LOOP=${QSG_RENDER_LOOP:-threaded}
export QSG_RENDER_LOOP
MALLOC_CONF=${MALLOC_CONF:-narenas:2,dirty_decay_ms:1000,muzzy_decay_ms:1000}
export MALLOC_CONF
QSG_NO_DEPTH_BUFFER=${QSG_NO_DEPTH_BUFFER-1}
export QSG_NO_DEPTH_BUFFER
_qml_root=${XDG_DATA_HOME:-$HOME/.local/share}/lerp/qml
_qs_parent=$(dirname -- "$script_dir")
for _qml_dir in \
    "${LERP_RUNTIME_PREFIX:+$LERP_RUNTIME_PREFIX/qml}" \
    "$_qml_root" \
    "$_qs_parent" \
    "/usr/lib/lerp/qml" \
    "/usr/share/lerp/qml" \
    "/opt/lerp/current/qml"; do
    [ -n "$_qml_dir" ] && [ -d "$_qml_dir" ] || continue
    case ":${QML_IMPORT_PATH:-}:" in
        *":$_qml_dir:"*) ;;
        *) QML_IMPORT_PATH="${QML_IMPORT_PATH:+$QML_IMPORT_PATH:}$_qml_dir" ;;
    esac
done
export QML_IMPORT_PATH
# shellcheck source=_common.sh
. "$script_dir/_common.sh"

log_file=${state_dir:+$state_dir/lock.log}

check_interval=$(digits_or_default "${LERP_LOCK_WATCHDOG_CHECK_INTERVAL:-}" 15)
ipc_timeout=$(digits_or_default "${LERP_LOCK_WATCHDOG_IPC_TIMEOUT:-}" 5)
probe_steps=$((check_interval * 5))
[ "$probe_steps" -ge 1 ] || probe_steps=1

log() {
    [ -n "$log_file" ] || return 0
    printf '%s lock-watchdog: %s\n' "$(date '+%F %T')" "$1" 2>/dev/null >>"$log_file" || true
}

watchdog_running() {
    [ -n "$pidfile" ] || return 1
    old_pid=$(cat "$pidfile" 2>/dev/null)
    case $old_pid in '' | *[!0-9]*) return 1 ;; esac
    kill -0 "$old_pid" 2>/dev/null
}

wait_for_file() {
    polls=0
    while [ ! -f "$1" ] && [ "$polls" -lt "$2" ]; do
        sleep 0.1
        polls=$((polls + 1))
    done
    [ -f "$1" ]
}

signal_pid_file() {
    target=$(cat "$2" 2>/dev/null)
    [ -n "$target" ] && kill "-$1" "$target" 2>/dev/null || true
}

reap_wrapper() {
    [ -f "$2" ] || kill "$1" 2>/dev/null
    wait "$1" 2>/dev/null || true
}

# Runs a command in a background wrapper recording child pid ($1) and exit code ($2).
spawn_tracked() {
    _pidf=$1 _exitf=$2
    shift 2
    rm -f "$_pidf" "$_exitf"
    (
        "$@" >/dev/null 2>&1 &
        pid=$!
        printf '%s\n' "$pid" >"$_pidf"
        wait "$pid"
        printf '%s\n' "$?" >"$_exitf"
    ) >/dev/null 2>&1 &
    wrapper_pid=$!
}

stop_tracked() {
    wait_for_file "$1" 20
    signal_pid_file TERM "$1"
    if ! wait_for_file "$2" 20; then
        signal_pid_file KILL "$1"
        wait_for_file "$2" 20
    fi
    reap_wrapper "$3" "$2"
}

probe_locker() {
    spawn_tracked "$probe_pid_file" "$probe_done_file" qs -c LerpLock ipc call lockscreen state
    probe_wrapper=$wrapper_pid
    if wait_for_file "$probe_done_file" $((ipc_timeout * 10)); then
        status=$(cat "$probe_done_file" 2>/dev/null)
        reap_wrapper "$probe_wrapper" "$probe_done_file"
    else
        stop_tracked "$probe_pid_file" "$probe_done_file" "$probe_wrapper"
        status=1
    fi
    rm -f "$probe_pid_file" "$probe_done_file"
    [ "$status" = 0 ]
}

# Returns when the locker exits, or after killing a wedged one (sets terminated=1).
supervise_locker() {
    terminated=0
    steps=0
    while [ ! -f "$locker_exit_file" ]; do
        sleep 0.2
        steps=$((steps + 1))
        [ "$steps" -ge "$probe_steps" ] || continue
        steps=0
        probe_locker && continue
        if [ -f "$locker_exit_file" ] || [ ! -f "$sentinel_file" ]; then
            return 0
        fi
        log "LerpLock is running but its 'lockscreen state' IPC did not answer within ${ipc_timeout}s; terminating the wedged locker"
        stop_tracked "$locker_pid_file" "$locker_exit_file" "$locker_wrapper"
        terminated=1
        return 0
    done
}

restart_loop() {
    if [ -z "$sentinel_file" ]; then
        qs -c LerpLock >/dev/null 2>&1
        exit 0
    fi
    restarts=0
    while :; do
        started=$(date +%s)
        spawn_tracked "$locker_pid_file" "$locker_exit_file" qs -c LerpLock
        locker_wrapper=$wrapper_pid
        supervise_locker
        [ "$terminated" -ne 0 ] || reap_wrapper "$locker_wrapper" "$locker_exit_file"
        now=$(date +%s)
        if [ ! -f "$sentinel_file" ]; then
            log 'clean unlock; exiting'
            exit 0
        fi
        if [ "$terminated" -eq 0 ] && [ $((now - started)) -ge 5 ]; then
            restarts=0
        fi
        restarts=$((restarts + 1))
        if [ "$restarts" -gt 5 ]; then
            log 'LerpLock keeps dying while locked; giving up after 5 restarts'
            exit 1
        fi
        log "LerpLock exited while locked; restart $restarts/5"
        sleep 0.3
    done
}

mkdir -p "$state_dir" 2>/dev/null || true
sentinel_file=
pidfile=
resolve_runtime_dir
if [ -n "$runtime_dir" ]; then
    lock_dir=$runtime_dir/lerp-lock
    [ -e "$lock_dir" ] || [ -L "$lock_dir" ] || mkdir -m 700 "$lock_dir" 2>/dev/null || true
    if dir_ok "$lock_dir"; then
        sentinel_file=$lock_dir/locked
        pidfile=$lock_dir/watchdog.pid
        scratch_root=$runtime_dir
    else
        runtime_dir=
    fi
fi
if [ -z "$runtime_dir" ]; then
    log '[lock] no safe runtime dir: crash recovery disabled'
    scratch_root=$state_dir
fi

watchdog_running && exit 0

work=
if [ -n "$scratch_root" ]; then
    work=$(mktemp -d "$scratch_root/lerp-lock-watchdog.XXXXXX" 2>/dev/null) || work=
fi
[ -n "$work" ] || exec qs -c LerpLock >/dev/null 2>&1

locker_pid_file=$work/locker-pid
locker_exit_file=$work/locker-exit
probe_pid_file=$work/probe-pid
probe_done_file=$work/probe-done

trap '[ -z "$pidfile" ] || rm -f "$pidfile"; rm -rf "$work"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

if [ -n "$pidfile" ]; then
    write_private_file "$pidfile" "$$" || exit 1
fi
if [ -n "$sentinel_file" ] && ! write_private_file "$sentinel_file" ''; then
    log '[lock] could not write the lock sentinel: crash recovery disabled'
    sentinel_file=
fi

restart_loop
