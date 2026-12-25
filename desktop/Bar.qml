pragma ComponentBehavior: Bound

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

    property LerpCoreNs.ShellState hub: null
    readonly property bool captureHeld: hub ? hub.barHold : false
    readonly property bool settingsReady: Settings.ready

    readonly property bool barEnabled: Settings.barTyped.barEnabled
    readonly property string profile: Settings.barTyped.profile || "full"
    readonly property bool spotlightEnabled: Settings.spotlightTyped.spotlightEnabled
    readonly property bool spotlightApps: Settings.spotlightTyped.spotlightApps
    readonly property bool spotlightFiles: Settings.spotlightTyped.spotlightFiles
    readonly property bool spotlightCalc: Settings.spotlightTyped.spotlightCalc
    readonly property bool spotlightActions: Settings.spotlightTyped.spotlightActions
    readonly property bool spotlightWindows: Settings.spotlightTyped.spotlightWindows
    readonly property bool spotlightWeb: Settings.spotlightTyped.spotlightWeb
    readonly property bool reduceMotion: Settings.barTyped.reduceMotion
    readonly property bool ccEnabled: Settings.barTyped.ccEnabled
    readonly property string ccStyle: Settings.barTyped.ccStyle || "tiles"
    readonly property bool notificationsEnabled: NotificationService.wantEnabled
    readonly property bool clockAppEnabled: Settings.barTyped.clockAppEnabled
    readonly property bool barLayerNeeded: barEnabled || spotlightEnabled || ccEnabled || notificationsEnabled

    readonly property string appearanceMode: AppearanceService.appearanceMode
    readonly property bool darkMode: AppearanceService.darkMode
    function setAppearance(mode: string): void { AppearanceService.setAppearance(mode); }
    readonly property bool barDarkAppearance: appearanceMode === "auto" ? darkMode : appearanceMode === "dark"
    readonly property bool panelDarkMode: darkMode
    readonly property bool panelTextWhite: darkMode
    readonly property color accent: Settings.barTyped.accent || "#0A84FF"
    readonly property string fontFamily: Settings.barTyped.fontFamily || "Inter"
    readonly property string boldFontFamily: hub && hub.boldFontFamily ? hub.boldFontFamily : "Open Runde Semibold"
    function fontForWeight(weight: int, regularFamily: string): string { return Theme.fontForWeight(weight, regularFamily); }

    readonly property int barHeight: Settings.barTyped.barHeight
    readonly property bool uiScaleAuto: Settings.barTyped.uiScaleAuto
    readonly property real uiScaleManual: Settings.barTyped.uiScaleManual
    function autoUiScaleFor(screen: ShellScreen): real {
        if (!screen || !(screen.width > 0) || !(screen.height > 0)) return 1;
        return Math.max(0.7, Math.min(1, Math.min(screen.width / 1024, screen.height / 600)));
    }
    function primaryScreen(): ShellScreen {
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
    function uiScaleFor(screen: ShellScreen): real {
        var autoS = uiScaleAuto ? autoUiScaleFor(screen || primaryScreen()) : 1;
        return Math.max(0.5, Math.min(1.25, autoS * uiScaleManual));
    }
    function barHFor(screen: ShellScreen): int {
        return Math.max(14, Math.round(barHeight * uiScaleFor(screen)));
    }
    function barWidgetScaleFor(screen: ShellScreen): real {
        return Math.max(0.45, Math.min(1.55, barHeight / 28 * uiScaleFor(screen)));
    }
    function barPopupScaleFor(screen: ShellScreen): real {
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
            if (root.hub) root.hub.kickGeo();
            root.barRelayout();
            pass++;
            if (pass < 2) restart(); else pass = 0;
        }
    }

    readonly property string barLogoMode: Settings.barTyped.barLogoMode || "arch"
    readonly property string barCustomLogoPath: Settings.barTyped.barCustomLogoPath
    readonly property string barStyle: GlassPolicy.mode === "liquid" ? "liquid" : (GlassPolicy.mode === "frost" ? "blur" : "off")
    readonly property real glassOpacity: Settings.glassTyped.opacity
    readonly property real glassRim: Settings.glassTyped.rim
    readonly property real glassGrain: Settings.glassTyped.grain
    readonly property real glassLiquid: Settings.glassTyped.liquid
    readonly property real glassBlur: Settings.glassTyped.blur
    readonly property bool glassDebug: Settings.glassTyped.debug
    readonly property bool windowPlacementSupported: HyprConfigService.windowPlacementSupported

    Binding { target: ToneService; property: "barH"; value: root.barH }
    Binding { target: ToneService; property: "wallpaperAccent"; value: root.wallpaperAccent }
    Binding { target: ToneService; property: "glassClients"; value: root.glassClients }
    function measureBar(): void { ToneService.measureBar(); }

    readonly property bool lockArtBackground: Settings.powerTyped.lockArtBackground
    readonly property string lockClockStyle: Settings.powerTyped.lockClockStyle || "glass"
    readonly property string lockClockFont: Settings.powerTyped.lockClockFont || "rounded"
    readonly property int lockClockWeight: Settings.powerTyped.lockClockWeight
    readonly property string lockClockMaterial: Settings.powerTyped.lockClockMaterial || "glass"
    readonly property real lockClockIntensity: Settings.powerTyped.lockClockIntensity
    readonly property string lockClockTint: Settings.powerTyped.lockClockTint || "#FFFFFF"
    readonly property string lockClockDate: Settings.powerTyped.lockClockDate || "long"
    readonly property bool uiSounds: Settings.systemTyped.uiSounds

    readonly property bool gamingMode: GamingService.gamingMode
    readonly property bool gamingAuto: GamingService.gamingAuto
    readonly property bool gamingAutoActive: GamingService.gamingAutoActive
    readonly property bool gaming: GamingService.gaming
    function setGamingMode(on: bool): void { GamingService.setGamingMode(on); }

    readonly property string barBackgroundMode: Settings.barTyped.barBackgroundMode || "transparent"
    readonly property string wallpaperPath: WallpaperService.wallpaperPath
    readonly property bool use24h: Settings.barTyped.use24h
    readonly property string language: Settings.systemTyped.language || "auto"
    onLanguageChanged: Qt.uiLanguage = language === "auto" ? "" : language
    readonly property bool showDate: Settings.barTyped.showDate
    readonly property bool showSeconds: Settings.barTyped.showSeconds
    readonly property bool showBatteryPercent: Settings.barTyped.showBatteryPercent
    readonly property bool showTray: Settings.barTyped.showTray
    readonly property bool showSearch: Settings.barTyped.showSearch
    readonly property bool weekStartsMonday: Settings.barTyped.weekStartsMonday
    readonly property string terminal: Settings.systemTyped.terminal || "kitty"
    readonly property string launcher: Settings.spotlightTyped.launcher
    readonly property string filesCmd: Settings.systemTyped.filesCmd
    readonly property string clipboardCmd: Settings.spotlightTyped.clipboardCmd
    readonly property var appUsage: LerpCoreNs.State.appUsage || ({})
    readonly property bool clipHistory: ClipboardService.clipHistory
    readonly property bool clipAutoPaste: ClipboardService.clipAutoPaste
    readonly property var emojiRecent: ClipboardService.emojiRecent
    readonly property string screenshotDir: Settings.systemTyped.screenshotDir
    readonly property bool screenshotSave: Settings.systemTyped.screenshotSave
    readonly property bool screenshotClipboard: Settings.systemTyped.screenshotClipboard
    readonly property bool screenshotNotify: Settings.systemTyped.screenshotNotify
    readonly property int nightTemp: Settings.systemTyped.nightTemp
    readonly property bool recordAudio: Settings.systemTyped.recordAudio
    readonly property string recordDir: Settings.systemTyped.recordDir
    readonly property bool recordAllOutputs: Settings.systemTyped.recordAllOutputs
    readonly property bool autoContrast: Settings.barTyped.autoContrast
    readonly property bool highContrast: Settings.barTyped.highContrast
    readonly property int idleLockMinutes: Settings.powerTyped.idleLockMinutes
    readonly property int idleBlankMinutes: Settings.powerTyped.idleBlankMinutes
    readonly property int idleSuspendMinutes: Settings.powerTyped.idleSuspendMinutes

    property int spotRequest: 0
    property string spotWant: "home"
    signal ccRequest(bool open)
    signal popoverOpened(string screenName, string popName)
    signal spotQueryRequested(string query)
    signal spotCloseAppsRequested()
    signal notifPopToggleRequested()
    function search(): void {
        if (!spotlightEnabled && launcher === "") return;
        spotWant = "home";
        if (launcher !== "") sh(launcher);
        else spotRequest++;
    }
    function spotOpen(mode: string): void { if (!spotlightEnabled) return; spotWant = mode; spotRequest++; }
    function spotCloseApps(): void { spotCloseAppsRequested(); }
    function notifPopToggle(): void { notifPopToggleRequested(); }
    function spotQuery(q: string): void { if (!spotlightEnabled) return; spotQueryRequested(String(q)); }

    function _toList(v: var): list<string> {
        if (!v || typeof v === "string" || v.length === undefined) return [];
        var out = [];
        for (var i = 0; i < v.length; i++) out.push(String(v[i] || ""));
        return out;
    }

    readonly property list<string> defaultBarWidgets: ["systemMenu", "appMenus", "workspaces", "volume", "keyboard", "notifications", "wifi", "bluetooth", "privacy", "controlCenter"]
    readonly property list<string> barWidgets: {
        var raw = Settings.barTyped.barWidgets;
        return raw.length > 0 ? raw : defaultBarWidgets;
    }
    readonly property list<string> defaultBarRightOrder: ["tray", "rightBeginPlugins", "bluetooth", "volume", "keyboard", "ime", "recording", "battery", "wifi", "search", "controlCenter", "rightPlugins", "privacy"]
    readonly property list<string> barRightOrder: {
        var raw = Settings.barTyped.barRightOrder;
        if (raw.length === 0) raw = defaultBarRightOrder;
        var out = [];
        var seen = ({});
        for (var i = 0; i < raw.length; i++) {
            var k = raw[i];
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

    readonly property list<string> barTrayOrder: {
        var raw = Settings.barTyped.barTrayOrder;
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
    readonly property list<string> barTrayHidden: {
        var raw = Settings.barTyped.barTrayHidden;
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
    function trayBaseKey(item: SystemTrayItem): string {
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
    function trayLabel(item: SystemTrayItem): string {
        if (!item) return "";
        var title = String(item.tooltipTitle || item.title || "").trim();
        if (title !== "") return title;
        return String(item.id || "").trim();
    }
    function trayEntries(rawItems: var, includeHidden: bool): var {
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
    function sortTrayKeys(entries: var): list<string> {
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
    function mergeTrayOrder(visibleKeys: var): var {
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
    function setBarTrayOrder(list: var): void {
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
    function barWidgetEnabled(id: string): bool { return barWidgets.indexOf(id) >= 0; }
    function setPluginEnabled(id: string, on: bool): void { Plugins.setEnabled(id, on); }
    function resolvedBarLogoUrl(path: var): string {
        var p = String(path === undefined ? barCustomLogoPath : path || "").trim();
        if (p === "") return "";
        if (p.indexOf("://") >= 0) return p;
        var home = Quickshell.env("HOME") || "";
        if (p === "~") p = home;
        else if (p.indexOf("~/") === 0) p = home + p.substring(1);
        else if (p.charAt(0) !== "/") p = home + "/" + p;
        return Paths.fileUrl(p);
    }
    readonly property string barCustomLogoUrl: resolvedBarLogoUrl(barCustomLogoPath)

    readonly property var ccDefault: CCLayout.ccDefault
    readonly property list<string> ccControls: Settings.barTyped.ccControls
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
    function ccHasHardware(id: var): bool {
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
        var builtIn = CCLayout.catalog(I18n.tr);
        var filtered = [];
        for (var i = 0; i < builtIn.length; i++) {
            if (ccHasHardware(builtIn[i].id)) filtered.push(builtIn[i]);
        }
        return filtered.concat(ccPluginSpecs);
    }
    readonly property var ccVisibleControls: {
        var out = [];
        for (var i = 0; i < ccControls.length; i++) {
            if (ccHasHardware(CCLayout.entryId(ccControls[i]))) out.push(ccControls[i]);
        }
        return out;
    }
    readonly property real ccCellH: 64
    readonly property real ccGap: 12
    readonly property real ccSliderGap: 12
    readonly property var ccPlan: CCLayout.layout(ccVisibleControls, ccCellH, ccGap, ccSliderGap, ccCatalog)
    function ccSetControls(next: var): void {
        if (Array.isArray(next)) Settings.patch("bar", { ccControls: next });
    }
    function ccAdd(id: string): void {
        if (!ccHasHardware(CCLayout.entryId(id))) return;
        var next = CCLayout.add(ccControls, id, ccHasHardware, ccCatalog);
        if (next) Settings.patch("bar", { ccControls: next });
    }
    function ccAddAt(id: string, col: int, row: int): void {
        if (!ccHasHardware(CCLayout.entryId(id))) return;
        var next = CCLayout.addAt(ccControls, id, col, row, ccHasHardware, ccCatalog);
        if (next) Settings.patch("bar", { ccControls: CCLayout.compactEmptyRows(next, ccHasHardware, ccCatalog) });
    }
    function ccRemove(id: string): void {
        Settings.patch("bar", { ccControls: CCLayout.remove(ccControls, id, ccHasHardware, ccCatalog) });
    }
    function ccResize(id: string): void {
        var next = CCLayout.resize(ccControls, id, ccHasHardware, ccCatalog);
        if (next) Settings.patch("bar", { ccControls: CCLayout.compactEmptyRows(next, ccHasHardware, ccCatalog) });
    }
    function ccSetSize(id: string, w: int, h: int): void {
        var next = CCLayout.setSize(ccControls, id, w, h, ccHasHardware, ccCatalog);
        if (next) Settings.patch("bar", { ccControls: CCLayout.compactEmptyRows(next, ccHasHardware, ccCatalog) });
    }
    function ccReset(): void { Settings.patch("bar", { ccControls: ccDefault.slice() }); }

    readonly property string configDir: Paths.config("lerp/bar")
    readonly property int popRoom: 900
    function sh(cmd: string): void { AppHelpers.sh(cmd); }

    readonly property bool effDark: panelDarkMode
    property real dk: effDark ? 1 : 0
    Behavior on dk { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
    readonly property int barTone: ToneService.barTone
    readonly property int barToneRevision: ToneService.revision
    readonly property bool barTextDark: barTextDarkFor("")
    function barToneFor(screenName: string): int { return ToneService.toneFor(screenName); }
    function barToneFallbackFor(screenName: string): int { return ToneService.fallbackFor(screenName); }
    function barTextDarkFor(screenName: string): bool {
        void barToneRevision;
        return ToneMap.barTextDark(barToneFor(screenName), barToneFallbackFor(screenName), barDarkAppearance, barBackgroundMode);
    }
    function barMixedFor(screenName) {
        void barToneRevision;
        return ToneService.mixedFor(screenName) && !barTextDarkFor(screenName);
    }
    readonly property color barSolidColor: barDarkAppearance ? Qt.rgba(0.07, 0.07, 0.09, 1) : Qt.rgba(0.97, 0.97, 0.99, 1)
    readonly property bool panelTextDark: !panelTextWhite
    property real ptk: panelTextDark ? 0 : 1
    Behavior on ptk { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }

    BarPalettes { id: barPalettes; host: root }
    readonly property QtObject barPalette: barPalettes.bar
    readonly property QtObject panelPalette: barPalettes.panel
    readonly property QtObject popPalette: barPalettes.pop
    readonly property QtObject controlCenterPalette: barPalettes.cc

    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property date currentDate: clock.date

    function lookup(appId: string): DesktopEntry { return AppHelpers.lookup(appId) as DesktopEntry; }
    readonly property Toplevel activeTl: ToplevelManager.activeToplevel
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
    function osdQuiet(kind: string, ms: var): void { osd.quiet(kind, ms); }
    function showOsd(kind: string, value: real, label: var, icon: var): void { osd.show(kind, value, label, icon); }
    function playSound(name: string, vol: var): void { AppHelpers.playSound(name, vol); }
    onChargingChanged: if (charging && osdReady) playSound("charge", undefined)

    readonly property var sink: AudioService.sink
    readonly property real volume: AudioService.volume
    readonly property bool muted: AudioService.muted
    onVolumeChanged: showOsd("volume", muted ? 0 : volume, undefined, undefined)
    onMutedChanged: showOsd("volume", muted ? 0 : volume, undefined, undefined)
    function setVolume(v: real): void { AudioService.setVolume(v); }
    function toggleMute(): void { AudioService.toggleMute(); }
    readonly property var micSource: AudioService.micSource
    readonly property bool micMuted: AudioService.micMuted
    readonly property real micVolume: AudioService.micVolume
    readonly property real volLevel: AudioService.volLevel
    function toggleMicMute(): void { AudioService.toggleMicMute(); }
    function setMicVolume(v: real): void { AudioService.setMicVolume(v); }
    function audioKind(n: var, isOut: bool): string { return AudioService.audioKind(n, isOut); }
    function audioSplit(d: var): var { return AudioService.audioSplit(d); }
    readonly property var audioOutputs: AudioService.audioOutputs
    readonly property var audioInputs: AudioService.audioInputs
    readonly property var appAudioStreams: AudioService.appAudioStreams
    readonly property var appAudioKeys: AudioService.appAudioKeys
    function appByKey(key: string): var { return AudioService.appByKey(key); }
    function setAppVolume(app: var, v: real): void { AudioService.setAppVolume(app, v); }
    function chooseAudio(n: var): void { AudioService.chooseAudio(n); }

    readonly property bool hasBattery: BatteryService.hasBattery
    readonly property int batPct: BatteryService.percent
    readonly property bool charging: BatteryService.charging

    readonly property var player: {
        var media = Plugins.serviceMap["lerp.media"];
        return media && media.player !== undefined ? media.player : null;
    }
    function mediaCan(kind: string, p: var): bool {
        if (!p) return false;
        if (kind === "prev") return p.canGoPrevious === true;
        if (kind === "next") return p.canGoNext === true;
        return p.canTogglePlaying === true;
    }
    function mediaAction(kind: string, p: var): bool {
        if (!mediaCan(kind, p)) return false;
        if (kind === "prev") p.previous();
        else if (kind === "next") p.next();
        else p.togglePlaying();
        return true;
    }
    function mediaArtUrl(p: var): string {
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
    function setWifiError(message: string): void { NetworkService.setError(message); }
    function clearWifiError(): void { NetworkService.clearError(); }
    function scanWifi(): void { NetworkService.scanWifi(); }
    function stopWifiScan(): void { NetworkService.stopWifiScan(); }
    function toggleWifi(): void { NetworkService.toggleWifi(); }
    function connectWifi(ssid: string, pw: string): void { NetworkService.connectWifi(ssid, pw); }
    function disconnectWifi(): void { NetworkService.disconnectWifi(); }
    function refreshWifi(): void { NetworkService.refreshAddresses(); }
    readonly property bool airplane: NetworkService.airplane
    function toggleAirplane(): void { NetworkService.toggleAirplane(); }

    readonly property bool btPresent: BluetoothService.present
    readonly property bool btOn: BluetoothService.on
    readonly property int btConnected: BluetoothService.connected
    readonly property string btConnectedName: BluetoothService.connectedName
    readonly property var btDevices: BluetoothService.devices
    readonly property string btBusy: BluetoothService.busy
    readonly property string btBusyAction: BluetoothService.busyAction
    readonly property string btError: BluetoothService.error
    function clearBtError(): void { BluetoothService.error = ""; }
    function refreshBt(): void { BluetoothService.refresh(); }
    function scanBt(): void { BluetoothService.scan(); }
    function stopBtScan(): void { BluetoothService.stopScan(); }
    function connectBt(mac: string, connected: bool): void { BluetoothService.connectDevice(mac, connected); }
    function toggleBt(): void { BluetoothService.toggle(); }

    readonly property real brightness: BrightnessService.brightness
    readonly property string brightMode: BrightnessService.brightMode
    readonly property bool brightKnown: BrightnessService.brightKnown
    function refreshBrightness(): void { BrightnessService.refreshBrightness(); }
    function setBrightness(v: real): void { BrightnessService.setBrightness(v); }
    function hwBrightness(d: real): void { BrightnessService.hwBrightness(d); }
    function hwKeyboard(d: real): void { BrightnessService.hwKeyboard(d); }
    Connections { target: BrightnessService; function onOsdRequested(kind: string, value: real): void { osd.show(kind, value); } }
    Connections { target: AudioService; function onOsdRequested(kind: string, value: real): void { osd.show(kind, value); } }
    Connections {
        target: Plugins
        function onOsdRequested(icon: string, label: string, value: real): void {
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
    function switchKeyboardLayout(i: int): void { KeyboardLayoutService.switchTo(i); }
    function cycleKeyboardLayout(step: int): void { KeyboardLayoutService.cycle(step); }
    Binding { target: ImeService; property: "enabled"; value: root.barEnabled }
    readonly property bool imeAvailable: ImeService.available
    readonly property string imeLabel: ImeService.shortLabel
    function toggleIme(): void { ImeService.toggle(); }

    readonly property var privacy: PrivacyService.privacy
    readonly property bool privacyAny: PrivacyService.privacyAny
    readonly property var privacyDots: PrivacyService.privacyDots
    readonly property var privacyRows: PrivacyService.privacyRows
    readonly property bool recording: PrivacyService.recording
    readonly property int recSecs: PrivacyService.recSecs
    function toggleRecording(): void { PrivacyService.toggleRecording(); }
    function recTime(): string { return PrivacyService.recTime(); }

    function pickColor(): void { sh("c=$(hyprpicker -a) && [ -n \"$c\" ] && notify-send -a Lerp 'Color copied' \"$c\""); }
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
    function updateFileSearch(q: string): void { DesktopToolsService.updateFileSearch(q); }
    function loadRecents(): void { DesktopToolsService.loadRecents(); }
    function openPath(p: string): void { DesktopToolsService.openPath(p); }
    function relTime(t: var): string { return DesktopToolsService.relTime(t); }
    function toggleDnd(): void { DesktopToolsService.toggleDnd(); }
    function toggleNight(): void { DesktopToolsService.toggleNight(); }
    function setKeepAwake(on: bool): void { DesktopToolsService.setKeepAwake(on); }
    function toggleKeepAwake(): void { DesktopToolsService.toggleKeepAwake(); }

    // Referencing MenuService at bar creation keeps its IPC handlers live from startup.
    signal wifiJoinRequested(string ssid)
    function wifiJoin(ssid: string): void { MenuService.wifiJoin(ssid); }
    Connections {
        target: MenuService
        function onWifiJoinRequested(ssid: string): void { root.wifiJoinRequested(ssid); }
        function onSettingsRequested(pane: string): void { root.openSettings(pane); }
        function onControlCentreRequested(open: bool): void { root.ccRequest(open); }
        function onSpotlightSearchRequested(): void { root.search(); }
        function onSpotlightPanelRequested(mode: string): void { root.spotOpen(mode); }
        function onSpotlightQueryRequested(q: string): void { root.spotQuery(q); }
        function onBrightnessStepRequested(d: real): void { root.hwBrightness(d); }
        function onKeyboardStepRequested(d: real): void { root.hwKeyboard(d); }
        function onCloseQuietlyRequested(close: var): void {
            if (root.hub) root.hub.closeQuietly(close);
            else close();
        }
        function onAboutRequested(): void { Surfaces.openAbout(); }
    }
    readonly property var appList: MenuService.appList
    readonly property var appSections: MenuService.appSections
    function appSearchSection(q: string): var { return MenuService.appSearchSection(q); }
    function appKind(id: string): var { return MenuService.appKind(id); }
    function appItems(q: string, limit: int): var { return MenuService.appItems(q, limit); }
    function homeItems(q: string): var { return MenuService.homeItems(q); }
    function actionItems(q: string): var { return MenuService.actionItems(q); }
    function windowItems(q: string): var { return MenuService.windowItems(q); }
    function fileItems(q: string): var { return MenuService.fileItems(q); }
    function recentItems(): var { return MenuService.recentItems(); }
    function pluginCommandItems(q: string): var { return MenuService.pluginCommandItems(q); }
    function pluginSearch(query: string): var {
        var sh = Plugins.searchHost;
        if (!sh || typeof sh.query !== "function") return [];
        void Plugins.generation;
        return sh.query(query);
    }
    function pluginSearchActivate(pluginId: string, itemId: string, action: string): bool {
        var sh = Plugins.searchHost;
        if (!sh || typeof sh.activate !== "function") return false;
        return sh.activate(pluginId, itemId, action);
    }
    function pluginSearchItems(query: string): var {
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
    function calcValue(expr: string): var { return MenuService.calcValue(expr); }
    function conversion(q: string): var { return MenuService.conversion(q); }
    function menuModelFor(name: string): var { return MenuService.menuModelFor(name); }
    function refreshActive(): void { MenuService.refreshActive(); }
    function keys(mods: var, k: string): var { return MenuService.keys(mods, k); }
    function iconSrc(name: string, logicalPx: var): string { return MenuService.iconSrc(name, logicalPx); }
    function launchApp(e: var): void { MenuService.launchApp(e); }
    function runEntry(e: var): void { MenuService.runEntry(e); }
    function mi(label: string, shortcut: string, run: var): var { return MenuService.mi(label, shortcut, run); }
    function mc(label: string, run: var): var { return MenuService.mc(label, run); }
    function msep(): var { return MenuService.msep(); }
    function ico(item: var, g: string): var { return MenuService.ico(item, g); }

    readonly property string clipState: ClipboardService.clipState
    readonly property var clipEntries: ClipboardService.clipEntries
    readonly property bool clipLoading: ClipboardService.clipLoading
    readonly property string clipDir: ClipboardService.clipDir
    readonly property string emojiFont: ClipboardService.emojiFont
    readonly property var emojiList: ClipboardService.emojiList
    readonly property string emojiSource: ClipboardService.emojiSource
    readonly property var emojiIndex: ClipboardService.emojiIndex
    function clipRefresh(): void { ClipboardService.refresh(); }
    function clipOpen(en: var): void { ClipboardService.clipOpen(en); }
    function clipDelete(en: var): void { ClipboardService.clipDelete(en); }
    function clipClear(): void { ClipboardService.clipClear(); }
    function clipFiltered(q: string): var { return ClipboardService.clipFiltered(q); }
    function clipPick(en: var, paste: var): void { ClipboardService.clipPick(en, paste); }
    function clipRunner(en: var): var { return ClipboardService.clipRunner(en); }
    function clipWhen(ts: var): string { return ClipboardService.clipWhen(ts); }
    function emojiEnsure(): void { ClipboardService.ensure(); }
    function emojiItems(q: string, cat: int): var { return ClipboardService.emojiItems(q, cat); }
    function emojiPick(en: var): void { ClipboardService.emojiPick(en); }
    function pasteSoon(): void { ClipboardService.pasteSoon(); }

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
    function shotFinish(geom: string, tmpPath: string): void { ScreenshotService.shotFinish(geom, tmpPath); }
    function shotFailure(message: string): void { ScreenshotService.shotFailure(message); }
    function shotStart(): void { ScreenshotService.shotStart(); }
    function shot(region: var): void { ScreenshotService.shot(region); }
    function shotWindow(aw: var): void { ScreenshotService.shotWindow(aw); }
    function shotClose(): void { ScreenshotService.shotClose(); }
    Binding { target: ScreenshotService; property: "activeWin"; value: root.activeWin }
    Variants {
        model: root.shotOpen ? Quickshell.screens : []
        ScreenshotOverlay {
            required property ShellScreen modelData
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
    function startGlass(): void { barGlass.startGlass(); }
    readonly property var wallpaperMap: barGlass.wallpaperMap
    function wallpaperFor(screenName: string): var { return barGlass.wallpaperFor(screenName); }
    readonly property color wallpaperAccent: barGlass.wallpaperAccent
    readonly property string wallpaperAccentFor: barGlass.wallpaperAccentFor
    readonly property color menuBorderColor: barGlass.menuBorderColor
    readonly property string dominantWallpaperPath: barGlass.dominantWallpaperPath
    function sampleWallpaperColor(): void { barGlass.sampleWallpaperColor(); }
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

    function openSettings(pane: var): void { Surfaces.openSettings(pane || "menubar"); }

    signal notifPopRequest(bool open)
    signal notifDustAll()
    Connections { target: NotificationService; function onNotifDustAll(): void { root.notifDustAll(); } }
    readonly property bool notifDnd: NotificationService.dnd
    readonly property var notifHist: NotificationService.histModel
    readonly property var notifToasts: NotificationService.toastsModel
    readonly property bool notifOpen: NotificationService.open
    readonly property bool notifClearing: NotificationService.clearing
    readonly property var notifMergeFrom: NotificationService.mergeFrom
    function notifSetDnd(v: bool): void { NotificationService.setDnd(v); }
    function notifSetOpen(v: bool): void { NotificationService.setOpen(v); }
    function notifSetMergeFrom(m: var): void { NotificationService.setMergeFrom(m); }
    function notifAttachService(): void { NotificationService.attach(); }
    function notifMarkRead(): void { NotificationService.markRead(); }
    function notifDropToasts(): void { NotificationService.dropToasts(); }
    function notifToastRemove(id: var): void { NotificationService.toastRemove(id); }
    function notifDelete(id: var): void { NotificationService.deleteNotification(id); }
    function notifClearAnimated(): void { NotificationService.clearAnimated(); }
    function notifActivate(id: var): void { NotificationService.activate(id); }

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
    function wpRefresh(): void { WallpaperService.wpRefresh(); }
    function wpSetDir(d: string): void { WallpaperService.wpSetDir(d); }
    function wpToggleFav(path: string): void { WallpaperService.wpToggleFav(path); }
    function wpApply(path: string): void { WallpaperService.wpApply(path); }
    function wpApplyPair(lightPath: string, darkPath: string): void { WallpaperService.wpApplyPair(lightPath, darkPath); }
    function wpRestore(): void { WallpaperService.wpRestore(); }
    function wpToggle(): void { WallpaperService.wpToggle(); }
    function wpPickFolder(): void { WallpaperService.wpPickFolder(); }
    function wpApplyAppearance(): void { WallpaperService.wpApplyAppearance(); }
    function wpPairOf(path: string): var { return WallpaperService.wpPairOf(path); }
    function wpName(path: string): string { return WallpaperService.wpName(path); }
    function wpIsVideo(p: string): bool { return WallpaperService.wpIsVideo(p); }
    function wpResolveDir(): string { return WallpaperService.wpResolveDir(); }

    readonly property var wsIds: WorkspaceService.wsIds
    function hlWorkspace(sel: string): void { WorkspaceService.focus(sel); }

    readonly property bool swOpen: SwitcherService.swOpen
    readonly property var swApps: SwitcherService.swApps
    readonly property int swIndex: SwitcherService.swIndex
    readonly property var swMru: SwitcherService.swMru
    function swTrack(): void { SwitcherService.track(); }
    function swNext(dir: int): void { SwitcherService.next(dir); }
    function swCommit(): void { SwitcherService.commit(); }
    function swCancel(): void { SwitcherService.cancel(); }

    Variants {
        model: (root.settingsReady && root.barLayerNeeded) ? Quickshell.screens : []

        Scope {
            id: perScreen
            required property ShellScreen modelData

            BarPalettes { id: screenPals; host: root; screenName: perScreen.modelData.name }

            QtObject {
                id: barPluginHost
                readonly property bool use24h: root.use24h
                readonly property bool showDate: root.showDate
                readonly property bool showSeconds: root.showSeconds
                readonly property bool calendarOpen: barWin.panelRef.pop === "cal"
                readonly property bool notificationsOpen: barWin.panelRef.pop === "notif"
                readonly property bool barTextDark: screenPals.textDark
                readonly property QtObject barPalette: screenPals.bar
                function openCalendar(): void { barWin.panelRef.openPop("cal", 0); }
                function openNotifications(): void { barWin.panelRef.openPop("notif", barWin.width - 60); }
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
                spotWin: perScreen.spotWin
            }

            LazyLoader {
                active: GlassPolicy.blurOn && !root.gaming && barWin.panelRef.notifBackdropT > 0.002
                source: Qt.resolvedUrl("components/NotifBackdropWindow.qml").toString()
                initialProperties: ({
                    host: root,
                    screenInfo: perScreen.modelData,
                    panel: barWin.panelRef
                })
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
                id: switcherWinLoader
                wantOpen: Boolean(root.swOpen && barWin.panelRef.toastScreen)
                unloadMs: 20000
                source: Qt.resolvedUrl("components/SwitcherWindow.qml").toString()
                initialProperties: ({
                    host: root,
                    panel: barWin.panelRef,
                    screenInfo: perScreen.modelData,
                    barPal: root.popPalette
                })
            }
            Binding {
                target: switcherWinLoader.item
                property: "barPal"
                value: root.popPalette
                when: switcherWinLoader.item !== null
            }

            DeferredLoader {
                wantOpen: Boolean(OverviewService.open && barWin.panelRef.toastScreen)
                unloadMs: 15000
                source: Qt.resolvedUrl("components/OverviewWindow.qml").toString()
                initialProperties: ({
                    host: root,
                    panel: barWin.panelRef,
                    screenInfo: perScreen.modelData
                })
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
                id: wallpaperWinLoader
                wantOpen: Boolean(root.wpOpen && barWin.panelRef.toastScreen)
                unloadMs: 20000
                source: Qt.resolvedUrl("components/WallpaperPicker.qml").toString()
                initialProperties: ({
                    host: root,
                    panel: barWin.panelRef,
                    screenInfo: perScreen.modelData,
                    barPal: root.popPalette
                })
            }
            Binding {
                target: wallpaperWinLoader.item
                property: "barPal"
                value: root.popPalette
                when: wallpaperWinLoader.item !== null
            }

            // Overlay layer stays above fullscreen windows without promoting the bar itself.
            DeferredLoader {
                wantOpen: Boolean(barWin.panelRef.toastScreen && root.osdVisible)
                source: Qt.resolvedUrl("components/OsdWindow.qml").toString()
                initialProperties: ({
                    host: root,
                    panel: barWin.panelRef,
                    screenInfo: perScreen.modelData
                })
            }

            LazyLoader {
                active: root.shotErrorVisible && root.shotError !== ""
                source: Qt.resolvedUrl("components/ScreenshotStatus.qml").toString()
                initialProperties: ({
                    host: root,
                    screenInfo: perScreen.modelData
                })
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
                source: Qt.resolvedUrl("components/SpotlightWindow.qml").toString()
                initialProperties: ({
                    host: root,
                    panel: barWin.panelRef,
                    screenInfo: perScreen.modelData,
                    barPal: root.panelPalette
                })
            }
            Binding {
                target: spotWinLoader.item
                property: "barPal"
                value: root.panelPalette
                when: spotWinLoader.item !== null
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
