#!/bin/sh
# Offscreen Qt Quick runtime smoke. No Wayland, no Quickshell shell.
#
# Two passes:
#   1. UI controls, with no Quickshell at all.
#   2. Every Settings route from the registry, with a stub ctx/route and the
#      minimal Quickshell stubs in tests/qml-stubs/. The second pass proves the
#      real page QML compiles and instantiates; it is not a Wayland or
#      Quickshell-API test.
set -eu
root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
repo_root=$(CDPATH='' cd -- "$root/../../.." && pwd)
core_dir=${LERP_CORE_DIR:-$repo_root/../core}
core_qml="$core_dir/qml/LerpCore"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/lerp-qml-runtime.XXXXXX")
trap 'rm -rf "$tmp"' EXIT INT TERM
ln -s "$root/ui" "$tmp/UI"
stubs="$root/tests/qml-stubs"

qml=""
for c in qml6 /usr/lib/qt6/bin/qml6 qml /usr/lib/qt6/bin/qml; do
    if command -v "$c" >/dev/null 2>&1; then qml=$c; break; fi
done
[ -n "$qml" ] || { echo "qml-runtime: no Qt Quick runtime (skipped)"; exit 0; }
case "$(QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software "$qml" --version 2>&1 | head -1)" in
  *"6."*) ;;
  *) echo "qml-runtime: no Qt6 runtime (skipped)"; exit 0 ;;
esac

# ── UI controls, no Quickshell ──────────────────────────────────────────
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QML_IMPORT_PATH="$tmp" \
  timeout 15 "$qml" -I "$tmp" "$root/tests/ui-smoke.qml"
echo "qml-runtime: UI ok"

# ── Settings pages, stub ctx and stub Quickshell modules ───────────────────
log="$tmp/settings-pages.log"
# The runner, not the fixture, owns the coverage floor: a fixture with an empty
# or shortened route queue must not report success.
expected=$(node -e '
const fs = require("fs"), vm = require("vm");
const src = fs.readFileSync(process.argv[1], "utf8").replace(/^\.pragma library\s*/, "");
const box = {}; vm.createContext(box); vm.runInContext(src, box);
process.stdout.write(String(box.routes.length));
' "$root/../LerpSettings/settings/SettingsRegistry.js")
case "$expected" in
  ''|*[!0-9]*) echo "qml-runtime: cannot read the Settings route count" >&2; exit 1 ;;
esac
if [ "$expected" -lt 30 ]; then
    echo "qml-runtime: Settings registry has only $expected routes" >&2
    exit 1
