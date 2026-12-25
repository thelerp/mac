pragma ComponentBehavior: Bound

import QtQuick

DesktopSheetBase {
    id: sh

    property string title: ""
    property bool centerTitle: false
    property string actionLabel: ""
    property bool showHeaderDivider: false
    property real contentW: 320
    property real contentH: 60

    signal closeRequested()
    signal actionRequested()

    default property alias sheetContent: sheetBody.data

    readonly property real headH: Math.round(44 * k)
    function tint(da, la) { return tintColor(da, la); }

    width: Math.round(contentW * k)
    height: headH + Math.round(contentH * k)

    Text {
        x: sh.centerTitle ? Math.round(46 * sh.k) : Math.round(18 * sh.k)
        y: Math.round((sh.headH - height) / 2)
        width: sh.centerTitle
            ? Math.max(40, sh.width - 2 * Math.max(Math.round(46 * sh.k), actionBtn.visible ? actionBtn.width + Math.round(22 * sh.k) : Math.round(46 * sh.k)))
            : (closeBtn.x - x - Math.round(10 * sh.k))
        horizontalAlignment: sh.centerTitle ? Text.AlignHCenter : Text.AlignLeft
        elide: Text.ElideMiddle
        text: sh.title
        color: sh.fg
        font.family: sh.fam
        font.pixelSize: Math.max(10, Math.round(13 * sh.k))
        font.weight: Font.DemiBold
    }

    Rectangle {
        id: actionBtn
        visible: sh.actionLabel !== ""
        width: Math.ceil(actionTxt.implicitWidth) + Math.round(22 * sh.k)
        height: Math.round(24 * sh.k)
        radius: height / 2
        x: sh.width - width - Math.round(12 * sh.k)
        y: Math.round((sh.headH - height) / 2)
        color: actionMa.pressed ? sh.tintColor(0.32, 0.20)
            : (actionMa.containsMouse ? sh.tintColor(0.24, 0.14) : sh.tintColor(0.14, 0.08))
        border.width: 1
        border.color: sh.tintColor(0.16, 0.10)
        Text {
            id: actionTxt
            anchors.centerIn: parent
            text: sh.actionLabel
            color: sh.fg
            font.family: sh.fam
            font.pixelSize: Math.max(10, Math.round(12 * sh.k))
            font.weight: Font.Medium
        }
        MouseArea {
            id: actionMa
            anchors.fill: parent
            hoverEnabled: true
            onClicked: sh.actionRequested()
        }
    }

    Rectangle {
        id: closeBtn
        width: Math.round(24 * sh.k); height: width; radius: width / 2
        x: sh.centerTitle ? Math.round(12 * sh.k) : (sh.width - width - Math.round(12 * sh.k))
        y: Math.round((sh.headH - height) / 2)
        color: closeMa.containsMouse ? sh.tintColor(0.30, 0.20) : sh.tintColor(0.16, 0.11)
        Repeater {
            model: [45, -45]
            Rectangle {
                required property real modelData
                anchors.centerIn: parent
                width: Math.round(10 * sh.k); height: Math.max(1.5, 1.7 * sh.k); radius: height / 2
                rotation: modelData
                color: sh.tintColor(0.88, 0.62)
            }
        }
        MouseArea {
            id: closeMa
            anchors.fill: parent
            hoverEnabled: true
            onClicked: sh.closeRequested()
        }
    }

    Rectangle {
        visible: sh.showHeaderDivider
        x: Math.round(12 * sh.k); y: sh.headH - 1
        width: sh.width - 2 * x; height: 1
        color: sh.tintColor(0.12, 0.10)
    }

    Item {
        id: sheetBody
        x: 0; y: sh.headH
        width: sh.width
        height: Math.round(sh.contentH * sh.k)
    }
}
