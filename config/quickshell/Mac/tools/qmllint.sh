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
repo_root=$(CDPATH='' cd -- "../../.." 2>/dev/null && pwd || true)
core_dir=${LERP_CORE_DIR:-${repo_root:+$repo_root/../core}}
if [ -n "$core_dir" ] && [ -d "$core_dir/qml/LerpCore" ]; then
    ln -s "$core_dir/qml/LerpCore" "$tmp/LerpCore"
fi
# Link SettingsCore, LerpFiles, LerpSystem, and LerpSettingsBackend when built or installed so qmllint resolves them without warnings.
mods="${XDG_DATA_HOME:-$HOME/.local/share}/lerp/qml"
for mod in SettingsCore LerpFiles LerpSystem LerpSettingsBackend; do
    if [ -n "$core_dir" ] && [ -d "$core_dir/settings-core/build/qml/$mod" ]; then
        ln -s "$core_dir/settings-core/build/qml/$mod" "$tmp/$mod"
    elif [ -d "$mods/$mod" ]; then
        ln -s "$mods/$mod" "$tmp/$mod"
    fi
done

count=$(find ../LerpSettings -name '*.qml' -type f -printf . | wc -c)
[ "$count" -gt 0 ] || { echo "qmllint: no Settings QML files found" >&2; exit 1; }
out="$tmp/out"
if ! find ../LerpSettings -name '*.qml' -type f -exec "$QMLLINT" -I "$tmp" {} + >"$out" 2>&1 \
    || grep -Eq '^Error|error:' "$out"; then
    cat "$out" >&2
    exit 1
fi
echo "qmllint: settings ok ($count files)"