fi
# Minimal LerpCore stub for settings pages (Paths + real I18n) so they do not
# pull in shell-only services like Quickshell.Bluetooth.
mkdir -p "$tmp/pages-stubs/LerpCore"
cp "$core_qml/Paths.qml" "$tmp/pages-stubs/LerpCore/Paths.qml"
ln -s "$core_qml/Paths" "$tmp/pages-stubs/LerpCore/Paths"
ln -s "$core_qml/I18n" "$tmp/pages-stubs/LerpCore/I18n"
ln -s "$core_qml/lib" "$tmp/pages-stubs/LerpCore/lib"
cat > "$tmp/pages-stubs/LerpCore/BatteryService.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    readonly property bool present: false
    readonly property bool hasBattery: false
    readonly property real percentage: 0
    readonly property int percent: 0
    readonly property bool charging: false
    readonly property int state: 0
    readonly property real timeToEmpty: 0
    readonly property real timeToFull: 0
    readonly property real changeRate: 0
    readonly property real energy: 0
    readonly property real energyCapacity: 0
}
EOF2
cat > "$tmp/pages-stubs/LerpCore/qmldir" <<'EOF2'
module LerpCore
singleton Paths 1.0 Paths.qml
singleton BatteryService 1.0 BatteryService.qml
EOF2
mkdir -p "$tmp/pages-stubs/LerpFiles"
cat > "$tmp/pages-stubs/LerpFiles/PathInfo.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    function stat(p) { return ({ size: 0, birth: 0, mod: 0, perms: "", owner: "", extra: "", link: "", ready: false }); }
    function listStack(d, limit) { return []; }
    function scanDesktopEntries(dirs, opts) { return []; }
    function writeSolidColorPng(hex) { return ""; }
    function recentFiles(limit, xbelPath) { return []; }
    function sampleImageTone(imagePath, yFraction, heightFraction) { return ({ valid: false, luma: 0, value: 0, spread: 0, tone: 0 }); }
    function ensureDir(path, mode) { return true; }
}
EOF2
cat > "$tmp/pages-stubs/LerpFiles/AtomicFile.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    function write(p, t) { return true; }
}
EOF2
cat > "$tmp/pages-stubs/LerpFiles/qmldir" <<'EOF2'
module LerpFiles
singleton PathInfo 1.0 PathInfo.qml
singleton AtomicFile 1.0 AtomicFile.qml
EOF2
mkdir -p "$tmp/pages-stubs/LerpSystem"
cat > "$tmp/pages-stubs/LerpSystem/GSettingsBridge.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    readonly property bool available: false
    signal keyChanged(string schema, string key, var value)
    function hasSchema(schema) { return false; }
    function hasKey(schema, key) { return false; }
    function get(schema, key, fallback) { return fallback; }
    function set(schema, key, value) { return false; }
    function a11yStatus() { return ({ gsettings: "0" }); }
    function setOskEnabled(on) { return false; }
    function watchSchema(schema) {}
}
EOF2
cat > "$tmp/pages-stubs/LerpSystem/SystemInfo.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    signal aboutInfoReady(var info)
    signal soundInfoReady(var info)
    signal audioA11yStatusReady(var status)
    signal xkbLayoutsReady(var layouts)
    function aboutInfo() { return ({ model: "", sub: "", kind: "", hostname: "", serial: "", cpu: "", cpusub: "", gpu: "", mem: "", disk: "", diskused: "", disksub: "", kernel: "", hyprland: "", quickshell: "", osname: "", osver: "", pretty: "", logo: "", osid: "", home: "", uptimeSeconds: 0 }); }
    function refreshAboutInfo() {}
    function soundInfo() { return ({ player: "none", pulseAvailable: false, pactl: "0", balance: 0, sounds: [] }); }
    function refreshSoundInfo() {}
    function setSinkBalance(b) { return false; }
    function setChannelVolumes(l, r) { return false; }
    function audioA11yStatus() { return ({ audio: "0", audioAvailable: false, mono: "0", monoActive: false, default_sink: "" }); }
    function refreshAudioA11yStatus() {}
    function setMonoAudio(on) { return false; }
    function setDefaultAudioNode(nodeName, isSource) { return false; }
    function xkbLayouts() { return [{ code: "us", name: "English (US)" }]; }
    function refreshXkbLayouts() {}
    function cancelPending() {}
}
EOF2
cat > "$tmp/pages-stubs/LerpSystem/HyprlandRequest.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    signal finished(int requestId, string reply, bool ok)
    function request(path, payload) { return ""; }
    function requestAsync(path, payload) { return 1; }
    function cancel(id) {}
}
EOF2
cat > "$tmp/pages-stubs/LerpSystem/UDisks2Bridge.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    readonly property bool available: false
    readonly property var volumesModel: []
    signal volumesChanged()
    signal volumesReady(var volumes)
    signal mounted(string objectPath, string mountPoint)
    signal unlocked(string objectPath, string cleartextPath)
    signal operationFinished(string op, string target, bool ok, string error)
    signal diskSummaryReady(var summary)
    signal breakdownReady(var data)
    function volumes() { return []; }
    function refreshVolumes() {}
    function cancelPending() {}
    function mount(objectPath, options) {}
    function unmount(objectPath, force) {}
    function unlock(objectPath, passphrase) {}
    function lock(objectPath) {}
    function eject(drivePath) {}
    function powerOff(drivePath) {}
    function diskSummary() { return ({ total: 0, used: 0, avail: 0, fs: "", mount: "/", dev: "", categories: [], volumes: [] }); }
    function refreshDiskSummary() {}
    function refreshBreakdown() {}
}
EOF2
cat > "$tmp/pages-stubs/LerpSystem/ClipboardBridge.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    readonly property bool available: false
    readonly property bool active: false
    readonly property int count: 0
    readonly property var entriesModel: []
    signal entriesChanged()
    signal entryAdded(int id)
    function start(cacheDir) {}
    function stop() {}
    function setMaxEntries(limit) {}
    function entries() { return []; }
    function copyText(text) { return false; }
    function copyEntry(id) { return false; }
    function materializeText(id) { return ""; }
    function removeEntry(id) { return false; }
    function wipe() {}
    function emojiFontInfo() { return ({ family: "", color: false }); }
    function loadEmojiData(path) { return []; }
}
EOF2
cat > "$tmp/pages-stubs/LerpSystem/ImeBridge.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    readonly property bool available: false
    readonly property string currentIm: ""
    function start() {}
    function refresh() {}
    function toggle() {}
    function setCurrentIm(im) {}
}
EOF2
cat > "$tmp/pages-stubs/LerpSystem/ProcessInfo.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    function rssKiB(pids) { return ({}); }
    function terminatePid(pid, force) { return false; }
}
EOF2
cat > "$tmp/pages-stubs/LerpSystem/NetworkHelpers.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    signal rfkillChanged()
    function ipv4Address(iface) { return ""; }
    function ipv4Addresses() { return ({}); }
    function rfkillBlocked(type) { return false; }
    function setRfkill(type, blocked) { return false; }
}
EOF2
cat > "$tmp/pages-stubs/LerpSystem/Brightness.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    readonly property bool available: false
    readonly property string device: ""
    readonly property int percent: 0
    readonly property real value: 0
    signal changed()
    signal setBrightnessFailed(int percent, string error)
    signal kbdBacklightChanged()
    signal kbdBacklightFailed(int percent, string error)
    function refresh() {}
    function setBrightness(percent) {}
    function kbdBacklightStatus() { return ({ available: false, device: "", percent: 0 }); }
    function setKbdBacklight(percent) {}
}
EOF2
cat > "$tmp/pages-stubs/LerpSystem/RecorderBridge.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    readonly property bool running: false
    signal recordingFinished(bool ok, string message)
    function hasCapSysAdmin(binaryPath) { return false; }
    function probeBestEncoder(forceSoftware) { return ({ encoder: "", vaapiDevice: "", codecName: "" }); }
    function cleanupOrphans() { return 0; }
    function stopRecording() { return false; }
    function startRecording(targetPath, outputs, audio, allOutputs) { return false; }
    function sendNotification(title, body) {}
}
EOF2
cat > "$tmp/pages-stubs/LerpSystem/qmldir" <<'EOF2'
module LerpSystem
singleton GSettingsBridge 1.0 GSettingsBridge.qml
singleton SystemInfo 1.0 SystemInfo.qml
singleton HyprlandRequest 1.0 HyprlandRequest.qml
singleton UDisks2Bridge 1.0 UDisks2Bridge.qml
singleton ClipboardBridge 1.0 ClipboardBridge.qml
singleton ImeBridge 1.0 ImeBridge.qml
singleton ProcessInfo 1.0 ProcessInfo.qml
singleton NetworkHelpers 1.0 NetworkHelpers.qml
singleton Brightness 1.0 Brightness.qml
singleton RecorderBridge 1.0 RecorderBridge.qml
EOF2
mkdir -p "$tmp/pages-stubs/LerpSettingsBackend"
cat > "$tmp/pages-stubs/LerpSettingsBackend/SystemdBridge.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    signal timedateChanged()
    signal timedateReady(var info)
    signal timezonesReady(var timezones)
    signal hostnameChanged()
    signal hostnameReady(var info)
    signal localeChanged()
    signal localeReady(var info)
    signal sharingReady(var info)
    signal unitStatusReady(string unit, var status)
    signal unitChanged(string unit)
    signal operationFinished(string op, bool ok, string error)
    function subscribe() {}
    function timedateStatus() { return ({ available: false, timezone: "UTC", ntp: false, ntpSynchronized: false, canNtp: false }); }
    function refreshTimedate() {}
    function listTimezones() { return ["UTC"]; }
    function refreshTimezones() {}
    function setTimezone(tz) {}
    function setNtp(on) {}
    function hostnameInfo() { return ({ available: false, hostname: "", staticHostname: "", prettyHostname: "", chassis: "", iconName: "" }); }
    function refreshHostname() {}
    function setHostname(st, pr) {}
    function localeStatus() { return ({ available: false, lang: "C", localeList: [], vconsoleKeymap: "", x11Layout: "", source: "env" }); }
    function refreshLocale() {}
    function setLocale(lang) {}
    function unitStatus(u) { return ({ exists: false, installed: false, enabled: false, active: false, activeState: "", subState: "", unitFileState: "", loadState: "" }); }
    function refreshUnitStatus(u) {}
    function setUnitEnabled(u, on, now) {}
    function sharingInfo() { return ({ systemdOk: false, hostname: "", staticHostname: "", pretty: "", prettyHostname: "", user: "", ip: "", localIps: [], sshInstalled: false, sshActive: false, sshEnabled: false, sshUnit: "", rdpInstalled: false, rdpActive: false, rdpEnabled: false, rdpUnit: "", smbInstalled: false, smbActive: false, smbEnabled: false, smbUnit: "", mdnsInstalled: false, mdnsActive: false, mdnsEnabled: false, mdnsUnit: "" }); }
    function refreshSharing() {}
    function cancelPending() {}
}
EOF2
cat > "$tmp/pages-stubs/LerpSettingsBackend/AccountsBridge.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    readonly property var usersModel: []
    signal usersChanged()
    signal usersReady(var info)
    signal operationFinished(string op, bool ok, string error)
    function subscribe() {}
    function usersInfo() { return ({ accountsServiceAvailable: false, self: "", selfUid: 0, selfEuid: 0, autoLoginUser: "", autoLoginSrc: "", users: [] }); }
    function refreshUsers() {}
    function cancelPending() {}
    function createUser(u, f, a) {}
    function deleteUser(uid, rm) {}
    function setRealName(uid, f) {}
    function setAccountType(uid, a) {}
    function setIconFile(uid, p) {}
}
EOF2
cat > "$tmp/pages-stubs/LerpSettingsBackend/NetworkBridge.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    readonly property bool available: false
    readonly property var wifiModel: []
    readonly property var servicesModel: []
    readonly property var vpnModel: []
    signal networkChanged()
    signal wifiAccessPointsChanged()
    signal wifiStateReady(var state)
    signal wifiAdvancedReady(var info)
    signal wifiDetailsReady(string ssid, var info)
    signal servicesReady(var services)
    signal vpnListReady(var vpns)
    signal vpnDetailsReady(string nameOrUuid, var info)
    signal wifiAccessPointsReady(var aps)
    signal btInfoReady(string mac, var info)
    signal bluetoothChanged()
    signal operationFinished(string op, bool ok, string error)
    function wifiState() { return ({ available: false, enabled: false, hardwareEnabled: false, device: "", active: false, ssid: "" }); }
    function refreshWifiState() {}
    function wifiAdvanced() { return ({ available: false, hostname: "", device: "", mac: "", permMac: "", autoconnect: false, known: [] }); }
    function refreshWifiAdvanced() {}
    function wifiDetails(ssid) { return ({ available: false, found: false }); }
    function refreshWifiDetails(ssid) {}
    function wifiAccessPoints() { return []; }
    function refreshWifiAccessPoints() {}
    function services() { return []; }
    function refreshServices() {}
    function vpnList() { return []; }
    function refreshVpnList() {}
    function vpnDetails(n) { return ({ available: false, found: false }); }
    function refreshVpnDetails(n) {}
    function cancelPending() {}
    function btInfo(mac) { return ({ available: false, found: false }); }
    function refreshBtInfo(mac) {}
    function setWifiEnabled(on) {}
    function requestWifiScan() {}
    function connectWifi(ssid, password) {}
    function setWifiDeviceAutoconnect(on) {}
    function setHotspotAutoconnect(on) {}
    function activateConnection(id, up) {}
    function deleteConnection(id) {}
    function setConnectionAutoconnect(id, on) {}
    function setConnectionPriority(id, p) {}
    function setServiceOrder(list) {}
    function addService(t, n, i) {}
    function renewWifiLease(s) {}
    function applyWifiDetails(id, changes) {}
    function btSetTrusted(mac, on) {}
}
EOF2
cat > "$tmp/pages-stubs/LerpSettingsBackend/SecurityBridge.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    signal privacyChanged()
    signal privacyReady(var info)
    signal fingerprintChanged()
    signal fingerprintReady(var info)
    signal firewallChanged()
    signal firewallReady(var info)
    signal operationFinished(string op, bool ok, string error)
    function subscribe() {}
    function privacyInfo() { return ({ portalAvailable: false, permissions: [], luks: false, luksDevs: "", fwBackend: "none", fwActive: false, sbState: "unknown" }); }
    function refreshPrivacy() {}
    function revokePortalPermission(table, permId, appId) {}
    function fingerprintInfo() { return ({ passwdStatus: "set", pamEnabled: false, installed: false, hasReader: false, reader: "", fingers: [] }); }
    function refreshFingerprint() {}
    function deleteFingerprints(user) {}
    function firewallStatus() { return ({ backend: "none", active: false, blockAll: true, stealth: false, logging: false, loggingLevel: "off", zone: "" }); }
    function refreshFirewall() {}
    function setFirewallEnabled(backend, enabled) {}
    function setFirewallOptions(backend, blockAll, stealth, logging) {}
    function cancelPending() {}
}
EOF2
cat > "$tmp/pages-stubs/LerpSettingsBackend/PowerBridge.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    signal batteryChanged()
    signal batteryReady(var info)
    signal powerProfileChanged()
    signal powerProfileReady(var info)
    signal operationFinished(string op, bool ok, string error)
    function subscribe() {}
    function batteryInfo() { return ({ present: false, ac: false, name: "", device: "", percent: 0, status: "", technology: "", cycles: "", health: -1, limit: -1, limitPath: "", chargeThresholdSupported: false, chargeThresholdEnabled: false, chargeStartThreshold: -1, chargeEndThreshold: -1, history: [] }); }
    function refreshBattery() {}
    function powerProfileStatus() { return ({ available: false, activeProfile: "", profiles: [], error: "" }); }
    function refreshPowerProfile() {}
    function setPowerProfile(profile) {}
    function setChargeThreshold(limit) {}
    function cancelPending() {}
}
EOF2
cat > "$tmp/pages-stubs/LerpSettingsBackend/PrintersBridge.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    property var scanners: []
    property bool scanning: false
    readonly property var queuesModel: []
    signal printersChanged()
    signal statusReady(var info)
    signal jobsReady(string queueName, var jobs)
    signal operationFinished(string op, bool ok, string error)
    function status() { return ({ cupsAvailable: false, cupsError: "", defaultPrinter: "", paperSize: "A4", totalJobs: 0, queues: [] }); }
    function refreshStatus() {}
    function jobs(queueName) { return []; }
    function refreshJobs(queueName) {}
    function detectPaperSize() { return "A4"; }
    function refreshScanners() {}
    function cancelPending() {}
    function setPaperSize(size) {}
    function setDefaultPrinter(queueName) {}
    function setPrinterPaused(queueName, paused) {}
    function cancelAllJobs(queueName) {}
}
EOF2
cat > "$tmp/pages-stubs/LerpSettingsBackend/A11yBridge.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    signal hyprStatusReady(var status)
    signal shortcutStatusReady(var status)
    signal speechStatusReady(var status)
    signal speakFinished(bool ok, string error)
    function hyprStatus() { return ({ hypr: false, zoom: 1.0, zoomRigid: false, shader: "", borderSize: 1, zoomKbd: false, zoomScroll: false, zoomMod: "CTRL", invert: false, invertMode: "smart", showBorders: false, cursorSize: 24, cursorTheme: "Adwaita" }); }
    function refreshHyprStatus() {}
    function setZoom(factor) { return false; }
    function setZoomRigid(rigid) { return false; }
    function setZoomBinds(kbd, scroll, mod, helperPath) { return false; }
    function setShader(mode, assetsDir) { return false; }
    function setBorders(on) { return false; }
    function setCursorSize(size) { return false; }
    function shortcutStatus() { return ({ items: [], speak: false }); }
    function refreshShortcutStatus() {}
    function setShortcutItems(items) { return false; }
    function setShortcutSpeak(speak) { return false; }
    function speechStatus() { return ({ hasOrca: false, orcaRunning: false, screenReader: false, hasSpd: false, hasEspeak: false, engine: "", voices: ["default"], speakSelection: false, rate: 175, voice: "default" }); }
    function refreshSpeechStatus() {}
    function saveSpeech(key, value) { return false; }
    function setOrca(enabled) { return false; }
    function speak(mode) {}
    function cancelPending() {}
}
EOF2
cat > "$tmp/pages-stubs/LerpSettingsBackend/UpdatesBridge.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    signal checkFinished(var result)
    signal desktopCheckFinished(var result)
    function osAndKernel() { return ({ os: "Linux", kernel: "" }); }
    function systemdAutoTimer() { return ({ systemdOk: false, autoUnit: "", autoEnabled: false }); }
    function alpmUpdates() { return ({ available: false, pkgMgr: "none", count: 0, items: [] }); }
    function flatpakUpdates() { return ({ available: false, count: 0, items: [] }); }
    function lerpStatus() { return ({ lerpVersion: "", lerpAvailable: false, lerpMode: "none", lerpInstallMode: "none", lerpChannel: "", lerpCanSwitchChannel: false, lerpUpdateCommand: "", lerpStatus: "", lerpBehind: false }); }
    function checkAll(syncPacman) {}
    function checkDesktop() {}
}
EOF2
cat > "$tmp/pages-stubs/LerpSettingsBackend/ShortcutsBridge.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    signal listReady(var shortcuts)
    signal shortcutsChanged()
    signal errorOccurred(string message)
    function list() { return []; }
    function refreshList() {}
    function setShortcut(id, chord, enabled) { return []; }
    function addCustom(title, chord, command) { return []; }
    function removeCustom(id) { return []; }
    function restoreDefaults() { return []; }
    function cancelPending() {}
}
EOF2
cat > "$tmp/pages-stubs/LerpSettingsBackend/qmldir" <<'EOF2'
module LerpSettingsBackend
singleton SystemdBridge 1.0 SystemdBridge.qml
singleton AccountsBridge 1.0 AccountsBridge.qml
singleton NetworkBridge 1.0 NetworkBridge.qml
singleton SecurityBridge 1.0 SecurityBridge.qml
singleton PowerBridge 1.0 PowerBridge.qml
singleton PrintersBridge 1.0 PrintersBridge.qml
singleton A11yBridge 1.0 A11yBridge.qml
singleton UpdatesBridge 1.0 UpdatesBridge.qml
singleton ShortcutsBridge 1.0 ShortcutsBridge.qml
EOF2
if QT_ASSUME_STDERR_HAS_CONSOLE=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
     QML_IMPORT_PATH="$tmp:$tmp/pages-stubs:$stubs" \
     timeout 60 "$qml" -I "$tmp" -I "$tmp/pages-stubs" -I "$stubs" \
     "$root/tests/settings-pages-smoke.qml" >"$log" 2>&1; then
    loaded=$(grep '^qml: PAGE OK ' "$log" | sed 's/^qml: PAGE OK \([^ ]*\).*/\1/' | sort -u | wc -l | tr -d ' ')
    sed -n 's/^qml: PAGE OK \([^ ]*\).*/  - \1/p' "$log"
    sed -n 's/^qml: \(settings-pages:.*\)/\1/p' "$log"
    if [ "$loaded" -ne "$expected" ] || ! grep -q "^qml: settings-pages: $expected pages loaded$" "$log"; then
        cat "$log"
        echo "qml-runtime: settings pages FAILED ($loaded of $expected routes loaded)" >&2
        exit 1
    fi
    echo "qml-runtime: settings pages ok"
