pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: preview
    property int tab: 0    // 0: Point & Click | 1: Scroll & Zoom | 2: More Gestures
    property string gestureHint: ""
    property int coreFingers: 3
    readonly property int gestureFingers: (gestureHint === "switcher" || gestureHint === "volume" || gestureHint === "apps" || gestureHint === "desktop" || gestureHint === "notif") ? 4 : coreFingers
    readonly property bool gestureVertical: gestureHint === "mission" || gestureHint === "expose" || gestureHint === "volume"
    readonly property bool gesturePinch: gestureHint === "apps" || gestureHint === "desktop"
    readonly property bool gestureTap: gestureHint === "notif"
    implicitWidth: 468
    implicitHeight: 146
    width: parent ? parent.width : implicitWidth
    height: implicitHeight

    Accessible.role: Accessible.Graphic
    Accessible.name: preview.tab === 0 ? "Point and Click trackpad diagram"
                   : preview.tab === 1 ? "Scroll and Zoom trackpad diagram"
                   : "More Gestures trackpad diagram"

    readonly property real gap: 10
    readonly property real panelW: Math.max(0, (preview.width - preview.gap) / 2)

    Rectangle {
        x: 0; y: 0
        width: preview.panelW
        height: preview.height
        radius: Theme.control.cardRadius
        color: Theme.colors.card
        border.width: 1
        border.color: Theme.colors.cardBorder

        Rectangle {
            id: pad
            anchors.centerIn: parent
            width: 96; height: 74; radius: 10
            color: "transparent"
            border.width: 1.8
            border.color: Theme.colors.text

            Rectangle {
                visible: preview.tab === 0
                anchors.horizontalCenter: parent.horizontalCenter
                y: 19
                width: 12; height: 12; radius: 6
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.24)
                border.width: 1.6
                border.color: Theme.accent
            }

            Column {
                visible: preview.tab === 1
                anchors.centerIn: parent
                spacing: 5
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8
                    Repeater {
                        model: 2
                        delegate: Rectangle {
                            width: 11; height: 11; radius: 5.5
                            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.24)
                            border.width: 1.5
                            border.color: Theme.accent
                        }
                    }
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 15
                    Repeater {
                        model: 2
                        delegate: Rectangle {
                            width: 2; height: 14; radius: 1
                            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55)
                        }
                    }
                }
            }

            Column {
                visible: preview.tab === 2
                anchors.centerIn: parent
                spacing: 6
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: preview.gesturePinch ? (preview.gestureHint === "desktop" ? 9 : 4) : 5
                    Repeater {
                        model: preview.gestureFingers
                        delegate: Rectangle {
                            width: 9; height: 9; radius: 4.5
                            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.24)
                            border.width: 1.5
                            border.color: Theme.accent
                        }
                    }
                }
                Rectangle {
                    visible: !preview.gestureVertical && !preview.gestureTap
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: preview.gesturePinch ? 28 : 44; height: 2; radius: 1
                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55)
                }
                Rectangle {
                    visible: preview.gestureVertical
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 2; height: 18; radius: 1
                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55)
                }
                Rectangle {
                    visible: preview.gestureTap
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 20; height: 20; radius: 10
                    color: "transparent"
                    border.width: 1.2
                    border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55)
                }
            }
        }
    }

    Rectangle {
        x: preview.panelW + preview.gap
        y: 0
        width: preview.panelW
        height: preview.height
        radius: Theme.control.cardRadius
        clip: true
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.device.screenTop }
            GradientStop { position: 1.0; color: Theme.device.screenBottom }
        }

        Rectangle {
            width: parent.width
            height: 10
            color: Qt.rgba(0, 0, 0, 0.20)
            Row {
                x: 6
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Repeater {
                    model: [10, 14, 10, 12]
                    delegate: Rectangle {
                        required property int modelData
                        width: modelData; height: 2.5; radius: 1.2
                        color: Qt.rgba(1, 1, 1, 0.65)
                    }
                }
            }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                Repeater {
                    model: 4
                    delegate: Rectangle {
                        width: 4; height: 2.5; radius: 1.2
                        color: Qt.rgba(1, 1, 1, 0.65)
                    }
                }
            }
        }

        Rectangle {
            visible: preview.tab !== 2
            anchors.horizontalCenter: parent.horizontalCenter
            y: 16
            width: Math.max(80, parent.width - 42)
            height: 98
            radius: 7
            color: Qt.rgba(0.06, 0.12, 0.28, 0.72)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.18)

            Rectangle {
                width: parent.width
                height: 11
                radius: 7
                color: Qt.rgba(1, 1, 1, 0.08)
                Row {
                    x: 6; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                    Rectangle { width: 4; height: 4; radius: 2; color: Theme.windowButtons.close }
                    Rectangle { width: 4; height: 4; radius: 2; color: Theme.windowButtons.minimize }
                    Rectangle { width: 4; height: 4; radius: 2; color: Theme.windowButtons.zoom }
                }
            }

            Column {
                x: 14
                y: preview.tab === 1 ? 15 : 20
                width: parent.width - 28
                spacing: 6

                Row {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: 2
                        delegate: Column {
                            width: (parent.width - 8) / 2
                            spacing: 3
                            Repeater {
                                model: 4
                                delegate: Rectangle {
                                    width: parent.width; height: 2; radius: 1
                                    color: Qt.rgba(1, 1, 1, 0.48)
                                }
                            }
                        }
                    }
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 14
                    Rectangle { width: 24; height: 24; radius: 12; color: Theme.accent }
                    Rectangle { width: 24; height: 24; radius: 5; color: Theme.colors.ok }
                    Rectangle { width: 24; height: 24; radius: 5; color: Theme.colors.danger }
                }

                Column {
                    width: parent.width
                    spacing: 3
                    Repeater {
                        model: 3
                        delegate: Rectangle {
                            required property int index
                            width: parent.width * (index === 2 ? 0.7 : 1.0)
                            height: 2; radius: 1
                            color: Qt.rgba(1, 1, 1, 0.38)
                        }
                    }
                }
            }
        }

        Row {
            visible: preview.tab === 2
            anchors.horizontalCenter: parent.horizontalCenter
            y: 24
            spacing: 10
            Repeater {
                model: 2
                delegate: Rectangle {
                    id: winCard
                    required property int index
                    width: Math.max(60, (preview.panelW - 36) / 2)
                    height: 82
                    radius: 7
                    color: index === 0 ? Qt.rgba(0.06, 0.12, 0.28, 0.78) : Qt.rgba(0.06, 0.12, 0.28, 0.45)
                    border.width: 1
                    border.color: index === 0 ? Theme.accent : Qt.rgba(1, 1, 1, 0.20)
                    Column {
                        x: 10; y: 12; width: parent.width - 20; spacing: 5
                        Rectangle { width: parent.width * 0.65; height: 3; radius: 1.5; color: Qt.rgba(1, 1, 1, 0.65) }
                        Rectangle { width: parent.width; height: 2; radius: 1; color: Qt.rgba(1, 1, 1, 0.38) }
                        Rectangle { width: parent.width * 0.85; height: 2; radius: 1; color: Qt.rgba(1, 1, 1, 0.38) }
                        Rectangle { width: parent.width * 0.5; height: 20; radius: 4; color: winCard.index === 0 ? Theme.accent : Theme.colors.ok; opacity: 0.85 }
                    }
                }
            }
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            width: dockIcons.implicitWidth + 10
            height: 15
            radius: 5
            color: Qt.rgba(1, 1, 1, 0.20)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.26)
            Row {
                id: dockIcons
                anchors.centerIn: parent
                spacing: 3
                Repeater {
                    model: [Theme.accent, Theme.colors.warn, Theme.colors.ok, Theme.colors.danger, Theme.colors.knob, Theme.accent, Theme.colors.ctrlSel, Theme.colors.ok]
                    delegate: Rectangle {
                        required property color modelData
                        width: 9; height: 9; radius: 2.5
                        color: modelData
                    }
                }
            }
        }
    }
}
