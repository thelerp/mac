import QtQuick
import QtQuick.Effects
import QtMultimedia

Item {
    id: root

    property string wallpaper: ""
    property string wallpaperVideo: ""
    property bool reduceMotion: false
    property bool dark: true
    property bool showFallbackGradient: true
    property color baseColor: dark ? "#0b0c12" : "#cfdbe8"
    property bool shown: false
    property bool leaving: false
    property real initialScale: 1.06
    property real leavingScale: 1.05
    property int scaleDuration: 560
    property real engageBlur: 0.0
    property real engageOpacity: 0.0
    property int engageDuration: 650
    property int vignetteDuration: 220
    property real topVignetteAlpha: 0.22
    property real bottomVignetteAlpha: 0.30
    Behavior on topVignetteAlpha {
        enabled: root.vignetteDuration > 0
        NumberAnimation { duration: root.reduceMotion ? 1 : root.vignetteDuration; easing.type: Easing.OutCubic }
    }
    Behavior on bottomVignetteAlpha {
        enabled: root.vignetteDuration > 0
        NumberAnimation { duration: root.reduceMotion ? 1 : root.vignetteDuration; easing.type: Easing.OutCubic }
    }
    property real topVignetteStop: 0.35
    property real bottomVignetteStop: 0.72

    readonly property alias glassTexture: glassTex
    readonly property alias sceneTexture: sceneTex
    readonly property int imageStatus: wall.status
    readonly property bool videoActive: wallVideo.active

    default property alias sceneOverlays: extraLayer.data

    Rectangle {
        anchors.fill: parent
        color: root.baseColor
    }

    Item {
        id: scene
        anchors.fill: parent

        Rectangle {
            anchors.fill: parent
            visible: root.showFallbackGradient && wall.status !== Image.Ready && !wallVideo.active
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.dark ? "#161b2c" : "#648fc4" }
                GradientStop { position: 0.5; color: root.dark ? "#1e2033" : "#8eb1d8" }
                GradientStop { position: 1.0; color: root.dark ? "#0d1018" : "#4a6c96" }
            }
        }

        Image {
            id: wall
            anchors.fill: parent
            source: root.wallpaper !== "" ? "file://" + root.wallpaper : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            smooth: true
            sourceSize.width: Math.max(1, Math.min(Math.round(root.width * (Screen.devicePixelRatio || 1) * Math.max(root.initialScale, root.leavingScale)), 3840))
            scale: root.leaving ? root.leavingScale : (root.shown ? 1.0 : root.initialScale)
            Behavior on scale { NumberAnimation { duration: root.scaleDuration; easing.type: Easing.OutQuint } }
        }

        Loader {
            id: wallVideo
            anchors.fill: wall
            scale: wall.scale
            active: root.wallpaperVideo !== "" && !root.reduceMotion
            sourceComponent: Item {
                MediaPlayer {
                    id: player
                    source: "file://" + root.wallpaperVideo
                    loops: MediaPlayer.Infinite
                    videoOutput: vo
                    Component.onCompleted: if (root.visible) play()
                    onSourceChanged: if (root.visible) play()
                }
                Connections {
                    target: root
                    function onVisibleChanged() {
                        if (root.visible)
                            player.play();
                        else
                            player.pause();
                    }
                }
                VideoOutput {
                    id: vo
                    anchors.fill: parent
                    fillMode: VideoOutput.PreserveAspectCrop
                }
            }
        }

        MultiEffect {
            source: wallVideo.active ? wallVideo : wall
            anchors.fill: wall
            scale: wall.scale
            blurEnabled: true
            blurMax: 48
            blur: root.engageBlur
            opacity: root.engageOpacity
            visible: opacity > 0.002
            Behavior on blur { NumberAnimation { duration: root.engageDuration; easing.type: Easing.OutQuint } }
            Behavior on opacity { NumberAnimation { duration: root.engageDuration; easing.type: Easing.OutQuint } }
        }

        Item {
            id: extraLayer
            anchors.fill: parent
        }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, root.topVignetteAlpha) }
                GradientStop { position: root.topVignetteStop; color: Qt.rgba(0, 0, 0, 0.0) }
                GradientStop { position: root.bottomVignetteStop; color: Qt.rgba(0, 0, 0, 0.0) }
                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, root.bottomVignetteAlpha) }
            }
        }
    }

    ShaderEffectSource {
        id: sceneTex
        sourceItem: scene
        live: !wallVideo.active
        mipmap: true
        visible: false
        textureSize: Qt.size(Math.max(1, Math.round(root.width / 2)), Math.max(1, Math.round(root.height / 2)))
        onLiveChanged: if (!live) scheduleUpdate()
        Component.onCompleted: if (!live) scheduleUpdate()
    }

    // Video wallpapers skip live FBO updates to cap GPU work at ~12 fps.
    Timer {
        interval: 83
        repeat: true
        running: root.visible && wallVideo.active && root.shown && !root.leaving
        onTriggered: {
            sceneTex.scheduleUpdate();
            glassTex.scheduleUpdate();
        }
    }

    MultiEffect {
        id: sceneBlurFx
        source: sceneTex
        width: sceneTex.textureSize.width
        height: sceneTex.textureSize.height
        blurEnabled: true
        blurMax: 32
        blur: 0.35
        autoPaddingEnabled: false
        visible: false
    }

    ShaderEffectSource {
        id: glassTex
        sourceItem: sceneBlurFx
        live: !wallVideo.active
        mipmap: true
        visible: false
        onLiveChanged: if (!live) scheduleUpdate()
        Component.onCompleted: if (!live) scheduleUpdate()
    }
}