else
    cat "$log"
    echo "qml-runtime: settings pages FAILED" >&2
    exit 1
fi

# ── DockFacade display bridge, with a fake `live displays` query ───────────
# A recording Quickshell stub and a Process that answers only the displays
# command. No shell process, no compositor, no real IPC client.
stubsLive="$root/tests/qml-stubs-live"
log="$tmp/dock-live.log"
if QT_ASSUME_STDERR_HAS_CONSOLE=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
     QML_IMPORT_PATH="$stubsLive:$core_dir/qml" \
     timeout 30 "$qml" -I "$stubsLive" -I "$core_dir/qml" \
     "$root/tests/dock-live-smoke.qml" >"$log" 2>&1; then
    sed -n 's/^qml: \(dock-live:.*\)/  \1/p' "$log"
    echo "qml-runtime: dock live bridge ok"
else
    cat "$log"
    echo "qml-runtime: dock live bridge FAILED" >&2
    exit 1
fi

# ShellState lives beside a qmldir with process-wide singletons. Copy only its
# own dependency for this smoke, so the offscreen test does not load the shell.
mkdir -p "$tmp/shell-state/services" "$tmp/shell-state/tests"
cp "$core_qml/ShellState.qml" "$tmp/shell-state/services/"
cp "$root/tests/shell-state-smoke.qml" "$tmp/shell-state/tests/"
# ShellState reads PrivacyService.recording / privacy directly; give the copy an
# inert singleton so that binding resolves without loading the real service.
cat > "$tmp/shell-state/services/PrivacyService.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    property bool recording: false
    property var privacy: ({ share: [] })
}
EOF2
cat > "$tmp/shell-state/services/GamingService.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject { property bool gaming: false }
EOF2
cat > "$tmp/shell-state/services/WallpaperService.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    property string glassVideo: ""
    signal wallpaperApplied()
}
EOF2
cp "$core_qml/Surfaces.qml" "$tmp/shell-state/services/"
cat > "$tmp/shell-state/services/qmldir" <<'EOF2'
singleton PrivacyService 1.0 PrivacyService.qml
singleton GamingService 1.0 GamingService.qml
singleton WallpaperService 1.0 WallpaperService.qml
singleton Surfaces 1.0 Surfaces.qml
EOF2
log="$tmp/shell-state.log"
if QT_ASSUME_STDERR_HAS_CONSOLE=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
     QML_IMPORT_PATH="$stubs:$core_dir/qml" timeout 10 "$qml" -I "$stubs" -I "$core_dir/qml" \
     "$tmp/shell-state/tests/shell-state-smoke.qml" >"$log" 2>&1; then
    sed -n 's/^qml: \(shell-state:.*\)/\1/p' "$log"
