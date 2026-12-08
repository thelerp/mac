import QtQuick
import QtQuick.Window
import QtQuick.Effects

Item {
    id: root

    property url source: ""
    property url splitSource: ""
    property url previewSource: ""
    property bool previewOnHover: true
    property string label: ""
    property string description: ""
    property bool selected: false
    property real radius: Theme.control.radius
    property real aspectRatio: 1.6
    property int fillMode: Image.PreserveAspectCrop

    signal clicked()

    default property alias overlay: overlaySlot.data

    readonly property int labelBand: label !== "" ? 32 : 10
    readonly property real dpr: root.Window.window ? root.Window.window.devicePixelRatio : 1
    readonly property bool hovered: mouse.containsMouse
    readonly property bool showPreview: previewOnHover && previewSource.toString() !== "" && mouse.containsMouse

    implicitWidth: 160
    implicitHeight: aspectRatio > 0 ? Math.round(implicitWidth / aspectRatio) + labelBand : 132

    activeFocusOnTab: true
    Accessible.role: Accessible.RadioButton
    Accessible.name: label || description || "Image"
    Accessible.description: description
    Accessible.checkable: true
    Accessible.checked: selected
    Accessible.focusable: true
    Accessible.focused: activeFocus
    Accessible.onPressAction: activate()

    function activate() {
        root.clicked();
    }

    Item {
        id: frame
        x: 5
        y: 5
        width: Math.max(0, root.width - 10)
        height: Math.max(0, root.height - root.labelBand)
        scale: mouse.pressed ? 0.98 : 1.0

        Behavior on scale {
            NumberAnimation {
                duration: Theme.fast
                easing.type: Easing.OutCubic
            }
        }

        // Hidden source item so MultiEffect applies the rounded mask without clipping overlays.
        Item {
            id: mediaLayer
            anchors.fill: parent
            visible: false

            Rectangle {
                anchors.fill: parent
                color: Theme.colors.ctrl
            }

            Image {
                id: thumb
                anchors.fill: parent
                source: root.source
                asynchronous: true
                mipmap: true
                smooth: true
                fillMode: root.fillMode
                sourceSize: Qt.size(Math.max(1, Math.ceil(width * root.dpr)), Math.max(1, Math.ceil(height * root.dpr)))
                opacity: status === Image.Ready ? 1 : 0

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.base
                        easing.type: Easing.OutCubic
                    }
                }
            }

            Item {
                visible: root.splitSource.toString() !== ""
                x: Math.round(parent.width / 2)
                y: 0
                width: parent.width - x
                height: parent.height
                clip: true

                Image {
                    x: -parent.x
                    y: 0
                    width: mediaLayer.width
                    height: mediaLayer.height
                    source: root.splitSource
                    asynchronous: true
                    mipmap: true
                    smooth: true
                    fillMode: root.fillMode
                    sourceSize: Qt.size(Math.max(1, Math.ceil(mediaLayer.width * root.dpr)), Math.max(1, Math.ceil(mediaLayer.height * root.dpr)))
                    opacity: status === Image.Ready ? 1 : 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Theme.base
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }

            AnimatedImage {
                anchors.fill: parent
                source: root.showPreview ? root.previewSource : ""
                visible: root.showPreview
                playing: root.showPreview && root.visible
                cache: false
                asynchronous: true
                smooth: true
                fillMode: root.fillMode
                opacity: status === AnimatedImage.Ready ? 1 : 0
            }
        }

        Rectangle {
            id: maskShape
            anchors.fill: parent
            radius: root.radius
            color: "black"
            visible: false
        }

        ShaderEffectSource {
            id: maskTexture
            anchors.fill: parent
            sourceItem: maskShape
            hideSource: true
            live: false
            visible: false
            onWidthChanged: scheduleUpdate()
            onHeightChanged: scheduleUpdate()
            Component.onCompleted: scheduleUpdate()
            Connections {
                target: root
                function onRadiusChanged() { maskTexture.scheduleUpdate(); }
            }
        }

        MultiEffect {
            anchors.fill: parent
            source: mediaLayer
            maskEnabled: true
            maskSource: maskTexture
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }

        Item {
            id: overlaySlot
            anchors.fill: parent
        }

        Rectangle {
            anchors.fill: parent
            radius: root.radius
            color: "transparent"
            border.width: 1
            border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.12)
            antialiasing: true
        }

        Rectangle {
            visible: root.selected
            x: -3
            y: -3
            width: parent.width + 6
            height: parent.height + 6
            radius: root.radius + 3
            color: "transparent"
            border.width: 2.5
            border.color: Theme.accent
            antialiasing: true
        }
    }

    Text {
        visible: root.label !== ""
        x: 4
        y: frame.y + frame.height + 5
        width: Math.max(0, root.width - 8)
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: root.label
        color: root.selected ? Theme.colors.text : Theme.colors.text2
        font.family: Theme.fontForWeight(root.selected ? Font.DemiBold : Font.Normal)
        font.weight: root.selected ? Font.DemiBold : Font.Normal
        font.pixelSize: Theme.type.footnote
        Accessible.ignored: true
    }

    FocusRing {
        target: root
        x: frame.x - 3
        y: frame.y - 3
        width: frame.width + 6
        height: frame.height + 6
        radius: root.radius + 3
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            root.forceActiveFocus();
            root.activate();
        }
    }

    Keys.onReturnPressed: root.activate()
    Keys.onEnterPressed: root.activate()
    Keys.onSpacePressed: root.activate()
}
