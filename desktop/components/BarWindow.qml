pragma ComponentBehavior: Bound
import QtQuick
import UI
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import Lerp.Core
import Lerp.System

PanelWindow {
    id: win
    required property var host
    required property ShellScreen screenInfo
    property alias panelRef: ui
    required property var panelPal
    required property var pal
    required property var ccPal
    property var spotWin: null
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
    function widthForAnchor(anchorX: real): int {
        if (anchorX > 0 && anchorX < screenW)
            return Math.min(Math.round(screenW), Math.ceil(screenW - Math.max(0, anchorX - 180 * barPopupScale) + 16));
        return baseRightW;
    }
    readonly property int neededRightW: widthForAnchor(activeAnchorX)
    // Keep surface width stable while a popover animates, but allow growing (or updating when only toasts are shown) so popovers never clip.
    property int latchedW: baseRightW
    function syncLatchedW(nextAnchorX: var): void {
        var target = Math.max(baseRightW, nextAnchorX !== undefined ? widthForAnchor(Number(nextAnchorX)) : neededRightW);
        var noRightPop = !visible || ui.pop === "" || ui.pop === "spot" || ui.isMenu;
        if (noRightPop || target > latchedW)
            latchedW = target;
    }
    onVisibleChanged: {
        if (!visible) latchedW = Math.max(baseRightW, neededRightW);
    }
    onNeededRightWChanged: syncLatchedW(undefined)
    onBaseRightWChanged: syncLatchedW(undefined)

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
            readonly property Item leftMenuPop: leftMenuPopLoader.item as Item
            screen: win.screenInfo
            anchors { left: true; top: true }
            implicitWidth: Math.min(Math.round(win.screenW), Math.ceil(440 * win.barPopupScale))
            implicitHeight: win.fullPopH
            color: "transparent"
            visible: ui.isMenu || (leftMenuPop !== null && leftMenuPop.visible)
            exclusionMode: ExclusionMode.Normal
            exclusiveZone: 0
            WlrLayershell.namespace: "lerp-bar"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.margins.top: -win.barH
            WlrLayershell.keyboardFocus: ui.isMenu ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            mask: Region {
                Region { item: leftMenuWin.leftMenuPop && leftMenuWin.leftMenuPop.visible ? leftMenuWin.leftMenuPop : null }
            }

            Item {
                id: leftMenuHost
                anchors.fill: parent
            }

            Loader {
                id: leftMenuPopLoader
                onLoaded: if (leftMenuWin.leftMenuPop) leftMenuWin.leftMenuPop.parent = leftMenuHost
                Component.onCompleted: setSource(Qt.resolvedUrl("MenuPopover.qml"), { host: win.host, panel: ui, barPal: win.panelPal })
                Binding {
                    target: leftMenuPopLoader.item
                    property: "barPal"
                    value: win.panelPal
                    when: leftMenuPopLoader.item !== null
                }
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
            readonly property real ccW: ui.ccItem ? ui.ccItem.width : (win.host.ccStyle === "grouped" ? 312 : 292)
            readonly property real ccScreenLeftX: win.screenW - 12 - Math.ceil(ccW * ps)
            readonly property real ccScreenTopY: win.barH + 8
            readonly property real galW: Math.min(820, Math.max(600, Math.round((ccScreenLeftX - 48) / Math.max(0.5, ps))))
            readonly property real galH: Math.min(680, Math.max(460, Math.round((win.screenH - ccScreenTopY - 120) / Math.max(0.5, ps))))

            property var dragItem: null
            property real ghostX: 0
            property real ghostY: 0

            function ccLocalPoint(sx: real, sy: real): point {
                var s = Math.max(0.5, ps);
                return Qt.point((sx - ccScreenLeftX) / s, (sy - ccScreenTopY) / s);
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

                Loader {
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
                    readonly property string demiFont: Theme.fontForWeight(Font.DemiBold, win.host.boldFontFamily)
                    width: ccGalleryWin.galW
                    height: ccGalleryWin.galH
                    scale: ccGalleryWin.ps * animScale
                    transformOrigin: Item.TopLeft
                    x: targetX + (1 - ccGalleryWin.openT) * (width * ccGalleryWin.ps * 0.03 + 22 * ccGalleryWin.ps)
                    y: targetY + (1 - ccGalleryWin.openT) * (height * ccGalleryWin.ps * 0.03 + 10 * ccGalleryWin.ps)
                    opacity: Math.max(0.0, Math.min(1.0, ccGalleryWin.openT))
                    enabled: ccGalleryWin.opening

                    Component.onCompleted: setSource(Qt.resolvedUrl("controlcenter/CCEditGallery.qml"), {
                        catalog: win.host.ccCatalog || [],
                        inPlanMap: ui.cc ? ui.cc.committedPlanMap : ({}),
                        demiFont: galleryCard.demiFont,
                        dragRoot: ccGalleryCanvas,
                        draggingId: ccGalleryWin.dragItem ? ccGalleryWin.dragItem.id : ""
                    })

                    Binding {
                        target: galleryCard.item
                        property: "catalog"
                        value: win.host.ccCatalog || []
                        when: galleryCard.item !== null
                    }
                    Binding {
                        target: galleryCard.item
                        property: "inPlanMap"
                        value: ui.cc ? ui.cc.committedPlanMap : ({})
                        when: galleryCard.item !== null
                    }
                    Binding {
                        target: galleryCard.item
                        property: "demiFont"
                        value: galleryCard.demiFont
                        when: galleryCard.item !== null
                    }
                    Binding {
                        target: galleryCard.item
                        property: "draggingId"
                        value: ccGalleryWin.dragItem ? ccGalleryWin.dragItem.id : ""
                        when: galleryCard.item !== null
                    }

                    Connections {
                        target: galleryCard.item
                        ignoreUnknownSignals: true
                        function onControlAdded(id: string): void {
                            if (ui.cc) ui.cc.sizeMenuTileId = "";
                            win.host.ccAdd(id);
                        }
                        function onDragStarted(item: var, sx: real, sy: real): void {
                            ccGalleryWin.dragItem = item;
                            ccGalleryWin.ghostX = sx;
                            ccGalleryWin.ghostY = sy;
                            if (ui.cc) {
                                var lp = ccGalleryWin.ccLocalPoint(sx, sy);
                                ui.cc.startExternalAddDrag(item, lp.x, lp.y);
                            }
                        }
                        function onDragMoved(sx: real, sy: real): void {
                            ccGalleryWin.ghostX = sx;
                            ccGalleryWin.ghostY = sy;
                            if (ui.cc) {
                                var lp = ccGalleryWin.ccLocalPoint(sx, sy);
                                ui.cc.updateAddDrag(lp.x, lp.y);
                            }
                        }
                        function onDragEnded(id: string, sx: real, sy: real): void {
                            ccGalleryWin.dragItem = null;
                            if (ui.cc) {
                                var lp = ccGalleryWin.ccLocalPoint(sx, sy);
                                ui.cc.endExternalAddDrag(id, lp.x, lp.y);
                            }
                        }
                        function onDragCanceled(): void {
                            ccGalleryWin.dragItem = null;
                            if (ui.cc) ui.cc.clearEditPreview();
                        }
                        function onResetClicked(): void {
                            if (ui.cc) ui.cc.clearEditPreview();
                            win.host.ccReset();
                        }
                        function onDoneClicked(): void {
                            if (ui.cc) ui.cc.clearEditPreview();
                            ui.ccEdit = false;
                        }
                    }
                }

                // Floating drag preview rendered with CCPreviewTile (no BackdropShape so gallery Kawase stays intact).
                Loader {
                    id: dragPreviewLoader
                    visible: ccGalleryWin.dragItem !== null
                    active: ccGalleryWin.dragItem !== null
                    z: 50
                    readonly property int gw: ccGalleryWin.dragItem ? (ccGalleryWin.dragItem.w || 1) : 1
                    readonly property int gh: ccGalleryWin.dragItem ? (ccGalleryWin.dragItem.h || 1) : 1
                    readonly property real cornerR: (gw > 1 && gh > 1) ? 28 : ((gw === 4 && gh === 1) ? 26 : 32)
                    readonly property color tintCol: Theme.dark
                        ? Qt.rgba(0.24, 0.25, 0.28, 0.80)
                        : Qt.rgba(0.18, 0.19, 0.22, 0.68)
                    readonly property real bodyOp: Theme.dark ? 0.80 : 0.68
                    width: gw * 64 + Math.max(0, gw - 1) * 12
                    height: gh * 64 + Math.max(0, gh - 1) * 12
                    scale: ccGalleryWin.ps
                    transformOrigin: Item.Center
                    x: ccGalleryWin.ghostX - width * 0.5
                    y: ccGalleryWin.ghostY - height * 0.5
                    onActiveChanged: {
                        if (active) {
                            setSource(Qt.resolvedUrl("controlcenter/CCPreviewTile.qml"), {
                                item: ccGalleryWin.dragItem,
                                demiFont: galleryCard.demiFont,
                                cornerRadius: dragPreviewLoader.cornerR,
                                glassTintColor: dragPreviewLoader.tintCol,
                                glassBodyOpacity: dragPreviewLoader.bodyOp,
                                glassRim: 0.72,
                                hoverFactor: 0.5,
                                shadowAlpha: 0.42,
                                shadowSpread: 12,
                                shadowOffsetY: 5
                            });
                        } else {
                            setSource("");
                        }
                    }
                    Binding {
                        target: dragPreviewLoader.item
                        property: "item"
                        value: ccGalleryWin.dragItem
                        when: dragPreviewLoader.item !== null
                    }
                    Binding {
                        target: dragPreviewLoader.item
                        property: "demiFont"
                        value: galleryCard.demiFont
                        when: dragPreviewLoader.item !== null
                    }
                    Binding {
                        target: dragPreviewLoader.item
                        property: "cornerRadius"
                        value: dragPreviewLoader.cornerR
                        when: dragPreviewLoader.item !== null
                    }
                    Binding {
                        target: dragPreviewLoader.item
                        property: "glassTintColor"
                        value: dragPreviewLoader.tintCol
                        when: dragPreviewLoader.item !== null
                    }
                    Binding {
                        target: dragPreviewLoader.item
                        property: "glassBodyOpacity"
                        value: dragPreviewLoader.bodyOp
                        when: dragPreviewLoader.item !== null
                    }
                }
            }
        }
    }

    // Lazy popover loader; stays mounted briefly so exit fades finish.
    component PopoverLoader: Loader {
        id: popLoader
        property bool wantOpen: false
        property int unloadMs: 420
        property bool keepAlive: false
        property url popSource: ""
        property var popHost: null
        property Item popPanel: null
        property var popPal: null
        readonly property Item quickItem: item as Item
        z: 10
        active: wantOpen || keepAlive
        onActiveChanged: {
            if (popSource.toString() === "") return;
            if (active)
                setSource(popSource, { host: popHost, panel: popPanel, barPal: popPal });
            else
                setSource("");
        }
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
        Binding {
            target: popLoader.item
            property: "barPal"
            value: popLoader.popPal
            when: popLoader.item !== null && popLoader.popSource.toString() !== ""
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
        readonly property Item ccItem: ccLoader.quickItem
        readonly property Item cal: calLoader.quickItem
        readonly property var notifPop: notifPopLoader.item
        readonly property Item notifItem: notifPopLoader.quickItem
        readonly property Item kbPop: kbPopLoader.quickItem
        readonly property Item volPop: volPopLoader.quickItem
        readonly property Item trayPop: trayPopLoader.quickItem
        readonly property Item wifiPop: wifiPopLoader.quickItem
        readonly property Item btPop: btPopLoader.quickItem

        ScreenBar {
            id: screenBar
            host: win.host
            screenName: win.screenInfo.name
        }
        readonly property alias screenBar: screenBar
        property BarStrip stripRef: null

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
            if (ccPage !== "bt") win.host.stopBtScan();
            if (ccPage !== "wifi") win.host.stopWifiScan(); else win.host.scanWifi();
            if (ccPage === "display") win.host.refreshBrightness();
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
                    win.host.setWifiError(I18n.tr("Network not found: ") + s);
            }
        }
        property SystemTrayItem trayItem: null
        property var trayStack: []
        // Refresh app audio streams reactively when PipeWire nodes or AudioService devices change while open.
        Connections {
            target: Pipewire.nodes
            enabled: ui.pop === "vol"
            ignoreUnknownSignals: true
            function onValuesChanged(): void { AudioService.audioTick++; }
        }
        Connections {
            target: AudioService
            enabled: ui.pop === "vol"
            ignoreUnknownSignals: true
            function onSinkChanged(): void { AudioService.audioTick++; }
            function onAudioOutputsChanged(): void { AudioService.audioTick++; }
            function onAudioInputsChanged(): void { AudioService.audioTick++; }
        }
        readonly property bool toastScreen: {
            if (Quickshell.screens.length <= 1) return true;
            var fm = Hyprland.focusedMonitor;
            if (fm && fm.name) return fm.name === win.screenInfo.name;
            var ps = win.host.primaryScreen();
            return ps ? ps.name === win.screenInfo.name : (Quickshell.screens[0] === win.screenInfo);
        }
        readonly property bool appsGridShown: ui.pop === "spot" && ui.spMode === "apps"
        property bool appsGridOwned: false
        function syncAppsGridFlag(shown: bool): void {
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
        readonly property bool toastsShown: toastScreen && win.host.notifToasts.count > 0 && pop !== "cc" && !(ccItem && ccItem.visible)

        Connections {
            target: win.host
            function onPopoverOpened(screenName: string, popName: string): void {
                if (screenName !== win.screenInfo.name && ui.pop !== "") ui.pop = "";
            }
            function onCcRequest(open: bool): void {
                if (!win.host.ccEnabled) {
                    if (ui.pop === "cc") ui.pop = "";
                    return;
                }
                if (!ui.toastScreen) {
                    if (ui.pop === "cc") ui.pop = "";
                    return;
                }
                if (open && ui.pop !== "cc") {
                    win.host.popoverOpened(win.screenInfo.name, "cc");
                    ui.pop = "cc";
                } else {
                    ui.pop = "";
                }
            }
            function onActiveWinChanged(): void { if (ui.isMenu) ui.menuModel = win.host.menuModelFor(ui.pop); }
            function onSpotRequestChanged(): void {
                if (!ui.toastScreen) {
                    if (ui.pop === "spot") ui.pop = "";
                    return;
                }
                var want = win.host.spotWant;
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
            function onSpotQueryRequested(q: string): void {
                if (!ui.toastScreen) {
                    if (ui.pop === "spot") ui.pop = "";
                    return;
                }
                if (ui.pop !== "spot") { ui.spReqCalm = false; ui.spReqDirect = false; ui.openPop("spot", 0); }
                ui.spDirect = false;
                ui.spMode = "home";
                if (win.spotWin) win.spotWin.setText(q);
                ui.spSetQuery(q);
                ui.spFlushQuery();
                ui.spSel = 0;
            }
            function onNotifPopRequest(open: bool): void {
                if (!ui.toastScreen) {
                    if (ui.pop === "notif") ui.pop = "";
                    return;
                }
                if (open) ui.openPop("notif", win.screenW - 60); else if (ui.pop === "notif") ui.pop = "";
            }
            function onNotifPopToggleRequested(): void {
                if (!ui.toastScreen) {
                    if (ui.pop === "notif") ui.pop = "";
                    return;
                }
                if (ui.pop === "notif") ui.pop = "";
                else ui.openPop("notif", win.screenW - 60);
            }
            function onSpotCloseAppsRequested(): void {
                if (ui.pop === "spot" && ui.spMode === "apps") ui.pop = "";
            }
            function onWifiJoinRequested(ssid: string): void {
                if (!ui.toastScreen) return;
                ui.requestWifiJoin(ssid);
            }
            function onWifiNetsChanged(): void { ui.applyPendingWifiJoin(); }
        }

        function openTray(item: SystemTrayItem, x: real): void {
            if (!item || !item.hasMenu) return;
            if (pop === "tray" && trayItem === item) { pop = ""; return; }
            trayStack = [];
            trayItem = item;
            menuX = x; trayX = x;
            win.syncLatchedW(x);
            win.host.popoverOpened(win.screenInfo.name, "tray");
            pop = "tray";
        }

        function wifiPick(n: var): void {
            if (win.host.wifiBusy !== "" || win.host.wifiDisconnecting) return;
            if (n.inUse) { win.host.disconnectWifi(); return; }
            if (n.secure && !n.saved) { wifiPrompt = (wifiPrompt === n.ssid) ? "" : n.ssid; return; }
            wifiPrompt = "";
            win.host.connectWifi(n.ssid, "");
        }
        function wifiSubmit(ssid: string, pw: string): void {
            if (pw === "") { win.host.setWifiError(I18n.tr("Enter the password.")); return; }
            wifiPrompt = "";
            win.host.connectWifi(ssid, pw);
        }
        // Pending join requested by Settings waits until the scan lists the SSID.
        function applyPendingWifiJoin(): void {
            if (pendingWifiJoin === "") return;
            for (var i = 0; i < win.host.wifiNets.length; i++) {
                if (win.host.wifiNets[i].ssid !== pendingWifiJoin) continue;
                var n = win.host.wifiNets[i];
                pendingWifiJoin = "";
                if (n.inUse) return;
                if (n.secure && !n.saved) { wifiPrompt = n.ssid; return; }
                wifiPrompt = "";
                win.host.connectWifi(n.ssid, "");
                return;
            }
        }
        function requestWifiJoin(ssid: var): void {
            var s = String(ssid === undefined || ssid === null ? "" : ssid).trim();
            if (s === "") return;
            if (!win.host.wifiPresent) return;
            if (!win.host.barEnabled && !win.host.ccEnabled) return;
            win.host.clearWifiError();
            win.host.scanWifi();
            var useCc = (!win.host.barEnabled || pop === "cc") && win.host.ccEnabled;
            if (useCc) {
                if (pop !== "cc") {
                    win.host.popoverOpened(win.screenInfo.name, "cc");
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
        property var spResults: spMode === "apps" ? win.host.appItems(spQuery, 200)
                                : (spMode === "actions" ? win.host.actionItems(spQuery)
                                : (spMode === "clip" ? win.host.clipFiltered(spQuery)
                                : (spMode === "emoji" ? win.host.emojiItems(spQuery, emCat)
                                : (spQuery.trim() === "" ? [] : win.host.homeItems(spQuery).concat(win.host.pluginSearchItems(spQuery))))))
        // Coalesce rapid typing before querying providers; key actions flush immediately.
        Timer {
            id: spQueryTimer
            interval: 90
            repeat: false
            onTriggered: ui.spFlushQuery()
        }
        function spFlushQuery(): void {
            spQueryTimer.stop();
            if (spQuery === spQueryPending) return;
            spQuery = spQueryPending;
            spSel = 0;
            armed = "";
        }
        function spSetQuery(q: string): void {
            spQueryPending = q;
            spHoverLabel = "";
            spSel = 0;
            armed = "";
            if (q.trim() === "") { spQueryTimer.stop(); if (spQuery !== "") spQuery = ""; return; }
            spQueryTimer.restart();
        }
        function spSetMode(m: string): void {
            spQueryTimer.stop(); spMode = m; spQuery = ""; spQueryPending = ""; spHoverLabel = ""; spSel = 0; armed = ""; clipMenu = false;
            if (win.spotWin) win.spotWin.clearInputs();
            if (m === "clip") win.host.clipRefresh();
            if (m === "emoji") {
                win.host.emojiEnsure();
                emCat = win.host.emojiRecent.length > 0 ? 0 : 1;
            }
            if (win.spotWin) win.spotWin.restartFocus();
        }
        // Reset after Spotlight finishes closing without grabbing focus, so the next open starts in home layout.
        function spResetClosed(): void {
            var curText = win.spotWin ? win.spotWin.inputText : "";
            if (spMode === "home" && !spDirect && spQuery === "" && spQueryPending === "" && curText === "" && !clipMenu && armed === "" && spHoverLabel === "") return;
            spQueryTimer.stop(); spMode = "home"; spDirect = false; spQuery = ""; spQueryPending = ""; spHoverLabel = ""; spSel = 0; spExpanded = ({}); armed = ""; clipMenu = false;
            if (win.spotWin) win.spotWin.clearInputs();
        }
        function spEscape(): void {
            if (clipMenu) clipMenu = false;
            else if (win.spotWin && win.spotWin.dismissModeOverlay()) return;
            else if (spQuery !== "" || spQueryPending !== "") { if (win.spotWin) win.spotWin.clearInputs(); spQueryTimer.stop(); spQuery = ""; spQueryPending = ""; }
            else if (spDirect) pop = "";
            else if (spMode !== "home") spSetMode("home");
            else pop = "";
        }
        function spMove(d: int): void {
            var n = spResults.length;
            if (n > 0) spSel = (Math.min(spSel, n - 1) + d + n) % n;
        }
        function spActivate(i: int): void {
            var it = spResults[i];
            if (!it) return;
            if (it.confirm === true && armed !== it.title) { armed = it.title; return; }
            pop = "";
            if (it.run) it.run();
        }
        function spEnter(): void {
            var n = spResults.length;
            if (n === 0) return;
            var i = Math.max(0, Math.min(spSel, n - 1));
            if (spMode === "emoji") {
                var em = spResults[i];
                if (em) { pop = ""; win.host.emojiPick(em); }
            } else spActivate(i);
        }
        function spKey(ev: KeyEvent): void {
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
                if (n > 0) win.host.clipDelete(spResults[Math.min(spSel, n - 1)]);
                ev.accepted = true;
            }
            else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                if (spMode === "clip" && (ev.modifiers & Qt.ShiftModifier) && n > 0) {
                    var it = spResults[Math.min(spSel, n - 1)];
                    pop = "";
                    win.host.clipPick(it, false);       // Shift+Return: copy only, don't paste
                } else spEnter();
                ev.accepted = true;
            }
        }
        function spToggleSection(name: string): void {
            var o = {};
            for (var k in spExpanded) o[k] = spExpanded[k];
            o[name] = !o[name];
            spExpanded = o;
        }
        readonly property bool menuLead: {
            for (var i = 0; i < menuModel.length; i++) if (menuModel[i].checked !== undefined || menuModel[i].glyph !== undefined) return true;
            return false;
        }
        readonly property bool isMenu: pop === "system" || pop === "app"
        readonly property bool anyVisible: (ccItem && ccItem.visible) || (cal && cal.visible) || (wifiPop && wifiPop.visible) || (btPop && btPop.visible) || (trayPop && trayPop.visible) || (notifItem && notifItem.visible) || toastArea.visible || (volPop && volPop.visible) || (kbPop && kbPop.visible)
        function _popBottom(it: Item, b: real): real {
            if (!it || !it.visible) return b;
            if (it.x < toastArea.x + toastArea.width && it.x + it.width > toastArea.x)
                return Math.max(b, it.y + it.height);
            return b;
        }
        // Bottom edge of any open popover overlapping the toast column so toasts slide beneath it.
        readonly property real toastPopBottom: {
            if (pop === "" || pop === "spot" || pop === "cc" || isMenu) return 0;
            var b = 0;
            b = _popBottom(cal, b);
            b = _popBottom(wifiPop, b);
            b = _popBottom(btPop, b);
            b = _popBottom(trayPop, b);
            b = _popBottom(volPop, b);
            b = _popBottom(kbPop, b);
            return b;
        }
        onPopChanged: {
            armed = "";
            wifiPrompt = "";
            pendingWifiJoin = "";
            spHoverLabel = "";
            if (pop !== "cc") { ccEdit = false; ccPage = ""; }
            var notifShown = pop === "notif";
            win.host.notifSetOpen(notifShown);
            if (notifShown) win.host.notifMarkRead();
            if (pop === "vol") AudioService.audioTick++;
            if (pop === "wifi") { win.host.clearWifiError(); win.host.scanWifi(); }
            if (pop === "bt") { win.host.clearBtError(); win.host.scanBt(); win.host.refreshBt(); }
            if (pop !== "bt" && !(pop === "cc" && ccPage === "bt")) win.host.stopBtScan();
            if (pop !== "wifi" && !(pop === "cc" && ccPage === "wifi")) win.host.stopWifiScan();
            if (pop === "spot") {
                spQueryTimer.stop(); spMode = "home"; spQuery = ""; spQueryPending = ""; spSel = 0; spExpanded = ({}); clipMenu = false;
                if (win.spotWin) {
                    win.spotWin.clearInputs();
                    win.spotWin.restartFocus();
                }
            }
        }
        function hasHardwareFor(name: string): bool {
            return (name !== "wifi" || Boolean(win.host.wifiPresent)) && (name !== "bt" || Boolean(win.host.btPresent));
        }
        function openPop(name: string, x: real): void {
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
            if (name === "wifi" || name === "bt" || name === "vol" || name === "kb") win.syncLatchedW(x);
            else if (name === "cc" || name === "cal" || name === "notif") win.syncLatchedW(win.screenW);
            if (name === "system" || name === "app") {
                menuDropX = x;
                win.host.refreshActive();
                menuModel = win.host.menuModelFor(name);
            }
            if (name === "cal") { var d = new Date(); calYear = d.getFullYear(); calMonth = d.getMonth(); }
            if (name === "kb") KeyboardLayoutService.refresh();
            if (name !== "") win.host.popoverOpened(win.screenInfo.name, name);
            pop = name;
        }
        function hoverPop(name: string, x: real): void {
            if (!isMenu || name === pop) return;
            menuX = x; menuDropX = x;
            menuModel = win.host.menuModelFor(name);
            pop = name;
        }
        function calCells(): var {
            var first = new Date(calYear, calMonth, 1);
            var off = (first.getDay() - (win.host.weekStartsMonday ? 1 : 0) + 7) % 7;
            var today = new Date(), out = [];
            for (var i = 0; i < 42; i++) {
                var d = new Date(calYear, calMonth, 1 - off + i);
                out.push({ n: d.getDate(), cur: d.getMonth() === calMonth,
                           today: d.getFullYear() === today.getFullYear() && d.getMonth() === today.getMonth() && d.getDate() === today.getDate() });
            }
            return out;
        }
        function shiftMonth(delta: int): void {
            var d = new Date(calYear, calMonth + delta, 1);
            calYear = d.getFullYear(); calMonth = d.getMonth();
        }
        readonly property var calData: { void win.host.currentDate; return calLoader.active ? calCells() : []; }

        PopoverLoader {
            id: volPopLoader
            wantOpen: ui.pop === "vol"
            unloadMs: 30000
            popSource: Qt.resolvedUrl("VolumePopover.qml")
            popHost: win.host; popPanel: ui; popPal: win.pal
        }
        PopoverLoader {
            id: kbPopLoader
            wantOpen: ui.pop === "kb"
            unloadMs: 30000
            popSource: Qt.resolvedUrl("KeyboardPopover.qml")
            popHost: win.host; popPanel: ui; popPal: win.pal
        }

        // Target-bound masks avoid updating the Wayland input region mid-animation.
        component PopoverMask: Item {
            property Item target: null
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
            readonly property bool active: !!(ui.notifItem && ui.notifItem.visible)
            x: active ? Math.round(np.dstX) : 0
            y: active ? Math.round(np.dstY) : 0
            width: active ? Math.ceil(ui.width - np.dstX) : 0
            height: active ? Math.ceil(Math.max(np.fullH, np.targetH) * np.ps) : 0
        }
        PopoverMask { id: ccMask; target: ui.ccItem; pad: 12 }
        PopoverMask { id: calMask; target: ui.cal }
        NotificationToasts { id: toastArea; host: win.host; panel: ui; barPal: win.pal }
        PopoverLoader {
            id: notifPopLoader
            wantOpen: ui.pop === "notif"
            unloadMs: 30000
            popSource: Qt.resolvedUrl("NotificationCenter.qml")
            popHost: win.host; popPanel: ui; popPal: win.pal
        }
        PopoverLoader {
            id: trayPopLoader
            wantOpen: ui.pop === "tray"
            unloadMs: 30000
            popSource: Qt.resolvedUrl("TrayMenuPopover.qml")
            popHost: win.host; popPanel: ui; popPal: win.panelPal
        }
        PopoverLoader {
            id: wifiPopLoader
            wantOpen: ui.pop === "wifi"
            unloadMs: 30000
            popSource: Qt.resolvedUrl("WifiPopover.qml")
            popHost: win.host; popPanel: ui; popPal: win.pal
        }
        PopoverLoader {
            id: btPopLoader
            wantOpen: ui.pop === "bt"
            unloadMs: 30000
            popSource: Qt.resolvedUrl("BluetoothPopover.qml")
            popHost: win.host; popPanel: ui; popPal: win.pal
        }
        PopoverLoader {
            id: calLoader
            wantOpen: ui.pop === "cal"
            unloadMs: 30000
            popSource: Qt.resolvedUrl("CalendarPopover.qml")
            popHost: win.host; popPanel: ui; popPal: win.pal
        }
        PopoverLoader {
            id: ccLoader
            wantOpen: ui.pop === "cc"
            unloadMs: 30000
            popSource: Qt.resolvedUrl("ControlCenter.qml")
            popHost: win.host; popPanel: ui; popPal: win.ccPal
        }
    }
}
