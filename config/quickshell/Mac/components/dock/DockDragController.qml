import QtQuick

QtObject {
    id: dc

    required property var dockWindow
    required property var dockUi
    required property var host
    required property var dockRow
    required property var cellRepeater
    required property var tearOverlay

    property bool dragging: false
    property int dragIndex: -1
    property int dragTarget: -1
    property string dragKey: ""
    property bool dragTail: false
    property real dragPressX: 0
    property real dragDelta: 0
    property real dragShiftW: 0
    property bool justDragged: false

    function startTear(item, src, homeX, homeY, startX, startY) {
        if (dragging) { dragTarget = dragIndex; endDrag(); }
        dockUi.menuItem = null;
        tearOverlay.beginTear(item, src, homeX, homeY, startX, startY);
    }

    function pinnedCount() {
        var n = 0;
        for (var i = 0; i < dockWindow.localItems.length; i++) {
            var it = dockWindow.localItems[i];
            if (it.kind === "app" && it.pinned && (!it.special || it.special === "apps")) n++;
            else break;
        }
        return n;
    }

    function naturalCenter(i) {
        var c = cellRepeater.itemAt(i);
        return c ? dockRow.mapToItem(dockUi, c.x + c.width / 2, 0).x : 0;
    }

    function beginDrag(index, key, pressX, shiftW) {
        dockUi.menuItem = null;
        dragIndex = index;
        dragTarget = index;
        dragKey = key;
        dragTail = index >= pinnedCount();
        dragPressX = pressX;
        dragDelta = 0;
        dragShiftW = shiftW;
        dragging = true;
    }

    function dragUpdate(absX) {
        dragDelta = absX - dragPressX;
        var center = naturalCenter(dragIndex) + dragDelta;
        var P = pinnedCount(), t = 0;
        for (var j = 0; j < P; j++) {
            if (j === dragIndex) continue;
            if (naturalCenter(j) < center) t++;
        }
        // From its default spot "Apps" only moves once it is dropped among the pinned icons.
        if (dragTail) { dragTarget = (t >= P) ? dragIndex : t; return; }
        dragTarget = t;
    }

    function shiftFor(i) {
        if (dragIndex < i && i <= dragTarget) return -dragShiftW;
        if (dragTarget <= i && i < dragIndex) return dragShiftW;
        return 0;
    }

    function endDrag() {
        var from = dragIndex, to = dragTarget;
        dragging = false;
        dragKey = "";
        dragIndex = -1;
        dragTarget = -1;
        dragTail = false;
        dragDelta = 0;
        justDragged = true;
        Qt.callLater(function () { dc.justDragged = false; });
        if (to !== from) host.reorderPinned(dockWindow.localItems, from, to);
    }
}