else
    cat "$log"
    echo "qml-runtime: shell state FAILED" >&2
    exit 1
fi

# Exercise the IPC adapters against fake surfaces and stubbed services; no socket is opened.
cat > "$tmp/shell-state/services/BrightnessService.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    property bool brightKnown: true
    property string brightMode: "bl"
    property real brightness: 0.6
    property var calls: []
    function setBrightness(value) { calls.push(["brightness", value]); brightness = value; }
}
EOF2
cat > "$tmp/shell-state/services/NotificationService.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    property var calls: []
    function clearAnimated() { calls.push(["clear"]); }
}
EOF2
cat > "$tmp/shell-state/services/NetworkService.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    property bool wifiOn: false
    property string wifiSsid: ""
    property bool scanning: false
    property var wifiNets: []
    function scanWifi() {}
    function toggleWifi() {}
    function connectWifi(ssid, pw) {}
}
EOF2
cat > "$tmp/shell-state/services/MenuService.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject { function wifiJoin(ssid) {} }
EOF2
cat > "$tmp/shell-state/services/BluetoothService.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    property bool on: false
    property bool scanning: false
    property string busy: ""
    property string busyAction: ""
    property string error: ""
    property var devices: []
    function toggle() {}
    function scan() {}
    function refresh() {}
    function connectDevice(mac, connected) {}
    function forget(mac) {}
}
EOF2
cat > "$tmp/shell-state/services/DisplayService.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    property var monList: []
    property string monitorPrimary: ""
    property string pendingOut: ""
    property int revertLeft: 0
    function tryMode(out, mode) {}
    function tryPosition(out, pos) {}
    function tryScale(out, scale) {}
    function setScale(out, scale) {}
    function keepMode() {}
    function revertMode() {}
    function setPrimary(name) {}
    function refresh() {}
}
EOF2
cat >> "$tmp/shell-state/services/qmldir" <<'EOF2'
singleton BrightnessService 1.0 BrightnessService.qml
singleton NotificationService 1.0 NotificationService.qml
singleton NetworkService 1.0 NetworkService.qml
singleton MenuService 1.0 MenuService.qml
singleton BluetoothService 1.0 BluetoothService.qml
singleton DisplayService 1.0 DisplayService.qml
EOF2
cp "$core_qml/SurfaceIpc.qml" "$tmp/shell-state/services/"
cp "$core_qml/LiveStateIpc.qml" "$tmp/shell-state/services/"
cp "$root/tests/surface-ipc-smoke.qml" "$tmp/shell-state/tests/"
log="$tmp/surface-ipc.log"
if QT_ASSUME_STDERR_HAS_CONSOLE=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
     QML_IMPORT_PATH="$stubs:$core_dir/qml" timeout 10 "$qml" -I "$stubs" -I "$core_dir/qml" \
     "$tmp/shell-state/tests/surface-ipc-smoke.qml" >"$log" 2>&1; then
    sed -n 's/^qml: \(surface-ipc:.*\)/\1/p' "$log"
