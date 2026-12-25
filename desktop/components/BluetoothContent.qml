pragma ComponentBehavior: Bound
import QtQuick
import Lerp.Core

Item {
    id: content

    required property var host
    required property var panel
    property var pp: null

    readonly property var devices: content.host.btDevices || []
    readonly property string demiFont: content.host.fontForWeight(Font.DemiBold, content.pp.fam)
    readonly property string normalFont: content.host.fontForWeight(Font.Normal, content.pp.fam)

    width: parent ? parent.width : 294
    implicitHeight: blocks.implicitHeight
    height: implicitHeight

    Column {
        id: blocks
        width: content.width
        spacing: 0

        Item {
            width: blocks.width
            height: 30

            Text {
                x: 8
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr("Bluetooth")
                color: content.pp.fg
                font.family: content.demiFont
                font.pixelSize: 14
                font.weight: Font.DemiBold
            }

            PSwitch {
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                host: content.host
                t: content.pp
                checked: content.host.btOn
                onToggled: content.host.toggleBt()
            }
        }

        Item { width: 1; height: 5 }
        Rectangle { x: 8; width: blocks.width - 16; height: 1; color: content.pp.sep }

        Item {
            visible: content.host.btOn && content.devices.length > 0
            width: blocks.width
            height: 24

            Text {
                x: 8
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 3
                text: I18n.tr("Devices")
                color: content.pp.fg2
                font.family: content.demiFont
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }
        }

        ListView {
            visible: content.host.btOn && content.devices.length > 0
            width: blocks.width
            height: Math.min(contentHeight, 240)
            clip: true
            spacing: 2
            model: content.devices
            contentWidth: width
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick

            delegate: Item {
                id: row
                required property var modelData
                width: ListView.view.width
                height: 36

                readonly property bool busy: content.host.btBusy === modelData.mac
                readonly property bool hovered: rowMouse.containsMouse

                Rectangle {
                    anchors.fill: parent
                    radius: 10
                    color: content.pp.hover
                    visible: row.hovered && !row.busy
                }

                Rectangle {
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 26; height: 26; radius: 13
                    color: row.modelData.connected ? "white" : (content.pp.dark ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(0, 0, 0, 0.10))
                    BarGlyph {
                        anchors.centerIn: parent
                        width: 14; height: 14
                        kind: row.modelData.icon || "bluetooth"
                        color: row.modelData.connected ? content.host.accent : content.pp.fg
                    }
                }

                Text {
                    x: 42
                    width: Math.max(0, row.width - 42 - (statusText.visible ? statusText.implicitWidth + 18 : 12))
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.name || row.modelData.mac
                    color: content.pp.fg
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                    font.family: content.normalFont
                    font.pixelSize: 13
                }

                Text {
                    id: statusText
                    visible: text !== ""
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    wrapMode: Text.NoWrap
                    text: {
                        if (row.busy) {
                            if (content.host.btBusyAction === "forget") return I18n.tr("Removing\u2026");
                            if (content.host.btBusyAction === "disconnect") return I18n.tr("Disconnecting\u2026");
                            return I18n.tr("Connecting\u2026");
                        }
                        if (row.modelData.connected && row.modelData.battery >= 0)
                            return row.modelData.battery + "%";
                        return "";
                    }
                    color: content.pp.fg2
                    font.family: content.normalFont
                    font.pixelSize: 12
                }

                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !row.busy
                    onClicked: content.host.connectBt(row.modelData.mac, row.modelData.connected)
                }
            }
        }

        Text {
            visible: content.host.btError !== ""
            width: blocks.width
            leftPadding: 8; rightPadding: 8
            topPadding: 3; bottomPadding: 3
            text: content.host.btError
            color: "#FF6961"
            wrapMode: Text.WordWrap
            font.family: content.normalFont
            font.pixelSize: 12
        }

        PopoverSettingsFooter {
            width: blocks.width
            host: content.host
            panel: content.panel
            pp: content.pp
            fontFamily: content.normalFont
            showDivider: content.host.btOn && content.devices.length > 0
            label: I18n.tr("Bluetooth Settings\u2026")
            settingsPage: "bluetooth"
        }
    }
}
