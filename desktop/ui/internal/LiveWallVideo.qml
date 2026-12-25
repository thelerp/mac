pragma ComponentBehavior: Bound

import QtQuick
import QtMultimedia

Item {
    id: root

    property string video: ""
    property bool paused: false

    onPausedChanged: {
        if (paused)
            player.pause();
        else
            player.play();
    }

    MediaPlayer {
        id: player

        source: root.video !== "" ? "file://" + root.video : ""
        loops: MediaPlayer.Infinite
        audioOutput: AudioOutput {
            muted: true
        }
        videoOutput: output

        Component.onCompleted: {
            if (!root.paused)
                play();
        }

        onSourceChanged: {
            if (!root.paused)
                play();
        }
    }

    VideoOutput {
        id: output

        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
        visible: player.playbackState !== MediaPlayer.StoppedState && player.hasVideo
    }
}
