pragma ComponentBehavior: Bound
import QtQuick
import UI
import Lerp.Core
import ".."
import "../ControlCenterLayout.js" as CCLayout

Item {
    id: menu

    required property var t
    required property var gx
    required property string demiFont
    property var sizes: []
    property int currentW: 1
    property int currentH: 1

    signal sizePicked(int w, int h)
    signal removePicked

    readonly property int rowH: 30
    readonly property int pad: 6

    width: 138
    height: menuCol.implicitHeight + pad * 2
    z: 80

    GGlass {
        anchors.fill: parent
        gx: menu.gx
        cornerR: 14
    }

    Rectangle {
        anchors.fill: parent
        radius: 14
        color: menu.gx.dark ? Qt.rgba(0.10, 0.11, 0.13, 0.72) : Qt.rgba(0.98, 0.98, 1.0, 0.84)
    }

    CornerBorder {
        z: 2
        anchors.fill: parent
        cornerR: 14
        dark: menu.gx.dark
        tint: menu.gx.borderTint
        amount: menu.gx.borderAmount
        lineW: 0.9
    }

    Column {
        id: menuCol
        x: menu.pad
        y: menu.pad
        width: menu.width - menu.pad * 2
        spacing: 2

        Text {
            visible: menu.sizes && menu.sizes.length > 0
            x: 10
            topPadding: 3
            bottomPadding: 2
            text: I18n.tr("Size")
            color: menu.t.fg2
            opacity: 0.72
            font.family: menu.demiFont
            font.pixelSize: Theme.type.small
            font.weight: Font.Medium
        }

        Repeater {
            model: menu.sizes || []

            Item {
                id: opt
                required property var modelData
                readonly property int sw: modelData[0]
                readonly property int sh: modelData[1]
                readonly property bool selected: sw === menu.currentW && sh === menu.currentH

                width: menuCol.width
                height: menu.rowH

                Rectangle {
                    anchors.fill: parent
                    radius: 8
                    color: optMa.containsMouse
                        ? (menu.t.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.08))
                        : "transparent"
                }

                WGlyph {
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 12
                    height: 12
                    kind: "check"
                    color: Theme.colors.text
                    visible: opt.selected
                }

                Text {
                    x: 26
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 34
                    text: CCLayout.sizeLabel(opt.sw, opt.sh, I18n.tr)
                    color: Theme.colors.text
                    font.family: menu.demiFont
                    font.pixelSize: Theme.type.footnote
                    font.weight: opt.selected ? Font.DemiBold : Font.Medium
                    elide: Text.ElideRight
                }

                MouseArea {
                    id: optMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: menu.sizePicked(opt.sw, opt.sh)
                }
            }
        }

        Divider {
            visible: menu.sizes && menu.sizes.length > 0
            width: menuCol.width - 12
            anchors.horizontalCenter: parent.horizontalCenter
        }

        Item {
            width: menuCol.width
            height: menu.rowH

            Rectangle {
                anchors.fill: parent
                radius: 8
                color: delMa.containsMouse ? Qt.rgba(1.0, 0.27, 0.23, 0.18) : "transparent"
            }

            Text {
                x: 26
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 34
                text: I18n.tr("Remove")
                color: "#FF453A"
                font.family: menu.demiFont
                font.pixelSize: Theme.type.footnote
                font.weight: Font.Medium
            }

            MouseArea {
                id: delMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: menu.removePicked()
            }
        }
    }
}
