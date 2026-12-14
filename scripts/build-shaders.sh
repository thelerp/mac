#!/usr/bin/env bash
# Rebuild the Quickshell shader bytecode (.qsb) used by Mac, LerpSurfaceKit, and LerpLock.
#
#   scripts/build-shaders.sh            build every .frag/.vert
#   scripts/build-shaders.sh --check    list what would be rebuilt
#
# Qt's shader baker comes from qt6-shadertools. The shell can also compile on
# first use and cache the result, but prebuilding avoids a first-start hitch and
# is required on systems without qsb.
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"

CHECK=0
while (($#)); do
    case "$1" in
        --check) CHECK=1 ;;
        -h | --help)
            printf '%s\n' "usage: $0 [--check]"
            exit 0
            ;;
        *)
            printf 'error: unknown option: %s\n' "$1" >&2
            exit 2
            ;;
    esac
    shift
done

find_qsb() {
    command -v qsb 2>/dev/null || command -v qsb6 2>/dev/null || true
}

QSB="$(find_qsb)"
if [ -z "$QSB" ]; then
    for candidate in /usr/lib/qt6/bin/qsb /usr/lib64/qt6/bin/qsb /usr/lib/qt/bin/qsb; do
        if [ -x "$candidate" ]; then
            QSB="$candidate"
            break
        fi
    done
fi
if [ -z "$QSB" ]; then
    printf '%s\n' "error: qsb not found (install qt6-shadertools)" >&2
    exit 1
fi

QSB_ARGS=(--glsl 100es,120,150 --hlsl 50 --msl 12)
if "$QSB" --help 2>&1 | grep -q -- '--qt6'; then
    QSB_ARGS=(--qt6)
fi

roots=(
    "$ROOT/desktop"
    "$ROOT/surface"
    "$ROOT/lock"
    "$ROOT/greeter"
)
build_one() {
    local src="$1" out="$2"
    count=$((count + 1))
    if ((CHECK)); then
        printf '%s\n' "would build $src -> $out"
        return 0
    fi
    printf '%s\n' "building $src -> $out"
    "$QSB" "${QSB_ARGS[@]}" -o "$out" "$src"
}

count=0
for dir in "${roots[@]}"; do
    [ -d "$dir" ] || continue
    while IFS= read -r -d '' src; do
        if [ "$src" = "$ROOT/desktop/dust.frag" ]; then
            build_one "$src" "$ROOT/desktop/ui/dust.frag.qsb"
        else
            build_one "$src" "$src.qsb"
        fi
    done < <(find "$dir" -maxdepth 1 -type f \( -name '*.frag' -o -name '*.vert' \) -print0)
done

if [ -f "$ROOT/desktop/liquidglass.frag" ] && [ -d "$ROOT/settings" ]; then
    build_one "$ROOT/desktop/liquidglass.frag" \
        "$ROOT/settings/liquidglass.frag.qsb"
fi

if ((CHECK)); then
    printf '%s\n' "$count shader(s) found"
else
    printf '%s\n' "built $count shader(s) with $QSB"
fi
