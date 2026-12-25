import QtQuick
import Quickshell

Scope {
    id: ps

    required property bool showLabels
    required property Item dockUi
    required property bool dragging
    required property bool tucked
    required property real strength
    required property real activeTop
    required property Item dockRow
    required property HoverHandler hoverHandler
    required property var menuOverlay
    required property real menuTailX

    // Throttle raw pointer x into mx once per frame without per-event QML signals.
    property real mx: 0
    property real ptrX: 0
    property real ptrY: 0
    property bool ptrDirty: false
    property int tipSettle: 0
    property bool pointerInBand: false
    property DockCell pendingTipCell: null
    property DockCell tipCell: null
    property var tipCellData: ({ kind: "sep", name: "" })
    property real tipAnchorX: 0
    property real tipAnchorY: 0
    readonly property bool tipOn: showLabels && tipCell !== null && !menuOpen && !dragging && !tucked
    onTipOnChanged: if (tipOn) tipSettle = 2

    function scheduleTip(c: DockCell): void {
        pendingTipCell = c;
        tipDwell.restart();
    }

    function clearTip(c: DockCell): void {
        if (pendingTipCell === c) { pendingTipCell = null; tipDwell.stop(); }
        if (tipCell === c) tipCell = null;
    }

    function syncTipAnchor(): void {
        var c = tipCell;
        if (!c) return;
        tipAnchorX = dockRow.x + c.x + c.width / 2;
        tipAnchorY = dockRow.y + c.height - c.iconHeight - c.iconLift;
    }

    Timer {
        id: tipDwell
        interval: 90
        onTriggered: {
            var c = ps.pendingTipCell;
            if (c && !c.isSep) {
                ps.tipCell = c;
                ps.tipCellData = c.cellData;
                ps.tipSettle = 2;
                ps.syncTipAnchor();
            }
        }
    }

    readonly property bool strengthMoving: strength > 0.001 && strength < 0.999

    FrameAnimation {
        running: (ps.hoverHandler.hovered && !ps.dragging && ps.ptrDirty) || (ps.tipOn && (ps.tipSettle > 0 || ps.strengthMoving))
        onTriggered: {
            if (ps.ptrDirty) {
                ps.ptrDirty = false;
                if (ps.hoverHandler.hovered && !ps.dragging && ps.mx !== ps.ptrX && (!ps.menuOpen || ps.ptrY > ps.activeTop))
                    ps.mx = ps.ptrX;
                if (ps.tipOn) ps.tipSettle = 2;
            }
            if (ps.tipOn) {
                ps.syncTipAnchor();
                if (!ps.strengthMoving && ps.tipSettle > 0)
                    ps.tipSettle--;
            }
        }
    }

    property var menuItem: null
    property var menuModel: []
    property DockCell menuCell: null
    property real menuIconTop: -1
    property bool menuSyncActive: false
    property int menuSettle: 0
    property real menuCx: 0
    readonly property bool menuOpen: menuItem !== null

    onMenuItemChanged: {
        if (menuItem === null) {
            menuCell = null;
            menuIconTop = -1;
            menuSyncActive = false;
        }
    }

    onMenuCellChanged: {
        if (menuCell !== null) {
            menuSettle = 3;
            menuSyncActive = true;
        } else {
            menuSyncActive = false;
        }
    }

    function wakeMenuSync(): void {
        if (menuOpen && menuCell !== null) {
            menuSettle = 3;
            menuSyncActive = true;
        }
    }

    function syncMenu(): void {
        var c = menuCell;
        if (!c || !c.iconImg) { menuSyncActive = false; return; }
        var moved = false;
        var p = c.mapToItem(dockUi, c.width / 2, 0);
        if (Math.abs(p.x - menuCx) > 0.05) { menuCx = p.x; moved = true; }
        var t = c.iconImg.mapToItem(dockUi, 0, 0).y;
        if (Math.abs(t - menuIconTop) > 0.05) { menuIconTop = t; moved = true; }
        if (menuTailX < 0) { menuOverlay.updateMenuTail(); moved = true; }
        if (moved || strengthMoving) {
            menuSettle = 2;
        } else if (--menuSettle <= 0) {
            menuSyncActive = false;
        }
    }

    FrameAnimation { running: ps.menuOpen && ps.menuCell !== null && ps.menuSyncActive; onTriggered: ps.syncMenu() }
}
