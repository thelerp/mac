import QtQuick
import Quickshell
import Quickshell.Io
import Lerp.Core
import "settings/PageHelpers.js" as Helpers

// Settings backend: store-backed settings, LerpCore audio/network/Bluetooth services, and shell IPC.
QtObject {
    id: facade

    property var store: null
    property var settingsWindow: null
    property bool settingsOpen: settingsWindow ? settingsWindow.visible === true : false
    // Standalone app sets eagerBackends: false so PipeWire/NM/BlueZ and shell IPC only activate for routes that use them.
    property bool eagerBackends: true
    readonly property string activeRoute: settingsWindow && settingsWindow.routeId !== undefined
        ? String(settingsWindow.routeId) : ""
    property bool _audioLoaded: eagerBackends
    property bool _wifiLoaded: eagerBackends
    property bool _btLoaded: eagerBackends

    readonly property var barData: (store && store.bar) || ({})
    readonly property var inputData: (store && store.input) || ({})
    readonly property var powerData: (store && store.power) || ({})
    readonly property var notificationsData: (store && store.notifications) || ({})
    readonly property var spotlightData: (store && store.spotlight) || ({})
    readonly property var systemData: (store && store.system) || ({})

    readonly property bool barEnabled: barData.barEnabled !== false
    readonly property string fontFamily: barData.fontFamily || "Inter"
    readonly property int barHeight: barData.barHeight !== undefined ? barData.barHeight : 28
    readonly property string barBackgroundMode: barData.barBackgroundMode || "transparent"
    readonly property bool uiScaleAuto: barData.uiScaleAuto !== false
    readonly property real uiScaleManual: barData.uiScaleManual !== undefined ? barData.uiScaleManual : 1.0
    readonly property string barLogoMode: barData.barLogoMode || "arch"
    readonly property string barCustomLogoPath: barData.barCustomLogoPath || ""
    readonly property var barWidgets: barData.barWidgets || [
        "systemMenu", "appMenus", "workspaces", "volume", "keyboard",
        "notifications", "wifi", "bluetooth", "privacy", "controlCenter"
    ]
    function _toList(v) {
        if (!v || typeof v === "string" || v.length === undefined) return [];
        var out = [];
        for (var i = 0; i < v.length; i++) out.push(v[i]);
        return out;
    }

    readonly property var defaultBarRightOrder: [
        "tray", "rightBeginPlugins", "bluetooth", "volume", "keyboard",
        "ime", "recording", "battery", "wifi", "search",
        "controlCenter", "rightPlugins", "privacy"
    ]
    readonly property var barRightOrder: {
        var raw = _toList(barData.barRightOrder);
        if (raw.length === 0) raw = defaultBarRightOrder;
        var out = [];
        var seen = ({});
        for (var i = 0; i < raw.length; i++) {
            var k = String(raw[i] || "");
            if (defaultBarRightOrder.indexOf(k) >= 0 && !seen[k]) {
                seen[k] = true;
                out.push(k);
            }
        }
        for (var j = 0; j < defaultBarRightOrder.length; j++) {
            var dk = defaultBarRightOrder[j];
            if (!seen[dk]) out.push(dk);
        }
        return out;
    }
    function setBarRightOrder(list) {
        var next = _toList(list);
        if (next.length > 0) setBarValue("barRightOrder", next);
    }
    function resetBarRightOrder() {
        setBarValue("barRightOrder", defaultBarRightOrder.slice());
    }

    readonly property var barTrayOrder: {
        var raw = _toList(barData.barTrayOrder);
        var out = [];
        var seen = ({});
        for (var i = 0; i < raw.length; i++) {
            var k = String(raw[i] || "").trim().toLowerCase();
            if (k !== "" && !seen[k]) {
                seen[k] = true;
                out.push(k);
            }
        }
        return out;
    }
    readonly property var barTrayHidden: {
        var raw = _toList(barData.barTrayHidden);
        var out = [];
        var seen = ({});
        for (var i = 0; i < raw.length; i++) {
            var k = String(raw[i] || "").trim().toLowerCase();
            if (k !== "" && !seen[k]) {
                seen[k] = true;
                out.push(k);
            }
        }
        return out;
    }
    function resetBarTray() {
        if (store && typeof store.patch === "function")
            store.patch("bar", { barTrayOrder: [], barTrayHidden: [] });
        else {
            setBarValue("barTrayOrder", []);
            setBarValue("barTrayHidden", []);
        }
    }

    function barWidgetEnabled(id) {
        return barWidgets.indexOf(id) >= 0;
    }
    function setBarValue(key, value) {
        if (store && typeof store.set === "function") store.set("bar", key, value);
    }
    function setBarWidget(id, enabled) {
        var next = barWidgets.filter(w => w !== id);
        if (enabled) next.push(id);
        setBarValue("barWidgets", next);
    }

    readonly property bool use24h: barData.use24h !== false
    readonly property string language: systemData.language || "auto"
    readonly property bool showDate: barData.showDate !== false
    readonly property bool showSeconds: barData.showSeconds === true
    readonly property bool showBatteryPercent: barData.showBatteryPercent !== false
    readonly property bool showTray: barData.showTray !== false
    readonly property bool showSearch: barData.showSearch !== false
    readonly property bool spotlightEnabled: spotlightData.spotlightEnabled !== false
    readonly property bool spotlightApps: spotlightData.spotlightApps !== false
    readonly property bool spotlightFiles: spotlightData.spotlightFiles !== false
    readonly property bool spotlightCalc: spotlightData.spotlightCalc !== false
    readonly property bool spotlightActions: spotlightData.spotlightActions !== false
    readonly property bool spotlightWindows: spotlightData.spotlightWindows !== false
    readonly property bool spotlightWeb: spotlightData.spotlightWeb !== false
    readonly property bool weekStartsMonday: barData.weekStartsMonday === true
    readonly property string terminal: systemData.terminal || "kitty"

    readonly property bool clipHistory: spotlightData.clipHistory !== false
    readonly property bool clipAutoPaste: spotlightData.clipAutoPaste !== false

    readonly property string screenshotDir: systemData.screenshotDir || ""
    readonly property bool screenshotSave: systemData.screenshotSave !== false
    readonly property bool screenshotClipboard: systemData.screenshotClipboard !== false
    readonly property bool screenshotNotify: systemData.screenshotNotify !== false
    readonly property bool recordAudio: systemData.recordAudio === true
    readonly property var recordDir: systemData.recordDir || ""
    readonly property var recordAllOutputs: systemData.recordAllOutputs === true
    readonly property bool centerNewWindows: systemData.centerNewWindows !== false
    readonly property bool windowPlacementSupported: Quickshell.env("LERP_COMPOSITOR") === "hyprlerp"

    readonly property bool uiSounds: systemData.uiSounds !== false
    readonly property bool gamingMode: systemData.gamingMode === true
    readonly property bool gamingAuto: systemData.gamingAuto !== false
    readonly property string lockClockStyle: powerData.lockClockStyle || "glass"
    readonly property string lockClockFont: powerData.lockClockFont || "rounded"
    readonly property int lockClockWeight: powerData.lockClockWeight !== undefined ? powerData.lockClockWeight : 680
    readonly property string lockClockMaterial: powerData.lockClockMaterial || "glass"
    readonly property string lockClockTint: powerData.lockClockTint || "#FFFFFF"
    readonly property string lockClockDate: powerData.lockClockDate || "long"

    readonly property int nightTemp: systemData.nightTemp !== undefined ? systemData.nightTemp : 4000
    readonly property bool nightOn: systemData.nightOn === true
    readonly property bool keepAwake: powerData.keepAwake === true
    readonly property bool notifDnd: notificationsData.notifDnd === true

    readonly property int kbRepeatRate: inputData.kbRepeatRate !== undefined ? inputData.kbRepeatRate : 35
    readonly property int kbRepeatDelay: inputData.kbRepeatDelay !== undefined ? inputData.kbRepeatDelay : 250
    readonly property real mouseSens: inputData.mouseSens !== undefined ? inputData.mouseSens : 0
    readonly property bool mouseNatural: inputData.mouseNatural === true
    readonly property bool tpNatural: inputData.tpNatural !== false
    readonly property bool tpTap: inputData.tpTap !== false
    readonly property bool tpDwt: inputData.tpDwt !== false
    readonly property real tpScroll: inputData.tpScroll !== undefined ? inputData.tpScroll : 0.7
    readonly property bool tpClickfinger: inputData.tpClickfinger !== false
    readonly property bool tpTapAndDrag: inputData.tpTapAndDrag !== false
    readonly property int tpDragLock: inputData.tpDragLock !== undefined ? inputData.tpDragLock : 0
    readonly property bool tpThreeFingerDrag: inputData.tpThreeFingerDrag === true
    readonly property bool tpDisableOnMouse: inputData.tpDisableOnMouse === true
    readonly property int tpSwipeDistance: inputData.tpSwipeDistance !== undefined ? inputData.tpSwipeDistance : 700
    readonly property bool tpSwipeInvert: inputData.tpSwipeInvert === true
    readonly property string tpThreeFingerTap: inputData.tpThreeFingerTap || "middle"
    readonly property bool tpGestureSpaces: inputData.tpGestureSpaces !== false
    readonly property bool tpGestureMissionControl: inputData.tpGestureMissionControl !== false
    readonly property bool tpGestureAppExpose: inputData.tpGestureAppExpose !== false
    readonly property bool tpGestureSwitcher: inputData.tpGestureSwitcher !== false
    readonly property bool tpGestureVolume: inputData.tpGestureVolume !== false
    readonly property bool tpGestureAppsGrid: inputData.tpGestureAppsGrid !== false
    readonly property bool tpGestureShowDesktop: inputData.tpGestureShowDesktop !== false
    readonly property bool tpGestureNotifications: inputData.tpGestureNotifications !== false
    readonly property string keyboardLayout: ""

    readonly property var ccCatalog: [
        { id: "wifi", label: "Wi-Fi", glyph: "wifi", w: 2, h: 1 },
        { id: "bluetooth", label: "Bluetooth", glyph: "bluetooth", w: 2, h: 1 },
        { id: "airplane", label: "Airplane Mode", glyph: "airplane", w: 1, h: 1 },
        { id: "focus", label: "Do Not Disturb", glyph: "moon", w: 2, h: 1 },
        { id: "nightshift", label: "Night Shift", glyph: "nightshift", w: 1, h: 1 },
        { id: "keepawake", label: "Keep Awake", glyph: "coffee", w: 1, h: 1 },
        { id: "darkmode", label: "Dark Mode", glyph: "contrast", w: 1, h: 1 },
        { id: "gaming", label: "Game Mode", glyph: "gamepad", w: 2, h: 1 },
        { id: "record", label: "Record Screen", glyph: "record", w: 2, h: 1 },
        { id: "capture", label: "Capture Screen", glyph: "monitor", w: 2, h: 1 },
        { id: "capture_sel", label: "Capture Selection", glyph: "photo", w: 2, h: 1 },
        { id: "nowplaying", label: "Now Playing", glyph: "note", w: 2, h: 2 },
        { id: "display", label: "Display", glyph: "sun", w: 4, h: 1 },
        { id: "sound", label: "Sound", glyph: "speaker", w: 4, h: 1 }
    ]
    readonly property var ccControls: barData.ccControls || Helpers.defaultCcControls

    function liveCall(args) {
        Quickshell.execDetached(["qs", "-c", "Lerp", "ipc", "call", "live"].concat(args));
    }

    property var brightnessState: ({ known: false, mode: "none", value: 0.5 })
    readonly property bool brightnessAvailable: brightnessState.known === true && brightnessState.mode !== "none"
    readonly property real brightness: brightnessState.value !== undefined ? brightnessState.value : 0.5
    function applyBrightnessSnapshot(text) {
        try {
            var row = Helpers.parseIpcJson(text);
            if (!row || typeof row !== "object") return;
            brightnessState = {
                known: row.known === true,
                mode: String(row.mode || "none"),
                value: isFinite(Number(row.value)) ? Number(row.value) : 0.5
            };
        } catch (error) {
            brightnessState = { known: false, mode: "none", value: 0.5 };
        }
    }
    function refreshBrightness() {
        if (!brightnessQuery.running) brightnessQuery.running = true;
    }
    function setBrightness(value) {
        var next = Number(value);
        if (!brightnessAvailable || !isFinite(next)) return;
        next = Math.max(0, Math.min(1, next));
        brightnessState = { known: brightnessState.known, mode: brightnessState.mode, value: next };
        liveCall(["brightnessSet", String(next)]);
        brightnessRefresh.restart();
    }
    property Process brightnessQuery: Process {
        command: ["qs", "-c", "Lerp", "ipc", "call", "live", "brightness"]
        stdout: StdioCollector {
            onStreamFinished: facade.applyBrightnessSnapshot(text)
        }
    }
    property Timer brightnessRefresh: Timer {
        interval: 2500
        onTriggered: facade.refreshBrightness()
    }

    function notifClearAnimated() {
        liveCall(["notificationsClear"]);
    }

    function clearAppUsage() {
        Quickshell.execDetached(["qs", "-c", "Lerp", "ipc", "call", "state", "clearAppUsage"]);
    }

    property var pluginStates: []
    property var pluginThemes: []
    property var barPluginWidgets: []
    readonly property bool pluginsAvailable: pluginStates.length > 0
    function refreshPlugins() {
        if (!pluginQuery.running) pluginQuery.running = true;
        if (!placementQuery.running) placementQuery.running = true;
    }
    function refreshPluginThemes() {
        if (!themeQuery.running) themeQuery.running = true;
    }
    property Timer pluginRefresh: Timer {
        interval: 400
        onTriggered: {
            facade.refreshPlugins();
            facade.refreshPluginThemes();
        }
    }
    property Process pluginQuery: Process {
        command: ["qs", "-c", "Lerp", "ipc", "call", "plugins", "settingsList"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var rows = Helpers.parseIpcJson(text);
                    if (Array.isArray(rows)) facade.pluginStates = rows;
                } catch (error) {
                    facade.pluginStates = [];
                }
            }
        }
    }
    property Process placementQuery: Process {
        command: ["qs", "-c", "Lerp", "ipc", "call", "plugins", "placements"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var rows = Helpers.parseIpcJson(text);
                    facade.barPluginWidgets = Array.isArray(rows)
                        ? rows.filter(r => r && r.id != null).map(r => ({
                            id: String(r.id),
                            name: String(r.name != null ? r.name : r.id),
                            section: String(r.section || "right"),
                            index: r.index !== undefined ? Number(r.index) : 0
                        }))
                        : [];
                } catch (error) {
                    facade.barPluginWidgets = [];
                }
            }
        }
    }
    property Process themeQuery: Process {
        command: ["qs", "-c", "Lerp", "ipc", "call", "plugins", "themes"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var report = Helpers.parseIpcJson(text);
                    facade.pluginThemes = report && Array.isArray(report.themes) ? report.themes : [];
                } catch (error) {
                    facade.pluginThemes = [];
                }
            }
        }
    }
    function pluginEnabled(id) {
        var row = pluginStates.find(p => p && p.id === id);
        return !!(row && row.enabled === true);
    }
    function setPluginEnabled(id, on) {
        Quickshell.execDetached(["qs", "-c", "Lerp", "ipc", "call", "plugins",
                                 on ? "enable" : "disable", String(id)]);
        pluginRefresh.restart();
    }
    function barPluginPlacement(id) {
        return barPluginWidgets.find(w => w && w.id === id) || null;
    }
    function setBarPluginPlacement(id, section, index) {
        var targetId = String(id);
        var nextSec = String(section);
        var nextIdx = Number(index);
        var cur = _toList(barPluginWidgets);
        var updated = [];
        for (var i = 0; i < cur.length; i++) {
            var w = cur[i];
            if (!w) continue;
            if (w.id === targetId)
                updated.push({ id: w.id, name: w.name, section: nextSec, index: nextIdx });
            else
                updated.push(w);
        }
        barPluginWidgets = updated;
        Quickshell.execDetached(["qs", "-c", "Lerp", "ipc", "call", "plugins",
                                 "place", targetId, nextSec, String(nextIdx)]);
        pluginRefresh.restart();
    }

    // Wallpaper picker.
    property string awwwWallpaperPath: ""
    readonly property string wallpaperPath: barData.wallpaperPath || awwwWallpaperPath
    readonly property string wallpaperVideo: barData.wallpaperVideo || ""
    readonly property string wallpaperDir: barData.wallpaperDir || ""
    property var wpFavsLocal: null
    readonly property var wallpaperFavs: wpFavsLocal !== null ? wpFavsLocal : (barData.wallpaperFavs || [])
    readonly property string wallpaperAppearance: barData.wallpaperAppearance || "auto"
    readonly property bool wpHasPair: (barData.wpPairLight || "") !== "" && (barData.wpPairDark || "") !== ""
    property var wpFiles: []
    property var wpDirList: []
    readonly property string wpDirEff: {
        var dir = String(wallpaperDir || "").trim() || "~/Pictures/Wallpapers";
        if (dir.indexOf("~") === 0) dir = Quickshell.env("HOME") + dir.substring(1);
        while (dir.length > 1 && dir.charAt(dir.length - 1) === "/") dir = dir.substring(0, dir.length - 1);
        return dir;
    }
    function refreshAwwwWallpaper() {
        if (!wpCurrentQuery.running) wpCurrentQuery.running = true;
    }
    function wpEntry(path, fav) {
        var file = String(path);
        var name = file.substring(file.lastIndexOf("/") + 1);
        var dot = name.lastIndexOf(".");
        return {
            path: file,
            name: dot > 0 ? name.substring(0, dot) : name,
            fav: fav,
            video: /[.](mp4|webm|mkv|mov|m4v)$/i.test(file)
        };
    }
    function wpRebuild() {
        var favs = wallpaperFavs;
        var inDir = ({});
        var seen = ({});
        var out = [];
        var i;
        for (i = 0; i < wpDirList.length; i++) inDir[wpDirList[i]] = true;
        for (i = 0; i < favs.length; i++) {
            if (seen[favs[i]] || !inDir[favs[i]]) continue;
            seen[favs[i]] = true;
            out.push(wpEntry(favs[i], true));
        }
        for (i = 0; i < wpDirList.length; i++) {
            if (!seen[wpDirList[i]]) out.push(wpEntry(wpDirList[i], false));
        }
        wpFiles = out;
    }
    function wpParse(text) {
        wpDirList = String(text || "").split("\n")
            .filter(line => line.indexOf("A:") === 0)
            .map(line => line.substring(2));
        wpRebuild();
    }
    function wpRefresh() {
        refreshAwwwWallpaper();
        Quickshell.execDetached(["qs", "-c", "Lerp", "ipc", "call", "wallpapers", "refresh"]);
        if (wpScan.running) return;
        var script = [
            'd="$1"; shift',
            'if [ -d "$d" ]; then find -L "$d" -maxdepth 3 -type f 2>/dev/null | grep -iE "[.](jpe?g|png|webp|bmp|gif|mp4|webm|mkv|mov|m4v)$" | sort -V | sed "s/^/A:/"; fi',
            'for f in "$@"; do [ -f "$f" ] && echo "A:$f"; done',
            'exit 0'
        ].join("\n");
        wpScan.command = ["sh", "-c", script, "sh", wpDirEff].concat(wallpaperFavs);
        wpScan.running = true;
    }
    function wpApply(path) {
        if (!path) return;
        Quickshell.execDetached(["qs", "-c", "Lerp", "ipc", "call", "wallpapers", "set", String(path)]);
        wpAwwwRefresh.restart();
    }
    function wpApplyPair(lightPath, darkPath) {
        if (!lightPath || !darkPath) return;
        Quickshell.execDetached(["qs", "-c", "Lerp", "ipc", "call", "wallpapers", "setPair", String(lightPath), String(darkPath)]);
        wpAwwwRefresh.restart();
    }
    function wpSetAppearance(mode) {
        if (!mode) return;
        setBarValue("wallpaperAppearance", String(mode));
        Quickshell.execDetached(["qs", "-c", "Lerp", "ipc", "call", "wallpapers", "appearance", String(mode)]);
        wpAwwwRefresh.restart();
    }
    function wpToggleFav(path) {
        if (!path) return;
        var favs = wallpaperFavs.slice();
        var index = favs.indexOf(path);
        if (index >= 0) favs.splice(index, 1);
        else favs.push(path);
        wpFavsLocal = favs;
        setBarValue("wallpaperFavs", favs);
        wpRebuild();
    }
    property Process wpScan: Process {
        stdout: StdioCollector {
            onStreamFinished: facade.wpParse(text)
        }
    }
    property Process wpCurrentQuery: Process {
        command: ["sh", "-c", "awww query 2>/dev/null | sed -n 's/.*image: //p' | head -n1"]
        stdout: StdioCollector {
            onStreamFinished: {
                var path = String(text || "").trim();
                if (path !== "") facade.awwwWallpaperPath = path;
            }
        }
    }
    property Timer wpAwwwRefresh: Timer {
        interval: 900
        onTriggered: facade.refreshAwwwWallpaper()
    }
    property Connections storeConnections: Connections {
        target: facade.store
        ignoreUnknownSignals: true
        function onBarChanged() { facade.wpFavsLocal = null; }
        function onGenerationChanged() { facade.wpFavsLocal = null; }
    }

    // Audio (lazy-loaded via LerpCore.AudioService unless eagerBackends is enabled).
    readonly property var sink: facade._audioLoaded ? AudioService.sink : null
    readonly property var volume: facade._audioLoaded ? AudioService.volume : 0
    readonly property bool muted: facade._audioLoaded ? AudioService.muted : false
    readonly property var micSource: facade._audioLoaded ? AudioService.micSource : null
    readonly property bool micMuted: facade._audioLoaded ? AudioService.micMuted : true
    readonly property real micVolume: facade._audioLoaded ? AudioService.micVolume : 0
    readonly property var audioOutputs: facade._audioLoaded ? AudioService.audioOutputs : []
    readonly property var audioInputs: facade._audioLoaded ? AudioService.audioInputs : []
    readonly property var appAudioStreams: facade._audioLoaded ? AudioService.appAudioStreams : []
    readonly property var appAudioKeys: facade._audioLoaded ? AudioService.appAudioKeys : []

    function setVolume(v) { facade._audioLoaded = true; AudioService.setVolume(v); }
    function toggleMute() { facade._audioLoaded = true; AudioService.toggleMute(); }
    function setMicVolume(v) { facade._audioLoaded = true; AudioService.setMicVolume(v); }
    function toggleMicMute() { facade._audioLoaded = true; AudioService.toggleMicMute(); }
    function audioApps() { return facade._audioLoaded ? AudioService.audioApps() : []; }
    function syncAppKeys() { if (facade._audioLoaded) AudioService.syncAppKeys(); }
    function appByKey(key) { return facade._audioLoaded ? AudioService.appByKey(key) : null; }
    function setAppVolume(app, value) { facade._audioLoaded = true; AudioService.setAppVolume(app, value); }

    // Wi-Fi (lazy-loaded via LerpCore.NetworkService unless eagerBackends is enabled).
    readonly property var networkDevices: facade._wifiLoaded ? NetworkService.devices : []
    readonly property var wifiDevices: facade._wifiLoaded ? NetworkService.wifiDevices : []
    readonly property var wifiDevice: facade._wifiLoaded ? NetworkService.wifiDevice : null
    // Presence is a boolean read; the model/list properties stay lazy behind _wifiLoaded/_btLoaded.
    readonly property bool wifiPresent: NetworkService.wifiPresent
    readonly property bool available: facade._wifiLoaded ? NetworkService.available : false
    readonly property bool wifiOn: facade._wifiLoaded ? NetworkService.wifiOn : false
    readonly property var activeWifi: facade._wifiLoaded ? NetworkService.activeWifi : null
    readonly property string wifiSsid: facade._wifiLoaded ? NetworkService.wifiSsid : ""
    readonly property var wifiNets: facade._wifiLoaded ? NetworkService.wifiNets : []
    readonly property bool scanning: facade._wifiLoaded ? NetworkService.scanning : false
    readonly property bool wifiScanning: scanning

    function scanWifi() { facade._wifiLoaded = true; NetworkService.scanWifi(); }
    function stopWifiScan() { if (facade._wifiLoaded) NetworkService.stopWifiScan(); }
    function toggleWifi() { facade._wifiLoaded = true; NetworkService.toggleWifi(); }
    function connectWifi(ssid, password) { facade._wifiLoaded = true; NetworkService.connectWifi(ssid, password); }
    function wifiJoin(ssid) { liveCall(["wifiJoin", "--", String(ssid)]); }

    // Bluetooth (lazy-loaded via LerpCore.BluetoothService unless eagerBackends is enabled).
    readonly property var btAdapter: facade._btLoaded ? BluetoothService.adapter : null
    readonly property bool btPresent: BluetoothService.present
    readonly property bool btOn: facade._btLoaded ? BluetoothService.on : false
    readonly property bool btScanning: facade._btLoaded ? BluetoothService.scanning : false
    readonly property int btRevision: facade._btLoaded ? BluetoothService.revision : 0
    readonly property var btDevices: facade._btLoaded ? BluetoothService.devices : []
    readonly property string btBusy: facade._btLoaded ? BluetoothService.busy : ""
    readonly property string btBusyAction: facade._btLoaded ? BluetoothService.busyAction : ""
    readonly property string btError: facade._btLoaded ? BluetoothService.error : ""

    function refreshBt() { facade._btLoaded = true; BluetoothService.refresh(); }
    function scanBt() { facade._btLoaded = true; BluetoothService.scan(); }
    function stopBtScan() { if (facade._btLoaded) BluetoothService.stopScan(); }
    function toggleBt() { facade._btLoaded = true; BluetoothService.toggle(); }
    function connectBt(mac, connected) { facade._btLoaded = true; BluetoothService.connectDevice(mac, connected); }
    function forgetBt(mac) { facade._btLoaded = true; BluetoothService.forget(mac); }

    function syncRouteBackends() {
        if (!settingsOpen && !eagerBackends) return;
        var r = activeRoute;
        if (r === "sound") _audioLoaded = true;
        else if (r === "wifi" || r === "wifi-details" || r === "network") _wifiLoaded = true;
        else if (r === "bluetooth" || r === "bt-device") _btLoaded = true;

        if (r === "displays") refreshBrightness();
        if (r === "displays" || r === "display-monitor" || r === "wallpaper" || r === "lockscreen") {
            if (!barData.wallpaperPath) refreshAwwwWallpaper();
        }
        if (r === "plugins" || r === "menubar" || r === "appearance") {
            refreshPlugins();
            refreshPluginThemes();
        }
    }

    onActiveRouteChanged: syncRouteBackends()

    onSettingsOpenChanged: {
        if (!settingsOpen) return;
        if (eagerBackends) {
            refreshBrightness();
            refreshPlugins();
            refreshPluginThemes();
        } else {
            syncRouteBackends();
        }
    }

    Component.onCompleted: {
        if (_audioLoaded) syncAppKeys();
        if (eagerBackends) refreshAwwwWallpaper();
        else syncRouteBackends();
    }
}
