import QtQuick

Item {
    id: ghost

    property var en: null
    property real px: 0
    property real py: 0
    property real zoom: 1
    property real wob: 0
    property real homeX: 0
    property real homeY: 0
    property bool darkMode: false
    property bool textWhite: false
    property string textFont: ""

    signal launched(var entry)

    z: 50
    visible: en !== null
    width: 220
    height: en && en.kind === "image" ? 150 : 64
    x: px - width / 2
    y: py - height / 2
    scale: zoom
    rotation: wob

    function start(e) {
        en = e;
        zoom = 1.06;
        opacity = 1;
        homeX = px;
        homeY = py;
        wiggleClip.restart();
    }

    function drop(out) {
        wiggleClip.stop();
        if (out) clipLaunch.restart();
        else clipBack.restart();
    }

    Rectangle {
        anchors.fill: parent
        radius: 14
        color: ghost.darkMode ? Qt.rgba(0.16, 0.16, 0.18, 0.92) : Qt.rgba(0.97, 0.97, 0.98, 0.95)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.18)
    }

    Image {
        visible: ghost.en && ghost.en.kind === "image"
        anchors.fill: parent
        anchors.margins: 6
        source: ghost.en && ghost.en.thumb ? ghost.en.thumb : ""
        sourceSize: Qt.size(256, 256)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
    }

    Text {
        visible: !(ghost.en && ghost.en.kind === "image")
        anchors.fill: parent
        anchors.margins: 12
        text: ghost.en ? ghost.en.text : ""
        wrapMode: Text.Wrap
        elide: Text.ElideRight
        maximumLineCount: 2
        color: ghost.textWhite ? "white" : "#1d1d1f"
        font.family: ghost.textFont
        font.pixelSize: 13
    }

    SequentialAnimation {
        id: wiggleClip
        loops: Animation.Infinite
        NumberAnimation { target: ghost; property: "wob"; to: 3; duration: 90; easing.type: Easing.InOutSine }
        NumberAnimation { target: ghost; property: "wob"; to: -3; duration: 180; easing.type: Easing.InOutSine }
        NumberAnimation { target: ghost; property: "wob"; to: 0; duration: 90; easing.type: Easing.InOutSine }
    }

    SequentialAnimation {
        id: clipLaunch
        ParallelAnimation {
            NumberAnimation { target: ghost; property: "zoom"; to: 2.2; duration: 460; easing.type: Easing.OutQuint }
            NumberAnimation { target: ghost; property: "opacity"; to: 0; duration: 460; easing.type: Easing.OutCubic }
            NumberAnimation { target: ghost; property: "wob"; to: 0; duration: 200 }
        }
        ScriptAction {
            script: {
                const e = ghost.en;
                ghost.en = null;
                ghost.launched(e);
            }
        }
    }

    SequentialAnimation {
        id: clipBack
        ParallelAnimation {
            NumberAnimation { target: ghost; property: "px"; to: ghost.homeX; duration: 380; easing.type: Easing.OutQuint }
            NumberAnimation { target: ghost; property: "py"; to: ghost.homeY; duration: 380; easing.type: Easing.OutQuint }
            NumberAnimation { target: ghost; property: "wob"; to: 0; duration: 200 }
            NumberAnimation { target: ghost; property: "opacity"; to: 0; duration: 380; easing.type: Easing.InCubic }
        }
        ScriptAction {
            script: ghost.en = null
        }
    }
}
