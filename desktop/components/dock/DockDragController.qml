import QtQuick

QtObject {
    id: dc

    required property var dockWindow
    required property Item dockUi
    required property DockPointerState pointerState
    required property var host
    required property Row dockRow
    required property Repeater cellRepeater
    required property var tearOverlay
    required property int iconSize
    required property int dockSpacing
    required property real effMag
    required property real magRadius
    required property real magStrength
    required property real refLeft

    property bool dragging: false
    property int dragIndex: -1
    property int dragTarget: -1
    property string dragKey: ""
    property bool dragTail: false
    property real dragPressX: 0
    property real dragPointerX: 0
    property real dragGrabOffset: 0
    property real dragDelta: 0
    readonly property DockCell draggedCell: (dragging && dragIndex >= 0) ? (cellRepeater.itemAt(dragIndex) as DockCell) : null
    readonly property real dragShiftW: draggedCell ? (draggedCell.width + dockSpacing) : 0
    property bool dragCommitting: false
    property bool justDragged: false

    function startTear(item: var, src: string, homeX: real, homeY: real, startX: real, startY: real): void {
        if (dragging) { dragTarget = dragIndex; endDrag(); }
        pointerState.menuItem = null;
        tearOverlay.beginTear(item, src, homeX, homeY, startX, startY);
    }

    function pinnedCount(): int {
        var n = 0;
        var items = dockWindow.localItems;
        for (var i = 0; i < items.length; i++) {
            var it = items[i];
            if (it.kind === "app" && it.pinned && (!it.special || it.special === "apps")) n++;
            else break;
        }
        return n;
    }

    function naturalCenter(i: int): real {
        var c = cellRepeater.itemAt(i) as DockCell;
        return c ? dockRow.mapToItem(dockUi, c.x + c.width / 2, 0).x : 0;
    }

    // Visual centers of pinned slots 0..P-1 at magnification pointer mxVal.
    // Depends only on mxVal (never dragTarget) so target switching cannot oscillate.
    function pinnedSlotCenters(P: int, mxVal: real): list<real> {
        var sz = iconSize;
        var sp = dockSpacing;
        var step = sz + sp;
        var mag = effMag;
        var str = magStrength;
        var R = magRadius;
        var rl = refLeft;
        var x = dockRow.mapToItem(dockUi, 0, 0).x;
        var out = [];
        for (var k = 0; k < P; k++) {
            var s = 1.0;
            if (str > 0.001 && mag > 1) {
                var c0 = k * step + sz / 2;
                var dist = Math.abs(mxVal - rl - c0);
                var f = dist < R ? 0.5 * (1 + Math.cos(Math.PI * dist / R)) : 0;
                s = 1 + (mag - 1) * f * str;
            }
            var w = sz * s;
            out.push(x + w / 2);
            x += w + sp;
        }
        return out;
    }

    function beginDrag(index: int, key: string, pressX: real): void {
        for (var i = 0; i < cellRepeater.count; i++) {
            var c = cellRepeater.itemAt(i) as DockCell;
            if (c) c.clearDropSettle();
        }
        pointerState.menuItem = null;
        dragIndex = index;
        dragTarget = index;
        dragKey = key;
        dragTail = index >= pinnedCount();
        dragPressX = pressX;
        dragPointerX = pressX;
        dragGrabOffset = pressX - naturalCenter(index);
        dragDelta = 0;
        dragging = true;
    }

    function dragUpdate(absX: real): void {
        dragPointerX = absX;
        dragDelta = absX - dragPressX;
        pointerState.ptrX = absX;
        pointerState.mx = absX;
        dockRow.forceLayout();
        var center = dragPointerX - dragGrabOffset;
        var P = pinnedCount();
        if (P <= 0) { dragTarget = dragIndex; return; }
        var centers = pinnedSlotCenters(P, absX);
        // From its default spot "Apps" only moves once it is dropped among the pinned icons.
        if (dragTail) {
            var tTail = 0;
            for (var j = 0; j < P; j++) if (centers[j] < center) tTail++;
            dragTarget = (tTail >= P) ? dragIndex : tTail;
            return;
        }
        var t = 0;
        for (var k = 0; k < P - 1; k++) {
            if (center > (centers[k] + centers[k + 1]) / 2) t = k + 1;
        }
        dragTarget = t;
    }

    function shiftSignFor(i: int): int {
        if (dragIndex < i && i <= dragTarget) return -1;
        if (dragTarget <= i && i < dragIndex) return 1;
        return 0;
    }

    function endDrag(): void {
        if (!dragging) return;
        var from = dragIndex, to = dragTarget, droppedKey = dragKey;
        var reordered = to !== from;
        // Capture current visual centers before disabling shift animation and reordering the Row,
        // so cells stay put and only ease out any residual offset into their new slots.
        var oldCenters = {};
        for (var i = 0; i < cellRepeater.count; i++) {
            var c = cellRepeater.itemAt(i) as DockCell;
            if (!c || !c.key) continue;
            oldCenters[c.key] = dockRow.mapToItem(dockUi, c.x + c.width / 2, 0).x + c.dx;
        }
        dragCommitting = true;
        for (var s = 0; s < cellRepeater.count; s++) {
            var sc = cellRepeater.itemAt(s) as DockCell;
            if (sc) sc.clearDropSettle();
        }
        dragging = false;
        dragKey = "";
        dragIndex = -1;
        dragTarget = -1;
        dragTail = false;
        dragDelta = 0;
        justDragged = true;
        Qt.callLater(function () { dc.justDragged = false; });
        if (reordered) host.reorderPinned(dockWindow.localItems, from, to);
        dockRow.forceLayout();
        for (var k = 0; k < cellRepeater.count; k++) {
            var cell = cellRepeater.itemAt(k) as DockCell;
            if (!cell || !cell.key || oldCenters[cell.key] === undefined) continue;
            var newCenter = dockRow.mapToItem(dockUi, cell.x + cell.width / 2, 0).x;
            cell.settleFrom(oldCenters[cell.key] - newCenter, cell.key === droppedKey);
        }
        dragCommitting = false;
    }
}
