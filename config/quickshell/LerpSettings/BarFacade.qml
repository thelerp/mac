import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Networking
import Quickshell.Bluetooth
import "settings/PageHelpers.js" as Helpers

// Settings backend: store-backed settings, local PipeWire/Network/Bluetooth, and shell IPC.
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
    readonly property string language: barData.language || "auto"
    readonly property bool showDate: barData.showDate !== false
    readonly property bool showSeconds: barData.showSeconds === true
    readonly property bool showBatteryPercent: barData.showBatteryPercent !== false
    readonly property bool showTray: barData.showTray !== false
    readonly property bool showSearch: barData.showSearch !== false
    readonly property bool spotlightEnabled: barData.spotlightEnabled !== false
    readonly property bool spotlightApps: barData.spotlightApps !== false
    readonly property bool spotlightFiles: barData.spotlightFiles !== false
    readonly property bool spotlightCalc: barData.spotlightCalc !== false
    readonly property bool spotlightActions: barData.spotlightActions !== false
    readonly property bool spotlightWindows: barData.spotlightWindows !== false
    readonly property bool spotlightWeb: barData.spotlightWeb !== false
    readonly property bool weekStartsMonday: barData.weekStartsMonday === true
    readonly property string terminal: barData.terminal || "kitty"

    readonly property bool clipHistory: barData.clipHistory !== false
    readonly property bool clipAutoPaste: barData.clipAutoPaste !== false

    readonly property string screenshotDir: barData.screenshotDir || ""
    readonly property bool screenshotSave: barData.screenshotSave !== false
    readonly property bool screenshotClipboard: barData.screenshotClipboard !== false
    readonly property bool screenshotNotify: barData.screenshotNotify !== false
    readonly property bool recordAudio: barData.recordAudio === true
    readonly property var recordDir: barData.recordDir || ""
    readonly property var recordAllOutputs: barData.recordAllOutputs === true
    readonly property bool centerNewWindows: barData.centerNewWindows !== false
    readonly property bool windowPlacementSupported: Quickshell.env("LERP_COMPOSITOR") === "hyprlerp"

    readonly property bool uiSounds: barData.uiSounds !== false
    readonly property bool gamingMode: barData.gamingMode === true
    readonly property bool gamingAuto: barData.gamingAuto !== false
    readonly property string lockClockStyle: barData.lockClockStyle || "glass"
    readonly property string lockClockFont: barData.lockClockFont || "rounded"
    readonly property int lockClockWeight: barData.lockClockWeight !== undefined ? barData.lockClockWeight : 680
    readonly property string lockClockMaterial: barData.lockClockMaterial || "glass"
    readonly property string lockClockTint: barData.lockClockTint || "#FFFFFF"
    readonly property string lockClockDate: barData.lockClockDate || "long"

    readonly property int nightTemp: barData.nightTemp !== undefined ? barData.nightTemp : 4000
    readonly property bool nightOn: barData.nightOn === true
    readonly property bool keepAwake: barData.keepAwake === true
    readonly property bool notifDnd: barData.notifDnd === true

    readonly property int kbRepeatRate: barData.kbRepeatRate !== undefined ? barData.kbRepeatRate : 35
    readonly property int kbRepeatDelay: barData.kbRepeatDelay !== undefined ? barData.kbRepeatDelay : 250
    readonly property real mouseSens: barData.mouseSens !== undefined ? barData.mouseSens : 0
    readonly property bool mouseNatural: barData.mouseNatural === true
    readonly property bool tpNatural: barData.tpNatural !== false
    readonly property bool tpTap: barData.tpTap !== false
    readonly property bool tpDwt: barData.tpDwt !== false
    readonly property real tpScroll: barData.tpScroll !== undefined ? barData.tpScroll : 0.7
    readonly property bool tpClickfinger: barData.tpClickfinger !== false
    readonly property bool tpTapAndDrag: barData.tpTapAndDrag !== false
    readonly property int tpDragLock: barData.tpDragLock !== undefined ? barData.tpDragLock : 0
    readonly property bool tpThreeFingerDrag: barData.tpThreeFingerDrag === true
    readonly property bool tpDisableOnMouse: barData.tpDisableOnMouse === true
    readonly property int tpSwipeDistance: barData.tpSwipeDistance !== undefined ? barData.tpSwipeDistance : 700
    readonly property bool tpSwipeInvert: barData.tpSwipeInvert === true
    readonly property string tpThreeFingerTap: barData.tpThreeFingerTap || "middle"
    readonly property bool tpGestureSpaces: barData.tpGestureSpaces !== false
    readonly property bool tpGestureMissionControl: barData.tpGestureMissionControl !== false
    readonly property bool tpGestureAppExpose: barData.tpGestureAppExpose !== false
    readonly property bool tpGestureSwitcher: barData.tpGestureSwitcher !== false
    readonly property bool tpGestureVolume: barData.tpGestureVolume !== false
    readonly property bool tpGestureAppsGrid: barData.tpGestureAppsGrid !== false
    readonly property bool tpGestureShowDesktop: barData.tpGestureShowDesktop !== false
    readonly property bool tpGestureNotifications: barData.tpGestureNotifications !== false
    readonly property string keyboardLayout: ""

    readonly property var ccCatalog: [
        { id: "wifi", label: "Wi-Fi", glyph: "wifi", w: 2, h: 1 },
        { id: "bluetooth", label: "Bluetooth", glyph: "bluetooth", w: 2, h: 1 },
        { id: "airplane", label: "Airplane Mode", glyph: "airplane", w: 1, h: 1 },
        { id: "focus", label: "Focus", glyph: "moon", w: 2, h: 1 },
        { id: "nightshift", label: "Night Shift", glyph: "nightshift", w: 1, h: 1 },
        { id: "keepawake", label: "Keep Awake", glyph: "coffee", w: 1, h: 1 },
        { id: "darkmode", label: "Dark Mode", glyph: "contrast", w: 1, h: 1 },
        { id: "gaming", label: "Game Mode", glyph: "gamepad", w: 2, h: 1 },
        { id: "record", label: "Screen Recording", glyph: "record", w: 2, h: 1 },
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

    // Audio (lazy-connected on Sound route unless eagerBackends is enabled).
    property Loader audioTrackers: Loader {
        active: facade._audioLoaded
        sourceComponent: Component {
            QtObject {
                property PwObjectTracker sinkTracker: PwObjectTracker { objects: [Pipewire.defaultAudioSink] }
                property PwObjectTracker sourceTracker: PwObjectTracker { objects: [Pipewire.defaultAudioSource] }
                property PwObjectTracker nodesTracker: PwObjectTracker { objects: Pipewire.nodes.values }
            }
        }
    }
    readonly property var sink: facade._audioLoaded ? Pipewire.defaultAudioSink : null
    readonly property var volume: sink && sink.audio ? sink.audio.volume : 0
    readonly property bool muted: sink && sink.audio ? sink.audio.muted === true : false
    readonly property var micSource: facade._audioLoaded ? Pipewire.defaultAudioSource : null
    readonly property bool micMuted: micSource && micSource.audio ? micSource.audio.muted === true : true
    readonly property real micVolume: micSource && micSource.audio ? micSource.audio.volume : 0

    function setVolume(v) {
        facade._audioLoaded = true;
        var next = Number(v);
        if (!sink || !sink.audio || !isFinite(next)) return;
        sink.audio.muted = false;
        sink.audio.volume = Math.max(0, Math.min(1, next));
    }
    function toggleMute() {
        facade._audioLoaded = true;
        if (sink && sink.audio) sink.audio.muted = !sink.audio.muted;
    }
    function setMicVolume(v) {
        facade._audioLoaded = true;
        var next = Number(v);
        if (!micSource || !micSource.audio || !isFinite(next)) return;
        micSource.audio.muted = false;
        micSource.audio.volume = Math.max(0, Math.min(1, next));
    }
    function toggleMicMute() {
        facade._audioLoaded = true;
        if (micSource && micSource.audio) micSource.audio.muted = !micSource.audio.muted;
    }

    function nodeProperty(node, key) {
        return node && node.properties ? node.properties[key] : undefined;
    }
    function audioDevices(wantOutput) {
        if (!facade._audioLoaded) return [];
        var src = Pipewire.nodes.values;
        var out = [];
        for (var i = 0; i < src.length; i++) {
            var node = src[i];
            if (!node || !node.audio || node.isStream === true) continue;
            var type = node.type;
            var isOutput = type === undefined ? node.isSink === true
                : (type & PwNodeType.Sink) !== 0 && (type & PwNodeType.Source) === 0;
            var isInput = type === undefined ? !isOutput
                : (type & PwNodeType.Source) !== 0 && (type & PwNodeType.Sink) === 0;
            if (wantOutput ? isOutput : isInput) out.push(node);
        }
        out.sort(function (a, b) {
            return String(a.description || a.name || "").localeCompare(String(b.description || b.name || ""));
        });
        return out;
    }
    readonly property var audioOutputs: audioDevices(true)
    readonly property var audioInputs: audioDevices(false)

    readonly property var appAudioStreams: audioApps()
    property var appAudioKeys: []
    onAppAudioStreamsChanged: syncAppKeys()
    function audioApps() {
        if (!facade._audioLoaded) return [];
        var src = Pipewire.nodes.values;
        var groups = ({});
        var order = [];
        for (var i = 0; i < src.length; i++) {
            var node = src[i];
            if (!node || !node.audio || node.isStream !== true) continue;
            var type = node.type;
            var playback = type === undefined ? node.isSink !== true
                : (type & PwNodeType.AudioOutStream) !== 0;
            if (!playback) continue;

            var appId = nodeProperty(node, "application.id");
            var binary = nodeProperty(node, "application.process.binary");
            var display = appId || binary || "";
            var name = nodeProperty(node, "application.name")
                || nodeProperty(node, "node.description")
                || node.description
                || binary
                || nodeProperty(node, "node.name")
                || node.name
                || "App";
            if (String(name).toLowerCase() === "peak detect") continue;
            var key = String(display || name).toLowerCase();
            var group = groups[key];
            if (!group) {
                group = { key: key, name: String(name), nodes: [], volume: 0, muted: true };
                groups[key] = group;
                order.push(group);
            }
            group.nodes.push(node);
        }
        for (i = 0; i < order.length; i++) {
            var entry = order[i];
            var total = 0;
            var allMuted = true;
            for (var j = 0; j < entry.nodes.length; j++) {
                var stream = entry.nodes[j];
                var value = Number(stream.audio.volume);
                total += isFinite(value) ? Math.max(0, Math.min(1, value)) : 0;
                if (stream.audio.muted !== true) allMuted = false;
            }
            entry.volume = total / entry.nodes.length;
            entry.muted = allMuted;
        }
        order.sort(function (a, b) { return a.name.localeCompare(b.name); });
        return order;
    }
    function syncAppKeys() {
        var next = appAudioStreams.map(app => app.key);
        if (JSON.stringify(next) !== JSON.stringify(appAudioKeys)) appAudioKeys = next;
    }
    function appByKey(key) {
        return appAudioStreams.find(app => app.key === key) || null;
    }
    function setAppVolume(app, value) {
        var next = Number(value);
        if (!app || !app.nodes || !isFinite(next)) return;
        next = Math.max(0, Math.min(1, next));
        for (var i = 0; i < app.nodes.length; i++) {
            var node = app.nodes[i];
            if (!node || !node.audio) continue;
            node.audio.muted = false;
            node.audio.volume = next;
        }
    }

    // Wi-Fi (lazy-connected on Wi-Fi/Network routes unless eagerBackends is enabled).
    readonly property var networkDevices: facade._wifiLoaded && Networking.devices && Networking.devices.values
        ? Networking.devices.values : []
    readonly property var wifiDevices: networkDevices.filter(d => d && d.type === DeviceType.Wifi)
    readonly property var wifiDevice: wifiDevices.length > 0 ? wifiDevices[0] : null
    readonly property bool available: facade._wifiLoaded && Networking.backend === NetworkBackendType.NetworkManager
    readonly property bool wifiOn: facade._wifiLoaded && Networking.wifiEnabled === true

    function wifiNetworks() {
        if (!facade._wifiLoaded) return [];
        var device = wifiDevice;
        return device && device.networks && device.networks.values ? device.networks.values : [];
    }
    readonly property var activeWifi: wifiNetworks().find(net => net && net.connected) || null
    readonly property string wifiSsid: activeWifi ? String(activeWifi.name || "") : ""
    readonly property var wifiNets: {
        var list = wifiNetworks();
        var bySsid = ({});
        var rows = [];
        for (var i = 0; i < list.length; i++) {
            var net = list[i];
            var ssid = net ? String(net.name || "") : "";
            if (ssid === "") continue;
            var signal = Math.round(Number(net.signalStrength || 0) * 100);
            if (!isFinite(signal)) signal = 0;
            var secure = net.security !== WifiSecurityType.Open && net.security !== WifiSecurityType.Unknown;
            var inUse = net.connected === true;
            var saved = net.known === true;
            var row = bySsid[ssid];
            if (row) {
                row.signal = Math.max(row.signal, signal);
                row.secure = row.secure || secure;
                row.inUse = row.inUse || inUse;
                row.saved = row.saved || saved;
            } else {
                row = { ssid: ssid, signal: signal, secure: secure, inUse: inUse, saved: saved };
                bySsid[ssid] = row;
                rows.push(row);
            }
        }
        rows.sort(function (a, b) {
            if (a.inUse !== b.inUse) return a.inUse ? -1 : 1;
            return b.signal - a.signal;
        });
        return rows;
    }

    property bool scanning: false
    readonly property bool wifiScanning: scanning

    function scanWifi() {
        if (!wifiDevice || !wifiOn) return;
        wifiDevice.scannerEnabled = true;
        scanning = true;
        scanIdle.restart();
    }
    function stopWifiScan() {
        scanning = false;
        scanIdle.stop();
        if (wifiDevice) wifiDevice.scannerEnabled = false;
    }
    function toggleWifi() {
        if (!available) return;
        var next = !wifiOn;
        if (!next) stopWifiScan();
        Networking.wifiEnabled = next;
    }
    function connectWifi(ssid, password) {
        var name = String(ssid);
        var net = wifiNetworks().find(candidate => candidate && String(candidate.name || "") === name);
        if (!net) return;
        if (password && String(password) !== "") net.connectWithPsk(String(password));
        else net.connect();
    }
    function wifiJoin(ssid) {
        liveCall(["wifiJoin", String(ssid)]);
    }

    property Timer scanIdle: Timer {
        interval: 2500
        onTriggered: facade.scanning = false
    }

    // Bluetooth (lazy-connected on Bluetooth routes unless eagerBackends is enabled).
    readonly property var btAdapter: facade._btLoaded ? Bluetooth.defaultAdapter : null
    readonly property bool btOn: btAdapter ? btAdapter.enabled === true : false
    readonly property bool btScanning: btAdapter ? btAdapter.discovering === true : false
    property int btRevision: 0
    readonly property var btDevices: {
        btRevision;
        if (!facade._btLoaded) return [];
        var src = Bluetooth.devices.values;
        var out = [];
        for (var i = 0; i < src.length; i++) {
            var device = src[i];
            if (!device || !device.address) continue;
            var name = device.name || device.deviceName || device.address;
            out.push({
                mac: device.address,
                name: name,
                connected: device.connected === true,
                paired: device.paired === true || device.bonded === true,
                bat: device.batteryAvailable ? String(Math.round((device.battery || 0) * 100)) : "",
                icon: btIcon(name)
            });
        }
        out.sort(function (a, b) {
            if (a.connected !== b.connected) return a.connected ? -1 : 1;
            if (a.paired !== b.paired) return a.paired ? -1 : 1;
            return a.name.localeCompare(b.name);
        });
        return out;
    }
    property string btBusy: ""
    property string btBusyAction: ""
    property string btError: ""
    property var btActionDevice: null

    function btIcon(name) {
        var text = String(name || "").toLowerCase();
        var any = words => words.some(w => text.indexOf(w) >= 0);
        if (any(["headphone", "headset", "earbud", "airpod", "buds", "wh-", "wf-"])) return "headphones";
        if (any(["mouse", "trackpad"])) return "mouse";
        if (any(["keyboard", "keychron"])) return "keyboard";
        if (any(["speaker", "soundbar", "homepod"])) return "speaker";
        if (any(["controller", "gamepad", "xbox", "dualsense"])) return "gamepad";
        if (any(["phone", "iphone", "pixel"])) return "phone";
        return "bluetooth";
    }
    function findBtDevice(mac) {
        if (!facade._btLoaded) return null;
        return Bluetooth.devices.values.find(d => d && d.address === mac) || null;
    }
    function clearBtAction() {
        btBusy = "";
        btBusyAction = "";
        btActionWatch.stop();
    }
    function refreshBt() {
        btRevision++;
    }
    function scanBt() {
        if (!btAdapter || !btOn) return;
        btAdapter.discovering = true;
    }
    function stopBtScan() {
        if (btAdapter) btAdapter.discovering = false;
    }
    function toggleBt() {
        if (!btAdapter) return;
        if (btOn) stopBtScan();
        btAdapter.enabled = !btOn;
        btError = "";
    }
    function connectBt(mac, connected) {
        if (btBusy !== "" || !mac) return;
        var device = findBtDevice(mac);
        if (!device) return;
        btError = "";
        btBusy = mac;
        btActionDevice = device;
        if (connected) {
            btBusyAction = "disconnect";
            device.disconnect();
        } else {
            btBusyAction = "connect";
            if (device.paired || device.bonded) {
                device.trusted = true;
                device.connect();
            } else {
                device.pair();
            }
        }
        btActionWatch.restart();
    }
    function forgetBt(mac) {
        if (btBusy !== "" || !mac) return;
        var device = findBtDevice(mac);
        if (!device) return;
        btError = "";
        btBusy = mac;
        btBusyAction = "forget";
        btActionDevice = device;
        device.trusted = false;
        device.forget();
        btForgetWatch.restart();
    }
    property Timer btActionWatch: Timer {
        interval: 35000
        running: facade.btBusy !== ""
        onTriggered: {
            if (facade.btBusy === "") return;
            facade.btError = facade.btBusyAction === "forget"
                ? "Could not remove the device." : "The Bluetooth operation timed out.";
            facade.clearBtAction();
        }
    }
    property Timer btForgetWatch: Timer {
        interval: 5000
        running: facade.btBusyAction === "forget"
        onTriggered: {
            if (facade.btBusyAction !== "forget") return;
            facade.btBusy = "";
            facade.btBusyAction = "";
        }
    }
    property Connections btConnections: Connections {
        target: facade.btActionDevice
        function onConnectedChanged() {
            if (facade.btBusy === "") return;
            if (facade.btBusyAction === "connect" && facade.btActionDevice.connected) facade.clearBtAction();
            else if (facade.btBusyAction === "disconnect" && !facade.btActionDevice.connected) facade.clearBtAction();
        }
        function onPairedChanged() {
            if (facade.btBusy === "" || !facade.btActionDevice.paired) return;
            facade.btActionDevice.trusted = true;
            facade.btActionDevice.connect();
        }
        function onPairingChanged() {
            if (facade.btBusy === "") return;
            if (facade.btActionDevice.pairing || facade.btActionDevice.paired) return;
            facade.btError = "Could not pair the device.";
            facade.clearBtAction();
        }
    }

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
