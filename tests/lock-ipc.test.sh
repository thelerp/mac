#!/bin/sh
# lock-via-ipc.sh state machine with a fake qs: ready locks, busy does not,
# stopping waits and then locks. No live session or locker process.
set -eu
umask 077
root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/lerp-lock-ipc.XXXXXX")
trap 'rm -rf "$tmp"' EXIT INT TERM
mkdir -p "$tmp/bin" "$tmp/runtime" "$tmp/state"
export XDG_RUNTIME_DIR="$tmp/runtime" XDG_STATE_HOME="$tmp/state"
unset HYPRLAND_INSTANCE_SIGNATURE
export PATH="$tmp/bin:$PATH"

state="$tmp/state.txt"
calls="$tmp/calls.txt"
cat >"$tmp/bin/qs" <<'SH'
#!/bin/sh
state="$STATE_FILE"
calls="$CALLS_FILE"
case "$*" in
  *" state"*)
    s=$(cat "$state" 2>/dev/null || true)
    if [ "$s" = "hang" ]; then while :; do sleep 0.2; done; fi
    printf '%s\n' "$s"
    if [ "$s" = "stopping" ]; then printf 'ready\n' >"$state"; fi
    ;;
  *" lock"*)
    printf 'lock\n' >>"$calls"
    printf 'busy\n' >"$state"
    ;;
esac
SH
chmod +x "$tmp/bin/qs"
export STATE_FILE="$state" CALLS_FILE="$calls"

helper="$root/config/quickshell/LerpLock/lock-via-ipc.sh"

printf 'ready\n' >"$state"
sh "$helper"
grep -q '^lock$' "$calls" || { echo "ready state did not request a lock" >&2; exit 1; }

: >"$calls"; printf 'busy\n' >"$state"
sh "$helper"
[ ! -s "$calls" ] || { echo "busy state started a competing lock" >&2; exit 1; }

: >"$calls"; printf 'stopping\n' >"$state"
sh "$helper"
grep -q '^lock$' "$calls" || { echo "stopping did not settle and lock" >&2; exit 1; }

# A live but wedged state probe must not hang the helper: it is bounded, then the
# watchdog takes over. Run a copy beside a stub watchdog so no real locker starts.
mkdir -p "$tmp/helper"
cp "$helper" "$tmp/helper/lock-via-ipc.sh"
cat >"$tmp/helper/lock-watchdog.sh" <<SH
#!/bin/sh
: >"$tmp/watchdog-started"
SH
chmod +x "$tmp/helper/lock-watchdog.sh"
: >"$calls"; printf 'hang\n' >"$state"
started_at=$(date +%s)
LERP_LOCK_IPC_TIMEOUT=1 sh "$tmp/helper/lock-via-ipc.sh" \
    || { echo "wedged state probe was not handled safely" >&2; exit 1; }
elapsed=$(( $(date +%s) - started_at ))
[ "$elapsed" -le 5 ] || { echo "wedged state probe blocked for ${elapsed}s" >&2; exit 1; }
tries=0
while [ ! -f "$tmp/watchdog-started" ] && [ "$tries" -lt 20 ]; do
    sleep 0.1
    tries=$((tries + 1))
done
[ -f "$tmp/watchdog-started" ] || { echo "wedged state probe did not start the watchdog" >&2; exit 1; }

