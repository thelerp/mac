pragma ComponentBehavior: Bound
import QtQuick
import UI
import Lerp.Core

Item {
    id: stack

    required property var host
    required property var panel
    required property var hover
    property var metrics: null
    readonly property var met: metrics || host
    property int iconSize: -1
    property int bgHeight: -1
    readonly property int effIconSize: iconSize > 0 ? iconSize : met.iconSize
    readonly property int effBgHeight: bgHeight > 0 ? bgHeight : met.bgHeight
    property var files: []
    property real cx: 0
    property bool shown: false
    readonly property bool open: shown

    signal close()

    property real t: 0
    property int hoveredIdx: -1
    property bool everHovered: false

    readonly property int count: files ? files.length : 0
    readonly property real baseY: panel.height - met.margin - effBgHeight - effIconSize * (met.effMag - 1) * 0.4 - 6
    readonly property int lean: cx > panel.width - 260 ? -1 : 1
    readonly property real step: Math.max(48, Math.min(56, (baseY - 40) / (count + 0.6)))
    readonly property bool dockHovered: Boolean(hover && (hover.hovered === true || hover.containsMouse === true))
    readonly property bool fanOrDockHovered: hoveredIdx >= 0 || dockHovered

    z: 55
    anchors.fill: parent
    visible: shown || t > 0.001 || fanAnim.running

    Component.onCompleted: {
        if (shown) {
            forceActiveFocus();
            fanAnim.from = 0;
            fanAnim.to = 1;
            fanAnim.start();
        }
    }

    onShownChanged: {
        if (shown) {
            everHovered = false;
            hoveredIdx = -1;
            forceActiveFocus();
        }
        fanAnim.stop();
        fanAnim.from = t;
        fanAnim.to = shown ? 1 : 0;
        fanAnim.start();
    }

    NumberAnimation {
        id: fanAnim
        target: stack
        property: "t"
        duration: 460
        easing.type: Easing.OutQuint
    }

    Timer {
        id: graceTimer
        interval: 1800
        running: stack.shown && !stack.everHovered && !stack.fanOrDockHovered
        repeat: false
        onTriggered: {
            if (stack.shown && !stack.fanOrDockHovered)
                stack.close();
        }
    }

    Timer {
        id: leaveTimer
        interval: 500
        running: stack.shown && (stack.everHovered || (!fanAnim.running && stack.t >= 0.99)) && !stack.fanOrDockHovered
        repeat: false
        onTriggered: {
            if (stack.shown && !stack.fanOrDockHovered)
                stack.close();
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: stack.shown
        acceptedButtons: Qt.AllButtons
        onPressed: stack.close()
    }

    Repeater {
        model: stack.files

        delegate: Item {
            id: fanItem
            required property var modelData
            required property int index

            readonly property real delay: Math.min(0.6, index * 0.06)
            readonly property real raw: Math.max(0, Math.min(1, (stack.t - delay) / Math.max(0.01, 1 - delay)))
            readonly property real p: 1 - Math.pow(1 - raw, 3)
            readonly property real angleDeg: stack.lean * Math.min(28, (index + 1) * 3.2) * p
            readonly property real rad: angleDeg * Math.PI / 180
            readonly property real dist: (index + 1) * stack.step * p
            readonly property bool isImg: Boolean(modelData && (modelData.isImage || /\.(png|jpe?g|webp|gif|bmp|svg|avif)$/i.test(modelData.path || modelData.name || "")))

            property real hoverScale: itemMouse.containsMouse ? 1.12 : 1.0

            Behavior on hoverScale {
                NumberAnimation {
                    duration: Theme.fast
                    easing.type: Easing.OutCubic
                }
            }

            width: 40
            height: 40
            x: stack.cx + Math.sin(rad) * dist * 1.4 - width * 0.5
            y: stack.baseY - Math.cos(rad) * dist - height * 0.5
            rotation: angleDeg * 0.55
            scale: (0.55 + 0.45 * p) * hoverScale
            opacity: p

            Rectangle {
                id: iconBox
                anchors.fill: parent
                radius: 9
                color: itemMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.25)
                border.width: itemMouse.containsMouse ? 1.5 : 1
                border.color: itemMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.65) : Qt.rgba(1, 1, 1, 0.18)

                Behavior on color {
                    ColorAnimation {
                        duration: Theme.fast
                    }
                }
                Behavior on border.color {
                    ColorAnimation {
                        duration: Theme.fast
                    }
                }

                Image {
                    anchors.fill: parent
                    anchors.margins: fanItem.isImg ? 2 : 4
                    cache: true
                    sourceSize: Qt.size(80, 80)
                    fillMode: fanItem.isImg ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                    source: fanItem.isImg
                        ? ("file://" + (fanItem.modelData.path || ""))
                        : stack.host.iconSrc(fanItem.modelData.isDir ? "folder" : "text-x-generic")
                    clip: fanItem.isImg
                }
            }

            Text {
                anchors.verticalCenter: iconBox.verticalCenter
                anchors.left: stack.lean > 0 ? iconBox.right : undefined
                anchors.leftMargin: stack.lean > 0 ? 6 : 0
                anchors.right: stack.lean < 0 ? iconBox.left : undefined
                anchors.rightMargin: stack.lean < 0 ? 6 : 0
                width: Math.min(implicitWidth, 140)
                text: fanItem.modelData ? (fanItem.modelData.name || "") : ""
                color: "#ffffff"
                style: Text.Outline
                styleColor: Qt.rgba(0, 0, 0, 0.85)
                font.pixelSize: 10
                font.weight: Font.Medium
                elide: Text.ElideMiddle
                maximumLineCount: 1
                rotation: -fanItem.rotation
                opacity: fanItem.p
            }

            MouseArea {
                id: itemMouse
                anchors.fill: iconBox
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: {
                    stack.hoveredIdx = fanItem.index;
                    stack.everHovered = true;
                }
                onExited: {
                    if (stack.hoveredIdx === fanItem.index)
                        stack.hoveredIdx = -1;
                }
                onClicked: {
                    var it = fanItem.modelData;
                    stack.close();
                    if (it.isDir)
                        Surfaces.openFiles(it.path);
                    else
                        DesktopToolsService.openPath(it.path);
                }
            }
        }
    }
}
