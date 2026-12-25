import QtQuick

Item {
    id: dp
    property string kind: "laptop"    // "laptop" | "desktop" | "tablet"
    property url source: ""
    implicitWidth: 104
    implicitHeight: 64
    width: implicitWidth
    height: implicitHeight
    Accessible.role: Accessible.Graphic
    Accessible.name: dp.kind

    readonly property bool laptop: dp.kind !== "desktop" && dp.kind !== "tablet"
    readonly property bool tablet: dp.kind === "tablet"

    Rectangle {
        id: bezel
        x: dp.laptop ? 12 : (dp.tablet ? 22 : 10)
        width: dp.laptop ? 80 : (dp.tablet ? 60 : 84)
        height: dp.laptop ? 54 : (dp.tablet ? 64 : 52)
        radius: dp.tablet ? 6 : 4
        color: Theme.device.bezel
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.22)
        Rectangle {
            id: screen
            anchors.fill: parent
            anchors.margins: dp.tablet ? 4 : 3
            radius: 2
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.device.screenTop }
                GradientStop { position: 1.0; color: Theme.device.screenBottom }
            }
            Image {
                anchors.fill: parent
                visible: dp.source.toString() !== ""
                source: dp.source
                sourceSize: Qt.size(168, 128)
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
            }
        }
    }
    Rectangle {
        visible: dp.laptop
        x: 0
        y: bezel.height
        width: dp.width
        height: 5
        radius: 2.5
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.device.baseTop }
            GradientStop { position: 1.0; color: Theme.device.baseBottom }
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 18; height: 2; radius: 1
            color: Qt.rgba(0, 0, 0, 0.25)
        }
    }
    Rectangle {
        visible: !dp.laptop && !dp.tablet
        anchors.horizontalCenter: bezel.horizontalCenter
        y: bezel.height
        width: 16; height: 8
        color: Theme.device.stand
    }
    Rectangle {
        visible: !dp.laptop && !dp.tablet
        anchors.horizontalCenter: bezel.horizontalCenter
        y: bezel.height + 8
        width: 34; height: 3; radius: 1.5
        color: Theme.device.standBase
    }
}
