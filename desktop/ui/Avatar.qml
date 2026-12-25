pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Window

Rectangle {
    id: root

    property string source: ""
    property string fallback: ""
    property string description: ""
    property int size: 56

    readonly property real dpr: root.Window.window ? root.Window.window.devicePixelRatio : 1
    property bool visibleInk: false
    readonly property bool hasImage: source !== "" && img.status === Image.Ready && visibleInk

    width: size
    height: size
    radius: width / 2
    color: Theme.colors.ctrl

    Accessible.role: Accessible.Graphic
    Accessible.name: description !== "" ? description : fallback
    Accessible.description: description
    Accessible.ignored: description === "" && fallback === ""

    function probeAlpha() {
        visibleInk = false;
        if (source === "" || img.status !== Image.Ready)
            return;
        if (alphaProbe.isImageLoaded(img.source))
            alphaProbe.requestPaint();
        else
            alphaProbe.loadImage(img.source);
    }

    onSourceChanged: probeAlpha()
    Component.onCompleted: probeAlpha()

    Item {
        id: sourceHost
        width: root.size
        height: root.size
        visible: false

        Image {
            id: img
            anchors.fill: parent
            source: root.source
            fillMode: Image.PreserveAspectCrop
            smooth: true
            asynchronous: true
            sourceSize: Qt.size(Math.max(1, Math.ceil(root.size * root.dpr)), Math.max(1, Math.ceil(root.size * root.dpr)))
            onStatusChanged: root.probeAlpha()
        }
    }

    Loader {
        anchors.fill: parent
        active: root.hasImage
        sourceComponent: Component {
            Item {
                anchors.fill: parent

                ShaderEffectSource {
                    id: imgSource
                    sourceItem: img
                    live: false
                    visible: false
                    textureSize: img.sourceSize
                    onTextureSizeChanged: scheduleUpdate()
                    Component.onCompleted: scheduleUpdate()
                    Connections {
                        target: img
                        function onSourceChanged() { imgSource.scheduleUpdate(); }
                        function onStatusChanged() { if (img.status === Image.Ready) imgSource.scheduleUpdate(); }
                    }
                }

                Rectangle {
                    id: circleMask
                    width: root.size
                    height: root.size
                    radius: width / 2
                    color: Theme.colors.text
                    visible: false
                }

                ShaderEffectSource {
                    id: circleMaskSource
                    anchors.fill: parent
                    sourceItem: circleMask
                    hideSource: true
                    live: false
                    visible: false
                    textureSize: img.sourceSize
                    onTextureSizeChanged: scheduleUpdate()
                    Component.onCompleted: scheduleUpdate()
                }

                MultiEffect {
                    anchors.fill: parent
                    source: imgSource
                    maskEnabled: true
                    maskSource: circleMaskSource
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }
            }
        }
    }

    // Reject fully transparent images before hiding fallback text.
    Canvas {
        id: alphaProbe
        width: 16
        height: 16
        visible: false
        renderTarget: Canvas.Image

        onImageLoaded: if (root.source !== "" && img.status === Image.Ready) requestPaint()
        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            if (root.source === "" || img.status !== Image.Ready) {
                root.visibleInk = false;
                return;
            }
            try {
                ctx.drawImage(isImageLoaded(img.source) ? img.source : img, 0, 0, width, height);
            } catch (e) {
                root.visibleInk = false;
                return;
            }
            var data = ctx.getImageData(0, 0, width, height).data;
            for (var i = 3; i < data.length; i += 4) {
                if (data[i] > 0) {
                    root.visibleInk = true;
                    return;
                }
            }
            root.visibleInk = false;
        }
    }

    Text {
        anchors.centerIn: parent
        visible: !root.hasImage
        text: root.fallback
        color: Theme.colors.text
        font.pixelSize: Math.round(root.size * 0.36)
        font.weight: Font.DemiBold
        font.family: Theme.fontForWeight(Font.DemiBold)
        Accessible.ignored: true
    }
}
