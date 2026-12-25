pragma ComponentBehavior: Bound
import QtQuick
import Lerp.Core
import Quickshell

MenuPopoverBase {
    id: root

    required property var barPal

    readonly property var cur: panel.trayStack && panel.trayStack.length > 0
        ? panel.trayStack[panel.trayStack.length - 1]
        : (panel.trayItem ? panel.trayItem.menu : null)
    readonly property var entries: opener.children ? opener.children.values : []
    readonly property bool hasLead: {
        for (let i = 0; i < entries.length; ++i) {
            const e = entries[i];
            if (e && (e.buttonType !== QsMenuButtonType.None || (e.icon && e.icon.length > 0)))
                return true;
        }
        return false;
    }

    shown: panel.pop === "tray"
    anchorX: panel.trayX
    windowOffsetX: panel.windowX || 0
    height: Math.min(menuCol.height + 14, Math.max(120, Math.min(panel.height - root.barH - 20, host.popRoom - 20)))
    rowCount: entries.length
    rowValidFn: function (i) {
        const e = entries[i];
        return !!e && !e.isSeparator && e.enabled;
    }

    onEntriesChanged: sel = -1
    onCurChanged: { sel = -1; flick.contentY = 0; }
    onActivated: idx => activate(idx)
    onRightPressed: activate()
    onLeftPressed: back()
    onBackspacePressed: back()

    function clean(t) {
        if (!t) return "";
        // Preserve escaped double-underscores while stripping dbusmenu mnemonic underscores.
        return String(t).replace(/__/g, "\u0001").replace(/_/g, "").replace(/\u0001/g, "_");
    }

    function activate(i) {
        const idx = i === undefined ? sel : i;
        if (!valid(idx)) return;
        const e = entries[idx];
        if (e.hasChildren) panel.trayStack = panel.trayStack.concat([e]);
        else { e.triggered(); panel.pop = ""; }
    }

    function back() {
        if (panel.trayStack && panel.trayStack.length > 0)
            panel.trayStack = panel.trayStack.slice(0, panel.trayStack.length - 1);
    }

    QsMenuOpener { id: opener; menu: root.cur }

    Flickable {
        id: flick
        anchors { fill: parent; leftMargin: 6; rightMargin: 6; topMargin: 7; bottomMargin: 7 }
        clip: true
        contentWidth: width
        contentHeight: menuCol.height
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: menuCol
            width: flick.width
            spacing: 0

            Item {
                id: backRow
                visible: root.panel.trayStack && root.panel.trayStack.length > 0
                width: menuCol.width
                height: visible ? 26 : 0

                Accessible.role: Accessible.Button
                Accessible.name: I18n.tr("Back")
                Accessible.focusable: visible
                Accessible.onPressAction: root.back()

                Rectangle {
                    anchors.fill: parent
                    radius: 6
                    color: backArea.containsMouse ? (root.host.panelDarkMode ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.06)) : "transparent"
                }

                Text {
                    anchors { left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    text: "‹  " + root.clean(root.cur ? root.cur.text : "")
                    elide: Text.ElideRight
                    font { pixelSize: 13; weight: Font.DemiBold }
                    color: root.host.panelDarkMode ? "#f2f2f5" : "#1b1b1f"
                }

                MouseArea { id: backArea; anchors.fill: parent; hoverEnabled: true; onClicked: root.back() }
            }

            Item {
                visible: backRow.visible
                width: menuCol.width
                height: visible ? 11 : 0
                Rectangle { anchors { left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8; verticalCenter: parent.verticalCenter } height: 1; color: root.barPal.sep }
            }

            Repeater {
                model: opener.children

                delegate: Item {
                    id: rowItem

                    required property var modelData
                    required property int index

                    readonly property bool isSep: !!modelData && !!modelData.isSeparator
                    readonly property bool isEnabled: !!modelData && !isSep && modelData.enabled
                    readonly property bool isActive: root.sel === index && isEnabled
                    readonly property bool isCheckable: !isSep && !!modelData && modelData.buttonType !== QsMenuButtonType.None
                    readonly property bool isRadio: isCheckable && modelData.buttonType === QsMenuButtonType.RadioButton
                    readonly property bool isChecked: isCheckable && modelData.checkState === Qt.Checked
                    readonly property color fgCol: isActive
                        ? "#ffffff"
                        : isEnabled
                        ? (root.host.panelDarkMode ? "#f2f2f5" : "#1b1b1f")
                        : (root.host.panelDarkMode ? Qt.rgba(1, 1, 1, 0.36) : Qt.rgba(0, 0, 0, 0.36))

                    width: menuCol.width
                    height: isSep ? 11 : 26

                    Rectangle {
                        visible: rowItem.isSep
                        anchors { left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        height: 1
                        color: root.barPal.sep
                    }

                    Item {
                        visible: !rowItem.isSep
                        anchors.fill: parent

                        Accessible.role: Accessible.MenuItem
                        Accessible.name: !rowItem.isSep && rowItem.modelData ? root.clean(rowItem.modelData.text) : ""
                        Accessible.checkable: rowItem.isCheckable
                        Accessible.checked: rowItem.isChecked
                        Accessible.focusable: rowItem.isEnabled
                        Accessible.focused: rowItem.isActive
                        Accessible.onPressAction: { if (rowItem.isEnabled) root.activate(rowItem.index); }

                        Rectangle {
                            anchors.fill: parent
                            radius: 6
                            color: rowItem.isActive ? root.host.accent : "transparent"
                            border { width: rowItem.isActive && root.activeFocus ? 1.5 : 0; color: "#ffffff" }
                        }

                        Text {
                            visible: rowItem.isChecked
                            x: 10; width: 16
                            anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: Text.AlignHCenter
                            color: rowItem.fgCol
                            text: rowItem.isRadio ? I18n.tr("●") : "✓"
                            font { pixelSize: rowItem.isRadio ? 9 : 12; weight: Font.Medium }
                        }

                        Image {
                            visible: !rowItem.isSep && !rowItem.isChecked && !!rowItem.modelData && !!rowItem.modelData.icon && rowItem.modelData.icon.length > 0
                            x: 10; width: 16; height: 16
                            anchors.verticalCenter: parent.verticalCenter
                            source: visible ? Icons.resolve(rowItem.modelData.icon, 16) : ""
                            sourceSize: Qt.size(16, 16)
                            fillMode: Image.PreserveAspectFit
                            opacity: rowItem.isEnabled ? 1 : 0.4
                        }

                        Text {
                            x: root.hasLead ? 32 : 12
                            width: Math.max(0, parent.width - x - (chev.visible ? chev.width + 14 : 10))
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            font.pixelSize: 13
                            text: !rowItem.isSep && rowItem.modelData ? root.clean(rowItem.modelData.text) : ""
                            color: rowItem.fgCol
                        }

                        Text {
                            id: chev
                            visible: !rowItem.isSep && !!rowItem.modelData && rowItem.modelData.hasChildren
                            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            text: "›"
                            font.pixelSize: 14
                            color: rowItem.isActive
                                ? "#ffffff"
                                : (rowItem.isEnabled
                                    ? (root.host.panelDarkMode ? Qt.rgba(1, 1, 1, 0.65) : Qt.rgba(0, 0, 0, 0.6))
                                    : (root.host.panelDarkMode ? Qt.rgba(1, 1, 1, 0.3) : Qt.rgba(0, 0, 0, 0.3)))
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: rowItem.isEnabled
                            onEntered: root.sel = rowItem.index
                            onClicked: root.activate(rowItem.index)
                        }
                    }
                }
            }
        }
    }
}
