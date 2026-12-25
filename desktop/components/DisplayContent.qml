pragma ComponentBehavior: Bound
import QtQuick
import UI
import Lerp.Core

Column {
    id: dispCol
    required property var host
    required property var panel
    property var pp: null
    property var gx: null

    readonly property string demiFont: host.fontForWeight(Font.DemiBold, pp.fam)
    readonly property string normalFont: host.fontForWeight(Font.Normal, pp.fam)

    width: parent ? parent.width : 294
    spacing: 0

    Item {
        width: parent.width
        height: 24
        Text {
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.tr("Display")
            color: dispCol.pp.fg
            font.family: dispCol.demiFont
            font.pixelSize: 14
            font.weight: Font.DemiBold
        }
    }

    Item {
        width: parent.width
        height: 30
        CCSlider {
            t: dispCol.pp
            gx: dispCol.gx
            alwaysShowKnob: true
            x: 4
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 8
            value: dispCol.host.brightness
            leftKind: "sun"; leftLevel: 1
            rightKind: "sun"; rightLevel: 3
            onMoved: v => dispCol.host.setBrightness(v)
        }
    }

    Item { width: 1; height: 8 }

    Row {
        width: parent.width
        height: 82

        Repeater {
            model: [
                { id: "darkmode", title: I18n.tr("Dark Mode"), kind: "contrast", active: dispCol.host.darkMode, toggle: function () { dispCol.host.setAppearance(dispCol.host.darkMode ? "light" : "dark"); } },
                { id: "nightshift", title: I18n.tr("Night Shift"), kind: "nightshift", active: dispCol.host.nightOn, toggle: function () { dispCol.host.toggleNight(); } },
                { id: "keepawake", title: I18n.tr("Keep Awake"), kind: "coffee", active: dispCol.host.keepAwake, toggle: function () { dispCol.host.toggleKeepAwake(); } }
            ]

            delegate: Item {
                id: cell
                required property var modelData
                width: dispCol.width / 3
                height: 82

                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    spacing: 0

                    Rectangle {
                        id: disc
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 40; height: 40; radius: 20
                        color: cell.modelData.active
                            ? "#F2F2F7"
                            : (dispCol.pp.dark
                                ? Qt.rgba(1, 1, 1, cellMa.containsMouse ? 0.24 : 0.16)
                                : Qt.rgba(0, 0, 0, cellMa.containsMouse ? 0.16 : 0.10))
                        scale: cellMa.pressed ? 0.92 : 1
                        Behavior on color { ColorAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }

                        BarGlyph {
                            anchors.centerIn: parent
                            width: 20; height: 20
                            kind: cell.modelData.kind
                            color: cell.modelData.active ? "#1D1D1F" : dispCol.pp.fg
                        }
                    }

                    Item { width: 1; height: 6 }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: cell.modelData.title
                        color: dispCol.pp.fg
                        font.family: dispCol.demiFont
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    Item { width: 1; height: 1 }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: cell.modelData.active ? I18n.tr("On") : I18n.tr("Off")
                        color: dispCol.pp.fg2
                        font.family: dispCol.normalFont
                        font.pixelSize: 11
                    }
                }

                MouseArea {
                    id: cellMa
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: cell.modelData.toggle()
                }
            }
        }
    }

    PopoverSettingsFooter {
        width: parent.width
        host: dispCol.host
        panel: dispCol.panel
        pp: pp
        fontFamily: dispCol.normalFont
        topGap: 6
        label: I18n.tr("Display Settings\u2026")
        settingsPage: "displays"
    }
}
