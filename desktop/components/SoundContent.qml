pragma ComponentBehavior: Bound
import QtQuick
import UI
import Lerp.Core

Column {
    id: soundCol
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
            text: I18n.tr("Sound")
            color: soundCol.pp.fg
            font.family: soundCol.demiFont
            font.pixelSize: 14
            font.weight: Font.DemiBold
        }
    }

    Item {
        width: parent.width
        height: 30
        CCSlider {
            t: soundCol.pp
            gx: soundCol.gx
            alwaysShowKnob: true
            x: 4
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 8
            value: soundCol.host.muted ? 0 : soundCol.host.volume
            leftKind: "speaker"; leftLevel: soundCol.host.volLevel
            rightKind: "speaker"; rightLevel: 3
            onMoved: v => soundCol.host.setVolume(v)
        }
        MouseArea {
            x: 4
            width: 26; height: parent.height
            onClicked: soundCol.host.toggleMute()
        }
    }

    Item { width: 1; height: 6 }
    Rectangle { x: 8; width: parent.width - 16; height: 1; color: soundCol.pp.sep }

    Item {
        width: parent.width
        height: 24
        Text {
            x: 8
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 3
            text: I18n.tr("Output")
            color: soundCol.pp.fg2
            font.family: soundCol.demiFont
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
    }

    Flickable {
        id: outFlick
        visible: soundCol.host.audioOutputs.length > 0
        width: parent.width
        height: Math.min(outList.height, 220)
        contentWidth: width
        contentHeight: outList.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: outList
            width: outFlick.width
            spacing: 2

            Repeater {
                model: soundCol.host.audioOutputs
                delegate: Item {
                    id: outRow
                    required property var modelData
                    readonly property var parts: soundCol.host.audioSplit(modelData.description || modelData.name)
                    readonly property bool selected: !!soundCol.host.sink && soundCol.host.sink.id === modelData.id
                    width: outList.width
                    height: 36

                    Rectangle { anchors.fill: parent; radius: 10; color: soundCol.pp.hover; visible: oma.containsMouse }
                    Rectangle {
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 26; height: 26; radius: 13
                        color: outRow.selected ? "white" : (soundCol.pp.dark ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(0, 0, 0, 0.10))
                        Behavior on color { ColorAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
                        BarGlyph {
                            anchors.centerIn: parent
                            width: 14; height: 14
                            kind: soundCol.host.audioKind(outRow.modelData, true)
                            level: 3
                            color: outRow.selected ? "#1D1D1F" : soundCol.pp.fg
                        }
                    }
                    Text {
                        x: 42
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 42 - 12
                        elide: Text.ElideRight
                        text: outRow.parts[0]
                        color: soundCol.pp.fg
                        font.family: soundCol.normalFont
                        font.pixelSize: 13
                    }
                    MouseArea {
                        id: oma
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: soundCol.host.chooseAudio(outRow.modelData)
                    }
                }
            }
        }
    }

    Text {
        visible: soundCol.host.audioOutputs.length === 0
        width: parent.width
        height: 32
        leftPadding: 8
        verticalAlignment: Text.AlignVCenter
        text: I18n.tr("No output devices")
        color: soundCol.pp.fg2
        font.family: soundCol.normalFont
        font.pixelSize: 12
    }

    PopoverSettingsFooter {
        width: parent.width
        host: soundCol.host
        panel: soundCol.panel
        pp: pp
        fontFamily: soundCol.normalFont
        label: I18n.tr("Sound Settings\u2026")
        settingsPage: "sound"
    }
}