else
    cat "$log"
    echo "qml-runtime: surface IPC FAILED" >&2
    exit 1
fi

# Run the settings IPC adapter against an inert Settings singleton and a Dock
# double. No store, no settings file and no shell process is involved.
mkdir -p "$tmp/settings-ipc/services" "$tmp/settings-ipc/tests"
cp "$core_qml/SettingsIpc.qml" "$tmp/settings-ipc/services/"
cp "$root/tests/settings-ipc-smoke.qml" "$tmp/settings-ipc/tests/"
cat > "$tmp/settings-ipc/services/Settings.qml" <<'EOF2'
pragma Singleton
import QtQuick

// Fake settings facade for the SettingsIpc offscreen smoke. It records every
// write, returns controllable booleans and never touches a file.
QtObject {
    property var calls: []
    // Live sections as the shell facade would expose them.
    property var live: ({
        appearance: { variant: "mac", trafficLights: "liquid" },
        bar: { showSeconds: true, barHeight: 28, profile: "full", nullable: null,
               nested: { a: 1 } },
        dock: { iconSize: 48 },
        glass: { enabled: true, style: "liquid" },
        widgets: { tempUnit: "celsius", widgets: [] },
        tokens: { radius: 12, space: 8 },
        plugins: { enabled: true, disabled: [] },
        titlebars: { hidden: [], forced: [] },
        input: { kbRepeatRate: 35 },
        power: { keepAwake: false },
        notifications: { notificationsEnabled: true },
        spotlight: { spotlightEnabled: true },
        system: { language: "auto" }
    })
    // The shell facade's live section properties.
    property var appearance: live.appearance
    property var bar: live.bar
    property var dock: live.dock
    property var glass: live.glass
    property var widgets: live.widgets
    property var tokens: live.tokens
    property var plugins: live.plugins
    property var titlebars: live.titlebars
    property var input: live.input
    property var power: live.power
    property var notifications: live.notifications
    property var spotlight: live.spotlight
    property var system: live.system
    // Embedded defaults with deliberately unsorted keys.
    property var defaultsMap: ({
        appearance: { trafficLights: "liquid", variant: "mac" },
        glass: { style: "liquid", enabled: true, blur: 5 },
        bar: { showSeconds: false, accent: "#0A84FF", barHeight: 28 },
        dock: { iconSize: 48, dockEnabled: true },
        widgets: { widgets: [], tempUnit: "celsius" },
        tokens: { radius: 12, space: 8 },
        plugins: { disabled: [], enabled: true },
        titlebars: { hidden: [], forced: [] },
        input: { tpTap: true, kbRepeatRate: 35 },
        power: { keepAwake: false, idleLockMinutes: 10 },
        notifications: { notifDnd: false, notificationsEnabled: true },
        spotlight: { spotlightEnabled: true, clipHistory: true },
        system: { terminal: "kitty", language: "auto" }
    })
    property bool setResult: true
    property bool patchResult: true
    property bool resetResult: true
    property bool setForScreenResult: true
    property int flushCount: 0

    function _known(section) {
        return Object.prototype.hasOwnProperty.call(live, section);
    }
    function seed(section, key, value) {
        live[section][key] = value;
    }
    function get(section, key) {
        var s = live[section];
        if (!s || !Object.prototype.hasOwnProperty.call(s, key)) return undefined;
        return s[key];
    }
    function set(section, key, value) {
        calls.push(["set", section, key, value]);
        if (!_known(section)) return false;
        if (setResult) live[section][key] = value;
        return setResult;
    }
    function setForScreen(section, screen, key, value) {
        calls.push(["setForScreen", section, screen, key, value]);
        if (!_known(section)) return false;
        return setForScreenResult;
    }
    function patch(section, values) {
        calls.push(["patch", section, values]);
        if (!_known(section)) return false;
        if (values && typeof values === "object" && !Array.isArray(values) && Object.keys(values).length === 0)
            return false;
        return patchResult;
    }
    function reset(section) {
        calls.push(["reset", section]);
        if (!_known(section)) return false;
        return resetResult;
    }
    function flush() {
        flushCount++;
    }
    function defaults(section) { return defaultsMap[section]; }
    function defaultsAppearance() { return defaultsMap.appearance; }
    function defaultsBar() { return defaultsMap.bar; }
    function defaultsDock() { return defaultsMap.dock; }
    function defaultGlass() { return defaultsMap.glass; }
    function defaultsWidgets() { return defaultsMap.widgets; }
    function defaultTokens() { return defaultsMap.tokens; }
    function defaultsPlugins() { return defaultsMap.plugins; }
    function defaultsTitlebars() { return defaultsMap.titlebars; }
    function defaultsInput() { return defaultsMap.input; }
    function defaultsPower() { return defaultsMap.power; }
    function defaultsNotifications() { return defaultsMap.notifications; }
    function defaultsSpotlight() { return defaultsMap.spotlight; }
    function defaultsSystem() { return defaultsMap.system; }
}
EOF2
cat > "$tmp/settings-ipc/services/AppearanceService.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    property string appearanceMode: "light"
    property var calls: []
    function setAppearance(mode) { calls.push(["setAppearance", mode]); }
}
EOF2
cat > "$tmp/settings-ipc/services/Surfaces.qml" <<'EOF2'
pragma Singleton
import QtQuick
QtObject {
    property var calls: []
    function openSettings(pane) { calls.push(["openSettings", pane]); }
    function toggleSettings() { calls.push(["toggleSettings"]); }
}
EOF2
cat > "$tmp/settings-ipc/services/qmldir" <<'EOF2'
singleton Settings 1.0 Settings.qml
singleton AppearanceService 1.0 AppearanceService.qml
singleton Surfaces 1.0 Surfaces.qml
SettingsIpc 1.0 SettingsIpc.qml
EOF2
log="$tmp/settings-ipc.log"
if QT_ASSUME_STDERR_HAS_CONSOLE=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
     QML_IMPORT_PATH="$stubs" timeout 10 "$qml" -I "$stubs" \
     "$tmp/settings-ipc/tests/settings-ipc-smoke.qml" >"$log" 2>&1; then
    sed -n 's/^qml: \(settings-ipc:.*\)/\1/p' "$log"
