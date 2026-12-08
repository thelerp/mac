#!/bin/sh
# Offscreen behaviour smoke for the standalone Settings BarFacade audio and
# network surface. Reuses the fake PipeWire module and the fake Networking,
# clock and Process module; adds an inert Bluetooth singleton. No shell, IPC
# socket, NetworkManager, PipeWire or Wayland.
set -eu
root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
repo_root=$(CDPATH='' cd -- "$root/../../.." && pwd)
core_dir=${LERP_CORE_DIR:-$repo_root/../core}
core_qml="$core_dir/qml/LerpCore"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/lerp-backend-bar-facade.XXXXXX")
trap 'rm -rf "$tmp"' EXIT INT TERM
app="$tmp/app"
mkdir -p "$app"
cp -R "$root/tests/qml-stubs-backend-audio/Quickshell" "$app/"
cp -R "$root/tests/qml-stubs-backend-network/Quickshell/." "$app/Quickshell/"
cp -R "$root/tests/qml-stubs-backend-network/LerpSystem" "$app/"
cp -R "$root/tests/qml-stubs-backend-bluetooth/Quickshell/Bluetooth" "$app/Quickshell/"
mkdir -p "$app/LerpCore"
cp "$core_qml/AudioService.qml" "$core_qml/NetworkService.qml" "$core_qml/BluetoothService.qml" "$app/LerpCore/"
cat > "$app/LerpCore/AppHelpers.qml" <<'EOF'
pragma Singleton
import QtQuick
QtObject {
    function sh(cmd) {}
}
EOF
cat > "$app/LerpCore/qmldir" <<'EOF'
module LerpCore
singleton AppHelpers 1.0 AppHelpers.qml
singleton AudioService 1.0 AudioService.qml
singleton NetworkService 1.0 NetworkService.qml
singleton BluetoothService 1.0 BluetoothService.qml
EOF
cp "$root/../LerpSettings/BarFacade.qml" "$app/"
mkdir -p "$app/settings"
cp "$root/../LerpSettings/settings/PageHelpers.js" "$app/settings/"
cp "$root/tests/backend-bar-facade-smoke.qml" "$app/"

qml=""
for c in qml6 /usr/lib/qt6/bin/qml6 qml /usr/lib/qt6/bin/qml; do
    if command -v "$c" >/dev/null 2>&1; then qml=$c; break; fi
done
[ -n "$qml" ] || { echo "backend-bar-facade: no Qt Quick runtime (skipped)"; exit 0; }
case "$(QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software "$qml" --version 2>&1 | head -1)" in
  *"6."*) ;;
  *) echo "backend-bar-facade: no Qt6 runtime (skipped)"; exit 0 ;;
esac

log="$app/backend-bar-facade.log"
if QT_ASSUME_STDERR_HAS_CONSOLE=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
     QML_IMPORT_PATH="$app" timeout 30 "$qml" -I "$app" \
     "$app/backend-bar-facade-smoke.qml" >"$log" 2>&1; then
    sed -n 's/^qml: \(backend-bar-facade:.*\)/  \1/p' "$log"
    echo "backend-bar-facade: ok"
else
    cat "$log"
    echo "backend-bar-facade: FAILED" >&2
    exit 1
fi
