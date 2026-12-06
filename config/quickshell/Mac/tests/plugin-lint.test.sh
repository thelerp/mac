#!/bin/sh
# Plugin lint must accept the built-ins and reject a direct Quickshell import
# that the manifest did not declare a capability for.
set -eu
cd "$(dirname "$0")/.."

repo=$(CDPATH='' cd -- "../../.." 2>/dev/null && pwd || true)
lerp_dir=${repo:+$repo/../lerp}
if [ -n "${LERP_DIR:-}" ] && [ ! -d "$LERP_DIR/plugins/builtin" ] && [ ! -f "$LERP_DIR/shell.qml" ]; then
  lerp_dir=$LERP_DIR
fi
dev=${LERP_DEV:-}
if [ -z "$dev" ] && command -v lerp-dev >/dev/null 2>&1; then
  dev=$(command -v lerp-dev)
fi
if [ -z "$dev" ] && [ -n "$repo" ] && [ -x "$repo/build/tools/lerp-dev" ]; then
  dev=$repo/build/tools/lerp-dev
fi
if [ -z "$dev" ] && [ -n "$lerp_dir" ] && [ -x "$lerp_dir/build/tools/lerp-dev" ]; then
  dev=$lerp_dir/build/tools/lerp-dev
fi
if [ -z "$dev" ] || [ ! -x "$dev" ]; then
  echo "SKIP: plugin-lint: lerp-dev not found (set LERP_DEV or LERP_DIR)"
  exit 0
fi
export LERP_DEV="$dev"

tmp=$(mktemp -d "${TMPDIR:-/tmp}/lerp-plugin-lint.XXXXXX")
trap 'rm -rf "$tmp"' EXIT INT TERM

mkdir -p "$tmp/empty"

# 1. The shipped built-in plugins must lint clean.
if ! XDG_CONFIG_HOME="$tmp/empty" ./tools/plugin-lint >"$tmp/builtin.out" 2>&1; then
  echo "plugin-lint rejected the built-in plugins:" >&2
  cat "$tmp/builtin.out" >&2
  exit 1
fi

# 2. A user plugin that imports Quickshell.Io without a capability must fail.
bad="$tmp/bad-config/lerp/plugins/org.example.bad"
mkdir -p "$bad"
cat >"$bad/manifest.json" <<'JSON'
{
  "schemaVersion": 1,
  "apiVersion": 1,
  "id": "org.example.bad",
  "name": "Bad example",
  "version": "1.0.0",
  "kinds": ["bar-widget"],
  "entryPoints": { "barWidget": "Bad.qml" }
}
JSON
cat >"$bad/Bad.qml" <<'QML'
import QtQuick
import Quickshell.Io
Item {
    // import Quickshell.Hyprland
    Component.onCompleted: Quickshell.execDetached(["true"])
}
QML

if XDG_CONFIG_HOME="$tmp/bad-config" ./tools/plugin-lint >"$tmp/bad.out" 2>&1; then
  echo "plugin-lint accepted a forbidden Quickshell.Io import:" >&2
  cat "$tmp/bad.out" >&2
  exit 1
fi
if ! grep -q 'Bad.qml:2:.*add capability' "$tmp/bad.out"; then
  echo "plugin-lint did not report the forbidden import with a capability hint:" >&2
  cat "$tmp/bad.out" >&2
  exit 1
fi

# 3. The same import is accepted when the manifest declares the capability.
good="$tmp/good-config/lerp/plugins/org.example.good"
mkdir -p "$good"
cat >"$good/manifest.json" <<'JSON'
{
  "schemaVersion": 1,
  "apiVersion": 1,
  "id": "org.example.good",
  "name": "Exec example",
  "version": "1.0.0",
  "kinds": ["bar-widget"],
  "entryPoints": { "barWidget": "Bar.qml" },
  "capabilities": ["exec"]
}
JSON
cat >"$good/Bar.qml" <<'QML'
import QtQuick
import Quickshell.Io
Item { }
QML
if ! XDG_CONFIG_HOME="$tmp/good-config" ./tools/plugin-lint >"$tmp/good.out" 2>&1; then
  echo "plugin-lint rejected an import backed by the declared capability:" >&2
  cat "$tmp/good.out" >&2
  exit 1