else
    cat "$log"
    echo "qml-runtime: settings IPC FAILED" >&2
    exit 1
fi

# Real QML registry and stores with isolated IO stubs.
cp "$core_qml/PluginSettingsRegistry.qml" "$tmp/shell-state/services/"
cp "$core_qml/PluginSettings.qml" "$tmp/shell-state/services/"
cp "$root/tests/plugin-settings-smoke.qml" "$tmp/shell-state/tests/"
cat > "$tmp/shell-state/services/qmldir" <<'EOF'
singleton Paths Paths.qml
EOF
cat > "$tmp/shell-state/services/Paths.qml" <<'EOF'
pragma Singleton
import QtQuick
QtObject { readonly property string configHome: "/tmp" }
EOF
log="$tmp/plugin-settings.log"
cp -R "$stubs" "$tmp/plugin-stubs"
cat > "$tmp/plugin-stubs/Quickshell/Io/FileView.qml" <<'EOF'
import QtQuick
QtObject {
    property string path: ""
    property bool printErrors: false
    property bool watchChanges: false
    signal loaded()
    signal loadFailed(string error)
    signal fileChanged()
    function text() { return '{"enabled":true,"external":4}'; }
    function setText(value) {}
    function reload() {}
}
EOF
if QT_ASSUME_STDERR_HAS_CONSOLE=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
     QML_IMPORT_PATH="$tmp/plugin-stubs" timeout 10 "$qml" -I "$tmp/plugin-stubs" \
     "$tmp/shell-state/tests/plugin-settings-smoke.qml" >"$log" 2>&1; then
    sed -n 's/^qml: \(plugin-settings:.*\)/\1/p' "$log"
