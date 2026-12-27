#!/bin/sh
# Isolation, presentation-only boundary, shader, and qmllint checks for mac's greeter Look.
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
GREETER_UI="$ROOT/greeter"
SURFACE_KIT="$ROOT/surface"
LERP_DIR=${LERP_DIR:-$ROOT/../lerp}
GREETER_BACKEND=${LERP_GREETER_DIR:-$LERP_DIR/greeter}

fail=0
err() {
    echo "greeter-ui: FAIL: $1" >&2
    fail=1
}

offenders=$(grep -rnE '^[[:space:]]*\.?import[[:space:]]+(Lerp\.Core|Lerp\.Settings|Lerp\.SettingsBackend|Lerp\.System|Lerp\.Files|Lerp\.Plugins|LerpCore|UI|SettingsCore|LerpSystem|LerpMedia|LerpFiles|LerpPlugins|LerpSurface|Quickshell\.Services\.Greetd)\b|^[[:space:]]*\.?import[[:space:]]+["'\'']\.\./' "$GREETER_UI" --include='*.qml' --include='*.js' || true)
if [ -n "$offenders" ]; then
    err "greeter/ frontend imports forbidden desktop or backend-internal modules:\n$offenders"
fi

kit_offenders=$(grep -rnE '^[[:space:]]*\.?import[[:space:]]+(Lerp\.Core|Lerp\.Settings|Lerp\.SettingsBackend|Lerp\.System|Lerp\.Files|Lerp\.Plugins|LerpCore|UI|SettingsCore|LerpSystem|LerpMedia|LerpFiles|LerpPlugins|LerpSurface|Quickshell)\b|^[[:space:]]*\.?import[[:space:]]+["'\'']\.\./' "$SURFACE_KIT" --include='*.qml' --include='*.js' || true)
if [ -n "$kit_offenders" ]; then
    err "surface/ imports forbidden desktop or runtime modules:\n$kit_offenders"
fi

backend_leaks=$(grep -rnE 'Quickshell\.env\(["'\'']HOME["'\'']\)|/home/|systemctl|udisksctl|Greetd\.' "$GREETER_UI" "$SURFACE_KIT" --include='*.qml' --include='*.js' || true)
if [ -n "$backend_leaks" ]; then
    err "greeter/surface contains backend logic or HOME refs:\n$backend_leaks"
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
    mkdir -p "$tmp/qml/Look"
    ln -s "$SURFACE_KIT" "$tmp/qml/Look/Surface"
    set -- "$QMLLINT"
    if [ -d "${HOME:-}/.local/lib/qt6/qml" ]; then
        set -- "$@" --bare -I "${HOME}/.local/lib/qt6/qml"
        [ -d "${HOME}/.local/lib/lerp/qml" ] && set -- "$@" -I "${HOME}/.local/lib/lerp/qml"
        [ -d /usr/lib/qt6/qml ] && set -- "$@" -I /usr/lib/qt6/qml
    fi
    set -- "$@" -I "$tmp/qml"
    if [ -d "$GREETER_BACKEND/qml" ]; then
        set -- "$@" -I "$GREETER_BACKEND/qml"
        find "$SURFACE_KIT" "$GREETER_UI" -maxdepth 1 -name '*.qml' -type f -exec "$@" {} + >"$out" 2>&1 || true
    else
        # Pure C++23 lerp-greeter no longer ships a QML Lerp.Greeter module; lint SurfaceKit only.
        find "$SURFACE_KIT" -maxdepth 1 -name '*.qml' -type f -exec "$@" {} + >"$out" 2>&1 || true
    fi
    if grep -Eq '^Error|error:' "$out"; then
        cat "$out" >&2
        err "qmllint reported errors in surface/ or greeter/ UI"
    fi
fi

[ "$fail" -eq 0 ] || exit 1
echo "greeter-ui: ok"
