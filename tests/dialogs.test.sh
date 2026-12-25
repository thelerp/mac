#!/bin/sh
# Unit and QML lint tests for Lerp's system dialogs (SystemModal, ScreenShare,
# ForceQuit, AppChooser, VolumeUnlock, Welcome).
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
COMP_DIR="$ROOT/desktop/components"

if command -v node >/dev/null 2>&1; then
    node - "$COMP_DIR" <<'NODE'
const fs = require("fs");
const path = require("path");
const vm = require("vm");
const assert = require("assert");

const dir = process.argv[2];
const src = fs.readFileSync(path.join(dir, "ScreenShareModel.js"), "utf8")
    .replace(/^\s*\.pragma\s+library\s*/m, "");
const sb = {};
vm.createContext(sb);
vm.runInContext(src, sb, { filename: "ScreenShareModel.js" });
const plain = v => JSON.parse(JSON.stringify(v));

const raw = "[HC>]101[HT>]kitty[HT>]Terminal[HT>]0xabc[HE>][HC>]202[HT>]zen-browser[HT>]GitHub[HT>]0xdef[HE>]";
const wins = plain(sb.parseWindowList(raw));
assert.strictEqual(wins.length, 2);
assert.strictEqual(wins[0].id, "101");
assert.strictEqual(wins[0].appClass, "kitty");
assert.strictEqual(wins[1].title, "GitHub");

assert.strictEqual(sb.formatSelection("screen", "DP-1", true), "[SELECTION]r/screen:DP-1");
assert.strictEqual(sb.formatSelection("window", "202", false), "[SELECTION]/window:202");
assert.strictEqual(sb.formatSelection("region", "DP-1@0,0,1280,720", false), "[SELECTION]/region:DP-1@0,0,1280,720");
assert.strictEqual(sb.formatSelection("bogus", "DP-1", false), "");

const filtered = plain(sb.filterWindows(wins, "git"));
assert.strictEqual(filtered.length, 1);
assert.strictEqual(filtered[0].id, "202");
NODE
fi

QMLLINT=""
for c in /usr/lib/qt6/bin/qmllint /usr/lib64/qt6/bin/qmllint qmllint; do
    if command -v "$c" >/dev/null 2>&1 || [ -x "$c" ]; then
        QMLLINT=$c
        break
    fi
done
if [ -n "$QMLLINT" ]; then
    tmp=$(mktemp -d "${TMPDIR:-/tmp}/lerp-dialogs-lint.XXXXXX")
    trap 'rm -rf "$tmp"' EXIT INT TERM
    ln -s "$ROOT/desktop/ui" "$tmp/UI"
    core_dir=${LERP_CORE_DIR:-$ROOT/../lerp/core}
    mkdir -p "$tmp/Lerp"
    [ -d "$core_dir/qml/Lerp/Core" ] && ln -s "$core_dir/qml/Lerp/Core" "$tmp/Lerp/Core"
    out="$tmp/out"
    set -- "$QMLLINT"
    if [ -d "${HOME:-}/.local/lib/qt6/qml" ]; then
        set -- "$@" --bare -I "${HOME}/.local/lib/qt6/qml"
        [ -d "${HOME}/.local/lib/lerp/qml" ] && set -- "$@" -I "${HOME}/.local/lib/lerp/qml"
        [ -d /usr/lib/qt6/qml ] && set -- "$@" -I /usr/lib/qt6/qml
    fi
    "$@" -I "$tmp" \
        "$COMP_DIR/SystemModal.qml" \
        "$COMP_DIR/DialogButton.qml" \
        "$COMP_DIR/ScreenShareDialog.qml" \
        "$COMP_DIR/SystemDialog.qml" \
        "$COMP_DIR/ForceQuitDialog.qml" \
        "$COMP_DIR/AppChooserDialog.qml" \
        "$COMP_DIR/VolumeUnlockDialog.qml" >"$out" 2>&1 || true
    if grep -Eq '^Error|error:' "$out"; then
        cat "$out" >&2
        exit 1
    fi
fi

echo "dialogs: ok"