else
    cat "$log"
    echo "qml-runtime: plugin settings FAILED" >&2
    exit 1
fi

# Parse and run the extracted plugin IPC adapter with injected hosts.
mkdir -p "$tmp/shell-state/services/plugins"
cat >> "$tmp/shell-state/services/qmldir" <<'EOF'
singleton Plugins Plugins.qml
EOF
cat > "$tmp/shell-state/services/Plugins.qml" <<'EOF'
pragma Singleton
import QtQuick
QtObject {
    readonly property var plugins: [{ id: "example.plugin", name: "Example", version: "1", builtin: false,
        required: false, error: "", manifest: { settings: { defaults: { enabled: false },
        schema: [{ key: "enabled", type: "bool" }] } } }]
    function isObject(v) { return !!v && typeof v === "object" && !Array.isArray(v); }
    function isEnabled(d) { return true; }
    function byId(id) { return id === plugins[0].id ? plugins[0] : null; }
    function setSetting(id, key, value) { return id === plugins[0].id && key === "enabled" && value === true; }
}
EOF
cp "$core_qml/PluginControlIpc.qml" "$tmp/shell-state/services/"
cp "$core_qml/plugins/Manifest.js" "$core_qml/plugins/Placement.js" "$core_qml/plugins/Registry.js" "$tmp/shell-state/services/plugins/"
cp "$root/tests/plugin-control-smoke.qml" "$tmp/shell-state/tests/"
log="$tmp/plugin-control.log"
if QT_ASSUME_STDERR_HAS_CONSOLE=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
     QML_IMPORT_PATH="$stubs:$core_dir/qml" timeout 10 "$qml" -I "$stubs" -I "$core_dir/qml" \
     "$tmp/shell-state/tests/plugin-control-smoke.qml" >"$log" 2>&1; then
    sed -n 's/^qml: \(plugin-control:.*\)/\1/p' "$log"
