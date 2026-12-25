pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root

    property string video: ""
    property bool live: false
    property bool paused: false
    readonly property bool active: live && video !== ""

    Loader {
        id: loader

        anchors.fill: parent
        active: root.active
        // Defer QtMultimedia import until a video wallpaper is active.
        source: root.active ? Qt.resolvedUrl("internal/LiveWallVideo.qml") : ""
    }

    Binding {
        target: loader.item
        property: "video"
        value: root.video
        when: loader.item !== null
    }
    Binding {
        target: loader.item
        property: "paused"
        value: root.paused
        when: loader.item !== null
    }
}
