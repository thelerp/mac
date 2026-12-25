import QtQuick
import UI

Item {
    id: cell

    required property var modelData
    required property int index
    required property var dockWindow
    required property var dockUi
    required property var host
    required property var dockRow
    required property var dockBar
    required property var tearOverlay
    required property var dragEndTimer

    readonly property string key: modelData && modelData.key !== undefined ? String(modelData.key) : ""
    readonly property var cellData: dockWindow.localMap[key] || ({ kind: "sep", key: key, nA: 0, nS: 0 })
    readonly property bool isSep: cellData.kind === "sep"

    // Spring-loading: a file held over an app opens it (not while over the pinned-paths gap).
    Timer {
        id: dropSpring
        interval: 550
        repeat: false
        onTriggered: if (!dockWindow.gapWanted) host.springApp(cell.cellData, dockWindow.mon.name)
    }

    readonly property bool canDrag: !isSep && cellData.kind === "app" && ((cellData.pinned === true && !cellData.special) || cellData.special === "apps")
    readonly property bool torn: dockUi.tearing && tearOverlay.tearItem && !isSep && tearOverlay.tearItem.key === cellData.key
    opacity: (torn ? 0.3 : (isDragged ? 0.92 : 1)) * (leavingCell ? appear : 1)
    Behavior on opacity {
        NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic }
    }
    readonly property bool isDragged: dockUi.dragging && cellData.key === dockUi.dragKey

    // 0 left of the drag-to-pin gap, 1 right of it. Only eases when the gap moves under the pointer.
    property real pinSide: (dockWindow.pinGapIndex >= 0 && index >= dockWindow.pinGapIndex) ? 1 : 0
    Behavior on pinSide {
        enabled: dockWindow.pinGap > 0.5 && !host.pinDropCommit
        NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic }
    }
    readonly property real pinShift: pinSide * dockWindow.pinGap
    readonly property real draggedOffset: {
        if (!isDragged) return 0;
        return (dockUi.dragPointerX - dockUi.dragGrabOffset) - (dockBar.x + dockRow.x + cell.x + cell.width / 2);
    }
    // -1, 0, or +1 slot shift. Eases only when dragTarget crosses this cell; multiplying by live
    // dragShiftW keeps neighbors locked to the dragged icon's magnified width with zero lag.
    property real dragSlotShift: {
        if (!dockUi.dragging) return 0;
        if (isSep && !dockUi.dragTail) return 0;
        if (isDragged) return 0;
        return dockUi.shiftSignFor(index);
    }
    Behavior on dragSlotShift {
        enabled: !cell.dockUi.dragCommitting
        NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic }
    }
    property real dropOffset: 0
    property bool dropFront: false
    NumberAnimation {
        id: dropSettleAnim
        target: cell
        property: "dropOffset"
        to: 0
        duration: Theme.fast
        easing.type: Easing.OutCubic
        onFinished: cell.dropFront = false
    }
    readonly property real dx: (isDragged ? draggedOffset : dragSlotShift * dockUi.dragShiftW) + dropOffset
    transform: Translate { x: cell.dx + cell.pinShift }
    z: (isDragged || (dropSettleAnim.running && dropFront)) ? 100 : 0

    function clearDropSettle() {
        dropSettleAnim.stop();
        dropOffset = 0;
        dropFront = false;
    }

    function settleFrom(offset, front) {
        dropSettleAnim.stop();
        if (Math.abs(offset) < 0.5 || Theme.fast <= 0) {
            dropOffset = 0;
            dropFront = false;
            return;
        }
        dropFront = !!front;
        dropOffset = offset;
        dropSettleAnim.start();
    }

    readonly property Item iconImg: tileVisual.iconImg
    readonly property bool leavingCell: cellData.leaving === true
    property real appear: cellData.fresh ? 0 : 1
    Behavior on appear { NumberAnimation { duration: cell.leavingCell ? host.leaveMs : 320; easing.type: cell.leavingCell ? Easing.InOutCubic : Easing.OutCubic } }

    Timer {
        interval: 0; running: true; repeat: false
        onTriggered: { cell.appear = cell.leavingCell ? 0 : 1; tileVisual.bounceStep(); }
    }
    onLeavingCellChanged: appear = leavingCell ? 0 : 1
    enabled: !leavingCell

    // Continuous visual slot index during drag so sliding neighbors smoothly ride
    // the magnification curve, while the dragged icon holds steady peak magnification
    // under the pointer instead of pulsing at every slot boundary.
    readonly property real visualNA: {
        if (!dockUi.dragging || dockUi.dragTarget < 0 || dockUi.dragIndex < 0) return cellData.nA;
        return cellData.nA + dragSlotShift;
    }
    readonly property real c0: {
        if (isDragged) {
            var minC0 = dockWindow.dIconSize / 2;
            var maxC0 = Math.max(minC0, dockWindow.localTotalW0 - minC0);
            return Math.max(minC0, Math.min(maxC0, dockUi.mx - dockUi.refLeft));
        }
        return visualNA * (dockWindow.dIconSize + dockWindow.dSpacing)
               + cellData.nS * (host.sepWidth + dockWindow.dSpacing)
               + (isSep ? host.sepWidth : dockWindow.dIconSize) / 2;
    }
    readonly property real s: {
        if (isSep || dockUi.strength <= 0.001) return 1;
        var dist = Math.abs(dockUi.mx - dockUi.refLeft - cell.c0);
        var R = dockWindow.dMagRadius;
        var f = dist < R ? 0.5 * (1 + Math.cos(Math.PI * dist / R)) : 0;
        return 1 + (dockWindow.dEffMag - 1) * f * dockUi.strength;
    }

    width: isSep ? host.sepWidth * appear : dockWindow.dIconSize * s * appear
    height: dockWindow.dIconSize

    DockTileVisual {
        id: tileVisual
        host: cell.host
        mon: cell.dockWindow.mon
        monScale: cell.dockWindow.dMonScale
        cellData: cell.cellData
        isSep: cell.isSep
        pressed: ma.pressed
        windowVisible: cell.dockWindow.visible
        tucked: cell.dockUi.tucked
        iconSize: cell.dockWindow.dIconSize
        effMag: cell.dockWindow.dEffMag
        magnification: cell.dockWindow.dMagnification
        scaleFactor: cell.s
        appear: cell.appear
        strength: cell.dockUi.strength
        showIndicators: cell.dockWindow.dShowIndicators
        windowCapture: cell.dockWindow.dWindowCapture
        bounceOnLaunch: cell.dockWindow.dBounceOnLaunch
        iconTint: cell.dockWindow.dIconTint
        iconTintColor: cell.dockWindow.dIconTintColor
        iconTintStrength: cell.dockWindow.dIconTintStrength
        surfaceX: cell.dockUi.strength <= 0.01 ? (cell.dockBar.x + cell.dockRow.x + cell.x) : 0
        surfaceY: cell.dockUi.strength <= 0.01 ? (cell.dockBar.targetY + cell.dockRow.y) : 0
    }

    Connections {
        target: ma
        function onContainsMouseChanged() {
            if (ma.containsMouse && !cell.isSep && !ma.pressed)
                cell.dockUi.scheduleTip(cell);
            else
                cell.dockUi.clearTip(cell);
        }
        function onPressedChanged() { if (ma.pressed) cell.dockUi.clearTip(cell); }
    }
    readonly property bool ownsTear: Boolean(dockUi && dockUi.tearing && tearOverlay && tearOverlay.tearItem && tearOverlay.tearItem.key === cell.key)
    readonly property bool ownsDrag: Boolean(dockUi && dockUi.dragging && cell.key !== "" && dockUi.dragKey === cell.key)
    function cancelGesture() {
        if (ownsTear) {
            if (tearOverlay.abortTear) tearOverlay.abortTear();
            else tearOverlay.endTear();
        }
        if (ownsDrag) {
            dockUi.dragTarget = dockUi.dragIndex;
            dockUi.endDrag();
        }
    }

    Component.onDestruction: {
        cell.cancelGesture();
        if (cell.dockUi) cell.dockUi.clearTip(cell);
    }

    MouseArea {
        id: ma
        visible: !cell.isSep
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: -cell.host.bottomPad
        width: cell.width
        height: tileVisual.iconHeight + cell.host.bottomPad
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        property real pressX: 0
        property real pressY: 0

        onPressed: mouse => {
            if (mouse.button === Qt.LeftButton) {
                var pp = ma.mapToItem(cell.dockUi, mouse.x, mouse.y);
                pressX = pp.x; pressY = pp.y;
            }
        }
        onPositionChanged: mouse => {
            if (!(pressedButtons & Qt.LeftButton) || cell.isSep) return;
            var ap = ma.mapToItem(cell.dockUi, mouse.x, mouse.y);
            if (cell.dockUi.tearing) { cell.tearOverlay.updatePosition(ap.x, ap.y); return; }
            if (pressY - ap.y > 56 && (cell.cellData.kind === "app" || cell.cellData.kind === "win") && !cell.cellData.special) {
                var home = tileVisual.iconImg.mapToItem(cell.dockUi, tileVisual.iconImg.width / 2, tileVisual.iconImg.height / 2);
                cell.dockUi.startTear(cell.cellData, cell.host.cellIconSrc(cell.cellData), home.x, home.y, ap.x, ap.y);
                return;
            }
            if (!cell.canDrag) return;
            var ax = ap.x;
            if (!cell.dockUi.dragging) {
                if (Math.abs(ax - pressX) < 8) return;
                cell.dockUi.beginDrag(cell.index, cell.cellData.key, pressX);
            }
            if (cell.isDragged) cell.dockUi.dragUpdate(ax);
        }
        onReleased: mouse => {
            if (cell.dockUi.tearing) { cell.tearOverlay.endTear(); return; }
            if (cell.dockUi.dragging && cell.isDragged) cell.dockUi.endDrag();
        }
        onCanceled: cell.cancelGesture()
        onWheel: wheel => { wheel.accepted = host.wheelCycle(cell.cellData, wheel, dockWindow.mon.name); }
        onClicked: mouse => {
            if (cell.dockUi.justDragged) return;
            if (mouse.button === Qt.RightButton) {
                cell.dockUi.menuCx = cell.mapToItem(cell.dockUi, cell.width / 2, 0).x;
                cell.dockUi.menuModel = cell.host.menuFor(cell.cellData, cell.dockWindow.mon.name);
                cell.dockUi.menuCell = cell;
                cell.dockUi.menuItem = cell.cellData;
                cell.dockUi.syncMenu();
            } else if (cell.cellData.kind === "file") {
                host.openPinnedFile(cell.cellData.path);
            } else if (cell.cellData.kind === "folder") {
                if (cell.dockUi.stackItem && cell.dockUi.stackItem.key === cell.cellData.key) { cell.dockUi.stackItem = null; return; }
                cell.dockUi.stackCx = cell.mapToItem(cell.dockUi, cell.width / 2, 0).x;
                cell.dockUi.stackItem = cell.cellData;
                cell.host.loadStack(cell.cellData.path);
                if (cell.host.bar) cell.host.bar.playSound("pop", 0.5);
            } else {
                cell.host.activate(cell.cellData, mouse.button === Qt.MiddleButton, cell.dockWindow.mon.name);
            }
        }
    }

    DropArea {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: -cell.host.bottomPad
        width: cell.width
        height: tileVisual.iconHeight + cell.host.bottomPad
        enabled: !cell.isSep && ((cell.cellData.kind === "app" && !cell.cellData.special) || cell.cellData.kind === "win")
        onEntered: drag => {
            if (drag.hasUrls) cell.dockUi.fileDragEnter(drag, cell.mapToItem(cell.dockUi, drag.x, 0).x);
            else cell.dockUi.anyDragEnter(drag);
            dropSpring.restart();
        }
        onPositionChanged: drag => {
            cell.dragEndTimer.stop();
            if (drag.hasUrls) cell.dockWindow.fileDragX = cell.mapToItem(cell.dockUi, drag.x, 0).x;
        }
        onExited: { dropSpring.stop(); cell.dragEndTimer.restart(); }
        onDropped: drop => {
            dropSpring.stop();
            if (!drop.hasUrls) { drop.accepted = false; cell.dragEndTimer.restart(); return; }
            drop.accept(Qt.CopyAction);
            cell.dockWindow.fileDragX = cell.mapToItem(cell.dockUi, drop.x, 0).x;
            if (!dockWindow.gapWanted) { cell.dragEndTimer.restart(); host.openDroppedFiles(cell.cellData, drop.urls); }
            else cell.dockUi.fileDropPin(drop);
        }
    }
}
