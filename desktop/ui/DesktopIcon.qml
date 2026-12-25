pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window

Item {
    id: ic

    property var item: null
    property string source: ""
    property string fam: Theme.fontFamily
    property color accent: Theme.accent
    property int iconSize: 64
    readonly property real dpr: Window.window ? Window.window.devicePixelRatio : 1
    readonly property int sourcePx: Math.max(1, Math.ceil(ic.iconSize * ic.dpr * 1.25))
    property bool selected: false
    property bool renaming: false
    property bool dropTarget: false
    property bool dragging: false
    property bool hasTag: false
    property color tagColor: "transparent"
    property string badgeKind: ""
    property string badgeEmoji: ""
    property color badgeColor: Qt.rgba(0, 0, 0, 0.34)
    // Only the live desktop grid opts in; decorative backdrop copies stay out of tab/a11y order.
    property bool keyboardFocusable: false
    signal activated()

    readonly property int pad: 5
    readonly property int boxSize: iconSize + 2 * pad
    readonly property bool isPicture: item !== null && item.kind === "Image"
    readonly property int iconH: isPicture ? Math.round(iconSize * 0.68) : iconSize
    readonly property int boxH: iconH + 2 * pad
    readonly property string displayName: item ? (item.isApp ? item.name.replace(/\.desktop$/i, "") : item.name) : ""
    readonly property bool hasIcon: ic.source !== "" && img.status !== Image.Error

    function handleActivateKey(e) {
        if (ic.keyboardFocusable) ic.activated();
        e.accepted = true;
    }

    opacity: dragging ? 0.82 : 1.0

    Accessible.role: Accessible.ListItem
    Accessible.name: ic.displayName
    Accessible.description: item ? (item.isDir ? "Folder"
                                   : item.isApp ? "Application"
                                   : isPicture ? "Picture" : "File") : ""
    Accessible.selected: ic.selected
    Accessible.ignored: ic.item === null || !ic.keyboardFocusable

    activeFocusOnTab: ic.item !== null && ic.keyboardFocusable
    Accessible.focusable: ic.item !== null && ic.keyboardFocusable
    Accessible.focused: ic.activeFocus
    Accessible.onPressAction: if (ic.keyboardFocusable) ic.activated()
    Keys.onReturnPressed: (e) => ic.handleActivateKey(e)
    Keys.onEnterPressed: (e) => ic.handleActivateKey(e)
    Keys.onSpacePressed: (e) => ic.handleActivateKey(e)
    FocusRing { target: ic; margin: -2; radius: 10 }

    Item {
        id: box
        anchors.horizontalCenter: parent.horizontalCenter
        y: 3
        width: ic.boxSize; height: ic.boxH
        opacity: (ic.selected || ic.dropTarget) ? 1 : 0

        // Outer hairline alpha stays below the 0.21 layer-blur threshold.
        Rectangle {
            anchors.fill: parent; anchors.margins: -1
            radius: 7
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(0, 0, 0, 0.18)
        }
        Rectangle {
            anchors.fill: parent
            radius: 6
            color: ic.selected ? Qt.rgba(0.14, 0.14, 0.19, 0.44) : Qt.rgba(0.14, 0.14, 0.19, 0.28)
            border.width: 1.5
            border.color: Qt.rgba(1, 1, 1, ic.selected ? 0.26 : 0.20)
        }
    }

    Item {
        id: picFrame
        visible: ic.isPicture && ic.hasIcon
        anchors.horizontalCenter: parent.horizontalCenter
        y: 3 + ic.pad
        width: ic.iconSize; height: ic.iconH

        Rectangle {
            anchors.fill: parent
            anchors.topMargin: 2; anchors.bottomMargin: -2
            radius: 2
            color: Qt.rgba(0, 0, 0, 0.28)
        }
        Rectangle {
            anchors.fill: parent
            radius: 1
            color: "#ffffff"
        }
    }

    TintedIconImage {
        id: img
        anchors.horizontalCenter: parent.horizontalCenter
        y: 3 + ic.pad + (ic.isPicture ? 2 : 0)
        width: ic.iconSize - (ic.isPicture ? 4 : 0)
        height: ic.iconH - (ic.isPicture ? 4 : 0)
        cache: true; mipmap: true
        fillMode: ic.isPicture ? Image.PreserveAspectCrop : Image.PreserveAspectFit
        sourceSize: Qt.size(ic.sourcePx, ic.sourcePx)
        source: ic.source
        tintEnabled: ic.item !== null && ic.item.isApp === true
    }

    Text {
        visible: ic.item !== null && ic.item.isDir && ic.badgeEmoji !== ""
        anchors.horizontalCenter: img.horizontalCenter
        y: img.y + Math.round(img.height * 0.34)
        text: ic.badgeEmoji
        font.pixelSize: Math.max(14, Math.round(ic.iconSize * 0.42))
    }
    DesktopGlyph {
        visible: ic.item !== null && ic.item.isDir && ic.badgeEmoji === "" && ic.badgeKind !== ""
        anchors.horizontalCenter: img.horizontalCenter
        y: img.y + Math.round(img.height * 0.35)
        width: Math.max(14, Math.round(ic.iconSize * 0.42))
        height: width
        kind: ic.badgeKind
        color: ic.badgeColor
    }

    Item {
        id: fallbackIcon
        visible: !ic.hasIcon
        anchors.horizontalCenter: parent.horizontalCenter
        y: 3 + ic.pad
        width: Math.round(ic.iconSize * 0.72)
        height: Math.round(ic.iconH * 0.86)
        Rectangle {
            anchors.fill: parent
            radius: 3
            color: Qt.rgba(1, 1, 1, 0.14)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.38)
        }
        Column {
            anchors.centerIn: parent
            spacing: 3
            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    width: Math.round(fallbackIcon.width * (index === 2 ? 0.34 : 0.52))
                    height: 1
                    color: Qt.rgba(1, 1, 1, 0.50)
                }
            }
        }
    }

    Rectangle {
        id: labelPill
        visible: !ic.renaming
        anchors.horizontalCenter: parent.horizontalCenter
        y: 3 + ic.boxH + 2
        readonly property int maxW: Math.max(24, ic.width - 4)
        readonly property int dotSpace: ic.hasTag ? 13 : 0
        width: Math.min(maxW, Math.ceil(nameTxt.implicitWidth) + dotSpace + 10)
        height: Math.ceil(nameTxt.implicitHeight) + 3
        radius: 4
        color: ic.selected ? Qt.rgba(ic.accent.r, ic.accent.g, ic.accent.b, 0.88) : "transparent"

        Row {
            anchors.centerIn: parent
            spacing: 4
            Rectangle {
                visible: ic.hasTag
                anchors.verticalCenter: parent.verticalCenter
                width: 8; height: 8; radius: 4
                color: ic.tagColor
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.85)
            }
            Text {
                id: nameTxt
                width: Math.min(implicitWidth, labelPill.maxW - labelPill.dotSpace - 10)
                horizontalAlignment: Text.AlignHCenter
                maximumLineCount: 2; wrapMode: Text.Wrap; elide: Text.ElideMiddle
                lineHeight: 1.08
                text: ic.displayName
                color: "white"
                font.family: ic.fam
                font.pixelSize: 12
                font.weight: Font.DemiBold
                style: ic.selected ? Text.Normal : Text.Outline
                styleColor: Qt.rgba(0, 0, 0, 0.48)
            }
        }
    }
}