# Native hyprlerp compositor-owned socketpair locker delegation and fallback.
hypr_calls="$tmp/hypr-calls.txt"
hypr_mode="$tmp/hypr-mode.txt"
hypr_polls="$tmp/hypr-polls.txt"
cat >"$tmp/bin/hyprctl" <<'SH'
#!/bin/sh
printf '%s\n' "$*" >>"$HYPR_CALLS_FILE"
mode=$(cat "$HYPR_MODE_FILE" 2>/dev/null || printf 'ok')
case "$*" in
  "dispatch locksession")
    if [ "$mode" = reject ]; then
      printf 'Invalid dispatcher, requested "locksession" does not exist\n'
      exit 0
    fi
    printf 'ok\n'
    ;;
  "-j locked")
    if [ "$mode" = json-rendered ]; then
      n=$(cat "$HYPR_POLLS_FILE" 2>/dev/null || printf '0')
      n=$((n + 1))
      printf '%s\n' "$n" >"$HYPR_POLLS_FILE"
      if [ "$n" -ge 2 ]; then
        printf '{"locked": true, "clientLocked": true, "rendered": true}\n'
      else
        printf '{"locked": true, "clientLocked": true, "rendered": false}\n'
      fi
    elif [ "$mode" = json-client ]; then
      printf '{"locked": true, "clientLocked": true}\n'
    fi
    ;;
  "locked")
    n=$(cat "$HYPR_POLLS_FILE" 2>/dev/null || printf '0')
    n=$((n + 1))
    printf '%s\n' "$n" >"$HYPR_POLLS_FILE"
    if [ "$n" -ge 2 ]; then printf 'true\n'; else printf 'false\n'; fi
    ;;
esac
SH
chmod +x "$tmp/bin/hyprctl"
export HYPR_CALLS_FILE="$hypr_calls" HYPR_MODE_FILE="$hypr_mode" HYPR_POLLS_FILE="$hypr_polls"

: >"$calls"; : >"$hypr_calls"; printf 'ok\n' >"$hypr_mode"
HYPRLAND_INSTANCE_SIGNATURE=test-sig sh "$helper"
grep -qx 'dispatch locksession' "$hypr_calls" || { echo "hyprlerp did not delegate to hyprctl dispatch locksession" >&2; exit 1; }
[ ! -s "$calls" ] || { echo "hyprlerp delegation unexpectedly called qs" >&2; exit 1; }

: >"$calls"; : >"$hypr_calls"; printf '0\n' >"$hypr_polls"; printf 'ok\n' >"$hypr_mode"
HYPRLAND_INSTANCE_SIGNATURE=test-sig sh "$helper" --wait
grep -qx 'dispatch locksession' "$hypr_calls" || { echo "hyprlerp --wait did not dispatch locksession" >&2; exit 1; }
grep -qx 'locked' "$hypr_calls" || { echo "hyprlerp --wait did not poll hyprctl locked" >&2; exit 1; }
[ ! -s "$calls" ] || { echo "hyprlerp --wait unexpectedly called qs" >&2; exit 1; }

: >"$calls"; : >"$hypr_calls"; printf '0\n' >"$hypr_polls"; printf 'json-rendered\n' >"$hypr_mode"
HYPRLAND_INSTANCE_SIGNATURE=test-sig sh "$helper" --wait
grep -qx -- '-j locked' "$hypr_calls" || { echo "hyprlerp --wait did not query hyprctl -j locked" >&2; exit 1; }
[ "$(cat "$hypr_polls")" -eq 2 ] || { echo "hyprlerp --wait did not wait for rendered == true" >&2; exit 1; }

: >"$calls"; : >"$hypr_calls"; printf 'json-client\n' >"$hypr_mode"
HYPRLAND_INSTANCE_SIGNATURE=test-sig sh "$helper" --wait
grep -qx -- '-j locked' "$hypr_calls" || { echo "hyprlerp --wait did not query hyprctl -j locked for clientLocked" >&2; exit 1; }

: >"$calls"; : >"$hypr_calls"; printf 'reject\n' >"$hypr_mode"; printf 'ready\n' >"$state"
HYPRLAND_INSTANCE_SIGNATURE=test-sig sh "$helper"
grep -qx 'dispatch locksession' "$hypr_calls" || { echo "fallback did not probe hyprctl dispatch locksession" >&2; exit 1; }
grep -q '^lock$' "$calls" || { echo "rejected locksession did not fall back to qs IPC" >&2; exit 1; }

echo "lock-ipc: ok"
