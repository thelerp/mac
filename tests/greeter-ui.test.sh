#!/bin/sh
# Isolation, presentation-only boundary, shader, and qmllint checks for mac's LerpGreeter look.
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
GREETER_UI="$ROOT/config/quickshell/LerpGreeter"
SURFACE_KIT="$ROOT/config/quickshell/LerpSurfaceKit"
GREETER_BACKEND=${LERP_GREETER_DIR:-$ROOT/../greeter}

fail=0
err() {
    echo "greeter-ui: FAIL: $1" >&2
    fail=1
}

offenders=$(grep -rnE '^[[:space:]]*\.?import[[:space:]]+(LerpCore|UI|SettingsCore|LerpSystem|LerpMedia|LerpFiles|LerpPlugins|LerpSurface|Quickshell\.Services\.Greetd)\b|^[[:space:]]*\.?import[[:space:]]+["'\'']\.\./' "$GREETER_UI" --include='*.qml' --include='*.js' | grep -vE '^[[:space:]]*[^:]+:[0-9]+:[[:space:]]*import[[:space:]]+["'\'']\.\./LerpSurfaceKit["'\''][[:space:]]*$' || true)
if [ -n "$offenders" ]; then
    err "LerpGreeter frontend imports forbidden desktop or backend-internal modules:\n$offenders"
fi

kit_offenders=$(grep -rnE '^[[:space:]]*\.?import[[:space:]]+(LerpCore|UI|SettingsCore|LerpSystem|LerpMedia|LerpFiles|LerpPlugins|LerpSurface|Quickshell)\b|^[[:space:]]*\.?import[[:space:]]+["'\'']\.\./' "$SURFACE_KIT" --include='*.qml' --include='*.js' || true)
if [ -n "$kit_offenders" ]; then
    err "LerpSurfaceKit imports forbidden desktop or runtime modules:\n$kit_offenders"
fi

backend_leaks=$(grep -rnE 'Quickshell\.env\(["'\'']HOME["'\'']\)|/home/|systemctl|udisksctl|Greetd\.' "$GREETER_UI" "$SURFACE_KIT" --include='*.qml' --include='*.js' || true)
if [ -n "$backend_leaks" ]; then
    err "LerpGreeter/LerpSurfaceKit contains backend logic or HOME refs:\n$backend_leaks"
fi

for frag in "$GREETER_UI"/*.frag "$SURFACE_KIT"/*.frag; do
    [ -f "$frag" ] || continue
    [ -s "$frag.qsb" ] || err "missing prebuilt shader: $frag.qsb"
done

QMLLINT=""
for c in /usr/lib/qt6/bin/qmllint /usr/lib64/qt6/bin/qmllint qmllint; do
    if command -v "$c" >/dev/null 2>&1 || [ -x "$c" ]; then
        QMLLINT=$c
        break
    fi
done
if [ -n "$QMLLINT" ]; then
    tmp=$(mktemp -d "${TMPDIR:-/tmp}/lerp-greeter-ui-lint.XXXXXX")
    trap 'rm -rf "$tmp"' EXIT INT TERM
    out="$tmp/out"
    set -- "$QMLLINT" -I "$ROOT/config/quickshell"
    [ -d "$GREETER_BACKEND/qml" ] && set -- "$@" -I "$GREETER_BACKEND/qml"
    if ! find "$SURFACE_KIT" "$GREETER_UI" -maxdepth 1 -name '*.qml' -type f -exec "$@" {} + >"$out" 2>&1 \
        || grep -Eq '^Error|error:' "$out"; then
        cat "$out" >&2
        err "qmllint reported errors in LerpSurfaceKit/LerpGreeter UI"
    fi
fi

[ "$fail" -eq 0 ] || exit 1
echo "greeter-ui: ok"
