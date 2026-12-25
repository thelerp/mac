pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root
    property var items: []
    property string emptyText: ""
    property int selectedIndex: -1
    property bool canAdd: true
    property bool canRemove: selectedIndex >= 0 && selectedIndex < items.length
    signal addRequested()
    signal removeRequested(int index)

    onItemsChanged: {
        if (selectedIndex >= items.length) selectedIndex = items.length - 1;
    }

    width: parent ? parent.width : 0
    height: box.height

    component ActionBtn: Item {
        id: btn
        property bool plus: false
        property string label: ""
        signal triggered()

        width: 26; height: 24
        opacity: enabled ? 1 : 0.35
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: btn.label
        Accessible.focusable: true
        Accessible.focused: btn.activeFocus
        Accessible.onPressAction: if (btn.enabled) btn.triggered()
        Keys.onReturnPressed: if (btn.enabled) btn.triggered()
        Keys.onSpacePressed: if (btn.enabled) btn.triggered()

        Rectangle {
            anchors.fill: parent
            radius: 5
            color: ma.pressed ? Theme.colors.buttonPressed : (ma.containsMouse ? Theme.colors.hover : "transparent")
        }
        Canvas {
            anchors.centerIn: parent
            width: 12; height: 12
            property color ink: Theme.colors.text
            onInkChanged: requestPaint()
            onPaint: {
                var c = getContext("2d"); c.reset();
                c.strokeStyle = ink; c.lineWidth = 1.4; c.lineCap = "round";
                c.beginPath();
                if (btn.plus) { c.moveTo(6, 1.5); c.lineTo(6, 10.5); }
                c.moveTo(1.5, 6); c.lineTo(10.5, 6);
                c.stroke();
            }
        }
        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (btn.enabled) btn.triggered()
        }
        FocusRing { target: btn; margin: -1; radius: 6; lineWidth: 2; ringOpacity: 0.8 }
    }

    Rectangle {
        id: box
        width: parent.width
        height: contentCol.height
        radius: Theme.control.cardRadius
        color: Theme.colors.card
        border.width: Theme.highContrast ? 1 : 0
        border.color: Theme.colors.cardBorder

        Column {
            id: contentCol
            width: parent.width

            Item {
                visible: root.items.length === 0
                width: parent.width
                height: 36
                Text {
                    anchors.centerIn: parent
                    text: root.emptyText
                    color: Theme.colors.text2
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.type.body
                }
            }

            Repeater {
                model: root.items.length
                delegate: Item {
                    id: row
                    required property int index
                    readonly property string entry: String(root.items[index] || "")
                    readonly property bool selected: row.index === root.selectedIndex
                    width: contentCol.width
                    height: 32

                    Accessible.role: Accessible.ListItem
                    Accessible.name: row.entry
                    Accessible.selected: row.selected
                    Accessible.onPressAction: root.selectedIndex = row.index

                    Rectangle {
                        visible: row.index > 0
                        x: Theme.control.inset
                        width: parent.width - 2 * Theme.control.inset
                        height: 1
                        color: Theme.colors.sep
                    }
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 6
                        color: row.selected ? Theme.accent : (rowMa.containsMouse ? Theme.colors.hover : "transparent")
                    }
                    Text {
                        x: Theme.control.inset + 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 2 * Theme.control.inset - 4
                        elide: Text.ElideRight
                        text: row.entry
                        color: row.selected ? Theme.colors.selectedText : Theme.colors.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.type.body
                    }
                    MouseArea {
                        id: rowMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.selectedIndex = row.index
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.colors.sep
            }

            Item {
                width: parent.width
                height: 28

                Row {
                    x: 4
                    anchors.verticalCenter: parent.verticalCenter
                    height: 24
                    spacing: 0

                    ActionBtn {
                        plus: true
                        label: "Add"
                        enabled: root.canAdd
                        onTriggered: root.addRequested()
                    }
                    Rectangle {
                        width: 1; height: 14
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.colors.sep
                    }
                    ActionBtn {
                        label: "Remove"
                        enabled: root.canRemove
                        onTriggered: root.removeRequested(root.selectedIndex)
                    }
                }
            }
        }
    }
}
