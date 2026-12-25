pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: pd
    property var model: []
    property string glyph: "dots"
    property string variant: "pill"
    property string label: ""
    property string description: ""
    readonly property bool circle: pd.variant === "circle"
    readonly property bool open: menu.visible
    signal activated(int index)

    width: pd.circle ? 18 : 61
    height: pd.circle ? 18 : Theme.control.buttonHeight
    opacity: enabled ? 1 : 0.45
    activeFocusOnTab: true
    Accessible.role: Accessible.ButtonMenu
    Accessible.name: pd.label !== "" ? pd.label : (pd.glyph === "plus" ? "Add" : "More")
    Accessible.description: pd.description
    Accessible.focusable: true
    Accessible.focused: pd.activeFocus
    Accessible.onPressAction: pd.openMenu()

    function entry(i) {
        if (!pd.model || i < 0 || i >= pd.model.length)
            return { text: "", separator: false, enabled: false, checked: false };
        var e = pd.model[i];
        if (e === "-" || (e && e.separator)) return { text: "", separator: true, enabled: false, checked: false };
        if (typeof e === "string") return { text: e, separator: false, enabled: true, checked: false };
        return { text: String(e && e.text !== undefined ? e.text : ""), separator: false,
                 enabled: !(e && e.enabled === false), checked: !!(e && e.checked) };
    }
    function openMenu() {
        if (!pd.enabled || !pd.model || pd.model.length === 0)
            return;
        menu.updateMaxWidth();
        menu.open();
    }
    function choose(i) {
        if (!pd.entry(i).enabled) return;
        menu.close();
        pd.activated(i);
    }

    Rectangle {
        anchors.fill: parent
        radius: pd.circle ? width / 2 : Theme.control.buttonRadius
        color: pd.circle ? (ma.pressed || menu.visible ? Theme.colors.hover : "transparent")
                         : (ma.pressed || menu.visible ? Theme.colors.buttonPressed : Theme.colors.button)
        border.width: pd.circle ? 1.2 : 1
        border.color: pd.circle ? Theme.colors.text2 : Theme.colors.buttonBorder
    }
    // ··· or +
    Canvas {
        id: art
        width: pd.circle ? 12 : 14
        height: width
        x: pd.circle ? (pd.width - width) / 2 : 13
        anchors.verticalCenter: parent.verticalCenter
        property color ink: pd.circle ? Theme.colors.text2 : Theme.colors.text
        property string kind: pd.glyph
        onInkChanged: requestPaint()
        onKindChanged: requestPaint()
        onPaint: {
            var c = getContext("2d"); c.reset();
            var s = width / 14;
            c.scale(s, s);
            c.fillStyle = ink; c.strokeStyle = ink;
            if (kind === "plus") {
                c.lineWidth = 1.5; c.lineCap = "round";
                c.beginPath(); c.moveTo(7, 1.5); c.lineTo(7, 12.5); c.moveTo(1.5, 7); c.lineTo(12.5, 7); c.stroke();
            } else {
                var r = pd.circle ? 1.25 : 1.2;
                for (var i = 0; i < 3; i++) {
                    c.beginPath(); c.arc(pd.circle ? 2.6 + i * 4.4 : 2 + i * 5, 7, r, 0, Math.PI * 2); c.fill();
                }
            }
        }
    }
    // ⌄
    Canvas {
        visible: !pd.circle
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 9; height: 6
        property color ink: Theme.colors.text
        onInkChanged: requestPaint()
        onPaint: {
            var c = getContext("2d"); c.reset();
            c.strokeStyle = ink; c.lineWidth = 1.5; c.lineCap = "round"; c.lineJoin = "round";
            c.beginPath(); c.moveTo(1, 1); c.lineTo(4.5, 4.6); c.lineTo(8, 1); c.stroke();
        }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        anchors.margins: pd.circle ? -4 : 0
        cursorShape: Qt.PointingHandCursor
        onClicked: { pd.forceActiveFocus(); pd.openMenu(); }
    }
    FocusRing {
        target: pd
        margin: -2
        radius: pd.circle ? pd.width / 2 + 2 : Theme.control.buttonRadius + 2
        lineWidth: 2
        ringOpacity: 0.8
    }
    Keys.onReturnPressed: pd.openMenu()
    Keys.onSpacePressed: pd.openMenu()
    Keys.onDownPressed: pd.openMenu()

    PopupChrome {
        id: menu
        readonly property real rowH: 24
        readonly property real sepH: 11
        property int activeIndex: -1
        property real maxItemWidth: 0
        function updateMaxWidth() {
            var widest = 0;
            for (var i = 0; i < rep.count; i++) {
                var it = rep.itemAt(i);
                if (it && it.implicitWidth > widest)
                    widest = it.implicitWidth;
            }
            maxItemWidth = Math.ceil(widest);
        }
        function step(d) {
            var len = pd.model ? pd.model.length : 0;
            if (len <= 0) return;
            var i = activeIndex < 0 ? (d < 0 ? 0 : -1) : activeIndex;
            for (var n = 0; n < len; n++) {
                i = (i + d + len) % len;
                if (pd.entry(i).enabled) { activeIndex = i; return; }
            }
        }
        width: Math.max(200, menu.maxItemWidth + 12)
        x: pd.circle ? pd.width - width : -10
        y: pd.height + 4
        padding: 6
        cardColor: Theme.dark ? Qt.rgba(0.16, 0.16, 0.18, 0.985) : Qt.rgba(0.98, 0.98, 0.99, 0.99)
        borderColor: Theme.dark ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(0, 0, 0, 0.10)
        shadowBlur: 26
        shadowAlpha: 0.38
        enterScale: 0.96
        exitScale: 1.0
        enterScaleDuration: Theme.slow
        exitDuration: Theme.base
        onOpened: { activeIndex = -1; keyCatcher.forceActiveFocus(); }
        contentItem: Item {
            id: keyCatcher
            focus: true
            implicitHeight: menuCol.implicitHeight
            Accessible.role: Accessible.PopupMenu
            Accessible.name: pd.Accessible.name
            Keys.onDownPressed: menu.step(1)
            Keys.onUpPressed: menu.step(-1)
            Keys.onReturnPressed: if (menu.activeIndex >= 0) pd.choose(menu.activeIndex)
            Keys.onEnterPressed: if (menu.activeIndex >= 0) pd.choose(menu.activeIndex)
            Keys.onSpacePressed: if (menu.activeIndex >= 0) pd.choose(menu.activeIndex)
            Keys.onEscapePressed: menu.close()
            Column {
                id: menuCol
                width: parent.width
                Repeater {
                    id: rep
                    model: pd.model ? pd.model.length : 0
                    onItemAdded: menu.updateMaxWidth()
                    onItemRemoved: menu.updateMaxWidth()
                    delegate: Item {
                        id: row
                        required property int index
                        readonly property var e: pd.entry(row.index)
                        readonly property bool active: row.index === menu.activeIndex && row.e.enabled
                        readonly property real naturalWidth: row.e.separator ? 0 : label.implicitWidth + 40
                        onNaturalWidthChanged: menu.updateMaxWidth()
                        width: menuCol.width
                        height: row.e.separator ? menu.sepH : menu.rowH
                        implicitWidth: row.naturalWidth
                        Accessible.role: row.e.separator ? Accessible.Separator : Accessible.MenuItem
                        Accessible.name: row.e.text
                        Accessible.checked: row.e.checked
                        Accessible.onPressAction: pd.choose(row.index)
                        Rectangle {
                            visible: row.e.separator
                            x: 10; width: parent.width - 20; height: 1
                            anchors.verticalCenter: parent.verticalCenter
                            color: Theme.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.10)
                        }
                        Rectangle {
                            visible: !row.e.separator
                            anchors.fill: parent
                            radius: 6
                            color: row.active ? Theme.accent : "transparent"
                        }
                        Text {
                            visible: row.e.checked
                            x: 8; anchors.verticalCenter: parent.verticalCenter
                            text: "\u2713"
                            color: row.active ? Theme.colors.selectedText : Theme.colors.text
                            font.family: Theme.fontForWeight(Font.Bold, Theme.fontFamily)
                            font.pixelSize: Theme.type.footnote; font.bold: true
                        }
                        Text {
                            id: label
                            visible: !row.e.separator
                            x: 24; anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(0, parent.width - 32); elide: Text.ElideRight
                            text: row.e.text
                            color: row.active ? Theme.colors.selectedText
                                 : (row.e.enabled ? Theme.colors.text : Theme.colors.text3)
                            font.family: Theme.fontFamily; font.pixelSize: Theme.type.body
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: !row.e.separator
                            hoverEnabled: true
                            onEntered: menu.activeIndex = row.e.enabled ? row.index : -1
                            onClicked: pd.choose(row.index)
                        }
                    }
                }
            }
        }
    }
}