fi

# 4. --json is valid JSON and reports the failure.
if XDG_CONFIG_HOME="$tmp/bad-config" ./tools/plugin-lint --json >"$tmp/bad.json" 2>&1; then
  echo "plugin-lint --json succeeded on a failing plugin" >&2
  exit 1
fi
jq -e '.ok == false and .summary.errors >= 1' "$tmp/bad.json" >/dev/null ||
    { echo "plugin-lint --json report changed" >&2; exit 1; }

# 5. A plugin IPC target that reuses a shell target is an error.
reserved="$tmp/ipc-reserved/lerp/plugins/org.example.reserved"
mkdir -p "$reserved"
cat >"$reserved/manifest.json" <<'JSON'
{
  "schemaVersion": 1,
  "apiVersion": 1,
  "id": "org.example.reserved",
  "name": "Reserved IPC",
  "version": "1.0.0",
  "kinds": ["ipc"],
  "entryPoints": { "ipc": "Ipc.qml" },
  "capabilities": ["ipc"]
}
JSON
cat >"$reserved/Ipc.qml" <<'QML'
import QtQuick
import Quickshell
import Quickshell.Io
QtObject {
    IpcHandler {
        target: "plugins"
        function ping(): string { return "pong" }
    }
}
QML
if XDG_CONFIG_HOME="$tmp/ipc-reserved" ./tools/plugin-lint >"$tmp/reserved.out" 2>&1; then
  echo "plugin-lint accepted a reserved IPC target:" >&2
  cat "$tmp/reserved.out" >&2
  exit 1
fi
if ! grep -q 'reserved by the shell' "$tmp/reserved.out"; then
  echo "plugin-lint did not report the reserved IPC target:" >&2
  cat "$tmp/reserved.out" >&2
  exit 1
fi

# 6. Two plugins that declare the same target collide.
for pid in org.example.one org.example.two; do
  dir="$tmp/ipc-collision/lerp/plugins/$pid"
  mkdir -p "$dir"
  cat >"$dir/manifest.json" <<JSON
{
  "schemaVersion": 1,
  "apiVersion": 1,
  "id": "$pid",
  "name": "IPC $pid",
  "version": "1.0.0",
  "kinds": ["ipc"],
  "entryPoints": { "ipc": "Ipc.qml" },
  "capabilities": ["ipc"]
}
JSON
  cat >"$dir/Ipc.qml" <<'QML'
import QtQuick
import Quickshell
import Quickshell.Io
QtObject {
    IpcHandler {
        target: "sharedipc"
        function ping(): string { return "pong" }
    }
}
QML
done
if XDG_CONFIG_HOME="$tmp/ipc-collision" ./tools/plugin-lint >"$tmp/collision.out" 2>&1; then
  echo "plugin-lint accepted a duplicate IPC target:" >&2
  cat "$tmp/collision.out" >&2
  exit 1
fi
if ! grep -q 'global namespace' "$tmp/collision.out"; then
  echo "plugin-lint did not explain the duplicate IPC target:" >&2
  cat "$tmp/collision.out" >&2
  exit 1
fi

# 7. A unique plugin-owned target still passes.
unique="$tmp/ipc-unique/lerp/plugins/org.example.unique"
mkdir -p "$unique"
cat >"$unique/manifest.json" <<'JSON'
{
  "schemaVersion": 1,
  "apiVersion": 1,
  "id": "org.example.unique",
  "name": "Unique IPC",
  "version": "1.0.0",
  "kinds": ["ipc"],
  "entryPoints": { "ipc": "Ipc.qml" },
  "capabilities": ["ipc"]
}
JSON
cat >"$unique/Ipc.qml" <<'QML'
import QtQuick
import Quickshell
import Quickshell.Io
QtObject {
    IpcHandler {
        target: "org.example.unique"
        function ping(): string { return "pong" }
    }
}
QML
if ! XDG_CONFIG_HOME="$tmp/ipc-unique" ./tools/plugin-lint >"$tmp/unique.out" 2>&1; then
  echo "plugin-lint rejected a unique IPC target:" >&2
  cat "$tmp/unique.out" >&2
  exit 1
fi

