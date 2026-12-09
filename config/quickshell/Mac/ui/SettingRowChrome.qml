import QtQuick

// Shared divider, title/subtitle column, and trailing control slot for settings rows.
Item {
    id: root

    property bool showDivider: false
    property string title: ""
    property string subtitle: ""
    property bool emphasized: false
    property bool locked: false
    property color titleColor: Theme.colors.text
    property real textX: Theme.control.inset
    property real textY: 0
    property bool centerText: true
    property real textSpacing: 2
    property bool styledSubtitle: false
    property real subtitleLineHeight: 1.12
    property real slotRightMargin: Theme.control.inset
    property real slotGap: 18
    property real slotY: 0
    property bool centerSlot: true

    default property alias control: slot.data

    readonly property real textHeight: textCol.height
    readonly property real slotHeight: slot.height

    anchors.fill: parent

    Rectangle {
        visible: root.showDivider
        x: Theme.control.inset
        width: parent.width - 2 * Theme.control.inset
        height: 1
        color: Theme.colors.sep
    }

    Column {
        id: textCol
        x: root.textX
        y: root.centerText ? (root.height - height) / 2 : root.textY
        width: Math.max(0, root.width - x - slot.width - (slot.width > 0 ? root.slotGap : 0) - root.slotRightMargin)
        spacing: root.textSpacing

        Row {
            id: titleRow
            width: parent.width
            spacing: 6

            Text {
                width: root.locked
                    ? Math.min(implicitWidth, Math.max(0, titleRow.width - lockBadge.width - titleRow.spacing))
                    : titleRow.width
                text: root.title
                elide: Text.ElideRight
                color: root.titleColor
                font.family: Theme.fontForWeight(root.emphasized ? Font.DemiBold : Font.Normal)
                font.weight: root.emphasized ? Font.DemiBold : Font.Normal
                font.pixelSize: Theme.type.body
            }

            Row {
                id: lockBadge
                visible: root.locked
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3

                WGlyph {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 11
                    height: 11
                    kind: "lock"
                    color: Theme.colors.text3
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Managed"
                    color: Theme.colors.text3
                    font.family: Theme.fontForWeight(Font.Medium)
                    font.weight: Font.Medium
                    font.pixelSize: Theme.type.caption
                }
            }
        }

        Text {
            visible: root.subtitle !== ""
            width: parent.width
            text: root.subtitle
            wrapMode: Text.WordWrap
            lineHeight: root.subtitleLineHeight
            color: Theme.colors.text2
            font.family: Theme.fontForWeight(Font.Normal)
            font.pixelSize: Theme.type.footnote
            textFormat: root.styledSubtitle ? Text.StyledText : Text.PlainText
            linkColor: Theme.accent
            onLinkActivated: link => Qt.openUrlExternally(link)
        }
    }

    Item {
        id: slot
        enabled: !root.locked
        opacity: root.locked ? 0.55 : 1.0
        anchors.right: parent.right
        anchors.rightMargin: root.slotRightMargin
        y: root.centerSlot ? (root.height - height) / 2 : root.slotY
        width: childrenRect.width
        // Measure children directly: childrenRect.height loops with vertically centred controls.
        height: {
            var h = 0;
            for (var i = 0; i < children.length; ++i) {
                var c = children[i];
                h = Math.max(h, c.anchors.fill !== null ? c.implicitHeight : c.height);
            }
            return h;
        }
    }
}
