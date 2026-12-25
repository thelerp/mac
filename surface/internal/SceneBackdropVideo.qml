pragma ComponentBehavior: Bound

import QtQuick
import QtMultimedia

Item {
    id: root

    property string video: ""
    property bool playing: false

    onPlayingChanged: playing ? player.play() : player.pause()

    MediaPlayer {
        id: player
        source: root.video !== "" ? "file://" + root.video : ""
        loops: MediaPlayer.Infinite
        videoOutput: vo
        Component.onCompleted: if (root.playing) play()
        onSourceChanged: if (root.playing) play()
    }

    VideoOutput {
        id: vo
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
    }
}
