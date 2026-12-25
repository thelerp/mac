pragma ComponentBehavior: Bound

import QtQuick
import Lerp.Core

DesktopSheetBase {
    id: ps

    property var item: null
    property string source: ""
    property real maxW: 900
    property real maxH: 600

    signal closeRequested()
    signal openRequested()
    signal pictureReady()
    signal pictureFailed()

    readonly property int status: img.status
    readonly property bool loaded: img.status === Image.Ready
    readonly property string title: item ? item.name : ""
    readonly property real pad: Math.round(14 * k)
    readonly property real headH: Math.round(44 * k)
    readonly property real footH: Math.round(26 * k)

    readonly property real fit: (img.implicitWidth > 0 && img.implicitHeight > 0)
        ? Math.min(1, Math.max(1, maxW) / img.implicitWidth, Math.max(1, maxH) / img.implicitHeight) : 1
    readonly property real picW: Math.round(img.implicitWidth * fit)
    readonly property real picH: Math.round(img.implicitHeight * fit)
    width: Math.max(Math.round(340 * k), picW + 2 * pad)
    height: headH + pad + picH + footH + Math.round(4 * k)

    Rectangle {
        id: closeBtn
        width: Math.round(24 * ps.k); height: width; radius: width / 2
        x: Math.round(12 * ps.k)
        y: Math.round((ps.headH - height) / 2)
        color: closeMa.containsMouse ? ps.tintColor(0.30, 0.20) : ps.tintColor(0.16, 0.11)
        Repeater {
            model: [45, -45]
            Rectangle {
                required property real modelData
                anchors.centerIn: parent
                width: Math.round(10 * ps.k); height: Math.max(1.5, 1.7 * ps.k); radius: height / 2
                rotation: modelData
                color: ps.tintColor(0.88, 0.62)
            }
        }
        MouseArea {
            id: closeMa
            anchors.fill: parent
            hoverEnabled: true
            onClicked: ps.closeRequested()
        }
    }

    Text {
        readonly property real sideReserve: Math.max(Math.round(48 * ps.k), openBtn.width + Math.round(22 * ps.k))
        x: sideReserve
        y: Math.round((ps.headH - height) / 2)
        width: Math.max(60, ps.width - 2 * sideReserve)
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideMiddle
        text: ps.title
        color: ps.fg
        font.family: ps.fam
        font.pixelSize: Math.max(10, Math.round(13 * ps.k))
        font.weight: Font.DemiBold
    }

    Rectangle {
        id: openBtn
        width: Math.ceil(openTxt.implicitWidth) + Math.round(22 * ps.k)
        height: Math.round(24 * ps.k)
        radius: height / 2
        x: ps.width - width - Math.round(12 * ps.k)
        y: Math.round((ps.headH - height) / 2)
        color: openMa.pressed ? ps.tintColor(0.32, 0.20)
            : (openMa.containsMouse ? ps.tintColor(0.24, 0.14) : ps.tintColor(0.14, 0.08))
        border.width: 1
        border.color: ps.tintColor(0.16, 0.10)
        Text {
            id: openTxt
            anchors.centerIn: parent
            text: I18n.tr("Open")
            color: ps.fg
            font.family: ps.fam
            font.pixelSize: Math.max(10, Math.round(12 * ps.k))
            font.weight: Font.Medium
        }
        MouseArea {
            id: openMa
            anchors.fill: parent
            hoverEnabled: true
            onClicked: ps.openRequested()
        }
    }

    Rectangle {
        x: Math.round(12 * ps.k); y: ps.headH - 1
        width: ps.width - 2 * x; height: 1
        color: ps.tintColor(0.12, 0.10)
    }

    Image {
        id: img
        x: Math.round((ps.width - width) / 2)
        y: ps.headH + ps.pad
        width: ps.picW; height: ps.picH
        asynchronous: true
        cache: false
        smooth: true
        mipmap: false
        fillMode: Image.PreserveAspectFit
        sourceSize: Qt.size(Math.max(1, Math.round(ps.maxW)), Math.max(1, Math.round(ps.maxH)))
        source: ps.source
        onStatusChanged: {
            if (status === Image.Ready) ps.pictureReady();
            else if (status === Image.Error) ps.pictureFailed();
        }
    }

    Rectangle {
        x: img.x; y: img.y; width: img.width; height: img.height
        color: "transparent"
        border.width: 1
        border.color: ps.tintColor(0.16, 0.12)
    }

    Text {
        visible: img.implicitWidth > 0 && img.implicitHeight > 0
        anchors.horizontalCenter: parent.horizontalCenter
        y: img.y + img.height + Math.round((ps.footH - height) / 2) + Math.round(2 * ps.k)
        text: img.implicitWidth + " \u00D7 " + img.implicitHeight
        color: ps.fg2
        font.family: ps.fam
        font.pixelSize: Math.max(9, Math.round(11 * ps.k))
        font.weight: Font.Medium
    }
}
