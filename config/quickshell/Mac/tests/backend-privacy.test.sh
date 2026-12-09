#!/bin/sh
# Offscreen behaviour test for services/PrivacyService.qml.
#
# Copies the real service, ui/I18n.js, ui/Recording.js and the lang tables
# beside fake PipeWire/Settings/Notification/RecorderBridge/clock stubs, then
# runs qml6 offscreen. No PipeWire, Wayland, real recorder, notification daemon
# or Quickshell shell is started.
set -eu
root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
repo_root=$(CDPATH='' cd -- "$root/../../.." && pwd)
core_dir=${LERP_CORE_DIR:-$repo_root/../core}
core_qml="$core_dir/qml/LerpCore"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/lerp-backend-privacy.XXXXXX")
trap 'rm -rf "$tmp"' EXIT INT TERM
app="$tmp/app"
mkdir -p "$app/LerpTestServices/lib" "$app/ui"
cp -R "$root/tests/qml-stubs-backend-privacy/." "$app/"
# QtQuick is shadowed by a Timer-only module; QtQml is a dependency of the real
# QtQuick module. The production file is untouched.
awk '{ print } /^pragma Singleton$/ && !done { print "import QtQml"; done = 1 }' \
    "$core_qml/PrivacyService.qml" > "$app/LerpTestServices/PrivacyService.qml"
awk '{ print } /^pragma Singleton$/ && !done { print "import QtQml"; done = 1 }' \
    "$core_qml/Paths.qml" > "$app/LerpTestServices/Paths.qml"
printf 'singleton Paths 1.0 Paths.qml\n' >> "$app/LerpTestServices/qmldir"
cp "$core_qml/lib/I18n.js" "$core_qml/lib/Recording.js" "$app/LerpTestServices/lib/"
cp -R "$core_qml/lib/lang" "$app/LerpTestServices/lib/lang"
cp "$root/tests/backend-privacy-smoke.qml" "$app/"

qml=""
for c in qml6 /usr/lib/qt6/bin/qml6 qml /usr/lib/qt6/bin/qml; do
    if command -v "$c" >/dev/null 2>&1; then qml=$c; break; fi
done
[ -n "$qml" ] || { echo "backend-privacy: no Qt Quick runtime (skipped)"; exit 0; }
case "$(QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software "$qml" --version 2>&1 | head -1)" in
  *"6."*) ;;
  *) echo "backend-privacy: no Qt6 runtime (skipped)"; exit 0 ;;
esac

log="$app/backend-privacy.log"
if QT_ASSUME_STDERR_HAS_CONSOLE=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
     QML_IMPORT_PATH="$app:$core_dir/qml" timeout 60 "$qml" -I "$app" -I "$core_dir/qml" \
     "$app/backend-privacy-smoke.qml" >"$log" 2>&1; then
    if grep -Eq 'TypeError|ReferenceError|SyntaxError|is not defined|Unable to assign|Cannot assign' "$log"; then
        cat "$log"
        echo "backend-privacy: QML errors" >&2
        exit 1
    fi
    sed -n 's/^qml: \(backend-privacy:.*\)/  \1/p' "$log"
else
    cat "$log"
    echo "backend-privacy: FAILED" >&2
    exit 1
fi

echo "backend-privacy: ok"
