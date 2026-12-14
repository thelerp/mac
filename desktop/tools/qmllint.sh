#!/bin/sh
# Lint Settings QML files with the local UI module; fail only on hard errors
# because Quickshell runtime imports emit warnings outside the running shell.
set -eu
cd "$(dirname "$0")/.."
QMLLINT=${QMLLINT:-}
if [ -z "$QMLLINT" ]; then
    for c in /usr/lib/qt6/bin/qmllint /usr/lib64/qt6/bin/qmllint qmllint; do
        if command -v "$c" >/dev/null 2>&1 || [ -x "$c" ]; then
            QMLLINT=$c
            break
        fi
    done
fi
[ -n "$QMLLINT" ] || { echo "qmllint not found (install qt6-declarative)" >&2; exit 1; }

tmp=$(mktemp -d "${TMPDIR:-/tmp}/lerp-qmllint.XXXXXX")
trap 'rm -rf "$tmp"' EXIT INT TERM
ln -s "$PWD/ui" "$tmp/UI"
mkdir -p "$tmp/Lerp" "$tmp/Look"
[ -d "../surface" ] && ln -s "$(CDPATH='' cd -- ../surface && pwd)" "$tmp/Look/Surface"
repo_root=$(CDPATH='' cd -- ".." 2>/dev/null && pwd || true)
core_dir=${LERP_CORE_DIR:-${repo_root:+$repo_root/../lerp/core}}
if [ -n "$core_dir" ] && [ -d "$core_dir/qml/Lerp/Core" ]; then
    ln -s "$core_dir/qml/Lerp/Core" "$tmp/Lerp/Core"
fi
# Link Lerp.{Settings,Files,Plugins,System,SettingsBackend} when built or installed.
mods="${XDG_DATA_HOME:-$HOME/.local/share}/lerp/qml"
for mod in Settings Files Plugins System SettingsBackend; do
    if [ -n "$core_dir" ] && [ -d "$core_dir/settings-core/build/qml/Lerp/$mod" ]; then
        ln -s "$core_dir/settings-core/build/qml/Lerp/$mod" "$tmp/Lerp/$mod"
    elif [ -d "$mods/Lerp/$mod" ]; then
        ln -s "$mods/Lerp/$mod" "$tmp/Lerp/$mod"
    fi
done

count=$(find ../settings -name '*.qml' -type f -printf . | wc -c)
[ "$count" -gt 0 ] || { echo "qmllint: no Settings QML files found" >&2; exit 1; }
out="$tmp/out"
find ../settings -name '*.qml' -type f -exec "$QMLLINT" -I "$tmp" {} + >"$out" 2>&1 || true
if grep -Eq '^Error|error:' "$out"; then
    cat "$out" >&2
    exit 1
fi
echo "qmllint: settings ok ($count files)"
