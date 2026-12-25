import QtQuick
import UI
import ".."

Item {
    id: body

    required property var t
    required property var gx
    required property color fg
    required property string demiFont
    required property string kind
    required property string title
    property color fg2: fg
    property string medFont: demiFont
    property string subtitle: ""
    property int level: 3
    property bool flag: false
    property bool on: false
    property string wideOnTint: ""
    property string compactOnTint: ""
    property bool wrapTitle: true
    property bool hasDetail: false
    property bool editing: false

    signal detailClicked

    readonly property bool wide: width > 110
    readonly property bool large: width > 110 && height > 100

    anchors.fill: parent

    HoverHandler {
        id: hov
        enabled: body.hasDetail && !body.editing
    }

    CCBtn {
        x: body.wide ? 14 : (parent.width - width) / 2
        y: body.large ? 14 : (parent.height - height) / 2
        plain: true
        t: body.t
        gx: body.gx
        kind: body.kind
        level: body.level
        flag: body.flag
        on: body.on
        onTint: body.wide ? body.wideOnTint : body.compactOnTint
    }

    MouseArea {
        visible: body.hasDetail && body.wide && !body.editing
        x: body.large ? 0 : 54
        y: body.large ? 58 : 0
        width: body.large ? parent.width : parent.width - 54
        height: body.large ? Math.max(0, parent.height - 58) : parent.height
        cursorShape: Qt.PointingHandCursor
        onClicked: body.detailClicked()
    }

    Column {
        visible: body.wide
        x: body.large ? 14 : 57
        y: body.large ? Math.max(58, parent.height - height - 14) : (parent.height - height) / 2
        width: body.large
            ? Math.max(0, parent.width - 28)
            : Math.max(0, parent.width - 57 - (body.hasDetail && hov.hovered ? 22 : 10))
        spacing: body.large ? 2 : (body.wrapTitle ? 1 : 2)

        Text {
            width: parent.width
            text: body.title
            color: body.fg
            font.family: body.demiFont
            font.pixelSize: body.large ? 13 : 12
            font.weight: Font.DemiBold
            wrapMode: body.wrapTitle || body.large ? Text.WordWrap : Text.NoWrap
            maximumLineCount: body.wrapTitle || body.large ? 2 : 1
            lineHeight: body.wrapTitle || body.large ? 1.08 : 1.0
            elide: Text.ElideRight
        }

        MorphText {
            visible: body.subtitle !== ""
            animateWidth: false
            width: parent.width
            elide: Text.ElideRight
            text: body.subtitle
            color: body.fg2
            font.family: body.medFont
            font.weight: Font.Medium
            font.pixelSize: 11
        }
    }

    CCTileChevron {
        visible: body.hasDetail && body.wide
        anchors.right: parent.right
        anchors.rightMargin: body.large ? 14 : 12
        y: body.large ? 26 : (parent.height - height) / 2
        active: hov.hovered && !body.editing
        color: body.fg2
    }
}
