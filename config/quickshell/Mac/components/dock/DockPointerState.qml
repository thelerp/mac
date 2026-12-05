import QtQuick
import Quickshell

Scope {
    id: ps

    required property var dockWindow
    required property var dockUi
    required property var dockRow
    required property var hoverHandler
    required property var menuOverlay

    // Throttle raw pointer x into mx once per frame without per-event QML signals.
    property real mx: 0
    readonly property var ptr: ({ x: 0, y: 0 })
    property bool ptrDirty: false
    property int tipSettle: 0
    property bool pointerInBand: false
    property Item pendingTipCell: null
    property Item tipCell: null
    property var tipCellData: ({ kind: "sep", name: "" })
    property real tipAnchorX: 0
    property real tipAnchorY: 0
    readonly property bool tipOn: dockWindow.dShowLabels && tipCell !== null && !menuOpen && !dockUi.dragging && !dockUi.tucked
    onTipOnChanged: if (tipOn) tipSettle = 2

    function scheduleTip(c) {
        pendingTipCell = c;
        tipDwell.restart();
    }

    function clearTip(c) {
        if (pendingTipCell === c) { pendingTipCell = null; tipDwell.stop(); }
        if (tipCell === c) tipCell = null;
    }

    function syncTipAnchor() {
        var c = tipCell;
        if (!c || !c.iconImg) return;
        tipAnchorX = dockRow.x + c.x + c.width / 2;
        tipAnchorY = dockRow.y + c.height - c.iconImg.height - c.iconImg.lift;
    }

    Timer {
        id: tipDwell
        interval: 90
        onTriggered: {
            if (ps.pendingTipCell && !ps.pendingTipCell.isSep) {
                ps.tipCell = ps.pendingTipCell;
                ps.tipCellData = ps.pendingTipCell.cellData;
                ps.tipSettle = 2;
                ps.syncTipAnchor();
            }
        }
    }

    readonly property bool strengthMoving: dockUi.strength > 0.001 && dockUi.strength < 0.999

    FrameAnimation {
        running: (ps.hoverHandler.hovered && !ps.dockUi.dragging && ps.ptrDirty) || (ps.tipOn && (ps.tipSettle > 0 || ps.strengthMoving))
        onTriggered: {
            if (ps.ptrDirty) {
                ps.ptrDirty = false;
                if (ps.hoverHandler.hovered && !ps.dockUi.dragging && ps.mx !== ps.ptr.x && (!ps.menuOpen || ps.ptr.y > ps.dockUi.activeTop))
                    ps.mx = ps.ptr.x;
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
    property Item menuCell: null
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

    function wakeMenuSync() {
        if (menuOpen && menuCell !== null) {
            menuSettle = 3;
            menuSyncActive = true;
        }
    }

    function syncMenu() {
        var c = menuCell;
        if (!c || !c.iconImg) { menuSyncActive = false; return; }
        var moved = false;
        var p = c.mapToItem(dockUi, c.width / 2, 0);
        if (Math.abs(p.x - menuCx) > 0.05) { menuCx = p.x; moved = true; }
        var t = c.iconImg.mapToItem(dockUi, 0, 0).y;
        if (Math.abs(t - menuIconTop) > 0.05) { menuIconTop = t; moved = true; }
        if (menuOverlay.menuTailX < 0) { menuOverlay.updateMenuTail(); moved = true; }
        if (moved || strengthMoving) {
            menuSettle = 2;
        } else if (--menuSettle <= 0) {
            menuSyncActive = false;
        }
    }

    FrameAnimation { running: ps.menuOpen && ps.menuCell !== null && ps.menuSyncActive; onTriggered: ps.syncMenu() }
}
