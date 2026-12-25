pragma ComponentBehavior: Bound
import QtQuick
import Lerp.Core
import "BarLayout.js" as BarLayout

MenuPopoverBase {
    id: menuPop

    required property var barPal

    readonly property string normalFont: host.fontForWeight(Font.Normal, barPal.fam)
    readonly property var rows: panel.menuModel
    readonly property var screenBar: panel.screenBar
    readonly property var visibleMenuTitles: BarLayout.visibleMenuEntries(
        screenBar.widgetEnabled("systemMenu"),
        screenBar.widgetEnabled("workspaces") || screenBar.widgetEnabled("appMenus")
    )

    shown: panel.isMenu
    anchorX: panel.menuDropX
    height: menuCol.height + 14
    rowCount: rows.length
    rowValidFn: function (i) {
        var r = rows[i];
        return !!r && r.kind !== "sep" && r.disabled !== true;
    }

    function activate(i) {
        i = i === undefined ? sel : i;
        if (!valid(i)) return;
        var row = rows[i];
        if (row.confirm === true && panel.armed !== row.label) { panel.armed = row.label; return; }
        panel.pop = "";
        if (row.run) row.run();
    }

    function resetSel() { sel = firstValid(); }

    function step(d) {
        var titles = visibleMenuTitles;
        if (titles.length < 2) return;
        var i = -1;
        for (var k = 0; k < titles.length; k++) if (titles[k].id === panel.pop) i = k;
        if (i < 0) return;
        var next = titles[(i + d + titles.length) % titles.length];
        if (next && next.id !== panel.pop) panel.openPop(next.id, menuPop.x + 4);
    }

    onRowsChanged: resetSel()
    onActivated: idx => activate(idx)
    onRightPressed: step(1)
    onLeftPressed: step(-1)

    Connections {
        target: menuPop.panel
        function onPopChanged() { if (menuPop.panel.isMenu) menuPop.resetSel(); }
        function onMenuModelChanged() { menuPop.resetSel(); }
    }

    Column {
        id: menuCol
        x: 6; y: 7
        width: parent.width - 12

        Repeater {
            model: menuPop.panel.menuModel
            delegate: Item {
                id: it
                required property var modelData
                required property int index
                readonly property bool isSep: modelData.kind === "sep"
                readonly property bool armedNow: !isSep && modelData.confirm === true && menuPop.panel.armed === modelData.label
                readonly property bool off: !isSep && modelData.disabled === true
                readonly property bool keySel: !isSep && menuPop.sel === it.index
                readonly property bool hot: !isSep && !off && (ima.containsMouse || keySel)
                width: menuCol.width
                height: isSep ? 11 : 26
                Accessible.role: Accessible.MenuItem
                Accessible.name: it.isSep ? "" : I18n.tr(it.modelData.label)
                Accessible.description: it.armedNow ? I18n.tr("Click again to confirm") : ""
                Accessible.checkable: !it.isSep && it.modelData.checked !== undefined
                Accessible.checked: !it.isSep && it.modelData.checked === true
                Accessible.focusable: !it.isSep && !it.off
                Accessible.focused: it.keySel
                Accessible.onPressAction: if (!it.isSep && !it.off) menuPop.activate(it.index)

                Rectangle {
                    visible: it.isSep
                    anchors.verticalCenter: parent.verticalCenter
                    x: 8; width: parent.width - 16; height: 1
                    color: menuPop.barPal.sep
                }
                Rectangle {
                    visible: it.hot
                    anchors.fill: parent
                    radius: 6
                    color: it.armedNow ? "#FF453A" : menuPop.host.accent
                    border.width: it.keySel && menuPop.kbNav ? 1.5 : 0
                    border.color: Qt.rgba(1, 1, 1, 0.75)
                }
                BarGlyph {
                    visible: !it.isSep && it.modelData.glyph !== undefined
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: 15; height: 15
                    kind: it.modelData.glyph !== undefined ? it.modelData.glyph : ""
                    color: it.hot ? "white" : (it.off ? menuPop.barPal.fg2 : menuPop.barPal.fg)
                }
                Text {
                    visible: !it.isSep && it.modelData.checked === true
                    x: 11
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\u2713"
                    color: it.hot ? "white" : menuPop.barPal.fg
                    font.family: menuPop.normalFont
                    font.pixelSize: 13
                }
                Text {
                    visible: !it.isSep
                    x: menuPop.panel.menuLead ? 28 : 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - 12 - (sc.visible ? sc.implicitWidth + 12 : 0)
                    elide: Text.ElideRight
                    text: it.isSep ? "" : (it.armedNow ? I18n.tr("Click again to confirm") : I18n.tr(it.modelData.label))
                    color: it.hot ? "white" : (it.off ? menuPop.barPal.fg2 : menuPop.barPal.fg)
                    font.family: menuPop.normalFont
                    font.pixelSize: 13
                }
                Text {
                    id: sc
                    visible: !it.isSep && !!it.modelData.shortcut
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: it.isSep ? "" : (it.modelData.shortcut || "")
                    color: it.hot ? Qt.rgba(1, 1, 1, 0.8) : menuPop.barPal.fg2
                    font.family: menuPop.normalFont
                    font.pixelSize: 12
                }
                MouseArea {
                    id: ima
                    anchors.fill: parent
                    enabled: !it.isSep && !it.off
                    hoverEnabled: true
                    onEntered: { menuPop.sel = it.index; menuPop.kbNav = false; }
                    onClicked: menuPop.activate(it.index)
                }
            }
        }
    }
}
