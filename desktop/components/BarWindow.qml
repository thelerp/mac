import QtQuick
import UI
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import Lerp.Core
import Lerp.System
import "controlcenter"

PanelWindow {
    id: win
    required property var host
    required property var screenInfo
    readonly property var panelRef: ui
    required property var panelPal
    required property var pal
    required property var ccPal
    screen: screenInfo
    readonly property int barH: host.barHFor(screenInfo)
    readonly property real barPopupScale: host.barPopupScaleFor(screenInfo)
    readonly property real uiScale: host.uiScaleFor(screenInfo)

    readonly property real screenW: (screenInfo && screenInfo.width > 0) ? screenInfo.width : 1536
    readonly property real screenH: (screenInfo && screenInfo.height > 0) ? screenInfo.height : 1080
    readonly property int fullPopH: Math.min(win.barH + host.popRoom, screenInfo && screenInfo.height > 0 ? screenInfo.height : win.barH + host.popRoom)
    readonly property int baseRightW: Math.min(Math.round(screenW), Math.ceil(Math.max(440, 412 * barPopupScale) + 32))
    readonly property bool ccEditing: ui.pop === "cc" && ui.ccEdit
    readonly property real activeAnchorX: ui.pop === "tray" ? ui.trayX
        : ((ui.pop === "wifi" || ui.pop === "bt" || ui.pop === "vol" || ui.pop === "kb") ? ui.menuX : screenW)
    function widthForAnchor(anchorX) {
        if (anchorX > 0 && anchorX < screenW)
            return Math.min(Math.round(screenW), Math.ceil(screenW - Math.max(0, anchorX - 180 * barPopupScale) + 16));
        return baseRightW;
    }
    readonly property int neededRightW: widthForAnchor(activeAnchorX)
    // Keep surface width stable while a popover animates, but allow growing (or updating when only toasts are shown) so popovers never clip.
    property int latchedW: baseRightW
    function syncLatchedW(nextAnchorX) {
        var target = Math.max(baseRightW, nextAnchorX !== undefined ? widthForAnchor(nextAnchorX) : neededRightW);
        var noRightPop = !visible || ui.pop === "" || ui.pop === "spot" || ui.isMenu;
        if (noRightPop || target > latchedW)
            latchedW = target;
    }
    onVisibleChanged: {
        if (!visible) latchedW = Math.max(baseRightW, neededRightW);
    }
    onNeededRightWChanged: syncLatchedW()
    onBaseRightWChanged: syncLatchedW()

    anchors { right: true; top: true }
    implicitWidth: win.visible ? win.latchedW : Math.max(win.baseRightW, win.neededRightW)
    implicitHeight: win.fullPopH
    color: "transparent"
    visible: (ui.pop !== "" && ui.pop !== "spot" && !ui.isMenu) || (ui.toastsShown && host.notificationsEnabled) || ui.anyVisible

    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0

    WlrLayershell.namespace: "lerp-bar"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.margins.top: -win.barH
    WlrLayershell.keyboardFocus: (ui.pop !== "" && ui.pop !== "spot" && !ui.isMenu) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    mask: Region {
        Region { item: ccMask.active ? ccMask : null }
        Region { item: calMask.active ? calMask : null }
        Region { item: ui.wifiPop && ui.wifiPop.visible ? ui.wifiPop : null }
        Region { item: ui.btPop && ui.btPop.visible ? ui.btPop : null }
        Region { item: ui.trayPop && ui.trayPop.visible ? ui.trayPop : null }
        Region { item: notifMask.active ? notifMask : null }
        Region { item: toastMask }
        Region { item: ui.volPop && ui.volPop.visible ? ui.volPop : null }
        Region { item: ui.kbPop && ui.kbPop.visible ? ui.kbPop : null }
    }

    // Separate left-anchored window for System/App menus so the main popover window stays right-aligned and narrow.
    DeferredLoader {
        id: leftMenuWinLoader
        wantOpen: ui.isMenu
        unloadMs: 30000

        PanelWindow {
            id: leftMenuWin
            screen: win.screenInfo
            anchors { left: true; top: true }
            implicitWidth: Math.min(Math.round(win.screenW), Math.ceil(440 * win.barPopupScale))
            implicitHeight: win.fullPopH
            color: "transparent"
            visible: ui.isMenu || leftMenuPop.visible
            exclusionMode: ExclusionMode.Normal
            exclusiveZone: 0
            WlrLayershell.namespace: "lerp-bar"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.margins.top: -win.barH
            WlrLayershell.keyboardFocus: ui.isMenu ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            mask: Region {
                Region { item: leftMenuPop.visible ? leftMenuPop : null }
            }

            MenuPopover {
                id: leftMenuPop
                host: win.host
                panel: ui
                barPal: win.panelPal
            }
        }
    }

    // Separate surface for Controls Gallery so lerp-blur-v1 uses pure Kawase blur
    // without colliding with Control Centre's liquid_control BackdropShape variant.
    DeferredLoader {
        id: ccGalleryWinLoader
        wantOpen: win.ccEditing && ui.ccPage === ""
        unloadMs: 420

        PanelWindow {
            id: ccGalleryWin
            screen: win.screenInfo
            anchors { top: true; left: true; right: true; bottom: true }
            color: "transparent"
            readonly property bool opening: win.ccEditing && ui.ccPage === ""
            property bool mounted: false
            property real openT: mounted && opening ? 1 : 0
            Behavior on openT {
                NumberAnimation {
                    duration: Theme.reduceMotion ? 0 : (ccGalleryWin.opening ? Theme.slow : Theme.fast)
                    easing.type: ccGalleryWin.opening ? Easing.OutExpo : Easing.OutCubic
                }
            }
            Component.onCompleted: Qt.callLater(function () { ccGalleryWin.mounted = true; })
            visible: opening || openT > 0.001
            exclusionMode: ExclusionMode.Normal
            exclusiveZone: 0
            WlrLayershell.namespace: "lerp-bar"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.margins.top: -win.barH
            WlrLayershell.keyboardFocus: opening ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            mask: Region {
                Region { item: ccGalleryWin.opening ? galleryMaskItem : null }
            }

            Item {
                id: galleryMaskItem
                x: galleryCard.targetX
                y: galleryCard.targetY
                width: Math.ceil(galleryCard.width * ccGalleryWin.ps)
                height: Math.ceil(galleryCard.height * ccGalleryWin.ps)
            }

            readonly property real ps: win.barPopupScale
            readonly property real ccW: ui.cc ? ui.cc.width : (win.host.ccStyle === "grouped" ? 312 : 292)
            readonly property real ccScreenLeftX: win.screenW - 12 - Math.ceil(ccW * ps)
            readonly property real ccScreenTopY: win.barH + 8
            readonly property real galW: Math.min(820, Math.max(600, Math.round((ccScreenLeftX - 48) / Math.max(0.5, ps))))
            readonly property real galH: Math.min(680, Math.max(460, Math.round((win.screenH - ccScreenTopY - 120) / Math.max(0.5, ps))))

            property var dragItem: null
            property real ghostX: 0
            property real ghostY: 0

            function ccLocalPoint(sx, sy) {
                var s = Math.max(0.5, ps);
                return { x: (sx - ccScreenLeftX) / s, y: (sy - ccScreenTopY) / s };
            }

            Item {
                id: ccGalleryCanvas
                anchors.fill: parent
                focus: ccGalleryWin.opening

                Keys.onPressed: function (event) {
                    if (event.key !== Qt.Key_Escape) return;
                    if (ccGalleryWin.dragItem) {
                        ccGalleryWin.dragItem = null;
                        if (ui.cc) ui.cc.clearEditPreview();
                    } else {
                        ui.ccEdit = false;
                    }
                    event.accepted = true;
                }

                CCEditGallery {
                    id: galleryCard
                    readonly property real targetX: Math.max(16, Math.min(
                        Math.round((win.screenW - width * ccGalleryWin.ps) * 0.5),
                        Math.round(ccGalleryWin.ccScreenLeftX - 18 * ccGalleryWin.ps - width * ccGalleryWin.ps)
                    ))
                    readonly property real targetY: Math.max(
                        ccGalleryWin.ccScreenTopY,
                        Math.round((win.screenH - height * ccGalleryWin.ps) * 0.44)
                    )
                    readonly property real animScale: 0.94 + 0.06 * ccGalleryWin.openT
                    width: ccGalleryWin.galW
                    height: ccGalleryWin.galH
                    scale: ccGalleryWin.ps * animScale
                    transformOrigin: Item.TopLeft
                    x: targetX + (1 - ccGalleryWin.openT) * (width * ccGalleryWin.ps * 0.03 + 22 * ccGalleryWin.ps)
                    y: targetY + (1 - ccGalleryWin.openT) * (height * ccGalleryWin.ps * 0.03 + 10 * ccGalleryWin.ps)
                    opacity: Math.max(0.0, Math.min(1.0, ccGalleryWin.openT))
                    enabled: ccGalleryWin.opening
                    catalog: win.host.ccCatalog || []
                    inPlanMap: ui.cc ? ui.cc.committedPlanMap : ({})
                    demiFont: Theme.fontForWeight(Font.DemiBold, win.host.boldFontFamily)
                    dragRoot: ccGalleryCanvas
                    draggingId: ccGalleryWin.dragItem ? ccGalleryWin.dragItem.id : ""

                    onControlAdded: function (id) {
                        if (ui.cc) ui.cc.sizeMenuTileId = "";
                        win.host.ccAdd(id);
                    }
                    onDragStarted: function (item, sx, sy) {
                        ccGalleryWin.dragItem = item;
                        ccGalleryWin.ghostX = sx;
                        ccGalleryWin.ghostY = sy;
                        if (ui.cc) {
                            var lp = ccGalleryWin.ccLocalPoint(sx, sy);
                            ui.cc.startExternalAddDrag(item, lp.x, lp.y);
                        }
                    }
                    onDragMoved: function (sx, sy) {
                        ccGalleryWin.ghostX = sx;
                        ccGalleryWin.ghostY = sy;
                        if (ui.cc) {
                            var lp = ccGalleryWin.ccLocalPoint(sx, sy);
                            ui.cc.updateAddDrag(lp.x, lp.y);
                        }
                    }
                    onDragEnded: function (id, sx, sy) {
                        ccGalleryWin.dragItem = null;
                        if (ui.cc) {
                            var lp = ccGalleryWin.ccLocalPoint(sx, sy);
                            ui.cc.endExternalAddDrag(id, lp.x, lp.y);
                        }
                    }
                    onDragCanceled: {
                        ccGalleryWin.dragItem = null;
                        if (ui.cc) ui.cc.clearEditPreview();
                    }
                    onResetClicked: {
                        if (ui.cc) ui.cc.clearEditPreview();
                        win.host.ccReset();
                    }
                    onDoneClicked: {
                        if (ui.cc) ui.cc.clearEditPreview();
                        ui.ccEdit = false;
                    }
                }

                // Floating drag preview rendered with CCPreviewTile (no BackdropShape so gallery Kawase stays intact).
                CCPreviewTile {
                    visible: ccGalleryWin.dragItem !== null
                    z: 50
                    item: ccGalleryWin.dragItem
                    demiFont: Theme.fontForWeight(Font.DemiBold, win.host.boldFontFamily)
                    readonly property int gw: ccGalleryWin.dragItem ? (ccGalleryWin.dragItem.w || 1) : 1
                    readonly property int gh: ccGalleryWin.dragItem ? (ccGalleryWin.dragItem.h || 1) : 1
                    cornerRadius: (gw > 1 && gh > 1) ? 28 : ((gw === 4 && gh === 1) ? 26 : 32)
                    width: gw * 64 + Math.max(0, gw - 1) * 12
                    height: gh * 64 + Math.max(0, gh - 1) * 12
                    scale: ccGalleryWin.ps
                    transformOrigin: Item.Center
                    x: ccGalleryWin.ghostX - width * 0.5
                    y: ccGalleryWin.ghostY - height * 0.5
                    glassTintColor: Theme.dark
                        ? Qt.rgba(0.24, 0.25, 0.28, 0.80)
                        : Qt.rgba(0.18, 0.19, 0.22, 0.68)
                    glassBodyOpacity: Theme.dark ? 0.80 : 0.68
                    glassRim: 0.72
                    hoverFactor: 0.5
                    shadowAlpha: 0.42
                    shadowSpread: 12
                    shadowOffsetY: 5
                }
            }
        }
    }

    // Loads a visual popover on demand and keeps it mounted long enough for its close transition.
    component PopoverLoader: Loader {
        id: popLoader
        property bool wantOpen: false
        property int unloadMs: 420
        property bool keepAlive: false
        z: 10
        active: wantOpen || keepAlive
        onWantOpenChanged: {
            if (wantOpen) {
                unloadTimer.stop();
                keepAlive = true;
            } else if (keepAlive) {
                unloadTimer.restart();
            }
        }
        Timer {
            id: unloadTimer
            interval: popLoader.unloadMs
            onTriggered: popLoader.keepAlive = false
        }
    }

    Item {
        id: ui
        anchors.fill: parent

        readonly property int barH: win.barH
        readonly property real barPopupScale: win.barPopupScale
        readonly property real uiScale: win.uiScale
        readonly property real windowX: Math.max(0, win.screenW - win.width)
        readonly property var cc: ccLoader.item
        readonly property var cal: calLoader.item
        readonly property var notifPop: notifPopLoader.item
        readonly property var kbPop: kbPopLoader.item
        readonly property var volPop: volPopLoader.item
        readonly property var trayPop: trayPopLoader.item
        readonly property var wifiPop: wifiPopLoader.item
        readonly property var btPop: btPopLoader.item

        ScreenBar {
            id: screenBar
            host: win.host
            screenName: win.screenInfo.name
        }
        readonly property alias screenBar: screenBar
        property var stripRef: null

        property string pop: ""
        property bool barStripHovered: false
        readonly property real notifBackdropT: notifPop ? (notifPop.merging ? notifPop.chromeM : notifPop.t) : 0
        readonly property real notifFullH: notifPop ? notifPop.fullH : 0
        property real menuX: 0
        // Latched per popover family so opening another popover cannot shift one still fading out.
        property real menuDropX: 0
        property real trayX: 0
        property var menuModel: []
        property string armed: ""
        property int calYear: 2026
        property int calMonth: 0
        property string wifiPrompt: ""
        property string pendingWifiJoin: ""
        property bool ccEdit: false
        property string ccPage: ""
        onCcPageChanged: {
            if (!hasHardwareFor(ccPage)) {
                ccPage = "";
                return;
            }
            wifiPrompt = "";
            pendingWifiJoin = "";
            if (ccPage !== "bt") host.stopBtScan();
            if (ccPage !== "wifi") host.stopWifiScan(); else host.scanWifi();
            if (ccPage === "display") host.refreshBrightness();
        }
        onPendingWifiJoinChanged: if (pendingWifiJoin !== "") pendingWifiTimer.restart()
        Timer {
            id: pendingWifiTimer
            interval: 15000
            repeat: false
            running: ui.pendingWifiJoin !== ""
            onTriggered: {
                if (ui.pendingWifiJoin === "") return;
                var s = ui.pendingWifiJoin;
                ui.pendingWifiJoin = "";
                if (ui.pop === "wifi" || (ui.pop === "cc" && ui.ccPage === "wifi"))
                    host.setWifiError(I18n.tr("Network not found: ") + s);
            }
        }
        property var trayItem: null
        property var trayStack: []
        // Refresh app audio streams reactively when PipeWire nodes or AudioService devices change while open.
        Connections {
            target: Pipewire.nodes
            enabled: ui.pop === "vol"
            ignoreUnknownSignals: true
            function onValuesChanged() { AudioService.audioTick++; }
        }
        Connections {
            target: AudioService
            enabled: ui.pop === "vol"
            ignoreUnknownSignals: true
            function onSinkChanged() { AudioService.audioTick++; }
            function onAudioOutputsChanged() { AudioService.audioTick++; }
            function onAudioInputsChanged() { AudioService.audioTick++; }
        }
        readonly property bool toastScreen: {
            if (Quickshell.screens.length <= 1) return true;
            var fm = Hyprland.focusedMonitor;
            if (fm && fm.name) return fm.name === screenInfo.name;
            var ps = host.primaryScreen();
            return ps ? ps.name === screenInfo.name : (Quickshell.screens[0] === screenInfo);
        }
        readonly property bool appsGridShown: ui.pop === "spot" && ui.spMode === "apps"
        property bool appsGridOwned: false
        function syncAppsGridFlag(shown) {
            if (shown === appsGridOwned) return;
            appsGridOwned = shown;
            var sock = Hyprland.requestSocketPath;
            if (!sock) return;
            HyprlandRequest.requestAsync(sock,
                "eval _G.lerp_apps_grid_open = " + (shown ? "true" : "false"));
        }
        onAppsGridShownChanged: syncAppsGridFlag(appsGridShown)
        Component.onDestruction: if (appsGridOwned) syncAppsGridFlag(false)
        readonly property bool menuKeys: pop === "system" || pop === "app" || pop === "tray"
        readonly property bool toastsShown: toastScreen && host.notifToasts.count > 0 && pop !== "cc" && !(cc && cc.visible)

        Connections {
            target: host
            function onPopoverOpened(screenName, popName) {
                if (screenName !== screenInfo.name && ui.pop !== "") ui.pop = "";
            }
            function onCcRequest(open) {
                if (!host.ccEnabled) {
                    if (ui.pop === "cc") ui.pop = "";
                    return;
                }
                if (!ui.toastScreen) {
                    if (ui.pop === "cc") ui.pop = "";
                    return;
                }
                if (open && ui.pop !== "cc") {
                    host.popoverOpened(screenInfo.name, "cc");
                    ui.pop = "cc";
                } else {
                    ui.pop = "";
                }
            }
            function onActiveWinChanged() { if (ui.isMenu) ui.menuModel = host.menuModelFor(ui.pop); }
            function onSpotRequestChanged() {
                if (!ui.toastScreen) {
                    if (ui.pop === "spot") ui.pop = "";
                    return;
                }
                var want = host.spotWant;
                if (ui.pop === "spot") {
                    if (want === "home" || want === ui.spMode) ui.pop = "";
                    else ui.spSetMode(want);
                } else {
                    ui.spReqCalm = (want === "clip" || want === "emoji");
                    ui.spReqDirect = (want !== "home");
                    ui.openPop("spot", 0);
                    if (want !== "home") ui.spSetMode(want);
                }
            }
            function onSpotQueryRequested(q) {
                if (!ui.toastScreen) {
                    if (ui.pop === "spot") ui.pop = "";
                    return;
                }
                if (ui.pop !== "spot") { ui.spReqCalm = false; ui.spReqDirect = false; ui.openPop("spot", 0); }
                ui.spDirect = false;
                ui.spMode = "home";
                if (spotWin) spotWin.setText(q);
                ui.spSetQuery(q);
                ui.spFlushQuery();
                ui.spSel = 0;
            }
            function onNotifPopRequest(open) {
                if (!ui.toastScreen) {
                    if (ui.pop === "notif") ui.pop = "";
                    return;
                }
                if (open) ui.openPop("notif", win.screenW - 60); else if (ui.pop === "notif") ui.pop = "";
            }
            function onNotifPopToggleRequested() {
                if (!ui.toastScreen) {
                    if (ui.pop === "notif") ui.pop = "";
                    return;
                }
                if (ui.pop === "notif") ui.pop = "";
                else ui.openPop("notif", win.screenW - 60);
            }
            function onSpotCloseAppsRequested() {
                if (ui.pop === "spot" && ui.spMode === "apps") ui.pop = "";
            }
            function onWifiJoinRequested(ssid) {
                if (!ui.toastScreen) return;
                ui.requestWifiJoin(ssid);
            }
            function onWifiNetsChanged() { ui.applyPendingWifiJoin(); }
        }

        function openTray(item, x) {
            if (!item || !item.hasMenu) return;
            if (pop === "tray" && trayItem === item) { pop = ""; return; }
            trayStack = [];
            trayItem = item;
            menuX = x; trayX = x;
            win.syncLatchedW(x);
            host.popoverOpened(screenInfo.name, "tray");
            pop = "tray";
        }

        function wifiPick(n) {
            if (host.wifiBusy !== "" || host.wifiDisconnecting) return;
            if (n.inUse) { host.disconnectWifi(); return; }
            if (n.secure && !n.saved) { wifiPrompt = (wifiPrompt === n.ssid) ? "" : n.ssid; return; }
            wifiPrompt = "";
            host.connectWifi(n.ssid, "");
        }
        function wifiSubmit(ssid, pw) {
            if (pw === "") { host.setWifiError(I18n.tr("Enter the password.")); return; }
            wifiPrompt = "";
            host.connectWifi(ssid, pw);
        }
        // Pending join requested by Settings waits until the scan lists the SSID.
        function applyPendingWifiJoin() {
            if (pendingWifiJoin === "") return;
            for (var i = 0; i < host.wifiNets.length; i++) {
                if (host.wifiNets[i].ssid !== pendingWifiJoin) continue;
                var n = host.wifiNets[i];
                pendingWifiJoin = "";
                if (n.inUse) return;
                if (n.secure && !n.saved) { wifiPrompt = n.ssid; return; }
                wifiPrompt = "";
                host.connectWifi(n.ssid, "");
                return;
            }
        }
        function requestWifiJoin(ssid) {
            var s = String(ssid === undefined || ssid === null ? "" : ssid).trim();
            if (s === "") return;
            if (!host.wifiPresent) return;
            if (!host.barEnabled && !host.ccEnabled) return;
            host.clearWifiError();
            host.scanWifi();
            var useCc = (!host.barEnabled || pop === "cc") && host.ccEnabled;
            if (useCc) {
                if (pop !== "cc") {
                    host.popoverOpened(screenInfo.name, "cc");
                    pop = "cc";
                }
                ccPage = "wifi";
            } else if (pop !== "wifi") {
                var wx = ui.stripRef ? ui.stripRef.wifiAnchorX() : -1;
                ui.openPop("wifi", wx >= 0 ? wx : win.screenW - 60);
            }
            wifiPrompt = "";
            pendingWifiJoin = s;
            ui.applyPendingWifiJoin();
        }

        property string spMode: "home"
        property string spQuery: ""
        property string spQueryPending: ""
        property string spHoverLabel: ""
        property int spSel: 0
        property var spExpanded: ({})
        property bool clipMenu: false
        property bool spCalm: false
        property bool spReqCalm: false
        property bool spDirect: false
        property bool spReqDirect: false
        property int emCat: 0
        property bool spHover: false
        readonly property int emCols: 12
        readonly property bool spFull: spMode === "apps" || spMode === "actions" || spMode === "clip" || spMode === "emoji"
        property var spResults: spMode === "apps" ? host.appItems(spQuery, 200)
                                : (spMode === "actions" ? host.actionItems(spQuery)
                                : (spMode === "clip" ? host.clipFiltered(spQuery)
                                : (spMode === "emoji" ? host.emojiItems(spQuery, emCat)
                                : (spQuery.trim() === "" ? [] : host.homeItems(spQuery).concat(host.pluginSearchItems(spQuery))))))
        // Coalesce rapid typing before querying providers; key actions flush immediately.
        Timer {
            id: spQueryTimer
            interval: 90
            repeat: false
            onTriggered: ui.spFlushQuery()
        }
        function spFlushQuery() {
            spQueryTimer.stop();
            if (spQuery === spQueryPending) return;
            spQuery = spQueryPending;
            spSel = 0;
            armed = "";
        }
        function spSetQuery(q) {
            spQueryPending = q;
            spHoverLabel = "";
            spSel = 0;
            armed = "";
            if (q.trim() === "") { spQueryTimer.stop(); if (spQuery !== "") spQuery = ""; return; }
            spQueryTimer.restart();
        }
        function spSetMode(m) {
            spQueryTimer.stop(); spMode = m; spQuery = ""; spQueryPending = ""; spHoverLabel = ""; spSel = 0; armed = ""; clipMenu = false;
            if (spotWin) spotWin.clearInputs();
            if (m === "clip") host.clipRefresh();
            if (m === "emoji") {
                host.emojiEnsure();
                emCat = host.emojiRecent.length > 0 ? 0 : 1;
            }
            if (spotWin) spotWin.restartFocus();
        }
        // Reset after Spotlight finishes closing without grabbing focus, so the next open starts in home layout.
        function spResetClosed() {
            var curText = spotWin ? spotWin.inputText : "";
            if (spMode === "home" && !spDirect && spQuery === "" && spQueryPending === "" && curText === "" && !clipMenu && armed === "" && spHoverLabel === "") return;
            spQueryTimer.stop(); spMode = "home"; spDirect = false; spQuery = ""; spQueryPending = ""; spHoverLabel = ""; spSel = 0; spExpanded = ({}); armed = ""; clipMenu = false;
            if (spotWin) spotWin.clearInputs();
        }
        function spEscape() {
            if (clipMenu) clipMenu = false;
            else if (spotWin && spotWin.dismissModeOverlay()) return;
            else if (spQuery !== "" || spQueryPending !== "") { if (spotWin) spotWin.clearInputs(); spQueryTimer.stop(); spQuery = ""; spQueryPending = ""; }
            else if (spDirect) pop = "";
            else if (spMode !== "home") spSetMode("home");
            else pop = "";
        }
        function spMove(d) {
            var n = spResults.length;
            if (n > 0) spSel = (Math.min(spSel, n - 1) + d + n) % n;
        }
        function spActivate(i) {
            var it = spResults[i];
            if (!it) return;
            if (it.confirm === true && armed !== it.title) { armed = it.title; return; }
            pop = "";
            if (it.run) it.run();
        }
        function spEnter() {
            var n = spResults.length;
            if (n === 0) return;
            var i = Math.max(0, Math.min(spSel, n - 1));
            if (spMode === "emoji") {
                var em = spResults[i];
                if (em) { pop = ""; host.emojiPick(em); }
            } else spActivate(i);
        }
        function spKey(ev) {
            var k = ev.key;
            // Return / arrows must see the query that is in the field,
            // not the debounced one from the previous keystroke.
            if (k !== Qt.Key_Escape) ui.spFlushQuery();
            var n = spResults.length;
            if (k === Qt.Key_Escape) { spEscape(); ev.accepted = true; }
            else if (spMode === "emoji" && (k === Qt.Key_Left || k === Qt.Key_Right || k === Qt.Key_Up || k === Qt.Key_Down)) {
                var d = k === Qt.Key_Left ? -1 : (k === Qt.Key_Right ? 1 : (k === Qt.Key_Up ? -emCols : emCols));
                if (n > 0) spSel = Math.max(0, Math.min(n - 1, Math.min(spSel, n - 1) + d));
                ev.accepted = true;
            }
            else if (spMode === "emoji" && (k === Qt.Key_Tab || k === Qt.Key_Backtab)) {
                if (spQuery.trim() === "") { emCat = (emCat + (k === Qt.Key_Tab ? 1 : 9)) % 10; spSel = 0; }
                ev.accepted = true;
            }
            else if (k === Qt.Key_Down) { spMove(1); ev.accepted = true; }
            else if (k === Qt.Key_Up) { spMove(-1); ev.accepted = true; }
            else if (spMode === "clip" && k === Qt.Key_Delete) {
                if (n > 0) host.clipDelete(spResults[Math.min(spSel, n - 1)]);
                ev.accepted = true;
            }
            else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                if (spMode === "clip" && (ev.modifiers & Qt.ShiftModifier) && n > 0) {
                    var it = spResults[Math.min(spSel, n - 1)];
                    pop = "";
                    host.clipPick(it, false);       // Shift+Return: copy only, don't paste
                } else spEnter();
                ev.accepted = true;
            }
        }
        function spToggleSection(name) {
            var o = {};
            for (var k in spExpanded) o[k] = spExpanded[k];
            o[name] = !o[name];
            spExpanded = o;
        }
        readonly property bool menuLead: {
            for (var i = 0; i < menuModel.length; i++) if (menuModel[i].checked !== undefined || menuModel[i].glyph !== undefined) return true;
            return false;
        }
        readonly property bool isMenu: ["system", "app"].indexOf(pop) >= 0
        readonly property bool anyVisible: (cc && cc.visible) || (cal && cal.visible) || (wifiPop && wifiPop.visible) || (btPop && btPop.visible) || (trayPop && trayPop.visible) || (notifPop && notifPop.visible) || toastArea.visible || (volPop && volPop.visible) || (kbPop && kbPop.visible)
        // Bottom edge of any open popover overlapping the toast column so toasts slide beneath it.
        readonly property real toastPopBottom: {
            if (pop === "" || pop === "spot" || pop === "cc" || isMenu) return 0;
            var items = [cal, wifiPop, btPop, trayPop, volPop, kbPop], b = 0;
            for (var i = 0; i < items.length; i++) {
                var it = items[i];
                if (!it || !it.visible) continue;
                if (it.x < toastArea.x + toastArea.width && it.x + it.width > toastArea.x)
                    b = Math.max(b, it.y + it.height);
            }
            return b;
        }
        onPopChanged: {
            armed = "";
            wifiPrompt = "";
            pendingWifiJoin = "";
            spHoverLabel = "";
            if (pop !== "cc") { ccEdit = false; ccPage = ""; }
            var notifShown = pop === "notif";
            host.notifSetOpen(notifShown);
            if (notifShown) host.notifMarkRead();
            if (pop === "vol") AudioService.audioTick++;
            if (pop === "wifi") { host.clearWifiError(); host.scanWifi(); }
            if (pop === "bt") { host.clearBtError(); host.scanBt(); host.refreshBt(); }
            if (pop !== "bt" && !(pop === "cc" && ccPage === "bt")) host.stopBtScan();
            if (pop !== "wifi" && !(pop === "cc" && ccPage === "wifi")) host.stopWifiScan();
            if (pop === "spot") {
                spQueryTimer.stop(); spMode = "home"; spQuery = ""; spQueryPending = ""; spSel = 0; spExpanded = ({}); clipMenu = false;
                if (spotWin) {
                    spotWin.clearInputs();
                    spotWin.restartFocus();
                }
            }
        }
        function hasHardwareFor(name) {
            return (name !== "wifi" || host.wifiPresent) && (name !== "bt" || host.btPresent);
        }
        function openPop(name, x) {
            if (!hasHardwareFor(name))
                return;
            if (pop === name) {
                if (name === "cc" && ccPage !== "") { ccPage = ""; return; }
                pop = "";
                return;
            }
            if (name === "spot") {
                spCalm = spReqCalm; spReqCalm = false;
                spDirect = spReqDirect; spReqDirect = false;
            }
            menuX = x;
            if (["wifi", "bt", "vol", "kb"].indexOf(name) >= 0) win.syncLatchedW(x);
            else if (["cc", "cal", "notif"].indexOf(name) >= 0) win.syncLatchedW(win.screenW);
            if (["system", "app"].indexOf(name) >= 0) menuDropX = x;
            if (["system", "app"].indexOf(name) >= 0) host.refreshActive();
            if (["system", "app"].indexOf(name) >= 0) menuModel = host.menuModelFor(name);
            if (name === "cal") { var d = new Date(); calYear = d.getFullYear(); calMonth = d.getMonth(); }
            if (name === "kb") KeyboardLayoutService.refresh();
            if (name !== "") host.popoverOpened(screenInfo.name, name);
            pop = name;
        }
        function hoverPop(name, x) {
            if (!isMenu || name === pop) return;
            menuX = x; menuDropX = x;
            menuModel = host.menuModelFor(name);
            pop = name;
        }
        function calCells() {
            var first = new Date(calYear, calMonth, 1);
            var off = (first.getDay() - (host.weekStartsMonday ? 1 : 0) + 7) % 7;
            var today = new Date(), out = [];
            for (var i = 0; i < 42; i++) {
                var d = new Date(calYear, calMonth, 1 - off + i);
                out.push({ n: d.getDate(), cur: d.getMonth() === calMonth,
                           today: d.getFullYear() === today.getFullYear() && d.getMonth() === today.getMonth() && d.getDate() === today.getDate() });
            }
            return out;
        }
        function shiftMonth(delta) {
            var d = new Date(calYear, calMonth + delta, 1);
            calYear = d.getFullYear(); calMonth = d.getMonth();
        }
        readonly property var calData: { host.currentDate; return calLoader.active ? calCells() : []; }

        PopoverLoader {
            id: volPopLoader
            wantOpen: ui.pop === "vol"
            unloadMs: 30000
            sourceComponent: Component { VolumePopover { host: win.host; panel: ui; barPal: pal } }
        }
        PopoverLoader {
            id: kbPopLoader
            wantOpen: ui.pop === "kb"
            unloadMs: 30000
            sourceComponent: Component { KeyboardPopover { host: win.host; panel: ui; barPal: pal } }
        }

        // Target-bound masks avoid updating the Wayland input region mid-animation.
        component PopoverMask: Item {
            property var target: null
            property int pad: 0
            readonly property bool active: !!(target && target.visible)
            readonly property real ps: win.barPopupScale
            readonly property real rawW: active ? Math.ceil(target.width * ps) : 0
            readonly property real rawH: active ? Math.ceil(target.height * ps) : 0
            readonly property real rawX: active ? Math.round(target.x + target.width - rawW) : 0
            readonly property real rawY: active ? Math.round(target.y) : 0
            x: active ? Math.max(0, rawX - pad) : 0
            y: active ? Math.max(0, rawY - pad) : 0
            width: active ? Math.min(ui.width - x, rawW + pad * 2) : 0
            height: active ? Math.min(ui.height - y, rawH + pad * 2) : 0
        }
        Item {
            id: toastMask
            readonly property real topY: Math.min(toastArea.y, toastArea.targetY)
            readonly property real botY: Math.max(toastArea.y, toastArea.targetY) + toastArea.height
            x: toastArea.x
            y: Math.floor(topY)
            width: toastArea.visible ? toastArea.width : 0
            height: toastArea.visible ? Math.ceil(Math.max(0, botY - topY)) : 0
        }
        Item {
            id: notifMask
            readonly property var np: ui.notifPop
            readonly property bool active: !!(np && np.visible)
            x: active ? Math.round(np.dstX) : 0
            y: active ? Math.round(np.dstY) : 0
            width: active ? Math.ceil(ui.width - np.dstX) : 0
            height: active ? Math.ceil(Math.max(np.fullH, np.targetH) * np.ps) : 0
        }
        PopoverMask { id: ccMask; target: ui.cc; pad: 12 }
        PopoverMask { id: calMask; target: ui.cal }
        NotificationToasts { id: toastArea; host: win.host; panel: ui; barPal: pal }
        PopoverLoader {
            id: notifPopLoader
            wantOpen: ui.pop === "notif"
            unloadMs: 30000
            sourceComponent: Component { NotificationCenter { host: win.host; panel: ui; barPal: pal } }
        }
        PopoverLoader {
            id: trayPopLoader
            wantOpen: ui.pop === "tray"
            unloadMs: 30000
            sourceComponent: Component { TrayMenuPopover { host: win.host; panel: ui; barPal: panelPal } }
        }
        PopoverLoader {
            id: wifiPopLoader
            wantOpen: ui.pop === "wifi"
            unloadMs: 30000
            sourceComponent: Component { WifiPopover { host: win.host; panel: ui; barPal: pal } }
        }
        PopoverLoader {
            id: btPopLoader
            wantOpen: ui.pop === "bt"
            unloadMs: 30000
            sourceComponent: Component { BluetoothPopover { host: win.host; panel: ui; barPal: pal } }
        }
        PopoverLoader {
            id: calLoader
            wantOpen: ui.pop === "cal"
            unloadMs: 30000
            sourceComponent: Component { CalendarPopover { host: win.host; panel: ui; barPal: pal } }
        }
        PopoverLoader {
            id: ccLoader
            wantOpen: ui.pop === "cc"
            unloadMs: 30000
            sourceComponent: Component { ControlCenter { host: win.host; panel: ui; barPal: ccPal } }
        }
    }
}
