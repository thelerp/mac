#!/bin/sh
# Check removed duplicates, shell.toml sync, and LerpLock / LerpSurfaceKit isolation.
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)

fail=0
err() {
    echo "sync-check: FAIL: $1" >&2
    fail=1
}

# Removed duplicates stay gone.
for gone in \
    config/quickshell/Mac/ui/Recording.js \
    config/quickshell/Mac/ui/SettingsSig.js \
    config/quickshell/Mac/ui/I18n.js \
    config/quickshell/Mac/ui/lang/es.js \
    config/quickshell/Mac/ui/lang/ru.js \
    config/quickshell/Mac/components/ToneMap.js \
    config/quickshell/LerpSettings/ui/Fonts.js \
    config/quickshell/LerpSettings/ui/I18n.js \
    config/quickshell/LerpSettings/ui/lang/es.js \
    config/quickshell/LerpSettings/ui/lang/ru.js \
    config/quickshell/LerpLock/Glass.qml \
    config/quickshell/LerpLock/ContourGlow.qml \
    config/quickshell/LerpLock/MorphText.qml \
    config/quickshell/LerpLock/Glyph.qml \
    config/quickshell/LerpLock/_sdf.glsl \
    config/quickshell/LerpLock/contourglow.frag \
    config/quickshell/LerpLock/contourglow.frag.qsb \
    config/quickshell/LerpLock/glasstext.frag \
    config/quickshell/LerpLock/glasstext.frag.qsb \
    config/quickshell/LerpLock/liquidglass.frag \
    config/quickshell/LerpLock/liquidglass.frag.qsb \
    config/quickshell/LerpLock/fonts \
    config/quickshell/LerpGreeter/Glass.qml \
    config/quickshell/LerpGreeter/ContourGlow.qml \
    config/quickshell/LerpGreeter/MorphText.qml \
    config/quickshell/LerpGreeter/Glyph.qml \
    config/quickshell/LerpGreeter/_sdf.glsl \
    config/quickshell/LerpGreeter/contourglow.frag \
    config/quickshell/LerpGreeter/contourglow.frag.qsb \
    config/quickshell/LerpGreeter/glasstext.frag \
    config/quickshell/LerpGreeter/glasstext.frag.qsb \
    config/quickshell/LerpGreeter/liquidglass.frag \
    config/quickshell/LerpGreeter/liquidglass.frag.qsb \
    config/quickshell/LerpGreeter/fonts; do
    if [ -e "$ROOT/$gone" ]; then
        err "removed duplicate reappeared: $gone"
    fi
done

# shell.toml stays synced into Mac and parses cleanly.
if [ ! -f "$ROOT/shell.toml" ]; then
    err "missing root shell.toml"
elif [ ! -f "$ROOT/config/quickshell/Mac/shell.toml" ]; then
    err "missing config/quickshell/Mac/shell.toml"
elif ! cmp -s "$ROOT/shell.toml" "$ROOT/config/quickshell/Mac/shell.toml"; then
    err "drift detected between shell.toml and config/quickshell/Mac/shell.toml"
elif command -v python3 >/dev/null 2>&1; then
    python3 - "$ROOT/shell.toml" <<'PY' || err "shell.toml failed validation"
import sys, tomllib
with open(sys.argv[1], "rb") as fh:
    doc = tomllib.load(fh)
assert doc["shell"]["id"] == "mac", "shell.id must be mac"
assert doc["shell"]["name"], "shell.name must be non-empty"
assert doc["shell"]["version"], "shell.version must be non-empty"
for k in ("quickshell", "ui", "lock", "settings", "entry"):
    assert doc["paths"][k], f"paths.{k} missing"
assert isinstance(doc["settings"]["shell_pages"], list) and len(doc["settings"]["shell_pages"]) > 0
assert doc["contract"]["core_module"] == "LerpCore"
assert doc["contract"]["min_core_version"]
PY
fi

# LerpLock stays self-contained, importing only LerpSurfaceKit.
LOCK_DIR="$ROOT/config/quickshell/LerpLock"
if [ ! -f "$LOCK_DIR/I18n.js" ]; then
    err "LerpLock/I18n.js missing (LerpLock must remain self-contained)"
fi
lock_offenders=$(grep -rnE '^[[:space:]]*\.?import[[:space:]]+(LerpCore|UI|SettingsCore|LerpSystem|LerpMedia|LerpFiles|LerpPlugins|LerpSurface)\b|^[[:space:]]*\.?import[[:space:]]+["'\'']\.\./' "$LOCK_DIR" --include='*.qml' --include='*.js' | grep -vE '^[[:space:]]*[^:]+:[0-9]+:[[:space:]]*import[[:space:]]+["'\'']\.\./LerpSurfaceKit["'\''][[:space:]]*$' || true)
if [ -n "$lock_offenders" ]; then
    err "LerpLock imports outside itself/LerpSurfaceKit (violates lock isolation):\n$lock_offenders"
fi

# LerpSurfaceKit stays pure Qt UI with no desktop or runtime imports.
KIT_DIR="$ROOT/config/quickshell/LerpSurfaceKit"
if [ ! -f "$KIT_DIR/qmldir" ]; then
    err "LerpSurfaceKit/qmldir missing"
fi
kit_offenders=$(grep -rnE '^[[:space:]]*\.?import[[:space:]]+(LerpCore|UI|SettingsCore|LerpSystem|LerpMedia|LerpFiles|LerpPlugins|LerpSurface|Quickshell)\b|^[[:space:]]*\.?import[[:space:]]+["'\'']\.\./' "$KIT_DIR" --include='*.qml' --include='*.js' || true)
if [ -n "$kit_offenders" ]; then
    err "LerpSurfaceKit imports forbidden desktop or runtime modules:\n$kit_offenders"
fi
kit_leaks=$(grep -rnE 'Quickshell\.env\(["'\'']HOME["'\'']\)|/home/|systemctl|udisksctl|Greetd\.' "$KIT_DIR" --include='*.qml' --include='*.js' || true)
if [ -n "$kit_leaks" ]; then
    err "LerpSurfaceKit contains backend logic or HOME refs:\n$kit_leaks"
fi
for frag in "$KIT_DIR"/*.frag; do
    [ -f "$frag" ] || continue
    [ -s "$frag.qsb" ] || err "missing prebuilt shader: $frag.qsb"
done

[ "$fail" -eq 0 ] || exit 1
echo "sync-check: ok"
