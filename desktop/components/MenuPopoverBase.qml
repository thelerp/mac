import QtQuick
import UI
import Lerp.Core

Item {
    id: base

    required property var host
    required property var panel
    required property bool shown
    required property real anchorX
    property real windowOffsetX: 0
    property real glassTint: host.glassOpacity
    property int rowCount: 0
    property var rowValidFn: function (i) { return false; }

    property int sel: -1
    property bool kbNav: false

    signal activated(int index)
    signal leftPressed()
    signal rightPressed()
    signal backspacePressed()

    default property alias content: body.data

    readonly property real ps: panel.barPopupScale !== undefined ? panel.barPopupScale : host.barPopupScale
    readonly property int barH: panel.barH !== undefined ? panel.barH : host.barH

    property bool mounted: false

    z: 10
    width: 260
    x: Math.max(6, Math.min((parent ? parent.width : panel.width) - width * base.ps - 6, (anchorX - windowOffsetX) - 4))
    y: base.barH + 3
    opacity: (mounted && shown) ? 1 : 0
    visible: opacity > 0
    scale: base.ps * ((mounted && shown) ? 1 : 0.97)
    transformOrigin: Item.TopLeft
    focus: shown

    onVisibleChanged: if (visible) forceActiveFocus()
    Component.onCompleted: Qt.callLater(function () {
        base.mounted = true;
        if (base.visible) base.forceActiveFocus();
    })

    Behavior on opacity { NumberAnimation { duration: Theme.fast } }
    Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }

    function valid(i) {
        return i >= 0 && i < rowCount && rowValidFn(i);
    }

    function firstValid() {
        for (var i = 0; i < rowCount; i++) if (valid(i)) return i;
        return -1;
    }

    function lastValid() {
        for (var i = rowCount - 1; i >= 0; i--) if (valid(i)) return i;
        return -1;
    }

    function move(d) {
        if (rowCount === 0) return;
        var i = valid(sel) ? sel : (d > 0 ? -1 : rowCount);
        for (var n = 0; n < rowCount; n++) {
            i = (i + d + rowCount) % rowCount;
            if (valid(i)) { sel = i; return; }
        }
    }

    Keys.onPressed: event => {
        base.kbNav = true;
        if (event.key === Qt.Key_Down) base.move(1);
        else if (event.key === Qt.Key_Up) base.move(-1);
        else if (event.key === Qt.Key_Home) base.sel = base.firstValid();
        else if (event.key === Qt.Key_End) {
            var last = base.lastValid();
            if (last >= 0) base.sel = last;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) base.activated(base.sel);
        else if (event.key === Qt.Key_Escape) base.panel.pop = "";
        else if (event.key === Qt.Key_Right) base.rightPressed();
        else if (event.key === Qt.Key_Left) base.leftPressed();
        else if (event.key === Qt.Key_Backspace) base.backspacePressed();
        else return;
        event.accepted = true;
    }

    LGlass {
        anchors.fill: parent
        dark: base.host.panelDarkMode
        cornerR: 14
        tint: GlassPolicy.mode === "frost" ? 0.58 : base.glassTint
    }

    MenuBorder {
        z: 2
        anchors.fill: parent
        cornerR: 14
        dark: base.host.panelDarkMode
        tint: base.host.menuBorderColor
    }

    Item {
        id: body
        z: 3
        anchors.fill: parent
    }
}
