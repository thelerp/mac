pragma ComponentBehavior: Bound

import QtQuick
import UI

Item {
    id: root

    required property var host
    required property var panel
    required property var barPal

    readonly property bool open: panel.pop === "kb"
    property bool mounted: false
    // Latch anchor X on open so closing animations stay put if another popover moves panel.menuX.
    property real anchorX: panel.menuX
    Component.onCompleted: Qt.callLater(function () { root.mounted = true; })

    onOpenChanged: {
        if (open)
            anchorX = panel.menuX;
    }

    readonly property real ps: panel.barPopupScale !== undefined ? panel.barPopupScale : host.barPopupScale
    readonly property int barH: panel.barH !== undefined ? panel.barH : host.barH

    z: 10
    width: 250
    height: layoutList.height + 16
    x: Math.max(6, Math.min(panel.width - width * root.ps - 8, (anchorX - (panel.windowX || 0)) - width / 2))
    y: root.barH + 6
    opacity: mounted && open ? 1 : 0
    visible: opacity > 0
    scale: root.ps * (mounted && open ? 1 : 0.96)
    transformOrigin: Item.Top

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.fast
        }
    }

    Behavior on scale {
        NumberAnimation {
            duration: Theme.fast
            easing.type: Easing.OutCubic
        }
    }

    LGlass {
        anchors.fill: parent
        dark: root.host.effDark
        cornerR: 22
        tint: root.host.glassOpacity
    }

    MenuBorder {
        anchors.fill: parent
        z: 2
        cornerR: 22
        dark: root.host.effDark
        tint: root.host.menuBorderColor
    }

    MouseArea {
        anchors.fill: parent
    }

    Column {
        id: layoutList
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 8

        Repeater {
            model: root.host.kbLayouts

            Rectangle {
                id: rowItem
                required property var modelData
                required property int index

                readonly property bool active: index === root.host.kbIndex

                width: layoutList.width
                height: 40
                radius: 12
                color: rowMa.containsMouse ? root.barPal.hover : "transparent"

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.right: codeLabel.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: rowItem.modelData.name || ""
                    color: root.barPal.fg
                    font.family: root.barPal.fam
                    font.pixelSize: 13
                    font.weight: rowItem.active ? Font.DemiBold : Font.Normal
                    elide: Text.ElideRight
                }

                Text {
                    id: codeLabel
                    anchors.right: checkIcon.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: (rowItem.modelData.code || "").toUpperCase()
                    color: root.barPal.fg2
                    font.family: root.barPal.fam
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }

                BarGlyph {
                    id: checkIcon
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    kind: "check"
                    width: 14
                    height: 14
                    color: root.barPal.fg
                    visible: rowItem.active
                }

                MouseArea {
                    id: rowMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.host.switchKeyboardLayout(rowItem.index);
                        root.panel.pop = "";
                    }
                }
            }
        }
    }
}