else
    cat "$log"
    echo "qml-runtime: plugin control IPC FAILED" >&2
    exit 1
fi

# The app's Settings facade queues writes through the shell IPC. A stub store
# makes direct C++ writes visible as test failures without starting a shell.
mkdir -p "$tmp/settings-write/app" "$tmp/settings-write/tests"
cp "$root/../LerpSettings/SettingsFacade.qml" "$tmp/settings-write/app/"
cp "$root/../LerpSettings/qmldir" "$tmp/settings-write/app/"
cp "$root/tests/settings-write-smoke.qml" "$tmp/settings-write/tests/"
settingsStubs="$root/tests/qml-stubs-settings"
log="$tmp/settings-write.log"
if QT_ASSUME_STDERR_HAS_CONSOLE=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
     QML_IMPORT_PATH="$stubs:$settingsStubs" timeout 10 "$qml" -I "$stubs" -I "$settingsStubs" \
     "$tmp/settings-write/tests/settings-write-smoke.qml" >"$log" 2>&1; then
    sed -n 's/^qml: \(settings-write:.*\)/\1/p' "$log"
else
    cat "$log"
    echo "qml-runtime: settings writer FAILED" >&2
    exit 1
fi

cp "$root/../LerpSettings/settings/PluginSettings.qml" "$tmp/settings-write/app/"
cp "$root/tests/plugin-app-store-smoke.qml" "$tmp/settings-write/tests/"
log="$tmp/plugin-app-store.log"
if QT_ASSUME_STDERR_HAS_CONSOLE=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
     QML_IMPORT_PATH="$stubs:$settingsStubs" timeout 10 "$qml" -I "$stubs" -I "$settingsStubs" \
     "$tmp/settings-write/tests/plugin-app-store-smoke.qml" >"$log" 2>&1; then
    sed -n 's/^qml: \(plugin-app-store:.*\)/\1/p' "$log"
else
    cat "$log"
    echo "qml-runtime: plugin app store FAILED" >&2
    exit 1
fi

echo "qml-runtime: ok"
