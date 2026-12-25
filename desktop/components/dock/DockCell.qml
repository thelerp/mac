import QtQuick
import Quickshell
import UI

Item {
    id: cell

    required property var modelData
    required property int index
    required property var dockWindow
    required property var dockUi
    required property var host
    required property Item dockRow
    required property Item dockBar
    required property var tearOverlay
    required property Timer dragEndTimer
    required property ShellScreen mon

    required property int iconSize
    required property int dockSpacing
    required property int sepWidth
    required property int bottomPad
    required property int leaveMs
    required property real effMag
    required property real magnification
    required property real magRadius
    required property real localTotalW0
    required property real monScale
    required property real barTargetY
    required property bool windowVisible
    required property bool showIndicators
    required property bool windowCapture
    required property bool bounceOnLaunch
    required property bool iconTint
    required property string iconTintColor
    required property real iconTintStrength
    required property bool dockDark
    required property bool hubWindowCapture
    required property real pointerMx
    required property real refLeft
    required property real magStrength
    required property bool dockTucked
    required property bool dockDragging
    required property int dockDragIndex
    required property int dockDragTarget
    required property string dockDragKey
    required property bool dockDragTail
    required property real dockDragPointerX
    required property real dockDragGrabOffset
    required property real dockDragShiftW
    required property bool dockDragCommitting
    required property bool dockTearing
    required property string tearItemKey
    required property int pinGapIndex
    required property real pinGapVal
    required property bool pinDropCommit

    readonly property string key: modelData && modelData.key !== undefined ? String(modelData.key) : ""
    readonly property var cellData: dockWindow.localMap[key] || ({ kind: "sep", key: key, nA: 0, nS: 0 })
    readonly property string cellKey: cellData.key !== undefined ? String(cellData.key) : ""
    readonly property string cellKind: cellData.kind !== undefined ? String(cellData.kind) : "sep"
    readonly property string cellSpecial: cellData.special !== undefined ? String(cellData.special) : ""
    readonly property bool cellRunning: Boolean(cellData.running)
    readonly property bool cellPinned: cellData.pinned === true
    readonly property int cellNA: cellData.nA !== undefined ? Number(cellData.nA) : 0
    readonly property int cellNS: cellData.nS !== undefined ? Number(cellData.nS) : 0
    readonly property bool isSep: cellKind === "sep"

    // Spring-loading: a file held over an app opens it (not while over the pinned-paths gap).
    Timer {
        id: dropSpring
        interval: 550
        repeat: false
        onTriggered: if (!cell.dockWindow.gapWanted) cell.host.springApp(cell.cellData, cell.mon.name)
    }

    readonly property bool canDrag: !isSep && cellKind === "app" && ((cellPinned && cellSpecial === "") || cellSpecial === "apps")
    readonly property bool torn: dockTearing && tearItemKey !== "" && !isSep && tearItemKey === cellKey
    opacity: (torn ? 0.3 : (isDragged ? 0.92 : 1)) * (leavingCell ? appear : 1)
    Behavior on opacity {
        NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic }
    }
    readonly property bool isDragged: dockDragging && cellKey === dockDragKey

    // 0 left of the drag-to-pin gap, 1 right of it. Only eases when the gap moves under the pointer.
    property real pinSide: (pinGapIndex >= 0 && index >= pinGapIndex) ? 1 : 0
    Behavior on pinSide {
        enabled: cell.pinGapVal > 0.5 && !cell.pinDropCommit
        NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic }
    }
    readonly property real pinShift: pinSide * dockWindow.pinGap
    readonly property real draggedOffset: {
        if (!isDragged) return 0;
        return (dockDragPointerX - dockDragGrabOffset) - (dockBar.x + dockRow.x + cell.x + cell.width / 2);
    }
    // -1, 0, or +1 slot shift. Eases only when dragTarget crosses this cell; multiplying by live
    // dragShiftW keeps neighbors locked to the dragged icon's magnified width with zero lag.
    property real dragSlotShift: {
        if (!dockDragging) return 0;
        if (isSep && !dockDragTail) return 0;
        if (isDragged) return 0;
        if (dockDragIndex < index && index <= dockDragTarget) return -1;
        if (dockDragTarget <= index && index < dockDragIndex) return 1;
        return 0;
    }
    Behavior on dragSlotShift {
        enabled: !cell.dockDragCommitting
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
    readonly property real dx: (isDragged ? draggedOffset : dragSlotShift * dockDragShiftW) + dropOffset
    transform: Translate { x: cell.dx + cell.pinShift }
    z: (isDragged || (dropSettleAnim.running && dropFront)) ? 100 : 0

    function clearDropSettle(): void {
        dropSettleAnim.stop();
        dropOffset = 0;
        dropFront = false;
    }

    function settleFrom(offset: real, front: bool): void {
        dropSettleAnim.stop();
        if (Math.abs(offset) < 0.5 || Theme.fast <= 0) {
            dropOffset = 0;
            dropFront = false;
            return;
        }
        dropFront = front;
        dropOffset = offset;
        dropSettleAnim.start();
    }

    readonly property Item iconImg: tileVisual.iconImg
    readonly property real iconHeight: tileVisual.iconHeight
    readonly property real iconLift: tileVisual.lift
    readonly property bool leavingCell: cellData.leaving === true
    property real appear: cellData.fresh ? 0 : 1
    Behavior on appear { NumberAnimation { duration: cell.leavingCell ? cell.leaveMs : 320; easing.type: cell.leavingCell ? Easing.InOutCubic : Easing.OutCubic } }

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
        if (!dockDragging || dockDragTarget < 0 || dockDragIndex < 0) return cellNA;
        return cellNA + dragSlotShift;
    }
    readonly property real c0: {
        if (isDragged) {
            var minC0 = iconSize / 2;
            var maxC0 = Math.max(minC0, localTotalW0 - minC0);
            return Math.max(minC0, Math.min(maxC0, pointerMx - refLeft));
        }
        return visualNA * (iconSize + dockSpacing)
               + cellNS * (sepWidth + dockSpacing)
               + (isSep ? sepWidth : iconSize) / 2;
    }
    readonly property real s: {
        if (isSep || magStrength <= 0.001) return 1;
        var dist = Math.abs(pointerMx - refLeft - cell.c0);
        var R = magRadius;
        var f = dist < R ? 0.5 * (1 + Math.cos(Math.PI * dist / R)) : 0;
        return 1 + (effMag - 1) * f * magStrength;
    }

    width: isSep ? sepWidth * appear : iconSize * s * appear
    height: iconSize

    DockTileVisual {
        id: tileVisual
        host: cell.host
        mon: cell.mon
        monScale: cell.monScale
        cellData: cell.cellData
        isSep: cell.isSep
        cellKey: cell.cellKey
        cellKind: cell.cellKind
        cellSpecial: cell.cellSpecial
        cellRunning: cell.cellRunning
        dockDark: cell.dockDark
        hubWindowCapture: cell.hubWindowCapture
        pressed: ma.pressed
        windowVisible: cell.windowVisible
        tucked: cell.dockTucked
        iconSize: cell.iconSize
        effMag: cell.effMag
        magnification: cell.magnification
        scaleFactor: cell.s
        appear: cell.appear
        strength: cell.magStrength
        showIndicators: cell.showIndicators
        windowCapture: cell.windowCapture
        bounceOnLaunch: cell.bounceOnLaunch
        iconTint: cell.iconTint
        iconTintColor: cell.iconTintColor
        iconTintStrength: cell.iconTintStrength
        surfaceX: cell.magStrength <= 0.01 ? (cell.dockBar.x + cell.dockRow.x + cell.x) : 0
        surfaceY: cell.magStrength <= 0.01 ? (cell.barTargetY + cell.dockRow.y) : 0
    }

    Connections {
        target: ma
        function onContainsMouseChanged(): void {
            if (ma.containsMouse && !cell.isSep && !ma.pressed)
                cell.dockUi.scheduleTip(cell);
            else
                cell.dockUi.clearTip(cell);
        }
        function onPressedChanged(): void { if (ma.pressed) cell.dockUi.clearTip(cell); }
    }
    readonly property bool ownsTear: dockTearing && tearItemKey !== "" && tearItemKey === cell.key
    readonly property bool ownsDrag: dockDragging && cell.key !== "" && dockDragKey === cell.key
    function cancelGesture(): void {
        if (ownsTear && tearOverlay) {
            if (tearOverlay.abortTear) tearOverlay.abortTear();
            else tearOverlay.endTear();
        }
        if (ownsDrag) {
            dockUi.dragTarget = dockDragIndex;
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
        anchors.bottomMargin: -cell.bottomPad
        width: cell.width
        height: tileVisual.iconHeight + cell.bottomPad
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
            if (cell.dockTearing) { cell.tearOverlay.updatePosition(ap.x, ap.y); return; }
            if (pressY - ap.y > 56 && (cell.cellKind === "app" || cell.cellKind === "win") && cell.cellSpecial === "") {
                var home = tileVisual.iconImg.mapToItem(cell.dockUi, tileVisual.iconImg.width / 2, tileVisual.iconImg.height / 2);
                cell.dockUi.startTear(cell.cellData, cell.host.cellIconSrc(cell.cellData, cell.iconSize), home.x, home.y, ap.x, ap.y);
                return;
            }
            if (!cell.canDrag) return;
            var ax = ap.x;
            if (!cell.dockDragging) {
                if (Math.abs(ax - pressX) < 8) return;
                cell.dockUi.beginDrag(cell.index, cell.cellKey, pressX);
            }
            if (cell.isDragged) cell.dockUi.dragUpdate(ax);
        }
        onReleased: mouse => {
            if (cell.dockTearing) { cell.tearOverlay.endTear(); return; }
            if (cell.dockDragging && cell.isDragged) cell.dockUi.endDrag();
        }
        onCanceled: cell.cancelGesture()
        onWheel: wheel => { wheel.accepted = cell.host.wheelCycle(cell.cellData, wheel, cell.mon.name); }
        onClicked: mouse => {
            if (cell.dockUi.justDragged) return;
            if (mouse.button === Qt.RightButton) {
                cell.dockUi.menuCx = cell.mapToItem(cell.dockUi, cell.width / 2, 0).x;
                cell.dockUi.menuModel = cell.host.menuFor(cell.cellData, cell.mon.name);
                cell.dockUi.menuCell = cell;
                cell.dockUi.menuItem = cell.cellData;
                cell.dockUi.syncMenu();
            } else if (cell.cellData.kind === "file") {
                cell.host.openPinnedFile(cell.cellData.path);
            } else if (cell.cellKind === "folder") {
                if (cell.dockUi.stackItem && cell.dockUi.stackItem.key === cell.cellKey) { cell.dockUi.stackItem = null; return; }
                cell.dockUi.stackCx = cell.mapToItem(cell.dockUi, cell.width / 2, 0).x;
                cell.dockUi.stackItem = cell.cellData;
                cell.host.loadStack(cell.cellData.path);
                if (cell.host.bar) cell.host.bar.playSound("pop", 0.5);
            } else {
                cell.host.activate(cell.cellData, mouse.button === Qt.MiddleButton, cell.mon.name);
            }
        }
    }

    DropArea {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: -cell.bottomPad
        width: cell.width
        height: tileVisual.iconHeight + cell.bottomPad
        enabled: !cell.isSep && ((cell.cellKind === "app" && cell.cellSpecial === "") || cell.cellKind === "win")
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
            if (!cell.dockWindow.gapWanted) { cell.dragEndTimer.restart(); cell.host.openDroppedFiles(cell.cellData, drop.urls); }
            else cell.dockUi.fileDropPin(drop);
        }
    }
}
