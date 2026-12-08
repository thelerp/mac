pragma ComponentBehavior: Bound

import QtQuick
import UI
import LerpCore

Item {
    id: root

    required property var host
    required property var panel
    required property var barPal

    readonly property bool open: panel.pop === "cal"
    property bool mounted: false
    Component.onCompleted: Qt.callLater(function () { root.mounted = true; })

    readonly property real ps: panel.barPopupScale !== undefined ? panel.barPopupScale : host.barPopupScale
    readonly property int barH: panel.barH !== undefined ? panel.barH : host.barH

    z: 10
    width: 310
    height: bodyCol.height + 28
    x: Math.max(6, panel.width - width - 8)
    y: root.barH + 6
    opacity: mounted && open ? 1 : 0
    visible: opacity > 0
    scale: root.ps * (mounted && open ? 1 : 0.96)
    transformOrigin: Item.TopRight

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
        dark: host.effDark
        cornerR: 24
        tint: host.glassOpacity
    }

    MenuBorder {
        anchors.fill: parent
        z: 2
        cornerR: 24
        dark: host.effDark
        tint: host.menuBorderColor
    }

    MouseArea {
        anchors.fill: parent
    }

    Column {
        id: bodyCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.topMargin: 14
        spacing: 8

        Text {
            width: parent.width
            text: I18n.locale().toString(host.currentDate, "dddd")
            color: barPal.fg2
            font.family: barPal.fam
            font.pixelSize: 12
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            text: I18n.locale().toString(host.currentDate, I18n.tr("d MMMM yyyy"))
            color: barPal.fg
            font.family: barPal.fam
            font.pixelSize: 22
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }

        Item {
            width: parent.width
            height: 28

            Text {
                anchors.left: parent.left
                anchors.right: navRow.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.locale().monthName(panel.calMonth, Locale.LongFormat) + " " + panel.calYear
                color: barPal.fg
                font.family: barPal.fam
                font.pixelSize: 14
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            Row {
                id: navRow
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Rectangle {
                    width: 26
                    height: 26
                    radius: 13
                    color: prevMa.containsMouse ? barPal.hover : "transparent"

                    BarGlyph {
                        anchors.centerIn: parent
                        kind: "chevL"
                        width: 14
                        height: 14
                        color: barPal.fg
                    }

                    MouseArea {
                        id: prevMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panel.shiftMonth(-1)
                    }
                }

                Rectangle {
                    width: 26
                    height: 26
                    radius: 13
                    color: nextMa.containsMouse ? barPal.hover : "transparent"

                    BarGlyph {
                        anchors.centerIn: parent
                        kind: "chevR"
                        width: 14
                        height: 14
                        color: barPal.fg
                    }

                    MouseArea {
                        id: nextMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panel.shiftMonth(1)
                    }
                }
            }
        }

        Row {
            width: parent.width

            Repeater {
                model: 7

                Item {
                    required property int index
                    readonly property int dayOfWeek: ((host.weekStartsMonday ? 0 : 6) + index) % 7 + 1

                    width: bodyCol.width / 7
                    height: 20

                    Text {
                        anchors.centerIn: parent
                        text: I18n.locale().dayName(parent.dayOfWeek, Locale.NarrowFormat)
                        color: barPal.fg3
                        font.family: barPal.fam
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }
                }
            }
        }

        Grid {
            width: parent.width
            columns: 7

            Repeater {
                model: panel.calData

                Item {
                    required property var modelData
                    readonly property bool inCurMonth: modelData.cur !== undefined
                        ? modelData.cur
                        : (modelData.inMonth !== undefined ? modelData.inMonth : true)

                    width: bodyCol.width / 7
                    height: 32

                    Rectangle {
                        anchors.centerIn: parent
                        width: 28
                        height: 28
                        radius: 14
                        color: host.accent
                        visible: !!parent.modelData.today
                    }

                    Text {
                        anchors.centerIn: parent
                        text: parent.modelData.n
                        color: parent.modelData.today ? "#ffffff" : (parent.inCurMonth ? barPal.fg : barPal.fg3)
                        font.family: barPal.fam
                        font.pixelSize: 13
                        font.weight: parent.modelData.today ? Font.DemiBold : Font.Normal
                    }
                }
            }
        }
    }
}
