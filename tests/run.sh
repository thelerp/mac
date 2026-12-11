#!/bin/sh
# One-command test entry for mac.
# Uses LERP_CORE_DIR (default ../core) for shared LerpCore modules, schema,
# services, and CLI helpers; when sibling checkouts (LERP_DIR)
# or LERP_DEV are present, cross-repo checks run automatically as well.
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"

core_dir=${LERP_CORE_DIR:-$ROOT/../core}
if [ -d "$core_dir/qml/LerpCore" ]; then
    LERP_CORE_DIR=$(CDPATH='' cd -- "$core_dir" && pwd)
    export LERP_CORE_DIR
fi

lerp_dir=$ROOT/../lerp
if [ -n "${LERP_DIR:-}" ] && [ ! -d "$LERP_DIR/plugins/builtin" ] && [ ! -f "$LERP_DIR/shell.qml" ]; then
    lerp_dir=$LERP_DIR
fi
if [ -z "${LERP_DEV:-}" ]; then
    if command -v lerp-dev >/dev/null 2>&1; then
        LERP_DEV=$(command -v lerp-dev)
        export LERP_DEV
    elif [ -x "$ROOT/build/tools/lerp-dev" ]; then
        LERP_DEV="$ROOT/build/tools/lerp-dev"
        export LERP_DEV
    elif [ -d "$lerp_dir" ]; then
        if [ ! -x "$lerp_dir/build/tools/lerp-dev" ] \
            && [ -f "$lerp_dir/tools/build-dev.sh" ] \
            && command -v cmake >/dev/null 2>&1; then
            sh "$lerp_dir/tools/build-dev.sh" >/dev/null || true
        fi
        if [ -x "$lerp_dir/build/tools/lerp-dev" ]; then
            LERP_DEV="$lerp_dir/build/tools/lerp-dev"
            export LERP_DEV
        fi
    fi
fi

# Runs Node tests, shellcheck, QML syntax gate, and Mac/tests/*.test.sh
# (including qml-runtime.test.sh).
sh config/quickshell/Mac/tools/test.sh < /dev/null

sh config/quickshell/Mac/tools/qmllint.sh
sh tests/sync-check.test.sh
sh tests/shaders.test.sh
sh tests/lock-core.test.sh
sh tests/lock-hardening.test.sh
sh tests/lock-ipc.test.sh
sh tests/lock-watchdog.test.sh
sh tests/hypridle-hook.test.sh
sh tests/dialogs.test.sh
sh tests/greeter-ui.test.sh
sh tests/liquid-visual.test.sh

echo "mac tests: ok"
