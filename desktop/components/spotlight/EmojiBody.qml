pragma ComponentBehavior: Bound
import QtQuick
import UI

ModeBody {
    id: eb

    required property var items
    required property int selectedIndex
    required property int category
    required property int columns
    required property string query
    required property string emojiFont
    required property string textFont
    required property color accentColor
    required property color fgColor
    required property color fg2Color
    required property color fg3Color
    required property color sepColor
    required property bool darkMode
    required property string emptyText
    required property string hintLabel

    signal categorySelected(int cat)
    signal itemHovered(int idx)
    signal itemPicked(var entry)

    readonly property int cell: 50
    readonly property int gridRows: 6
    readonly property bool searching: query.trim() !== ""
    readonly property int clampedSel: items.length > 0 ? Math.max(0, Math.min(selectedIndex, items.length - 1)) : -1
    readonly property var currentEntry: clampedSel >= 0 ? items[clampedSel] : null
    readonly property real preferredHeight: 48 + 46 + gridRows * cell + 44

    function scrollToSelected() {
        if (clampedSel >= 0)
            emojiGrid.positionViewAtIndex(clampedSel, GridView.Contain);
    }

    Row {
        id: catRow
        x: 20
        y: 5
        height: 36
        opacity: eb.searching ? 0.35 : 1
        Behavior on opacity {
            NumberAnimation {
                duration: eb.reduceMotion ? 0 : Theme.fast
            }
        }
        Repeater {
            model: ["\uD83D\uDD58", "\uD83D\uDE00", "\uD83E\uDDD1", "\uD83D\uDC3B", "\uD83C\uDF54", "\u2708\uFE0F", "\u26BD", "\uD83D\uDCA1", "\uD83D\uDD23", "\uD83C\uDFF3\uFE0F"]
            delegate: Item {
                id: tab
                required property string modelData
                required property int index
                readonly property bool isActive: eb.category === tab.index && !eb.searching
                width: 60
                height: 36

                Rectangle {
                    anchors.centerIn: parent
                    width: 48
                    height: 30
                    radius: 10
                    color: tab.isActive ? eb.accentColor : (eb.darkMode ? "white" : "black")
                    opacity: tab.isActive ? 0.9 : (tabMa.containsMouse ? (eb.darkMode ? 0.14 : 0.08) : 0)
                    Behavior on opacity {
                        NumberAnimation {
                            duration: eb.reduceMotion ? 0 : Theme.fast
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    text: tab.modelData
                    font.family: eb.emojiFont
                    font.pixelSize: 20
                }

                MouseArea {
                    id: tabMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: eb.categorySelected(tab.index)
                }
            }
        }
    }

    Rectangle {
        x: 16
        y: 45
        width: parent.width - 32
        height: 1
        color: eb.sepColor
    }

    GridView {
        id: emojiGrid
        x: 20
        y: 46
        width: eb.columns * eb.cell
        height: eb.gridRows * eb.cell
        cellWidth: eb.cell
        cellHeight: eb.cell
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: eb.items

        delegate: Item {
            id: ec
            required property var modelData
            required property int index
            readonly property bool sel: index === eb.clampedSel
            width: eb.cell
            height: eb.cell

            Rectangle {
                anchors.centerIn: parent
                width: parent.width - 4
                height: parent.height - 4
                radius: 12
                color: eb.accentColor
                opacity: ec.sel ? 1 : 0
            }

            Text {
                anchors.centerIn: parent
                text: ec.modelData && ec.modelData[0] !== undefined ? String(ec.modelData[0]) : ""
                font.family: eb.emojiFont
                font.pixelSize: 34
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: eb.itemHovered(ec.index)
                onClicked: eb.itemPicked(ec.modelData)
            }
        }
    }

    LiquidScrollBar {
        flick: emojiGrid
        compact: true
        alwaysVisible: true
        anchors.right: parent.right
        anchors.rightMargin: 4
        anchors.top: emojiGrid.top
        anchors.topMargin: 4
        anchors.bottom: emojiGrid.bottom
        anchors.bottomMargin: 4
        dark: eb.darkMode
    }

    Text {
        visible: eb.items.length === 0
        x: 20
        y: 46
        width: parent.width - 40
        height: eb.gridRows * eb.cell
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: eb.emptyText
        color: eb.fg2Color
        font.family: eb.textFont
        font.pixelSize: 14
    }

    Item {
        x: 16
        y: parent.height - 44
        width: parent.width - 32
        height: 44

        Rectangle {
            width: parent.width
            height: 1
            color: eb.sepColor
        }

        Text {
            x: 4
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - emojiHintChip.width - 20
            elide: Text.ElideRight
            text: eb.currentEntry && eb.currentEntry[0] !== undefined
                  ? (eb.currentEntry[0] + "  " + (eb.currentEntry[1] || "")) : ""
            color: eb.fg2Color
            font.family: eb.textFont
            font.pixelSize: 13
        }

        KeyHintChip {
            id: emojiHintChip
            anchors.right: parent.right
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            darkMode: eb.darkMode
            fgColor: eb.fg3Color
            fontFamily: eb.textFont
            label: eb.hintLabel
        }
    }
}
