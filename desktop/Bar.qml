import QtQuick
import UI
import "components"
import "components/ControlCenterLayout.js" as CCLayout
import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray
import Lerp.Core
import Lerp.Core as LerpCoreNs
import Quickshell.Wayland

Scope {
    id: root

    property var hub: null
    readonly property bool captureHeld: hub ? hub.barHold : false
    readonly property var cfg: Settings.bar || ({})
    readonly property var powerCfg: Settings.power || ({})
    readonly property var spotlightCfg: Settings.spotlight || ({})
    readonly property var systemCfg: Settings.system || ({})
    readonly property var glassCfg: (Settings.glass && typeof Settings.glass === "object") ? Settings.glass : ({})
    readonly property bool settingsReady: Settings.ready

    readonly property bool barEnabled: cfg.barEnabled !== false
    readonly property string profile: cfg.profile || "full"
    readonly property bool spotlightEnabled: spotlightCfg.spotlightEnabled !== false
    readonly property bool spotlightApps: spotlightCfg.spotlightApps !== false
    readonly property bool spotlightFiles: spotlightCfg.spotlightFiles !== false
    readonly property bool spotlightCalc: spotlightCfg.spotlightCalc !== false
    readonly property bool spotlightActions: spotlightCfg.spotlightActions !== false
    readonly property bool spotlightWindows: spotlightCfg.spotlightWindows !== false
    readonly property bool spotlightWeb: spotlightCfg.spotlightWeb !== false
    readonly property bool reduceMotion: cfg.reduceMotion === true
    readonly property bool ccEnabled: cfg.ccEnabled !== false
    readonly property string ccStyle: cfg.ccStyle || "tiles"
    readonly property bool notificationsEnabled: NotificationService.wantEnabled
    readonly property bool clockAppEnabled: cfg.clockAppEnabled !== false
    readonly property bool barLayerNeeded: barEnabled || spotlightEnabled || ccEnabled || notificationsEnabled

    readonly property string appearanceMode: AppearanceService.appearanceMode
    readonly property bool darkMode: AppearanceService.darkMode
    function setAppearance(mode) { AppearanceService.setAppearance(mode); }
    readonly property bool barDarkAppearance: appearanceMode === "auto" ? darkMode : appearanceMode === "dark"
    readonly property bool panelDarkMode: darkMode
    readonly property bool panelTextWhite: darkMode
    readonly property color accent: cfg.accent || "#0A84FF"
    readonly property string fontFamily: cfg.fontFamily || "Inter"
    readonly property string boldFontFamily: hub && hub.boldFontFamily ? hub.boldFontFamily : "Open Runde Semibold"
    function fontForWeight(weight, regularFamily) { return Theme.fontForWeight(weight, regularFamily); }

    readonly property int barHeight: cfg.barHeight !== undefined ? cfg.barHeight : 28
    readonly property bool uiScaleAuto: cfg.uiScaleAuto !== false
    readonly property real uiScaleManual: cfg.uiScaleManual !== undefined ? cfg.uiScaleManual : 1.0
    function autoUiScaleFor(screen) {
        if (!screen || !(screen.width > 0) || !(screen.height > 0)) return 1;
        return Math.max(0.7, Math.min(1, Math.min(screen.width / 1024, screen.height / 600)));
    }
    function primaryScreen() {
        var sc = Quickshell.screens;
        if (!sc || sc.length === 0) return null;
        var primaryName = DisplayService.monitorPrimary || "";
        if (primaryName !== "") {
            for (var i = 0; i < sc.length; i++) {
                if (sc[i] && sc[i].name === primaryName) return sc[i];
            }
        }
        return sc[0];
    }
    function uiScaleFor(screen) {
        var autoS = uiScaleAuto ? autoUiScaleFor(screen || primaryScreen()) : 1;
        return Math.max(0.5, Math.min(1.25, autoS * uiScaleManual));
    }
    function barHFor(screen) {
        return Math.max(14, Math.round(barHeight * uiScaleFor(screen)));
    }
    function barWidgetScaleFor(screen) {
        return Math.max(0.45, Math.min(1.55, barHeight / 28 * uiScaleFor(screen)));
    }
    function barPopupScaleFor(screen) {
        return Math.max(0.5, Math.min(1.25, (1 + (barHeight - 28) / 60) * uiScaleFor(screen)));
    }
    readonly property real autoUiScale: autoUiScaleFor(primaryScreen())
    readonly property real uiScale: uiScaleFor(primaryScreen())
    readonly property int barH: barHFor(primaryScreen())
    readonly property real barWidgetScale: barWidgetScaleFor(primaryScreen())
    readonly property real barPopupScale: barPopupScaleFor(primaryScreen())

    // Refresh captures and tone measurement after Hyprland settles re-tiling on bar resize.
    signal barRelayout()
    onBarHeightChanged: { if (settingsReady) barRelayoutT.restart(); }
    Timer {
        id: barRelayoutT; interval: 180
        property int pass: 0
        onTriggered: {
            if (root.hub && root.hub.kickGeo) root.hub.kickGeo();
            root.barRelayout();
            pass++;
            if (pass < 2) restart(); else pass = 0;
        }
    }

    readonly property string barLogoMode: cfg.barLogoMode || "arch"
    readonly property string barCustomLogoPath: cfg.barCustomLogoPath || ""
    readonly property string barStyle: GlassPolicy.mode === "liquid" ? "liquid" : (GlassPolicy.mode === "frost" ? "blur" : "off")
    readonly property real glassOpacity: glassCfg.opacity !== undefined ? glassCfg.opacity : 0.42
    readonly property real glassRim: glassCfg.rim !== undefined ? glassCfg.rim : 0.45
    readonly property real glassGrain: glassCfg.grain !== undefined ? glassCfg.grain : 0.015
    readonly property real glassLiquid: glassCfg.liquid !== undefined ? glassCfg.liquid : 1.0
    readonly property real glassBlur: glassCfg.blur !== undefined ? glassCfg.blur : 5
    readonly property bool glassDebug: glassCfg.debug === true
    readonly property bool windowPlacementSupported: HyprConfigService.windowPlacementSupported

    Binding { target: ToneService; property: "barH"; value: root.barH }
    Binding { target: ToneService; property: "wallpaperAccent"; value: root.wallpaperAccent }
    Binding { target: ToneService; property: "glassClients"; value: root.glassClients }
    function measureBar() { ToneService.measureBar(); }

    readonly property bool lockArtBackground: powerCfg.lockArtBackground !== false
    readonly property string lockClockStyle: powerCfg.lockClockStyle || "glass"
    readonly property string lockClockFont: powerCfg.lockClockFont || "rounded"
    readonly property int lockClockWeight: powerCfg.lockClockWeight !== undefined ? powerCfg.lockClockWeight : 680
    readonly property string lockClockMaterial: powerCfg.lockClockMaterial || "glass"
    readonly property real lockClockIntensity: powerCfg.lockClockIntensity !== undefined ? powerCfg.lockClockIntensity : 0.6
    readonly property string lockClockTint: powerCfg.lockClockTint || "#FFFFFF"
    readonly property string lockClockDate: powerCfg.lockClockDate || "long"
    readonly property bool uiSounds: systemCfg.uiSounds !== false

    readonly property bool gamingMode: GamingService.gamingMode
    readonly property bool gamingAuto: GamingService.gamingAuto
    readonly property bool gamingAutoActive: GamingService.gamingAutoActive
    readonly property bool gaming: GamingService.gaming
    function setGamingMode(on) { GamingService.setGamingMode(on); }

    readonly property string barBackgroundMode: cfg.barBackgroundMode || "transparent"
    readonly property string wallpaperPath: WallpaperService.wallpaperPath
    readonly property bool use24h: cfg.use24h !== false
    readonly property string language: systemCfg.language || "auto"
    onLanguageChanged: Qt.uiLanguage = language === "auto" ? "" : language
    readonly property bool showDate: cfg.showDate !== false
    readonly property bool showSeconds: cfg.showSeconds === true
    readonly property bool showBatteryPercent: cfg.showBatteryPercent !== false
    readonly property bool showTray: cfg.showTray !== false
    readonly property bool showSearch: cfg.showSearch !== false
    readonly property bool weekStartsMonday: cfg.weekStartsMonday === true
    readonly property string terminal: String(systemCfg.terminal || "kitty")
    readonly property string launcher: spotlightCfg.launcher || ""
    readonly property string filesCmd: systemCfg.filesCmd !== undefined ? systemCfg.filesCmd : "xdg-open \"$HOME\""
    readonly property string clipboardCmd: spotlightCfg.clipboardCmd !== undefined ? spotlightCfg.clipboardCmd : "cliphist list | (fuzzel --dmenu || wofi --dmenu || rofi -dmenu) | cliphist decode | wl-copy"
    readonly property var appUsage: LerpCoreNs.State.appUsage || ({})
    readonly property bool clipHistory: ClipboardService.clipHistory
    readonly property bool clipAutoPaste: ClipboardService.clipAutoPaste
    readonly property var emojiRecent: ClipboardService.emojiRecent
    readonly property string screenshotDir: systemCfg.screenshotDir || ""
    readonly property bool screenshotSave: systemCfg.screenshotSave !== false
    readonly property bool screenshotClipboard: systemCfg.screenshotClipboard !== false
    readonly property bool screenshotNotify: systemCfg.screenshotNotify !== false
    readonly property int nightTemp: systemCfg.nightTemp !== undefined ? systemCfg.nightTemp : 4000
    readonly property bool recordAudio: systemCfg.recordAudio === true
    readonly property string recordDir: systemCfg.recordDir || ""
    readonly property bool recordAllOutputs: systemCfg.recordAllOutputs === true
    readonly property bool autoContrast: cfg.autoContrast !== false
    readonly property bool highContrast: cfg.highContrast === true
    readonly property int idleLockMinutes: powerCfg.idleLockMinutes !== undefined ? powerCfg.idleLockMinutes : 10
    readonly property int idleBlankMinutes: powerCfg.idleBlankMinutes !== undefined ? powerCfg.idleBlankMinutes : 20
    readonly property int idleSuspendMinutes: powerCfg.idleSuspendMinutes !== undefined ? powerCfg.idleSuspendMinutes : 0

    property int spotRequest: 0
    property string spotWant: "home"
    signal ccRequest(bool open)
    signal popoverOpened(string screenName, string popName)
    signal spotQueryRequested(string query)
    signal spotCloseAppsRequested()
    signal notifPopToggleRequested()
    function search() {
        if (!spotlightEnabled && launcher === "") return;
        spotWant = "home";
        if (launcher !== "") sh(launcher);
        else spotRequest++;
    }
    function spotOpen(mode) { if (!spotlightEnabled) return; spotWant = mode; spotRequest++; }
    function spotCloseApps() { spotCloseAppsRequested(); }
    function notifPopToggle() { notifPopToggleRequested(); }
    function spotQuery(q) { if (!spotlightEnabled) return; spotQueryRequested(String(q)); }

    function _toList(v) {
        if (!v || typeof v === "string" || v.length === undefined) return [];
        var out = [];
        for (var i = 0; i < v.length; i++) out.push(v[i]);
        return out;
    }

    readonly property var defaultBarWidgets: ["systemMenu", "appMenus", "workspaces", "volume", "keyboard", "notifications", "wifi", "bluetooth", "privacy", "controlCenter"]
    readonly property var barWidgets: {
        var raw = _toList(cfg.barWidgets);
        return raw.length > 0 ? raw : defaultBarWidgets;
    }
    readonly property var defaultBarRightOrder: ["tray", "rightBeginPlugins", "bluetooth", "volume", "keyboard", "ime", "recording", "battery", "wifi", "search", "controlCenter", "rightPlugins", "privacy"]
    readonly property var barRightOrder: {
        var raw = _toList(cfg.barRightOrder);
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

    readonly property var barTrayOrder: {
        var raw = _toList(cfg.barTrayOrder);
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
        var raw = _toList(cfg.barTrayHidden);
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
    function trayBaseKey(item) {
        if (!item) return "";
        var id = String(item.id || "").trim();
        var title = String(item.tooltipTitle || item.title || "").trim().replace(/\s*\(\d+\)$/, "");
        var unstableId = id === ""
            || /_status_icon_\d*$/i.test(id)
            || (/^[a-z0-9_]{8,16}$/i.test(id) && /[0-9]/.test(id) && /_/.test(id));
        if (!unstableId) return id.toLowerCase();
        if (title !== "") return title.toLowerCase();
        return id.toLowerCase();
    }
    function trayLabel(item) {
        if (!item) return "";
        var title = String(item.tooltipTitle || item.title || "").trim();
        if (title !== "") return title;
        return String(item.id || "").trim();
    }
    function trayEntries(rawItems, includeHidden) {
        var list = rawItems || [];
        var counts = ({});
        var hiddenMap = ({});
        for (var h = 0; h < barTrayHidden.length; h++) hiddenMap[barTrayHidden[h]] = true;

        var entries = [];
        for (var i = 0; i < list.length; i++) {
            var it = list[i];
            if (!it) continue;
            var base = trayBaseKey(it) || ("item-" + i);
            counts[base] = (counts[base] || 0) + 1;
            var key = counts[base] === 1 ? base : (base + "#" + counts[base]);
            var isHidden = !!hiddenMap[key];
            if (!includeHidden && isHidden) continue;
            entries.push({
                key: key,
                title: trayLabel(it) || key,
                item: it,
                hidden: isHidden,
                present: true,
                orig: i
            });
        }
        return entries;
    }
    function sortTrayKeys(entries) {
        var orderMap = ({});
        for (var i = 0; i < barTrayOrder.length; i++) orderMap[barTrayOrder[i]] = i;
        var sorted = entries.slice();
        sorted.sort(function(a, b) {
            var ai = orderMap.hasOwnProperty(a.key) ? orderMap[a.key] : 100000 + a.orig;
            var bi = orderMap.hasOwnProperty(b.key) ? orderMap[b.key] : 100000 + b.orig;
            if (ai !== bi) return ai - bi;
            return a.orig - b.orig;
        });
        var keys = [];
        for (var j = 0; j < sorted.length; j++) keys.push(sorted[j].key);
        return keys;
    }
    function mergeTrayOrder(visibleKeys) {
        var nextVis = [];
        var visSet = ({});
        for (var i = 0; i < visibleKeys.length; i++) {
            var k = String(visibleKeys[i] || "").trim().toLowerCase();
            if (k !== "" && !visSet[k]) {
                visSet[k] = true;
                nextVis.push(k);
            }
        }
        var out = [];
        var emitted = ({});
        var cursor = 0;
        for (var j = 0; j < barTrayOrder.length; j++) {
            var prevKey = barTrayOrder[j];
            if (visSet[prevKey]) {
                if (cursor < nextVis.length) {
                    var replacement = nextVis[cursor++];
                    if (!emitted[replacement]) {
                        emitted[replacement] = true;
                        out.push(replacement);
                    }
                }
            } else if (!emitted[prevKey]) {
                emitted[prevKey] = true;
                out.push(prevKey);
            }
        }
        while (cursor < nextVis.length) {
            var rem = nextVis[cursor++];
            if (!emitted[rem]) {
                emitted[rem] = true;
                out.push(rem);
            }
        }
        return out;
    }
    function setBarTrayOrder(list) {
        var src = _toList(list);
        var out = [];
        var seen = ({});
        for (var i = 0; i < src.length; i++) {
            var k = String(src[i] || "").trim().toLowerCase();
            if (k !== "" && !seen[k]) {
                seen[k] = true;
                out.push(k);
            }
        }
        Settings.patch("bar", { barTrayOrder: out });
    }
    function barWidgetEnabled(id) { return barWidgets.indexOf(id) >= 0; }
    function setPluginEnabled(id, on) { Plugins.setEnabled(id, on); }
    function resolvedBarLogoUrl(path) {
        var p = String(path === undefined ? barCustomLogoPath : path || "").trim();
        if (p === "") return "";
        if (p.indexOf("://") >= 0) return p;
        var home = Quickshell.env("HOME") || "";
        if (p === "~") p = home;
        else if (p.indexOf("~/") === 0) p = home + p.substring(1);
        else if (p.charAt(0) !== "/") p = home + "/" + p;
        return Paths.fileUrl(p);
    }
    readonly property string barCustomLogoUrl: resolvedBarLogoUrl()

    readonly property var ccDefault: CCLayout.ccDefault
    readonly property var ccControls: Array.isArray(cfg.ccControls) ? cfg.ccControls : ccDefault
    readonly property var ccPluginSpecs: {
        void Plugins.generation;
        void Plugins.controlTiles;
        var hostObj = Plugins.controlTileHost;
        var out = [];
        if (hostObj && typeof hostObj.list === "function") {
            var rows = hostObj.list() || [];
            for (var i = 0; i < rows.length; i++) {
                var spec = CCLayout.makePluginSpec(rows[i]);
                if (spec) out.push(spec);
            }
        } else {
            var raw = Plugins.controlTiles || [];
            for (var j = 0; j < raw.length; j++) {
                var d = raw[j];
                if (!d || !d.id) continue;
                var ct = d.manifest && d.manifest.controlTile ? d.manifest.controlTile : ({});
                var spec2 = CCLayout.makePluginSpec({
                    pluginId: d.id,
                    title: ct.title || d.name || d.id,
                    size: ct.size || "2x1",
                    kind: "toggle",
                    icon: "bolt"
                });
                if (spec2) out.push(spec2);
            }
        }
        return out;
    }
    function ccHasHardware(id) {
        var clean = CCLayout.entryId(id);
        if (clean === "wifi") return wifiPresent;
        if (clean === "bluetooth") return btPresent;
        if (CCLayout.isPluginControlId(clean)) {
            for (var i = 0; i < ccPluginSpecs.length; i++) {
                if (ccPluginSpecs[i].id === clean) return true;
            }
            return false;
        }
        return true;
    }
    readonly property var ccCatalog: {
        void language;
        var builtIn = CCLayout.catalog(I18n.tr).filter(function(item) { return ccHasHardware(item.id); });
        return builtIn.concat(ccPluginSpecs);
    }
    readonly property var ccVisibleControls: ccControls.filter(function(entry) {
        return ccHasHardware(CCLayout.entryId(entry));
    })
    readonly property real ccCellH: 64
    readonly property real ccGap: 12
    readonly property real ccSliderGap: 12
    readonly property var ccPlan: CCLayout.layout(ccVisibleControls, ccCellH, ccGap, ccSliderGap, ccCatalog)
    function ccSetControls(next) {
        if (Array.isArray(next)) Settings.patch("bar", { ccControls: next });
    }
    function ccAdd(id) {
        if (!ccHasHardware(CCLayout.entryId(id))) return;
        var next = CCLayout.add(ccControls, id, ccHasHardware, ccCatalog);
        if (next) Settings.patch("bar", { ccControls: next });
    }
    function ccAddAt(id, col, row) {
        if (!ccHasHardware(CCLayout.entryId(id))) return;
        var next = CCLayout.addAt(ccControls, id, col, row, ccHasHardware, ccCatalog);
        if (next) Settings.patch("bar", { ccControls: CCLayout.compactEmptyRows(next, ccHasHardware, ccCatalog) });
    }
    function ccRemove(id) {
        Settings.patch("bar", { ccControls: CCLayout.remove(ccControls, id, ccHasHardware, ccCatalog) });
    }
    function ccResize(id) {
        var next = CCLayout.resize(ccControls, id, ccHasHardware, ccCatalog);
        if (next) Settings.patch("bar", { ccControls: CCLayout.compactEmptyRows(next, ccHasHardware, ccCatalog) });
    }
    function ccSetSize(id, w, h) {
        var next = CCLayout.setSize(ccControls, id, w, h, ccHasHardware, ccCatalog);
        if (next) Settings.patch("bar", { ccControls: CCLayout.compactEmptyRows(next, ccHasHardware, ccCatalog) });
    }
    function ccReset() { Settings.patch("bar", { ccControls: ccDefault.slice() }); }

    readonly property string configDir: Paths.config("lerp/bar")
    readonly property int popRoom: 900
    function sh(cmd) { AppHelpers.sh(cmd); }

    readonly property bool effDark: panelDarkMode
    property real dk: effDark ? 1 : 0
    Behavior on dk { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
    readonly property int barTone: ToneService.barTone
    readonly property int barToneRevision: ToneService.revision
    readonly property bool barTextDark: barTextDarkFor("")
    function barToneFor(screenName) { return ToneService.toneFor(screenName); }
    function barToneFallbackFor(screenName) { return ToneService.fallbackFor(screenName); }
    function barTextDarkFor(screenName) {
        void barToneRevision;
        return ToneMap.barTextDark(barToneFor(screenName), barToneFallbackFor(screenName), barDarkAppearance, barBackgroundMode);
    }
    function barMixedFor(screenName) {
        barToneRevision;
        return ToneService.mixedFor(screenName) && !barTextDarkFor(screenName);
    }
    readonly property color barSolidColor: barDarkAppearance ? Qt.rgba(0.07, 0.07, 0.09, 1) : Qt.rgba(0.97, 0.97, 0.99, 1)
    readonly property bool panelTextDark: !panelTextWhite
    property real ptk: panelTextDark ? 0 : 1
    Behavior on ptk { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }

    BarPalettes { id: barPalettes; host: root }
    readonly property var barPalette: barPalettes.bar
    readonly property var panelPalette: barPalettes.panel
    readonly property var popPalette: barPalettes.pop
    readonly property var controlCenterPalette: barPalettes.cc

    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property date currentDate: clock.date

    function lookup(appId) { return AppHelpers.lookup(appId); }
    readonly property var activeTl: ToplevelManager.activeToplevel
    readonly property string activeAppId: activeTl ? (activeTl.appId || "") : ""
    readonly property string appName: {
        if (activeAppId === "") return I18n.tr("Desktop");
        if (activeAppId === "org.quickshell") return (activeTl.title === "Clock" || activeTl.title === "App Store") ? I18n.tr(activeTl.title) : "Lerp";
        var e = lookup(activeAppId);
        return e ? e.name : activeAppId;
    }
    readonly property var activeWin: MenuService.activeWin
    onActiveTlChanged: swTrack()

    OsdController { id: osd }
    readonly property bool osdReady: osd.ready
    readonly property bool osdVisible: osd.visible
    readonly property string osdKind: osd.kind
    readonly property real osdValue: osd.value
    readonly property string osdLabel: osd.label
    function osdQuiet(kind, ms) { osd.quiet(kind, ms); }
    function showOsd(kind, value, label, icon) { osd.show(kind, value, label, icon); }
    function playSound(name, vol) { AppHelpers.playSound(name, vol); }
    onChargingChanged: if (charging && osdReady) playSound("charge")

    readonly property var sink: AudioService.sink
    readonly property real volume: AudioService.volume
    readonly property bool muted: AudioService.muted
    onVolumeChanged: showOsd("volume", muted ? 0 : volume)
    onMutedChanged: showOsd("volume", muted ? 0 : volume)
    function setVolume(v) { AudioService.setVolume(v); }
    function toggleMute() { AudioService.toggleMute(); }
    readonly property var micSource: AudioService.micSource
    readonly property bool micMuted: AudioService.micMuted
    readonly property real micVolume: AudioService.micVolume
    readonly property real volLevel: AudioService.volLevel
    function toggleMicMute() { AudioService.toggleMicMute(); }
    function setMicVolume(v) { AudioService.setMicVolume(v); }
    function audioKind(n, isOut) { return AudioService.audioKind(n, isOut); }
    function audioSplit(d) { return AudioService.audioSplit(d); }
    readonly property var audioOutputs: AudioService.audioOutputs
    readonly property var audioInputs: AudioService.audioInputs
    readonly property var appAudioStreams: AudioService.appAudioStreams
    readonly property var appAudioKeys: AudioService.appAudioKeys
    function appByKey(key) { return AudioService.appByKey(key); }
    function setAppVolume(app, v) { AudioService.setAppVolume(app, v); }
    function chooseAudio(n) { AudioService.chooseAudio(n); }

    readonly property bool hasBattery: BatteryService.hasBattery
    readonly property int batPct: BatteryService.percent
    readonly property bool charging: BatteryService.charging

    readonly property var player: {
        var media = Plugins.serviceMap["lerp.media"];
        return media && media.player !== undefined ? media.player : null;
    }
    function mediaCan(kind, p) {
        if (!p) return false;
        if (kind === "prev") return p.canGoPrevious === true;
        if (kind === "next") return p.canGoNext === true;
        return p.canTogglePlaying === true;
    }
    function mediaAction(kind, p) {
        if (!mediaCan(kind, p)) return false;
        if (kind === "prev") p.previous();
        else if (kind === "next") p.next();
        else p.togglePlaying();
        return true;
    }
    function mediaArtUrl(p) {
        p = String(p || "");
        if (p === "") return "";
        if (/^[a-zA-Z][a-zA-Z0-9+.-]*:/.test(p)) return p;
        if (p.indexOf("~/") === 0) p = Quickshell.env("HOME") + p.substring(1);
        return Paths.fileUrl(p);
    }

    readonly property bool wifiPresent: NetworkService.wifiPresent
    readonly property bool wifiOn: NetworkService.wifiOn
    readonly property string wifiSsid: NetworkService.wifiSsid
    readonly property int wifiSignal: NetworkService.wifiSignal
    readonly property string wifiIp: NetworkService.wifiIp
    readonly property bool ethernetUp: NetworkService.ethernetUp
    readonly property bool showEthernet: ethernetUp && wifiSsid === ""
    readonly property int wifiLevel: !wifiOn ? 0 : (wifiSsid === "" ? 0 : (wifiSignal > 66 ? 3 : (wifiSignal > 33 ? 2 : 1)))
    readonly property var wifiNets: NetworkService.wifiNets
    readonly property bool wifiScanning: NetworkService.scanning
    readonly property string wifiBusy: NetworkService.busy
    readonly property bool wifiDisconnecting: NetworkService.disconnecting
    readonly property string wifiError: NetworkService.error
    function setWifiError(message) { NetworkService.setError(message); }
    function clearWifiError() { NetworkService.clearError(); }
    function scanWifi() { NetworkService.scanWifi(); }
    function stopWifiScan() { NetworkService.stopWifiScan(); }
    function toggleWifi() { NetworkService.toggleWifi(); }
    function connectWifi(ssid, pw) { NetworkService.connectWifi(ssid, pw); }
    function disconnectWifi() { NetworkService.disconnectWifi(); }
    function refreshWifi() { NetworkService.refreshAddresses(); }
    readonly property bool airplane: NetworkService.airplane
    function toggleAirplane() { NetworkService.toggleAirplane(); }

    readonly property bool btPresent: BluetoothService.present
    readonly property bool btOn: BluetoothService.on
    readonly property int btConnected: BluetoothService.connected
    readonly property string btConnectedName: BluetoothService.connectedName
    readonly property var btDevices: BluetoothService.devices
    readonly property string btBusy: BluetoothService.busy
    readonly property string btBusyAction: BluetoothService.busyAction
    readonly property string btError: BluetoothService.error
    function clearBtError() { BluetoothService.error = ""; }
    function refreshBt() { BluetoothService.refresh(); }
    function scanBt() { BluetoothService.scan(); }
    function stopBtScan() { BluetoothService.stopScan(); }
    function connectBt(mac, connected) { BluetoothService.connectDevice(mac, connected); }
    function toggleBt() { BluetoothService.toggle(); }

    readonly property real brightness: BrightnessService.brightness
    readonly property string brightMode: BrightnessService.brightMode
    readonly property bool brightKnown: BrightnessService.brightKnown
    function refreshBrightness() { BrightnessService.refreshBrightness(); }
    function setBrightness(v) { BrightnessService.setBrightness(v); }
    function hwBrightness(d) { BrightnessService.hwBrightness(d); }
    function hwKeyboard(d) { BrightnessService.hwKeyboard(d); }
    Connections { target: BrightnessService; function onOsdRequested(kind, value) { osd.show(kind, value); } }
    Connections { target: AudioService; function onOsdRequested(kind, value) { osd.show(kind, value); } }
    Connections {
        target: Plugins
        function onOsdRequested(icon, label, value) {
            var kind = (icon === "brightness" || icon === "volume" || icon === "mic" || icon === "keyboard") ? icon : "plugin";
            osd.show(kind, value, label, icon);
        }
    }

    Binding { target: KeyboardLayoutService; property: "enabled"; value: root.barEnabled && root.barWidgetEnabled("keyboard") }
    readonly property var kbLayouts: KeyboardLayoutService.layouts
    readonly property int kbIndex: KeyboardLayoutService.index
    readonly property string keyboardLayout: KeyboardLayoutService.label
    readonly property bool capsLock: KeyboardLayoutService.capsLock
    readonly property bool capsLockAvailable: KeyboardLayoutService.capsLockAvailable
    function switchKeyboardLayout(i) { KeyboardLayoutService.switchTo(i); }
    function cycleKeyboardLayout(step) { KeyboardLayoutService.cycle(step); }
    Binding { target: ImeService; property: "enabled"; value: root.barEnabled }
    readonly property bool imeAvailable: ImeService.available
    readonly property string imeLabel: ImeService.shortLabel
    function toggleIme() { ImeService.toggle(); }

    readonly property var privacy: PrivacyService.privacy
    readonly property bool privacyAny: PrivacyService.privacyAny
    readonly property var privacyDots: PrivacyService.privacyDots
    readonly property var privacyRows: PrivacyService.privacyRows
    readonly property bool recording: PrivacyService.recording
    readonly property int recSecs: PrivacyService.recSecs
    function toggleRecording() { PrivacyService.toggleRecording(); }
    function recTime() { return PrivacyService.recTime(); }

    function pickColor() { sh("c=$(hyprpicker -a) && [ -n \"$c\" ] && notify-send -a Lerp 'Color copied' \"$c\""); }
    onNotifDndChanged: {
        if (dnd !== notifDnd) DesktopToolsService.dnd = notifDnd;
        if (notifDnd) notifDropToasts();
    }
    onDndChanged: if (notifDnd !== dnd) notifSetDnd(dnd)
    readonly property var fileQuery: DesktopToolsService.fileQuery
    readonly property var fileSearchFor: DesktopToolsService.fileSearchFor
    readonly property bool fileSearchPending: DesktopToolsService.fileSearchPending
    readonly property var fileHits: DesktopToolsService.fileHits
    readonly property var recentHits: DesktopToolsService.recentHits
    readonly property bool recentLoading: DesktopToolsService.recentLoading
    readonly property bool dnd: DesktopToolsService.dnd
    readonly property bool nightOn: DesktopToolsService.nightOn
    readonly property string nightError: DesktopToolsService.nightError
    readonly property bool keepAwake: DesktopToolsService.keepAwake
    readonly property string awakeError: DesktopToolsService.awakeError
    function updateFileSearch(q) { DesktopToolsService.updateFileSearch(q); }
    function loadRecents() { DesktopToolsService.loadRecents(); }
    function openPath(p) { DesktopToolsService.openPath(p); }
    function relTime(t) { return DesktopToolsService.relTime(t); }
    function toggleDnd() { DesktopToolsService.toggleDnd(); }
    function toggleNight() { DesktopToolsService.toggleNight(); }
    function setKeepAwake(on) { DesktopToolsService.setKeepAwake(on); }
    function toggleKeepAwake() { DesktopToolsService.toggleKeepAwake(); }

    // Referencing MenuService at bar creation keeps its IPC handlers live from startup.
    signal wifiJoinRequested(string ssid)
    function wifiJoin(ssid) { MenuService.wifiJoin(ssid); }
    Connections {
        target: MenuService
        function onWifiJoinRequested(ssid) { root.wifiJoinRequested(ssid); }
        function onSettingsRequested(pane) { root.openSettings(pane); }
        function onControlCentreRequested(open) { root.ccRequest(open); }
        function onSpotlightSearchRequested() { root.search(); }
        function onSpotlightPanelRequested(mode) { root.spotOpen(mode); }
        function onSpotlightQueryRequested(q) { root.spotQuery(q); }
        function onBrightnessStepRequested(d) { root.hwBrightness(d); }
        function onKeyboardStepRequested(d) { root.hwKeyboard(d); }
        function onCloseQuietlyRequested(close) {
            if (root.hub && root.hub.closeQuietly) root.hub.closeQuietly(close);
            else close();
        }
        function onAboutRequested() { Surfaces.openAbout(); }
    }
    readonly property var appList: MenuService.appList
    readonly property var appSections: MenuService.appSections
    function appSearchSection(q) { return MenuService.appSearchSection(q); }
    function appKind(id) { return MenuService.appKind(id); }
    function appItems(q, limit) { return MenuService.appItems(q, limit); }
    function homeItems(q) { return MenuService.homeItems(q); }
    function actionItems(q) { return MenuService.actionItems(q); }
    function windowItems(q) { return MenuService.windowItems(q); }
    function fileItems(q) { return MenuService.fileItems(q); }
    function recentItems() { return MenuService.recentItems(); }
    function pluginCommandItems(q) { return MenuService.pluginCommandItems(q); }
    function pluginSearch(query) {
        var sh = Plugins.searchHost;
        if (!sh || typeof sh.query !== "function") return [];
        void Plugins.generation;
        return sh.query(query);
    }
    function pluginSearchActivate(pluginId, itemId, action) {
        var sh = Plugins.searchHost;
        if (!sh || typeof sh.activate !== "function") return false;
        return sh.activate(pluginId, itemId, action);
    }
    function pluginSearchItems(query) {
        if (!spotlightActions) return [];
        var raw = String(query || "");
        if (raw.trim() === "") return [];
        var hits = pluginSearch(raw);
        if (!hits || !hits.length) return [];
        var rows = [];
        for (var i = 0; i < hits.length; i++) {
            var hit = hits[i];
            if (!hit) continue;
            var icon = String(hit.icon || "");
            var isImage = icon.indexOf("/") >= 0 || icon.indexOf(".") >= 0;
            rows.push({
                title: String(hit.title || hit.id || ""),
                sub: String(hit.subtitle || ""),
                icon: isImage ? icon : "",
                glyph: isImage ? "" : icon,
                run: (function (pid, iid) {
                    return function () { root.pluginSearchActivate(pid, iid, ""); };
                })(String(hit.pluginId || ""), String(hit.id || ""))
            });
        }
        return rows;
    }
    function calcValue(expr) { return MenuService.calcValue(expr); }
    function conversion(q) { return MenuService.conversion(q); }
    function menuModelFor(name) { return MenuService.menuModelFor(name); }
    function refreshActive() { MenuService.refreshActive(); }
    function keys(mods, k) { return MenuService.keys(mods, k); }
    function iconSrc(name, logicalPx) { return MenuService.iconSrc(name, logicalPx); }
    function launchApp(e) { MenuService.launchApp(e); }
    function runEntry(e) { MenuService.runEntry(e); }
    function mi(label, shortcut, run) { return MenuService.mi(label, shortcut, run); }
    function mc(label, run) { return MenuService.mc(label, run); }
    function msep() { return MenuService.msep(); }
    function ico(item, g) { return MenuService.ico(item, g); }

    readonly property string clipState: ClipboardService.clipState
    readonly property var clipEntries: ClipboardService.clipEntries
    readonly property bool clipLoading: ClipboardService.clipLoading
    readonly property string clipDir: ClipboardService.clipDir
    readonly property string emojiFont: ClipboardService.emojiFont
    readonly property var emojiList: ClipboardService.emojiList
    readonly property string emojiSource: ClipboardService.emojiSource
    readonly property var emojiIndex: ClipboardService.emojiIndex
    function clipRefresh() { ClipboardService.refresh(); }
    function clipOpen(en) { ClipboardService.clipOpen(en); }
    function clipDelete(en) { ClipboardService.clipDelete(en); }
    function clipClear() { ClipboardService.clipClear(); }
    function clipFiltered(q) { return ClipboardService.clipFiltered(q); }
    function clipPick(en, paste) { ClipboardService.clipPick(en, paste); }
    function clipRunner(en) { return ClipboardService.clipRunner(en); }
    function clipWhen(ts) { return ClipboardService.clipWhen(ts); }
    function emojiEnsure() { ClipboardService.ensure(); }
    function emojiItems(q, cat) { return ClipboardService.emojiItems(q, cat); }
    function emojiPick(en) { ClipboardService.emojiPick(en); }
    function pasteSoon() { ClipboardService.pasteSoon(); }

    onSettingsReadyChanged: {
        if (settingsReady) {
            if (barStyle !== "off") barGlass.startGlass();
            Qt.callLater(root.notifAttachService);
        }
    }

    readonly property bool shotOpen: ScreenshotService.shotOpen
    readonly property bool shotBusy: ScreenshotService.shotBusy
    readonly property int shotId: ScreenshotService.shotId
    readonly property string shotError: ScreenshotService.shotError
    readonly property bool shotErrorVisible: ScreenshotService.shotErrorVisible
    readonly property string shotTmp: ScreenshotService.shotTmp
    function shotFinish(geom, tmpPath) { ScreenshotService.shotFinish(geom, tmpPath); }
    function shotFailure(message) { ScreenshotService.shotFailure(message); }
    function shotStart() { ScreenshotService.shotStart(); }
    function shot(region) { ScreenshotService.shot(region); }
    function shotWindow(aw) { ScreenshotService.shotWindow(aw); }
    function shotClose() { ScreenshotService.shotClose(); }
    Binding { target: ScreenshotService; property: "activeWin"; value: root.activeWin }
    Variants {
        model: root.shotOpen ? Quickshell.screens : []
        ScreenshotOverlay {
            required property var modelData
            host: root
            screenInfo: modelData
        }
    }

    readonly property bool videoWall: WallpaperService.videoWall
    readonly property var screenCovered: WallpaperService.screenCovered
    readonly property var screenFullscreen: WallpaperService.screenFullscreen
    readonly property string glassVideo: WallpaperService.glassVideo

    BarGlass { id: barGlass; host: root }
    property alias glassState: barGlass.glassState
    readonly property bool glassBlurActive: barGlass.glassBlurActive
    readonly property string glassShaderOut: barGlass.glassShaderOut
    readonly property url glassShaderUrl: barGlass.glassShaderUrl
    function startGlass() { barGlass.startGlass(); }
    readonly property var wallpaperMap: barGlass.wallpaperMap
    function wallpaperFor(screenName) { return barGlass.wallpaperFor(screenName); }
    readonly property color wallpaperAccent: barGlass.wallpaperAccent
    readonly property string wallpaperAccentFor: barGlass.wallpaperAccentFor
    readonly property color menuBorderColor: barGlass.menuBorderColor
    readonly property string dominantWallpaperPath: barGlass.dominantWallpaperPath
    function sampleWallpaperColor() { barGlass.sampleWallpaperColor(); }
    onBarStyleChanged: if (barStyle !== "off") barGlass.startGlass()

    readonly property var monData: hub ? hub.monData : []
    readonly property var glassClients: hub ? hub.glassClients : []

    Component.onCompleted: {
        AudioService.quietOsd = root.osdQuiet;
        AudioService.syncAppKeys();
        BrightnessService.quietOsd = root.osdQuiet;
        Qt.uiLanguage = language === "auto" ? "" : language;
        if (settingsReady && barStyle !== "off") barGlass.startGlass();
        void HyprConfigService.windowPlacementSupported;
        Quickshell.execDetached(["mkdir", "-p", configDir]);
        refreshWifi();
        KeyboardLayoutService.refresh();
        Qt.callLater(root.notifAttachService);
    }

    function openSettings(pane) { Surfaces.openSettings(pane || "menubar"); }

    signal notifPopRequest(bool open)
    signal notifDustAll()
    Connections { target: NotificationService; function onNotifDustAll() { root.notifDustAll(); } }
    readonly property bool notifDnd: NotificationService.dnd
    readonly property var notifHist: NotificationService.histModel
    readonly property var notifToasts: NotificationService.toastsModel
    readonly property bool notifOpen: NotificationService.open
    readonly property bool notifClearing: NotificationService.clearing
    readonly property var notifMergeFrom: NotificationService.mergeFrom
    function notifSetDnd(v) { NotificationService.setDnd(v); }
    function notifSetOpen(v) { NotificationService.setOpen(v); }
    function notifSetMergeFrom(m) { NotificationService.setMergeFrom(m); }
    function notifAttachService() { NotificationService.attach(); }
    function notifMarkRead() { NotificationService.markRead(); }
    function notifDropToasts() { NotificationService.dropToasts(); }
    function notifToastRemove(id) { NotificationService.toastRemove(id); }
    function notifDelete(id) { NotificationService.deleteNotification(id); }
    function notifClearAnimated() { NotificationService.clearAnimated(); }
    function notifActivate(id) { NotificationService.activate(id); }

    readonly property var wallpaperFavs: WallpaperService.favs
    readonly property string wallpaperVideo: WallpaperService.video
    readonly property string wpRestorePath: WallpaperService.restorePath
    readonly property string wallpaperCmd: WallpaperService.cmd
    readonly property bool wpOpen: WallpaperService.wpOpen
    readonly property string wpStatus: WallpaperService.wpStatus
    readonly property string wpQuery: WallpaperService.wpQuery
    readonly property string wpDirEff: WallpaperService.wpDirEff
    readonly property var wpShown: WallpaperService.wpShown
    readonly property var wpFiles: WallpaperService.wpFiles
    readonly property var wpPreviews: WallpaperService.wpPreviews
    readonly property var wpThumbs: WallpaperService.wpThumbs
    readonly property bool wpHasPair: WallpaperService.wpHasPair
    readonly property var wpAppliedPair: WallpaperService.wpAppliedPair
    function wpRefresh() { WallpaperService.wpRefresh(); }
    function wpSetDir(d) { WallpaperService.wpSetDir(d); }
    function wpToggleFav(path) { WallpaperService.wpToggleFav(path); }
    function wpApply(path) { WallpaperService.wpApply(path); }
    function wpApplyPair(lightPath, darkPath) { WallpaperService.wpApplyPair(lightPath, darkPath); }
    function wpRestore() { WallpaperService.wpRestore(); }
    function wpToggle() { WallpaperService.wpToggle(); }
    function wpPickFolder() { WallpaperService.wpPickFolder(); }
    function wpApplyAppearance() { WallpaperService.wpApplyAppearance(); }
    function wpPairOf(path) { return WallpaperService.wpPairOf(path); }
    function wpName(path) { return WallpaperService.wpName(path); }
    function wpIsVideo(p) { return WallpaperService.wpIsVideo(p); }
    function wpResolveDir() { return WallpaperService.wpResolveDir(); }

    readonly property var wsIds: WorkspaceService.wsIds
    function hlWorkspace(sel) { WorkspaceService.focus(sel); }

    readonly property bool swOpen: SwitcherService.swOpen
    readonly property var swApps: SwitcherService.swApps
    readonly property int swIndex: SwitcherService.swIndex
    readonly property var swMru: SwitcherService.swMru
    function swTrack() { SwitcherService.track(); }
    function swNext(dir) { SwitcherService.next(dir); }
    function swCommit() { SwitcherService.commit(); }
    function swCancel() { SwitcherService.cancel(); }

    Variants {
        model: (root.settingsReady && root.barLayerNeeded) ? Quickshell.screens : []

        Scope {
            id: perScreen
            required property var modelData

            BarPalettes { id: screenPals; host: root; screenName: perScreen.modelData.name }

            QtObject {
                id: barPluginHost
                readonly property bool use24h: root.use24h
                readonly property bool showDate: root.showDate
                readonly property bool showSeconds: root.showSeconds
                readonly property bool calendarOpen: barWin.panelRef.pop === "cal"
                readonly property bool notificationsOpen: barWin.panelRef.pop === "notif"
                readonly property bool barTextDark: !screenPals.bar.dark
                readonly property var barPalette: screenPals.bar
                function openCalendar() { barWin.panelRef.openPop("cal", 0); }
                function openNotifications() { barWin.panelRef.openPop("notif", barWin.width - 60); }
            }

            // Separate background layer stays below the popover-bearing bar window.
            LazyLoader {
                active: root.barEnabled && (root.barBackgroundMode === "solid" || !root.autoContrast || !ToneService.toolsOk)
                PanelWindow {
                    id: barBgWin
                    screen: perScreen.modelData
                    visible: true
                    anchors { left: true; right: true; top: true }
                    implicitHeight: root.barHFor(perScreen.modelData)
                    color: "transparent"
                    exclusionMode: ExclusionMode.Ignore
                    mask: Region {}
                    WlrLayershell.namespace: "lerp-bar-bg"
                    WlrLayershell.layer: WlrLayer.Top
                    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                    Rectangle {
                        anchors.fill: parent
                        color: root.barSolidColor
                    }
                }
            }

            LazyLoader {
                active: barWin.panelRef.pop !== "" && barWin.panelRef.pop !== "spot"
                DismissWindow {
                    screenInfo: perScreen.modelData
                    panel: barWin.panelRef
                    layerNamespace: "lerp-bar-dismiss"
                    active: true
                }
            }

            BarWindow {
                id: barWin
                host: root
                screenInfo: perScreen.modelData
                panelPal: root.panelPalette
                pal: root.popPalette
                ccPal: root.controlCenterPalette
            }

            LazyLoader {
                active: GlassPolicy.blurOn && !root.gaming && barWin.panelRef.notifBackdropT > 0.002
                NotifBackdropWindow {
                    host: root
                    screenInfo: perScreen.modelData
                    panel: barWin.panelRef
                }
            }

            BarStripWindow {
                host: root
                screenInfo: perScreen.modelData
                pluginHost: barPluginHost
                bpal: screenPals.bar
                panel: barWin.panelRef
            }

            LazyLoader {
                active: Boolean(root.swOpen && barWin.panelRef.toastScreen)
                DismissWindow {
                    screenInfo: perScreen.modelData
                    layerNamespace: "lerp-switcher-dismiss"
                    ignoreExclusion: true
                    active: true
                    onDismissed: root.swCancel()
                }
            }

            DeferredLoader {
                wantOpen: Boolean(root.swOpen && barWin.panelRef.toastScreen)
                unloadMs: 20000
                SwitcherWindow {
                    host: root
                    panel: barWin.panelRef
                    screenInfo: perScreen.modelData
                    barPal: root.popPalette
                }
            }

            DeferredLoader {
                wantOpen: Boolean(OverviewService.open && barWin.panelRef.toastScreen)
                unloadMs: 15000
                OverviewWindow {
                    host: root
                    panel: barWin.panelRef
                    screenInfo: perScreen.modelData
                }
            }

            LazyLoader {
                active: Boolean(root.wpOpen && barWin.panelRef.toastScreen)
                DismissWindow {
                    screenInfo: perScreen.modelData
                    layerNamespace: "lerp-wallpaper-dismiss"
                    ignoreExclusion: true
                    active: true
                    onDismissed: WallpaperService.wpOpen = false
                }
            }

            DeferredLoader {
                wantOpen: Boolean(root.wpOpen && barWin.panelRef.toastScreen)
                unloadMs: 20000
                WallpaperPicker {
                    host: root
                    panel: barWin.panelRef
                    screenInfo: perScreen.modelData
                    barPal: root.popPalette
                }
            }

            // Overlay layer stays above fullscreen windows without promoting the bar itself.
            DeferredLoader {
                wantOpen: Boolean(barWin.panelRef.toastScreen && root.osdVisible)
                OsdWindow {
                    host: root
                    panel: barWin.panelRef
                    screenInfo: perScreen.modelData
                }
            }

            LazyLoader {
                active: root.shotErrorVisible && root.shotError !== ""
                ScreenshotStatus {
                    host: root
                    screenInfo: perScreen.modelData
                }
            }

            LazyLoader {
                active: root.spotlightEnabled && barWin.panelRef.pop === "spot"
                DismissWindow {
                    screenInfo: perScreen.modelData
                    panel: barWin.panelRef
                    layerNamespace: "lerp-spotlight-dismiss"
                    ignoreExclusion: true
                    active: true
                }
            }

            readonly property var spotWin: spotWinLoader.item
            DeferredLoader {
                id: spotWinLoader
                wantOpen: root.spotlightEnabled && barWin.panelRef.pop === "spot"
                unloadMs: 30000
                SpotlightWindow {
                    host: root
                    panel: barWin.panelRef
                    screenInfo: perScreen.modelData
                    barPal: root.panelPalette
                }
            }
        }
    }

    IpcHandler {
        target: "tray"
        function list(): string {
            var raw = (SystemTray.items && SystemTray.items.values) ? SystemTray.items.values : [];
            var entries = root.trayEntries(raw, true);
            var orderedKeys = root.sortTrayKeys(entries);
            var byKey = ({});
            for (var i = 0; i < entries.length; i++) byKey[entries[i].key] = entries[i];

            var out = [];
            var seen = ({});
            for (var j = 0; j < orderedKeys.length; j++) {
                var e = byKey[orderedKeys[j]];
                if (!e) continue;
                seen[e.key] = true;
                out.push({
                    key: e.key,
                    title: e.title,
                    hidden: e.hidden,
                    present: true
                });
            }
            for (var h = 0; h < root.barTrayHidden.length; h++) {
                var hk = root.barTrayHidden[h];
                if (seen[hk]) continue;
                seen[hk] = true;
                out.push({
                    key: hk,
                    title: hk,
                    hidden: true,
                    present: false
                });
            }
            return JSON.stringify(out);
        }
    }

    IpcHandler {
        target: "state"
        function clearAppUsage(): void {
            LerpCoreNs.State.set("appUsage", ({}));
        }
    }
}
