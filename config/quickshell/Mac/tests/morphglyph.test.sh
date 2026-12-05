#!/bin/sh
# Target: config/quickshell/Lerp/tests/morphglyph.test.sh. Instantiates LerpLock/MorphGlyph.qml offscreen, flips kind, and
# fails on any "undefined"/"Unable to assign" warning. Optional $1 = LerpLock dir (default: repo copy).
set -u
here=$(cd "$(dirname "$0")" && pwd)
dir=${1:-$here/../../LerpLock}
dir=$(cd "$dir" && pwd)
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
mkdir -p "$work/app"
ln -s "$dir/../LerpSurfaceKit" "$work/LerpSurfaceKit"
cp "$dir/MorphGlyph.qml" "$work/app/"
cat > "$work/app/t.qml" <<Q
import QtQuick
Window {
    visible: true; width: 100; height: 100
    MorphGlyph { id: g; width: 40; height: 40; kind: "play"; duration: 120 }
    property int n: 0
    Timer { interval: 150; running: true; repeat: true; onTriggered: { n++; g.kind = ["pause", "next", "prev", "play"][n % 4]; if (n >= 6) Qt.quit(); } }
}
Q
out=$(cd "$work/app" && env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY QML_IMPORT_PATH="$work" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_FORCE_STDERR_LOGGING=1 timeout 30 qml6 -I "$work" t.qml 2>&1); rc=$?
echo "$out" | grep -qiE 'undefined|unable to assign|error' && { echo "FAIL: MorphGlyph warnings:"; echo "$out"; exit 1; }
[ $rc -eq 0 ] || { echo "FAIL: qml6 exit $rc"; echo "$out"; exit 1; }
echo "morphglyph ok"
