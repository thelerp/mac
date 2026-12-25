pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: root

    property var model: []
    property alias options: root.model
    property int current: 0
    property string label: ""
    property string description: ""
    property string variant: "inline"

    signal picked(int index)
    signal activated(int index)

    readonly property bool button: variant === "button"
    readonly property string currentText: (model && current >= 0 && current < model.length && model[current] !== undefined) ? String(model[current]) : ""

    width: button ? 160 : Math.min(280, valueText.implicitWidth + Theme.control.popupCircle + 8)
    height: button ? 26 : 22
    implicitWidth: width
    implicitHeight: height
    activeFocusOnTab: true

    Accessible.role: Accessible.ComboBox
    Accessible.name: label || currentText || "Options"
    Accessible.description: description
    Accessible.focusable: true
    Accessible.focused: activeFocus
    Accessible.onPressAction: openMenu()

    function openMenu() {
        if (!root.model || root.model.length === 0)
            return;
        menu.updateMaxWidth();
        menu.highlightedIndex = (root.current >= 0 && root.current < root.model.length) ? root.current : 0;
        menu.x = root.button ? 0 : Math.round(root.width - menu.width);
        menu.y = root.height + 4;
        menu.open();
        flick.forceActiveFocus();
        flick.ensureVisible();
    }

    function choose(i) {
        menu.close();
        root.forceActiveFocus();
        if (!root.model || i < 0 || i >= root.model.length)
            return;
        root.activated(i);
        if (i !== root.current)
            root.picked(i);
    }

    Rectangle {
        visible: root.button
        anchors.fill: parent
        radius: Theme.control.buttonRadius
        color: mouse.pressed ? Theme.colors.buttonPressed : (mouse.containsMouse ? Theme.colors.hover : Theme.colors.button)
        border.width: 1
        border.color: Theme.colors.buttonBorder
        antialiasing: true
    }

    Text {
        id: valueText
        x: root.button ? 8 : 0
        width: Math.max(0, root.width - Theme.control.popupCircle - (root.button ? 12 : 8))
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: root.button ? Text.AlignLeft : Text.AlignRight
        elide: Text.ElideRight
        text: root.currentText
        color: Theme.colors.text
        font.family: Theme.fontForWeight(Font.Normal)
        font.pixelSize: Theme.type.body
        Accessible.ignored: true
    }

    Rectangle {
        id: badge
        anchors.right: parent.right
        anchors.rightMargin: root.button ? 3 : 0
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.control.popupCircle
        height: Theme.control.popupCircle
        radius: width / 2
        color: root.button ? "transparent" : (mouse.pressed ? Theme.colors.buttonPressed : Theme.colors.popupCircle)
        antialiasing: true

        Canvas {
            id: chevrons
            anchors.fill: parent
            property color ink: Theme.colors.text2
            onInkChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                var c = getContext("2d");
                c.reset();
                var cx = width / 2;
                var cy = height / 2;
                c.strokeStyle = ink;
                c.lineWidth = 1.4;
                c.lineCap = "round";
                c.lineJoin = "round";
                c.beginPath();
                c.moveTo(cx - 3, cy - 2);
                c.lineTo(cx, cy - 5);
                c.lineTo(cx + 3, cy - 2);
                c.moveTo(cx - 3, cy + 2);
                c.lineTo(cx, cy + 5);
                c.lineTo(cx + 3, cy + 2);
                c.stroke();
            }
        }
    }

    FocusRing {
        target: root
        radius: root.button ? Theme.control.buttonRadius + 2 : Theme.control.radius
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            root.forceActiveFocus();
            root.openMenu();
        }
    }

    Keys.onReturnPressed: root.openMenu()
    Keys.onEnterPressed: root.openMenu()
    Keys.onSpacePressed: root.openMenu()
    Keys.onDownPressed: root.openMenu()

    PopupChrome {
        id: menu
        padding: 0

        property int highlightedIndex: 0
        property real maxItemWidth: 0
        readonly property int itemHeight: 26

        function updateMaxWidth() {
            var widest = 0;
            for (var i = 0; i < rep.count; i++) {
                var it = rep.itemAt(i);
                if (it && it.implicitWidth > widest)
                    widest = it.implicitWidth;
            }
            maxItemWidth = Math.ceil(widest);
        }

        width: Math.max(root.button ? root.width : 120, Math.min(340, menu.maxItemWidth + 8))
        height: Math.min(280, listCol.implicitHeight + 8)
        transformOrigin: Item.Top

        contentItem: Flickable {
            id: flick
            clip: true
            contentWidth: width
            contentHeight: listCol.implicitHeight + 8
            boundsBehavior: Flickable.StopAtBounds
            focus: true

            function ensureVisible() {
                var itemY = 4 + menu.highlightedIndex * (menu.itemHeight + listCol.spacing);
                if (itemY < contentY)
                    contentY = Math.max(0, itemY - 4);
                else if (itemY + menu.itemHeight > contentY + height)
                    contentY = Math.min(Math.max(0, contentHeight - height), itemY + menu.itemHeight - height + 4);
            }

            Keys.onUpPressed: {
                if (menu.highlightedIndex > 0) {
                    menu.highlightedIndex--;
                    ensureVisible();
                }
            }
            Keys.onDownPressed: {
                if (root.model && menu.highlightedIndex < root.model.length - 1) {
                    menu.highlightedIndex++;
                    ensureVisible();
                }
            }
            Keys.onReturnPressed: root.choose(menu.highlightedIndex)
            Keys.onEnterPressed: root.choose(menu.highlightedIndex)
            Keys.onSpacePressed: root.choose(menu.highlightedIndex)
            Keys.onEscapePressed: {
                menu.close();
                root.forceActiveFocus();
            }

            Column {
                id: listCol
                x: 4
                y: 4
                width: flick.width - 8
                spacing: 2

                Repeater {
                    id: rep
                    model: root.model
                    onItemAdded: menu.updateMaxWidth()
                    onItemRemoved: menu.updateMaxWidth()

                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        required property int index

                        readonly property bool isCurrent: row.index === root.current
                        readonly property bool isHighlighted: row.index === menu.highlightedIndex
                        readonly property real naturalWidth: itemLabel.implicitWidth + 36
                        onNaturalWidthChanged: menu.updateMaxWidth()

                        width: listCol.width
                        height: menu.itemHeight
                        implicitWidth: row.naturalWidth
                        radius: Theme.control.buttonRadius
                        color: row.isHighlighted ? Theme.accent : "transparent"

                        WGlyph {
                            visible: row.isCurrent
                            x: 7
                            anchors.verticalCenter: parent.verticalCenter
                            width: 12
                            height: 12
                            kind: "check"
                            color: row.isHighlighted ? Theme.readableOn(Theme.accent) : Theme.colors.text
                        }

                        Text {
                            id: itemLabel
                            x: 24
                            width: Math.max(0, parent.width - 32)
                            anchors.verticalCenter: parent.verticalCenter
                            text: String(row.modelData)
                            color: row.isHighlighted ? Theme.readableOn(Theme.accent) : Theme.colors.text
                            font.family: Theme.fontForWeight(row.isCurrent ? Font.DemiBold : Font.Normal)
                            font.weight: row.isCurrent ? Font.DemiBold : Font.Normal
                            font.pixelSize: Theme.type.body
                            elide: Text.ElideRight
                            Accessible.ignored: true
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: menu.highlightedIndex = row.index
                            onClicked: root.choose(row.index)
                        }
                    }
                }
            }
        }
    }
}
