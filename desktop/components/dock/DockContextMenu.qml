pragma ComponentBehavior: Bound
import QtQuick
import UI
import Lerp.Core
import "../.."

DockGlassPanel {
    id: menu
    required property var host
    required property bool open
    required property var menuModel
    required property real menuCx
    required property real menuIconTop
    required property real panelWidth
    required property real fallbackY
    readonly property real labelK: host.labelK
    readonly property bool darkMode: host.darkMode
    readonly property color accentColor: host.accent
    readonly property string normalFont: Theme.fontForWeight(Font.Normal, host.fontFamily)

    property string armed: ""
    property real menuTailX: -1
    property real menuTextW: 0
    readonly property real menuW: Math.max(Math.round(168 * labelK), Math.min(Math.round(360 * labelK), Math.ceil(menuTextW) + Math.round(38 * labelK)))

    signal dismissed()

    TextMetrics {
        id: menuTm
        font.pixelSize: Math.max(9, Math.round(13 * menu.labelK))
        font.family: menu.normalFont
    }

    function measureMenu(): void {
        var w = 0.0;
        if (!menuModel) { menuTextW = 0; return; }
        for (var i = 0; i < menuModel.length; i++) {
            var e = menuModel[i];
            if (e.kind === "sep") continue;
            menuTm.text = I18n.tr(e.label);
            w = Math.max(w, menuTm.advanceWidth);
            if (e.confirm === true) { menuTm.text = I18n.tr("Click again to confirm"); w = Math.max(w, menuTm.advanceWidth); }
        }
        menuTextW = w;
    }

    function updateMenuTail(): void {
        if (!open) return;
        var w = menuW;
        var idealX = menuCx - w / 2;
        var clampedX = Math.max(8, Math.min(panelWidth - w - 8, idealX));
        menuTailX = Math.round(menuCx - clampedX);
    }

    onOpenChanged: {
        armed = "";
        if (!open) menuTailX = -1;
        else updateMenuTail();
    }
    onMenuModelChanged: {
        armed = "";
        measureMenu();
        updateMenuTail();
    }
    Component.onCompleted: {
        measureMenu();
        updateMenuTail();
    }

    z: 60
    visible: opacity > 0
    opacity: open ? 1 : 0
    scale: open ? 1 : 0.96
    transformOrigin: Item.Bottom
    Behavior on opacity { NumberAnimation { duration: Theme.fast } }
    Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }

    frosted: false
    dark: darkMode
    k: labelK
    radius: 14 * k
    tailW: 24 * k
    tailH: 9 * k
    tailTipR: 3.6 * k
    readonly property real pad: Math.round(6 * k)

    width: menuW
    bodyH: menuCol.height + 2 * pad
    x: Math.max(8, Math.min(panelWidth - width - 8, menuCx - width / 2))
    y: menuIconTop >= 0 ? menuIconTop - Math.round(10 * k) - height : fallbackY - Math.round(10 * k) - height
    // Lock tailX on open so magnification does not mutate shapeKey and trigger CPU Canvas repaints.
    tailX: menuTailX >= 0 ? menuTailX : width / 2

    Column {
        id: menuCol
        x: menu.pad
        y: menu.pad
        width: menu.width - 2 * menu.pad

        Repeater {
            model: menu.menuModel

            delegate: Item {
                id: mi
                required property var modelData
                readonly property bool isSep: modelData.kind === "sep"
                readonly property bool off: !isSep && modelData.disabled === true
                readonly property string itemLabel: isSep ? "" : String(modelData.label || "")
                readonly property bool itemConfirm: !isSep && modelData.confirm === true
                readonly property bool armedNow: itemConfirm && menu.armed === itemLabel
                width: menuCol.width
                height: isSep ? Math.round(11 * menu.k) : Math.round(26 * menu.k)

                Rectangle {
                    visible: mi.isSep
                    anchors.verticalCenter: parent.verticalCenter
                    x: Math.round(8 * menu.k)
                    width: parent.width - Math.round(16 * menu.k)
                    height: 1
                    color: menu.dark ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(0, 0, 0, 0.12)
                }
                Rectangle {
                    visible: !mi.isSep && !mi.off && mia.containsMouse
                    anchors.fill: parent
                    radius: Math.round(6 * menu.k)
                    color: mi.armedNow ? "#FF453A" : menu.accentColor
                }
                Text {
                    visible: !mi.isSep
                    x: Math.round(11 * menu.k)
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 2 * Math.round(11 * menu.k)
                    elide: Text.ElideRight
                    text: mi.isSep ? "" : (mi.armedNow ? I18n.tr("Click again to confirm") : I18n.tr(mi.itemLabel))
                    color: (!mi.isSep && !mi.off && mia.containsMouse) ? "white"
                         : (mi.off ? (menu.dark ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(0, 0, 0, 0.28))
                                   : (menu.dark ? Qt.rgba(1, 1, 1, 0.92) : Qt.rgba(0, 0, 0, 0.86)))
                    font.pixelSize: Math.max(9, Math.round(13 * menu.k))
                    font.family: menu.normalFont
                }
                MouseArea {
                    id: mia
                    anchors.fill: parent
                    enabled: !mi.isSep && !mi.off
                    hoverEnabled: true
                    onContainsMouseChanged: if (!containsMouse && menu.armed === mi.itemLabel) menu.armed = ""
                    onClicked: {
                        if (mi.itemConfirm && menu.armed !== mi.itemLabel) { menu.armed = mi.itemLabel; return; }
                        var run = mi.modelData.run;
                        menu.dismissed();
                        if (run) run();
                    }
                }
            }
        }
    }
}
