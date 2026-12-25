pragma ComponentBehavior: Bound
import QtQuick
import UI
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Lerp.Core
import "."
import "dock"
import "DockRects.js" as DockRects

PanelWindow {
    id: win
    required property var host
    required property ShellScreen screenInfo
    readonly property ShellScreen mon: screenInfo
    readonly property bool solid: GlassPolicy.panelSolid
    screen: screenInfo
    readonly property int dHPad: host.hPad
    readonly property int dTopPad: host.topPad
    readonly property int dBottomPad: host.bottomPad
    readonly property int dSepWidth: host.sepWidth
    readonly property bool dHasDockPlugins: host.hasDockPlugins
    readonly property int dDockPluginCount: dHasDockPlugins ? host.dockPluginItems.length : 0
    readonly property bool dDockDark: host.dockDark
    readonly property bool dFrostActive: host.frostActive
    readonly property bool dNativeActive: host.nativeActive
    readonly property real dGlassOpacity: host.glassOpacity
    readonly property bool dGaming: Boolean(host.bar && host.bar.gaming)
    readonly property color dMenuBorderColor: host.bar ? host.bar.menuBorderColor : "#8A9AB5"
    readonly property int dLeaveMs: host.leaveMs
    readonly property real dLabelK: host.labelK
    readonly property bool dPinDropCommit: host.pinDropCommit
    readonly property bool dHubWindowCapture: !(host.hub && !host.hub.windowCapture)
    readonly property var sd: {
        void Settings.generation;
        return (host && host.dockForScreen && screenInfo) ? host.dockForScreen(screenInfo.name) : ({});
    }
    readonly property DockViewMetrics metrics: DockViewMetrics {
        host: win.host
        screenCfg: win.sd
    }
    readonly property int dIconSize: {
        var base = metrics.iconSize;
        var sw = (screenInfo && screenInfo.width > 0) ? screenInfo.width : 0;
        var count = win.localAppCount + win.dDockPluginCount;
        if (sw <= 0 || count <= 0) return base;
        var fixedW = win.dHPad * 2
                     + Math.max(0, win.localAppCount + win.localSepCount - 1) * metrics.spacing
                     + win.localSepCount * win.dSepWidth
                     + (win.dHasDockPlugins ? metrics.spacing + Math.max(0, win.dDockPluginCount - 1) * Math.max(2, Math.round(metrics.spacing / 2)) : 0);
        var avail = sw - 24 - fixedW;
        if (avail <= 0) return Math.min(base, 28);
        return Math.max(24, Math.min(base, Math.floor(avail / count)));
    }
    readonly property real dMagnification: metrics.magnification
    readonly property int dSpacing: metrics.spacing
    readonly property int dMargin: metrics.margin
    readonly property int dCornerRadius: metrics.cornerRadius
    readonly property string dHideMode: metrics.hideMode
    readonly property int dHideDelay: metrics.hideDelay
    readonly property bool dShowLabels: metrics.showLabels
    readonly property bool dShowIndicators: metrics.showIndicators
    readonly property bool dWindowCapture: metrics.windowCapture
    readonly property bool dBounceOnLaunch: metrics.bounceOnLaunch
    readonly property bool dIconTint: metrics.iconTint
    readonly property string dIconTintColor: metrics.iconTintColor
    readonly property real dIconTintStrength: metrics.iconTintStrength
    readonly property real dEffMag: metrics.effMag
    readonly property int dBgHeight: dIconSize + win.dTopPad + win.dBottomPad
    readonly property real dMagRadius: (dIconSize + dSpacing) * 2.6
    readonly property int dWindowHeight: Math.min(metrics.windowHeight, screenInfo && screenInfo.height > 0 ? screenInfo.height : metrics.windowHeight)
    readonly property real dMonScale: {
        var sc = (screenInfo && screenInfo.devicePixelRatio > 0) ? screenInfo.devicePixelRatio : 1.0;
        var list = host && host.monData ? host.monData : [];
        var name = mon ? mon.name : "";
        for (var i = 0; i < list.length; i++)
            if (list[i] && list[i].name === name && list[i].scale)
                return list[i].scale;
        return sc;
    }

    // Single animated gap value drives glass width (+pinGap), row center (-pinGap/2), and right-side cell shift (+pinGap).
    readonly property bool pinHere: host.pinDragActive && host.pinDragScreen === screenInfo.name
    property bool gapWanted: false
    readonly property real pinGapTarget: gapWanted ? win.dIconSize + win.dSpacing : 0
    property real pinGap: pinGapTarget
    Behavior on pinGap {
        enabled: !win.dPinDropCommit
        NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic }
    }
    // Latched while the gap closes so cells right of it slide back with the glass instead of snapping.
    property int pinGapIndex: -1
    onPinGapChanged: if (pinGap <= 0 && !gapWanted) pinGapIndex = -1
    property real fileDragX: -1
    property int fileDropAt: -1
    onFileDragXChanged: recomputePinGap()

    function recomputePinGap(): void {
        var mode = pinHere ? "app" : (ui.fileDrag ? "path" : "");
        if (mode !== "app") host.setPinDropIndex(screenInfo.name, -1);
        if (mode !== "path") fileDropAt = -1;
        if (mode === "") {
            gapWanted = false;
            if (win.dPinDropCommit) pinGapIndex = -1;
            return;
        }
        // Compare against rest positions (+pinGap/2 cancels the row's centering offset) so a still pointer does not oscillate.
        var x = mode === "app" ? host.pinDragX - screenInfo.x : win.fileDragX;
        var before = 0, gapAt = -1, lastIdx = -1, firstPath = -1, lastPathRight = -1, afterIdx = -1, afterMid = -1;
        for (var j = 0; j < rep.count; j++) {
            var c = rep.itemAt(j) as DockCell;
            var md = c ? c.cellData : null;
            if (!md || md.leaving) continue;
            var left = row.mapToItem(ui, c.x, 0).x + win.pinGap / 2;
            if (mode === "app") {
                if (!(md.kind === "app" && md.pinned === true && md.special !== "trash")) continue;
                if (left + c.width / 2 < x) before++;
                else if (gapAt < 0) gapAt = j;
                lastIdx = j;
                continue;
            }
            var isPath = md.kind === "folder" || md.kind === "file";
            if (isPath) {
                if (firstPath < 0) firstPath = j;
                if (left + c.width / 2 < x) before++;
                else if (gapAt < 0) gapAt = j;
                lastIdx = j; lastPathRight = left + c.width;
            } else if (afterIdx < 0 && md.tail === true) {
                afterIdx = j; afterMid = left + c.width / 2;
            }
        }
        if (mode === "app") {
            pinGapIndex = gapAt >= 0 ? gapAt : lastIdx + 1;
            gapWanted = true;
            host.setPinDropIndex(screenInfo.name, before);
            return;
        }
        // Only open a file-pin gap in the pinned paths zone; elsewhere drops target the hovered app.
        var slot = win.dIconSize + win.dSpacing;
        var startIdx = firstPath >= 0 ? firstPath : afterIdx;
        if (startIdx < 0) { gapWanted = false; fileDropAt = -1; return; }
        var startCell = rep.itemAt(startIdx);
        var zoneStart = row.mapToItem(ui, startCell.x, 0).x + win.pinGap / 2 - slot / 2;
        var zoneEnd = afterIdx >= 0 ? afterMid : lastPathRight + slot;
        if (x < zoneStart || x > zoneEnd) { gapWanted = false; fileDropAt = -1; return; }
        pinGapIndex = gapAt >= 0 ? gapAt : (afterIdx >= 0 ? afterIdx : lastIdx + 1);
        fileDropAt = before;
        gapWanted = true;
    }

    readonly property rect dockDropRect: Qt.rect(screenInfo.x, screenInfo.y + screenInfo.height - dWindowHeight,
                                                  screenInfo.width, dWindowHeight)
    visible: host.monitor === "" || screenInfo.name === host.monitor
    onVisibleChanged: { win.syncList(); rectTimer.restart(); }
    onScreenInfoChanged: { win.syncList(); host.setDockDropRect(screenInfo.name, dockDropRect); }
    onDockDropRectChanged: host.setDockDropRect(screenInfo.name, dockDropRect)

    DockListModel {
        id: listModel
        mon: win.mon
        windowVisible: win.visible
        leaveMs: win.dLeaveMs
        host: win.host
    }
    property alias dockValues: listModel.dockValues
    property alias localItems: listModel.localItems
    property alias localMap: listModel.localMap
    property alias localKnown: listModel.localKnown
    property alias localLeaving: listModel.localLeaving
    property alias localAppCount: listModel.localAppCount
    property alias localSepCount: listModel.localSepCount
    property alias localSig: listModel.localSig
    function cloneCells(src: var): var { return listModel.cloneCells(src); }
    function syncList(): void { listModel.syncList(); }

    readonly property real localTotalW0: Math.max(0, localAppCount * (win.dIconSize + win.dSpacing)
                                                     + localSepCount * (win.dSepWidth + win.dSpacing) - win.dSpacing)
    readonly property real dDockPluginSpacing: Math.max(2, Math.round(win.dSpacing / 2))
    readonly property real dDockPluginsWidth: win.dHasDockPlugins
        ? win.dDockPluginCount * win.dIconSize + (win.dDockPluginCount - 1) * win.dDockPluginSpacing : 0
    readonly property real dDockPluginsRoom: win.dHasDockPlugins ? win.dDockPluginsWidth + win.dSpacing : 0

    Connections {
        target: win.host
        function onRebuildTickChanged(): void { win.syncList(); }
        function onPinDragXChanged(): void { win.recomputePinGap(); }
        function onPinDragActiveChanged(): void { win.recomputePinGap(); }
    }
    Component.onCompleted: { win.syncList(); win.host.setDockDropRect(win.screenInfo.name, win.dockDropRect); rectTimer.restart(); }

    property var rectsSent: []
    function reportRects(): void {
        var entries = [];
        if (win.visible && win.mon && win.mon.name && win.width > 0 && win.height > 0) {
            var hover = (ui.active && !ui.dragging && win.dEffMag > 1)
                ? { mx: ui.mx, effMag: win.dEffMag, magRadius: win.dMagRadius }
                : null;
            var placed = DockRects.restRects(win.localItems, {
                surfaceWidth: win.width,
                surfaceHeight: win.height,
                iconSize: win.dIconSize,
                spacing: win.dSpacing,
                sepWidth: win.dSepWidth,
                hPad: win.dHPad,
                topPad: win.dTopPad,
                bottomPad: win.dBottomPad,
                margin: win.dMargin,
                pluginsRoom: win.dDockPluginsRoom,
                hover: hover
            });
            for (var i = 0; i < placed.length; i++) {
                var md = placed[i].item, tls = [];
                if (md.kind === "win") { if (md.tl) tls = [md.tl]; }
                else if (md.kind === "app" && md.running && md.key) tls = host.windowsFor(md.key);
                if (tls.length === 0) continue;
                entries.push({ tls: tls, rect: placed[i].rect });
            }
        }
        var mine = win.mon ? win.mon.name : "";
        var onlyScreen = (Quickshell.screens && Quickshell.screens.length === 1);
        var p = DockRects.plan(entries, function (tl) {
            return DockRects.owns(mine, host.monitorNameOf(tl), host.monitor, onlyScreen);
        }, win.rectsSent);
        for (var a = 0; a < p.set.length; a++) {
            var rr = p.set[a].rect;
            try { p.set[a].tl.setRectangle(win, Qt.rect(Math.round(rr.x), Math.round(rr.y), Math.round(rr.width), Math.round(rr.height))); } catch (e) {}
        }
        for (var b = 0; b < p.clear.length; b++) { try { p.clear[b].unsetRectangle(); } catch (e2) {} }
        win.rectsSent = p.want;
    }
    Timer { id: rectTimer; interval: 16; onTriggered: win.reportRects() }
    Connections { target: ToplevelManager.toplevels; function onValuesChanged(): void { rectTimer.restart(); } }
    Connections { target: Hyprland.toplevels; function onValuesChanged(): void { rectTimer.restart(); } }
    Connections {
        target: win.host
        function onRebuildTickChanged(): void { rectTimer.restart(); }
        function onMonDataChanged(): void { rectTimer.restart(); }
    }
    Connections {
        target: ui
        function onTuckedChanged(): void { rectTimer.restart(); }
        function onActiveChanged(): void { rectTimer.restart(); }
        function onPendingTipCellChanged(): void { if (ui.active) rectTimer.restart(); }
    }
    onLocalSigChanged: rectTimer.restart()
    onWidthChanged: rectTimer.restart()
    onHeightChanged: rectTimer.restart()
    onDIconSizeChanged: rectTimer.restart()
    onDSpacingChanged: rectTimer.restart()
    onDMarginChanged: rectTimer.restart()
    onDDockPluginsRoomChanged: rectTimer.restart()
    Component.onDestruction: {
        for (var i = 0; i < win.rectsSent.length; i++) { try { win.rectsSent[i].tl.unsetRectangle(); } catch (e) {} }
    }

    anchors { left: true; right: true; bottom: true }
    // Keep surface height constant so opening menus or folder stacks never reallocates the Wayland buffer; maskItem clips input.
    implicitHeight: win.dWindowHeight
    color: "transparent"

    exclusionMode: ExclusionMode.Normal
    exclusiveZone: win.dHideMode === "never" ? win.dBgHeight + win.dMargin : 0

    WlrLayershell.namespace: "lerp-dock"
    WlrLayershell.layer: WlrLayer.Top

    mask: Region { item: maskItem }

    IdleInhibitor { window: win; enabled: DesktopToolsService.keepAwake }

    // Click-through full-screen overlay so torn-off icons/windows can travel above the Dock strip.
    DeferredLoader {
        id: tearWin
        property bool tearRequested: false
        property var _pendingTear: null
        readonly property var tearItemObj: item
        readonly property bool tearing: tearItemObj ? Boolean(tearItemObj.tearing) : false
        readonly property var tearItem: tearItemObj ? tearItemObj.tearItem : null
        readonly property string tearItemKey: tearItem && tearItem.key !== undefined ? String(tearItem.key) : ""

        wantOpen: tearRequested || (tearItemObj !== null && Boolean(tearItemObj.visible))
        unloadMs: 600
        source: Qt.resolvedUrl("dock/DockTearWindow.qml").toString()
        initialProperties: ({
            host: win.host,
            mon: win.mon,
            dockWinHeight: win.height,
            iconSize: win.dIconSize,
            activeTop: ui.activeTop
        })

        function _flushPendingTear(): void {
            if (tearItemObj && _pendingTear) {
                var p = _pendingTear;
                _pendingTear = null;
                tearItemObj.beginTear(p.item, p.src, p.homeX, p.homeY, p.startX, p.startY);
            }
        }
        onTearItemObjChanged: _flushPendingTear()

        function beginTear(it: var, src: string, homeX: real, homeY: real, startX: real, startY: real): void {
            _pendingTear = { item: it, src: src, homeX: homeX, homeY: homeY, startX: startX, startY: startY };
            tearRequested = true;
            _flushPendingTear();
        }
        function updatePosition(x: real, y: real): void {
            if (tearItemObj) tearItemObj.updatePosition(x, y);
        }
        function abortTear(): void {
            _pendingTear = null;
            tearRequested = false;
            if (tearItemObj) tearItemObj.abortTear();
        }
        function endTear(): void {
            _pendingTear = null;
            tearRequested = false;
            if (tearItemObj) tearItemObj.endTear();
        }
    }
    Binding { target: tearWin.tearItemObj; property: "mon"; value: win.mon; when: tearWin.tearItemObj !== null }
    Binding { target: tearWin.tearItemObj; property: "dockWinHeight"; value: win.height; when: tearWin.tearItemObj !== null }
    Binding { target: tearWin.tearItemObj; property: "iconSize"; value: win.dIconSize; when: tearWin.tearItemObj !== null }
    Binding { target: tearWin.tearItemObj; property: "activeTop"; value: ui.activeTop; when: tearWin.tearItemObj !== null }
    Connections {
        target: tearWin.tearItemObj
        ignoreUnknownSignals: true
        function onTearEnded(): void {
            tearWin.tearRequested = false;
            ui.justDragged = true;
            Qt.callLater(function () { ui.justDragged = false; });
        }
    }

    Item {
        id: ui
        anchors.fill: parent

        DockPointerState {
            id: ptrState
            showLabels: win.dShowLabels
            dockUi: ui
            dragging: ui.dragging
            tucked: ui.tucked
            strength: ui.strength
            activeTop: ui.activeTop
            dockRow: row
            hoverHandler: hh
            menuOverlay: menuWin
            menuTailX: menuWin.menuTailX
        }
        property alias mx: ptrState.mx
        property alias ptrX: ptrState.ptrX
        property alias ptrY: ptrState.ptrY
        property alias ptrDirty: ptrState.ptrDirty
        property alias tipSettle: ptrState.tipSettle
        property alias pointerInBand: ptrState.pointerInBand
        property alias pendingTipCell: ptrState.pendingTipCell
        property alias tipCell: ptrState.tipCell
        property alias tipCellData: ptrState.tipCellData
        property alias tipAnchorX: ptrState.tipAnchorX
        property alias tipAnchorY: ptrState.tipAnchorY
        readonly property alias tipOn: ptrState.tipOn
        property alias menuItem: ptrState.menuItem
        property alias menuModel: ptrState.menuModel
        property alias menuCell: ptrState.menuCell
        property alias menuIconTop: ptrState.menuIconTop
        property alias menuSyncActive: ptrState.menuSyncActive
        property alias menuSettle: ptrState.menuSettle
        property alias menuCx: ptrState.menuCx
        readonly property alias menuOpen: ptrState.menuOpen
        function scheduleTip(c: DockCell): void { ptrState.scheduleTip(c); }
        function clearTip(c: DockCell): void { ptrState.clearTip(c); }
        function syncTipAnchor(): void { ptrState.syncTipAnchor(); }
        function wakeMenuSync(): void { ptrState.wakeMenuSync(); }
        function syncMenu(): void { ptrState.syncMenu(); }

        property bool revealed: false
        property var stackItem: null
        property real stackCx: 0
        readonly property bool wantsHide: win.dHideMode === "always"
            || (win.dHideMode === "smart" && win.mon && win.host.busyMonitors[win.mon.name] === true)
        onWantsHideChanged: if (wantsHide && !hh.hovered && !dragging && !menuOpen && ui.stackItem === null && !fileDrag && !dragHover) revealed = false

        DockDragController {
            id: dragCtrl
            dockWindow: win
            dockUi: ui
            pointerState: ptrState
            host: win.host
            dockRow: row
            cellRepeater: rep
            tearOverlay: tearWin
            iconSize: win.dIconSize
            dockSpacing: win.dSpacing
            effMag: win.dEffMag
            magRadius: win.dMagRadius
            magStrength: ui.strength
            refLeft: ui.refLeft
        }
        property alias dragging: dragCtrl.dragging
        property alias dragIndex: dragCtrl.dragIndex
        property alias dragTarget: dragCtrl.dragTarget
        property alias dragKey: dragCtrl.dragKey
        property alias dragTail: dragCtrl.dragTail
        property alias dragPressX: dragCtrl.dragPressX
        property alias dragPointerX: dragCtrl.dragPointerX
        property alias dragGrabOffset: dragCtrl.dragGrabOffset
        property alias dragDelta: dragCtrl.dragDelta
        property alias dragShiftW: dragCtrl.dragShiftW
        property alias dragCommitting: dragCtrl.dragCommitting
        property alias justDragged: dragCtrl.justDragged
        readonly property bool tearing: tearWin.tearing
        function startTear(item: var, src: string, homeX: real, homeY: real, startX: real, startY: real): void { dragCtrl.startTear(item, src, homeX, homeY, startX, startY); }
        function pinnedCount(): int { return dragCtrl.pinnedCount(); }
        function naturalCenter(i: int): real { return dragCtrl.naturalCenter(i); }
        function beginDrag(index: int, key: string, pressX: real): void { dragCtrl.beginDrag(index, key, pressX); }
        function dragUpdate(absX: real): void { dragCtrl.dragUpdate(absX); }
        function shiftSignFor(i: int): int { return dragCtrl.shiftSignFor(i); }
        function endDrag(): void { dragCtrl.endDrag(); }

        property bool fileDrag: false
        property bool dragHover: false
        onFileDragChanged: win.recomputePinGap()
        Timer { id: fileDragEnd; interval: 60; onTriggered: { ui.fileDrag = false; ui.dragHover = false; hideTimer.restart(); } }

        function fileDragEnter(drag, xInUi) {
            drag.accept(Qt.CopyAction); // CopyAction only; Move would delete source files in the file manager.
            fileDragEnd.stop();
            if (!ui.fileDrag) win.host.probeDragUrls(drag.urls);
            ui.revealed = true;
            hideTimer.stop();
            win.fileDragX = xInUi;
            ui.dragHover = true;
            ui.fileDrag = true;
        }
        function anyDragEnter(drag: var): void {
            drag.accept(Qt.CopyAction);
            fileDragEnd.stop();
            ui.revealed = true;
            hideTimer.stop();
            ui.dragHover = true;
        }
        function fileDropPin(drop) {
            var at = win.fileDropAt, inZone = win.gapWanted;
            win.host.beginDropCommit();
            ui.fileDrag = false;
            var ok = win.host.pinDroppedUrls(drop.urls, inZone ? at : undefined);
            win.host.endDropCommit();
            ui.dragHover = false;
            hideTimer.restart();
            return ok;
        }

        readonly property bool tucked: wantsHide && !revealed && !menuOpen && ui.stackItem === null && !dragging && !tearing && !fileDrag && !dragHover
        readonly property real refLeft: (width - win.localTotalW0 - win.dDockPluginsRoom) / 2
        readonly property real activeTop: height - win.dMargin - win.dBgHeight
                                          - win.dIconSize * (win.dEffMag - 1) - 12
        readonly property bool active: dragging || (hh.hovered && !tucked && pointerInBand)
        property real strength: active ? 1 : 0
        Behavior on strength { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
        onStrengthChanged: {
            if (ui.tipOn) ui.tipSettle = 2;
            ui.wakeMenuSync();
        }

        HoverHandler {
            id: hh
            onPointChanged: {
                if (!hovered || ui.dragging) return;
                var pt = point.position;
                ptrState.ptrX = pt.x;
                ptrState.ptrY = pt.y;
                ptrState.ptrDirty = true;
                var inBand = pt.y > ui.activeTop || (ptrState.menuOpen && pt.y > menuWin.menuY);
                if (inBand !== ptrState.pointerInBand) ptrState.pointerInBand = inBand;
                if (ui.strength < 0.02) ptrState.mx = pt.x;
                ptrState.wakeMenuSync();
            }
            onHoveredChanged: {
                if (hovered) { hideTimer.stop(); ui.revealed = true; ptrState.ptrDirty = true; }
                else { ptrState.ptrDirty = false; ptrState.pointerInBand = false; ptrState.clearTip(ptrState.pendingTipCell); ptrState.tipCell = null; hideTimer.restart(); }
            }
        }
        Timer { id: hideTimer; interval: win.dHideDelay; onTriggered: if (!ui.dragging) ui.revealed = false }

        Item {
            id: maskItem
            readonly property bool fullInput: ui.menuOpen || ui.stackItem !== null
            readonly property real dockRestY: ui.height - win.dMargin - win.dBgHeight
            readonly property real restDockW: win.localTotalW0 + win.dHPad * 2 + win.dDockPluginsRoom + win.pinGap
            // Keep one fixed hover mask width so the input region and SDF buffer stay stable mid-sweep.
            readonly property real hoverMaskW: Math.min(ui.width, Math.ceil((restDockW + (win.dEffMag - 1) * win.dIconSize * 3.2 + 16) / 64) * 64)
            readonly property real maskW: (hh.hovered || ui.strength > 0.01) ? hoverMaskW : restDockW
            readonly property bool dockVisible: dock.y < ui.height - 3
            readonly property real restDockX: Math.max(0, (ui.width - restDockW) / 2)
            readonly property real restDockH: win.dBgHeight + win.dMargin
            readonly property string hideMode: win.dHideMode
            function reportDockRect(): void {
                if (!win.host || !win.mon || !win.mon.name) return;
                if (win.dHideMode !== "smart") {
                    win.host.clearDockRect(win.mon.name);
                    return;
                }
                if (ui.width > 0)
                    win.host.setDockRect(win.mon.name, restDockX, Math.min(ui.width, restDockW), restDockH);
            }
            onHideModeChanged: reportDockRect()
            onRestDockXChanged: reportDockRect()
            onRestDockWChanged: reportDockRect()
            onRestDockHChanged: reportDockRect()
            Component.onCompleted: reportDockRect()
            Component.onDestruction: if (win.host && win.mon && win.mon.name) win.host.clearDockRect(win.mon.name)
            x: fullInput ? 0 : (ui.width - maskW) / 2
            width: (!dock.visible && !ui.tucked && !fullInput) ? 0 : (fullInput ? ui.width : maskW)
            y: fullInput ? 0 : (ui.tucked ? (dockVisible ? dockRestY : ui.height - 3) : ((hh.hovered || ui.fileDrag || ui.dragHover || ui.strength > 0.01) ? ui.activeTop : dockRestY))
            height: (!dock.visible && !ui.tucked && !fullInput) ? 0 : (ui.height - y)
        }

        DropArea {
            id: fileDrop
            x: maskItem.x; y: maskItem.y; width: maskItem.width; height: maskItem.height
            onEntered: drag => {
                if (!drag.hasUrls) { ui.anyDragEnter(drag); return; }
                ui.fileDragEnter(drag, fileDrop.x + drag.x);
            }
            onPositionChanged: drag => {
                fileDragEnd.stop();
                if (drag.hasUrls) win.fileDragX = fileDrop.x + drag.x;
            }
            onExited: fileDragEnd.restart()
            onDropped: drop => {
                if (!drop.hasUrls) { drop.accepted = false; fileDragEnd.restart(); return; }
                drop.accept(Qt.CopyAction);
                win.fileDragX = fileDrop.x + drop.x;
                if (ui.fileDropPin(drop) && win.host.bar) win.host.bar.playSound("pop", 0.5);
            }
        }

        Item {
            id: dock
            property bool introSettled: Quickshell.env("GREETD_SEAMLESS_HANDOVER") !== "1" || win.host.reduceMotionPolicy
            readonly property real targetY: ui.height - win.dMargin - height + ((ui.tucked || !introSettled) ? height + win.dMargin + 6 : 0)
            width: row.width + win.host.hPad * 2 + win.dDockPluginsRoom + win.pinGap
            height: win.dBgHeight
            anchors.horizontalCenter: parent.horizontalCenter
            y: targetY
            visible: y < ui.height
            opacity: introSettled ? 1.0 : 0.0
            Behavior on y { NumberAnimation { id: dockSlideAnim; duration: Theme.slow; easing.type: Easing.OutQuint } }
            Behavior on opacity { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
            onYChanged: {
                if (!dockSlideAnim.running) return;
                if (ui.tucked && y >= ui.height) dockSlideAnim.complete();
                else if (!ui.tucked && Math.abs(y - targetY) < 0.25) dockSlideAnim.complete();
            }
            Timer {
                interval: 16
                running: !dock.introSettled
                onTriggered: dock.introSettled = true
            }

            DockGlassChrome {
                anchors.fill: parent
                solid: win.solid
                cornerRadius: win.dCornerRadius
                bgHeight: win.dBgHeight
                paneColor: GlassPolicy.paneColor(win.dDockDark, win.dGlassOpacity)
                dockDark: win.dDockDark
                frostActive: win.dFrostActive
                nativeActive: win.dNativeActive
                glassOpacity: win.dGlassOpacity
                gaming: win.dGaming
                menuBorderColor: win.dMenuBorderColor
            }

            Row {
                id: row
                spacing: win.dSpacing
                height: win.dIconSize
                anchors.horizontalCenter: parent.horizontalCenter
                // Leave room for the plugin strip on the right so the two rows never overlap inside the glass.
                anchors.horizontalCenterOffset: -win.dDockPluginsRoom / 2 - win.pinGap / 2
                anchors.bottom: parent.bottom
                anchors.bottomMargin: win.dBottomPad

                Repeater {
                    id: rep
                    model: listModel.model

                    delegate: DockCell {
                        dockWindow: win
                        dockUi: ui
                        host: win.host
                        dockRow: row
                        dockBar: dock
                        tearOverlay: tearWin
                        dragEndTimer: fileDragEnd
                        mon: win.mon
                        iconSize: win.dIconSize
                        dockSpacing: win.dSpacing
                        sepWidth: win.dSepWidth
                        bottomPad: win.dBottomPad
                        leaveMs: win.dLeaveMs
                        effMag: win.dEffMag
                        magnification: win.dMagnification
                        magRadius: win.dMagRadius
                        localTotalW0: win.localTotalW0
                        monScale: win.dMonScale
                        barTargetY: dock.targetY
                        windowVisible: win.visible
                        showIndicators: win.dShowIndicators
                        windowCapture: win.dWindowCapture
                        bounceOnLaunch: win.dBounceOnLaunch
                        iconTint: win.dIconTint
                        iconTintColor: win.dIconTintColor
                        iconTintStrength: win.dIconTintStrength
                        dockDark: win.dDockDark
                        hubWindowCapture: win.dHubWindowCapture
                        pointerMx: ptrState.mx
                        refLeft: ui.refLeft
                        magStrength: ui.strength
                        dockTucked: ui.tucked
                        dockDragging: dragCtrl.dragging
                        dockDragIndex: dragCtrl.dragIndex
                        dockDragTarget: dragCtrl.dragTarget
                        dockDragKey: dragCtrl.dragKey
                        dockDragTail: dragCtrl.dragTail
                        dockDragPointerX: dragCtrl.dragPointerX
                        dockDragGrabOffset: dragCtrl.dragGrabOffset
                        dockDragShiftW: dragCtrl.dragShiftW
                        dockDragCommitting: dragCtrl.dragCommitting
                        dockTearing: tearWin.tearing
                        tearItemKey: tearWin.tearItemKey
                        pinGapIndex: win.pinGapIndex
                        pinGapVal: win.pinGap
                        pinDropCommit: win.dPinDropCommit
                    }
                }
            }

            Row {
                id: dockPlugins
                visible: win.dHasDockPlugins
                spacing: win.dDockPluginSpacing
                height: win.dIconSize
                anchors.right: parent.right
                anchors.rightMargin: win.dHPad
                anchors.bottom: parent.bottom
                anchors.bottomMargin: win.dBottomPad

                Repeater {
                    model: win.host.dockPluginItems
                    delegate: PluginLoader {
                        required property var modelData
                        descriptor: modelData
                        entryUrl: modelData.dockEntryUrl
                        fillItem: true
                        width: win.dIconSize
                        height: win.dIconSize
                    }
                }
            }
        }

        Connections {
            target: win.host
            function onStackRequest(path: string): void {
                if (!win.visible) return;
                if (win.host.monitor === "" && Quickshell.screens.length > 1) {
                    var fm = Hyprland.focusedMonitor;
                    var targetName = "";
                    if (fm && fm.name) {
                        for (var si = 0; si < Quickshell.screens.length; si++) {
                            if (Quickshell.screens[si] && Quickshell.screens[si].name === fm.name) {
                                targetName = fm.name;
                                break;
                            }
                        }
                    }
                    if (!targetName) {
                        var ps = DisplayService.primaryScreen();
                        targetName = ps ? ps.name : (Quickshell.screens[0] ? Quickshell.screens[0].name : "");
                    }
                    if (targetName && win.screenInfo && win.screenInfo.name !== targetName) return;
                }
                var it = null;
                var tail = win.host.dockAppTail;
                for (var i = 0; i < tail.length; i++) {
                    var m = tail[i];
                    if (m.kind === "folder" && m.path === path) { it = m; break; }
                }
                if (!it) return;
                ui.stackCx = ui.width / 2;
                ui.stackItem = it;
                win.host.loadStack(path);
            }
        }

        DeferredLoader {
            id: folderStackWin
            wantOpen: ui.stackItem !== null
            unloadMs: 550

            PanelWindow {
                id: stackOverlay
                screen: win.screenInfo
                anchors { left: true; right: true; top: true; bottom: true }
                color: "transparent"
                exclusionMode: ExclusionMode.Ignore
                visible: ui.stackItem !== null || (folderStackLoader.stackItemRef !== null && folderStackLoader.stackItemRef.visible)
                WlrLayershell.namespace: "lerp-dock"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: folderStackLoader.stackOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
                mask: Region { item: ui.stackItem !== null ? folderStackLoader.stackItemRef : null }

                Loader {
                    id: folderStackLoader
                    anchors.fill: parent
                    readonly property Item stackItemRef: item as Item
                    readonly property var stackObj: item
                    readonly property bool stackOpen: stackObj !== null && Boolean(stackObj.open)
                    focus: stackOpen
                    Keys.onEscapePressed: if (stackObj) stackObj.close()
                    Component.onCompleted: setSource(Qt.resolvedUrl("DockFolderStack.qml"), {
                        host: win.host,
                        metrics: win.metrics,
                        iconSize: win.dIconSize,
                        bgHeight: win.dBgHeight,
                        panel: stackOverlay,
                        hover: hh,
                        files: win.host.stackFiles,
                        cx: ui.stackCx,
                        shown: ui.stackItem !== null
                    })
                    Binding { target: folderStackLoader.item; property: "iconSize"; value: win.dIconSize; when: folderStackLoader.item !== null }
                    Binding { target: folderStackLoader.item; property: "bgHeight"; value: win.dBgHeight; when: folderStackLoader.item !== null }
                    Binding { target: folderStackLoader.item; property: "files"; value: win.host.stackFiles; when: folderStackLoader.item !== null }
                    Binding { target: folderStackLoader.item; property: "cx"; value: ui.stackCx; when: folderStackLoader.item !== null }
                    Binding { target: folderStackLoader.item; property: "shown"; value: ui.stackItem !== null; when: folderStackLoader.item !== null }
                    Binding { target: folderStackLoader.item; property: "focus"; value: folderStackLoader.stackOpen; when: folderStackLoader.item !== null }
                    Connections {
                        target: folderStackLoader.item
                        ignoreUnknownSignals: true
                        function onClose(): void { ui.stackItem = null; }
                    }
                }
            }
        }

        // Separate click-through tooltip surface so hover labels don't inflate the dock window.
        DeferredLoader {
            id: tipWinLoader
            wantOpen: ui.tipOn
            unloadMs: 15000

            PanelWindow {
                id: tipWin
                screen: win.screenInfo
                anchors { left: true; right: true; bottom: true }
                implicitHeight: win.dWindowHeight
                color: "transparent"
                exclusionMode: ExclusionMode.Ignore
                visible: ui.tipOn || sharedTip.opacity > 0.001
                WlrLayershell.namespace: "lerp-bar"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                mask: Region {}

                Loader {
                    id: sharedTip
                    z: 20
                    visible: opacity > 0.001
                    opacity: ui.tipOn ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                    readonly property var tipData: ptrState.tipCell ? ptrState.tipCell.cellData : ptrState.tipCellData
                    readonly property bool tipIsSep: !tipData || tipData.kind === "sep"
                    x: Math.max(8, Math.min(ui.width - width - 8, Math.round(dock.x + ptrState.tipAnchorX - width / 2)))
                    y: Math.round(dock.y + ptrState.tipAnchorY - height - Math.round(9 * win.dLabelK))
                    Component.onCompleted: setSource(Qt.resolvedUrl("dock/DockHoverLabel.qml"), {
                        host: win.host,
                        cellData: tipData,
                        isSep: tipIsSep,
                        shadowDark: 0.20,
                        shadowLight: 0.18
                    })
                    Binding { target: sharedTip.item; property: "cellData"; value: sharedTip.tipData; when: sharedTip.item !== null }
                    Binding { target: sharedTip.item; property: "isSep"; value: sharedTip.tipIsSep; when: sharedTip.item !== null }
                }
            }
        }

        DeferredLoader {
            id: menuWin
            wantOpen: ui.menuOpen
            source: Qt.resolvedUrl("dock/DockMenuOverlay.qml").toString()
            initialProperties: ({
                dockWindow: win,
                dockUi: ui,
                pointerState: ptrState,
                host: win.host
            })
            readonly property var menuObj: item
            readonly property real menuY: menuObj ? menuObj.menuY : 0
            readonly property real menuTailX: menuObj ? menuObj.menuTailX : -1
            function updateMenuTail(): void { if (menuObj) menuObj.updateMenuTail(); }
        }
    }
}
