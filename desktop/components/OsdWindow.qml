pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import UI

PanelWindow {
    id: osdWin

    required property var host
    required property var panel
    required property var screenInfo

    readonly property bool dark: host.panelDarkMode !== false
    readonly property color fg: dark ? "#ffffff" : "#1d1d1f"
    readonly property color trackColor: dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.16)

    screen: screenInfo
    anchors {
        bottom: true
    }
    implicitWidth: 288
    implicitHeight: 96
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}

    WlrLayershell.namespace: "lerp-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.margins.bottom: Math.max(16, Math.round((screenInfo && screenInfo.height > 0 ? screenInfo.height : 720) * 0.22 - implicitHeight / 2))
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    visible: panel.toastScreen && (host.osdVisible || capsule.opacity > 0)

    Item {
        id: osdRoot
        anchors.fill: parent

        Item {
            id: capsule
            z: 1000
            width: 256
            height: 67
            anchors.centerIn: parent

            opacity: osdWin.host.osdVisible ? 1 : 0
            scale: osdWin.host.osdVisible ? 1.0 : 0.94

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.base
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on scale {
                NumberAnimation {
                    duration: Theme.base
                    easing.type: Easing.OutCubic
                }
            }

            LGlass {
                anchors.fill: parent
                dark: osdWin.dark
                cornerR: height / 2
            }

            MenuBorder {
                anchors.fill: parent
                dark: osdWin.dark
                cornerR: height / 2
                outline: false
            }

            BarGlyph {
                x: 24
                anchors.verticalCenter: parent.verticalCenter
                width: 24
                height: 24
                color: osdWin.fg
                kind: osdWin.host.osdKind === "brightness"
                    ? "sun"
                    : (osdWin.host.osdKind === "mic"
                        ? "mic"
                        : (osdWin.host.osdKind === "keyboard"
                            ? "keyboard"
                            : (osdWin.host.osdKind === "plugin" ? "bolt" : "speaker")))
                level: Math.max(1, Math.min(3, Math.ceil(Math.max(0, osdWin.host.osdValue) * 3)))
            }

            Row {
                visible: osdWin.host.osdKind !== "plugin" || osdWin.host.osdValue >= 0
                x: 62
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3

                Repeater {
                    model: 22

                    Rectangle {
                        id: segTrack
                        required property int index
                        width: 5
                        height: 4
                        radius: 2
                        color: osdWin.trackColor

                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: osdWin.fg
                            opacity: Math.max(0, Math.min(1, osdWin.host.osdValue * 22 - segTrack.index))

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Theme.fast
                                }
                            }
                        }
                    }
                }
            }

            Text {
                visible: osdWin.host.osdKind === "plugin" && osdWin.host.osdValue < 0
                x: 62
                width: parent.width - 80
                anchors.verticalCenter: parent.verticalCenter
                text: osdWin.host.osdLabel
                color: osdWin.fg
                font.family: Theme.fontForWeight(Font.Medium)
                font.pixelSize: Theme.type.body
                elide: Text.ElideRight
            }
        }
    }
}
