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

    anchors.fill: parent

    HoverHandler {
        id: hov
        enabled: body.hasDetail
    }

    CCBtn {
        x: body.wide ? 14 : (parent.width - width) / 2
        anchors.verticalCenter: parent.verticalCenter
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
        visible: body.hasDetail && body.wide
        x: 54
        width: parent.width - 54
        height: parent.height
        cursorShape: Qt.PointingHandCursor
        onClicked: body.detailClicked()
    }

    Column {
        visible: body.wide
        x: 57
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, parent.width - 57 - (body.hasDetail && hov.hovered ? 22 : 10))
        spacing: body.wrapTitle ? 1 : 2

        Text {
            width: parent.width
            text: body.title
            color: body.fg
            // Dark halo keeps the label readable over see-through glass without changing the glass itself.
            style: body.on ? Text.Normal : Text.Outline
            styleColor: Qt.rgba(0, 0, 0, 0.6)
            font.family: body.demiFont
            font.pixelSize: 12
            font.weight: Font.DemiBold
            wrapMode: body.wrapTitle ? Text.WordWrap : Text.NoWrap
            maximumLineCount: body.wrapTitle ? 2 : 1
            lineHeight: body.wrapTitle ? 1.05 : 1.0
            elide: Text.ElideRight
        }

        MorphText {
            visible: body.subtitle !== ""
            animateWidth: false
            width: parent.width
            elide: Text.ElideRight
            text: body.subtitle
            color: body.fg2
            style: body.on ? Text.Normal : Text.Outline
            styleColor: Qt.rgba(0, 0, 0, 0.6)
            font.family: body.medFont
            font.weight: Font.Medium
            font.pixelSize: 11
        }
    }

    CCTileChevron {
        visible: body.hasDetail && body.wide
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        active: hov.hovered && !body.editing
        color: body.fg2
    }
}