# A non-string entry point must be a lint error, not a traceback.
mkdir -p "$tmp/badep-config/lerp/plugins/org.example.badep"
cat >"$tmp/badep-config/lerp/plugins/org.example.badep/manifest.json" <<'JSON'
{"schemaVersion":1,"apiVersion":1,"id":"org.example.badep","name":"X","version":"1.0.0","kinds":["bar-widget"],"entryPoints":{"barWidget":5}}
JSON
if XDG_CONFIG_HOME="$tmp/badep-config" ./tools/plugin-lint >"$tmp/badep.out" 2>&1; then
  echo "plugin-lint accepted a non-string entry point" >&2; exit 1
fi
if grep -q Traceback "$tmp/badep.out"; then
  echo "plugin-lint crashed on a non-string entry point:" >&2; cat "$tmp/badep.out" >&2; exit 1
fi

# 8. GUI/render-loop safety errors (raw-window, sync-xhr, fast-timer, heavy-import, shell-internals).
unsafe="$tmp/unsafe-config/lerp/plugins/org.example.unsafe"
mkdir -p "$unsafe"
cat >"$unsafe/manifest.json" <<'JSON'
{
  "schemaVersion": 1,
  "apiVersion": 1,
  "id": "org.example.unsafe",
  "name": "Unsafe",
  "version": "1.0.0",
  "kinds": ["bar-widget"],
  "entryPoints": { "barWidget": "Unsafe.qml" }
}
JSON
cat >"$unsafe/Unsafe.qml" <<'QML'
import QtQuick
import QtMultimedia
import LerpSystem
Item {
    PanelWindow { }
    Timer { interval: 50; repeat: true }
    Component.onCompleted: {
        var xhr = new XMLHttpRequest();
        xhr.open("GET", "https://example.com", false);
        Qt.quit();
    }
}
QML
if XDG_CONFIG_HOME="$tmp/unsafe-config" ./tools/plugin-lint --json >"$tmp/unsafe.json" 2>&1; then
  echo "plugin-lint accepted an unsafe plugin:" >&2; cat "$tmp/unsafe.json" >&2; exit 1
fi
for code in raw-window sync-xhr fast-timer heavy-import shell-internals; do
  jq -e --arg c "$code" '.diagnostics | any(.code == $c and .severity == "error")' "$tmp/unsafe.json" >/dev/null || {
    echo "plugin-lint missed expected error code '$code':" >&2; cat "$tmp/unsafe.json" >&2; exit 1
  }
done

# 9. Performance warnings (heavy-canvas, heavy-effect) pass normally and fail under --strict.
warnp="$tmp/warn-config/lerp/plugins/org.example.warn"
mkdir -p "$warnp"
cat >"$warnp/manifest.json" <<'JSON'
{
  "schemaVersion": 1,
  "apiVersion": 1,
  "id": "org.example.warn",
  "name": "Warn",
  "version": "1.0.0",
  "kinds": ["bar-widget"],
  "entryPoints": { "barWidget": "Warn.qml" }
}
JSON
cat >"$warnp/Warn.qml" <<'QML'
import QtQuick
Item {
    Canvas { }
    Repeater {
        model: 4
        Item { layer.enabled: true }
    }
}
QML
if ! XDG_CONFIG_HOME="$tmp/warn-config" ./tools/plugin-lint --json >"$tmp/warn.json" 2>&1; then
  echo "plugin-lint failed on warning-only plugin without --strict:" >&2; cat "$tmp/warn.json" >&2; exit 1
fi
jq -e '.ok == true and .summary.warnings >= 2' "$tmp/warn.json" >/dev/null || {
  echo "plugin-lint did not report expected warnings:" >&2; cat "$tmp/warn.json" >&2; exit 1
}
if XDG_CONFIG_HOME="$tmp/warn-config" ./tools/plugin-lint --strict --json >"$tmp/warn-strict.json" 2>&1; then
  echo "plugin-lint --strict accepted warnings:" >&2; cat "$tmp/warn-strict.json" >&2; exit 1
fi
jq -e '.ok == false and .summary.errors >= 2' "$tmp/warn-strict.json" >/dev/null || {
  echo "plugin-lint --strict did not promote warnings to errors:" >&2; cat "$tmp/warn-strict.json" >&2; exit 1
}

echo "plugin-lint: ok"
