import QtQuick
import UI

Item {
    id: cell

    required property var e
    property bool darkMode: false
    property bool reduceMotion: false
    property color fgColor: "white"
    property string normalFont: ""
    property string boldFont: ""
    property string iconSource: ""
    property Item dragRoot: null
    property Item cardRoot: null

    signal activated
    signal hoverChanged(bool hovered)
    signal contextRequested(real cardX, real cardY)
    signal pinDragStarted(real x, real y, string iconSrc)
    signal pinDragMoved(real x, real y)
    signal pinDragEnded(bool commit)

    Rectangle {
        anchors.fill: parent
        anchors.margins: 3
        radius: 14
        color: cell.darkMode ? Qt.rgba(1, 1, 1, 0.11) : Qt.rgba(0, 0, 0, 0.07)
        opacity: cellMa.containsMouse ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: cell.reduceMotion ? 0 : Theme.fast
            }
        }
    }

    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 10
        width: 56
        height: 56

        TintedIconImage {
            id: cellImg
            anchors.fill: parent
            source: cell.iconSource
            sourceSize: Qt.size(128, 128)
            asynchronous: true
            visible: source !== "" && status !== Image.Error
        }

        Rectangle {
            visible: !cellImg.visible
            anchors.fill: parent
            radius: 14
            color: cell.darkMode ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.08)

            Text {
                anchors.centerIn: parent
                text: cell.e.name.charAt(0).toUpperCase()
                color: cell.fgColor
                font.family: cell.boldFont
                font.pixelSize: 24
            }
        }
    }

    Text {
        y: 72
        width: parent.width - 8
        anchors.horizontalCenter: parent.horizontalCenter
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: cell.e.name
        color: cell.fgColor
        font.family: cell.normalFont
        font.pixelSize: 12
    }

    MouseArea {
        id: cellMa
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        property point dragStart: Qt.point(0, 0)
        property bool appDragging: false
        property bool appDragSuppress: false

        onEntered: cell.hoverChanged(true)
        onExited: cell.hoverChanged(false)
        onPressed: mouse => {
            if (mouse.button === Qt.RightButton) {
                const cp = mapToItem(cell.cardRoot, mouse.x, mouse.y);
                cell.contextRequested(cp.x, cp.y);
                return;
            }
            dragStart = mapToItem(cell.dragRoot, mouse.x, mouse.y);
            appDragging = false;
            appDragSuppress = false;
        }
        onPositionChanged: mouse => {
            if (!(mouse.buttons & Qt.LeftButton)) return;
            const p = mapToItem(cell.dragRoot, mouse.x, mouse.y);
            if (!appDragging && Math.abs(p.x - dragStart.x) + Math.abs(p.y - dragStart.y) > 12) {
                appDragging = true;
                appDragSuppress = true;
                cell.pinDragStarted(p.x, p.y, String(cellImg.source));
            }
            if (appDragging) cell.pinDragMoved(p.x, p.y);
        }
        onReleased: {
            if (!appDragging) return;
            appDragging = false;
            cell.pinDragEnded(true);
        }
        onCanceled: {
            appDragging = false;
            appDragSuppress = false;
            cell.pinDragEnded(false);
        }
        onClicked: mouse => {
            if (mouse.button !== Qt.LeftButton) return;
            if (appDragSuppress) {
                appDragSuppress = false;
                return;
            }
            cell.activated();
        }
    }
}
