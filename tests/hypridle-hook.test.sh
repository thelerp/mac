#!/bin/sh
# enable-sleep-lock.sh: create/append the LerpLock before_sleep_cmd without
# replacing user idle settings, and stay idempotent. No live Hypridle process.
set -eu
root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
lerp_dir=$root/../lerp
if [ -n "${LERP_DIR:-}" ] && [ ! -d "$LERP_DIR/plugins/builtin" ] && [ ! -f "$LERP_DIR/shell.qml" ]; then
    lerp_dir=$LERP_DIR
fi
dev=${LERP_DEV:-}
if [ -z "$dev" ] && command -v lerp-dev >/dev/null 2>&1; then
    dev=$(command -v lerp-dev)
fi
if [ -z "$dev" ] && [ -x "$root/build/tools/lerp-dev" ]; then
    dev="$root/build/tools/lerp-dev"
fi
if [ -z "$dev" ] && [ -x "$lerp_dir/build/tools/lerp-dev" ]; then
    dev="$lerp_dir/build/tools/lerp-dev"
fi
if [ -z "$dev" ] || [ ! -x "$dev" ]; then
    echo "SKIP: hypridle-hook: lerp-dev not found (set LERP_DEV or LERP_DIR)"
    exit 0
fi
export LERP_DEV="$dev"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/lerp-hypridle.XXXXXX")
trap 'rm -rf "$tmp"' EXIT INT TERM
export HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/config"
mkdir -p "$HOME" "$XDG_CONFIG_HOME" "$tmp/bin"
printf '#!/bin/sh\nexit 0\n' >"$tmp/bin/hypridle"
printf '#!/bin/sh\nexit 0\n' >"$tmp/bin/pkill"
chmod +x "$tmp/bin/hypridle" "$tmp/bin/pkill"
export PATH="$tmp/bin:$PATH"

script="$root/config/quickshell/LerpLock/enable-sleep-lock.sh"
conf="$XDG_CONFIG_HOME/hypr/hypridle.conf"
hook="sh $XDG_CONFIG_HOME/quickshell/LerpLock/lock-via-ipc.sh --wait"

sh "$script"
[ -f "$conf" ] || { echo "hook writer did not create $conf" >&2; exit 1; }
grep -q "before_sleep_cmd = $hook" "$conf" || { echo "hook missing after create" >&2; exit 1; }

cat >"$conf" <<EOF
general {
    before_sleep_cmd = notify-send keep-me
    lock_cmd = pidof hyprlock
}
EOF
sh "$script"
grep -q "before_sleep_cmd = notify-send keep-me; $hook" "$conf" \
    || { echo "existing user command was not preserved" >&2; exit 1; }
grep -q 'lock_cmd = pidof hyprlock' "$conf" \
    || { echo "unrelated general setting was lost" >&2; exit 1; }
[ -f "$conf.lerp-backup" ] || { echo "no backup before changing user file" >&2; exit 1; }

before=$(cat "$conf")
sh "$script"
[ "$(cat "$conf")" = "$before" ] || { echo "hook writer is not idempotent" >&2; exit 1; }

# A hook written before --wait is upgraded in place.
cat >"$conf" <<EOF
general {
    before_sleep_cmd = sh $XDG_CONFIG_HOME/quickshell/LerpLock/lock-via-ipc.sh
    lock_cmd = pidof hyprlock
}
EOF
sh "$script"
grep -qx "    before_sleep_cmd = $hook" "$conf" \
    || { echo "existing hook was not upgraded with --wait" >&2; cat "$conf" >&2; exit 1; }

# An env-form hook is upgraded in place and not duplicated with a second command.
cat >"$conf" <<'EOF'
general {
    before_sleep_cmd = sh "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/LerpLock/lock-via-ipc.sh"
}
EOF
sh "$script"
[ "$(grep -c 'lock-via-ipc.sh' "$conf")" -eq 1 ] \
    || { echo "env-form hook was duplicated" >&2; cat "$conf" >&2; exit 1; }
grep -q 'lock-via-ipc.sh" --wait' "$conf" \
    || { echo "env-form hook did not gain --wait outside quotes" >&2; cat "$conf" >&2; exit 1; }
quoted_before=$(cat "$conf")
sh "$script"
[ "$(cat "$conf")" = "$quoted_before" ] \
    || { echo "env-form quoted hook was not idempotent" >&2; cat "$conf" >&2; exit 1; }

echo "hypridle-hook: ok"
