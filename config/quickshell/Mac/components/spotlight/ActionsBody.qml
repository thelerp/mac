import QtQuick
import UI
import LerpCore
import ".."

ModeBody {
    id: actionsBody

    required property var host
    required property var panel
    required property var barPal
    required property string actionsTab

    signal tabSelected(string tabId)

    modeId: "actions"
    currentMode: panel.spMode
    reduceMotion: host.reduceMotion

    readonly property var allItems: active ? panel.spResults : []
    readonly property var filteredItems: actionsTab === "all"
        ? allItems
        : allItems.filter(r => r && (r.confirm === true || r.glyph === "lock" || r.glyph === "moon"))
    readonly property int rowH: 52
    readonly property real preferredHeight: Math.max(240, Math.min(500, 54 + 44 + 30 + filteredItems.length * rowH + 14))

    function scrollToSelected() {
        if (filteredItems.length > 0)
            actionsListView.positionViewAtIndex(Math.min(panel.spSel, filteredItems.length - 1), ListView.Contain);
    }

    function badgeColor(glyph) {
        return ({
            lock: "#5856D6", moon: "#5E5CE6", gear: "#636366",
            logout: "#FF9F0A", restart: "#30B0C7", power: "#FF453A"
        })[glyph] || host.accent;
    }

    function rowCategory(item) {
        if (!item) return I18n.tr("Action");
        if (item.glyph === "gear") return I18n.tr("System Settings");
        if (item.confirm === true || item.glyph === "lock" || item.glyph === "moon") return I18n.tr("Session");
        return item.sub || I18n.tr("System");
    }

    Row {
        id: actionTabs
        x: 16; y: 10
        width: parent.width - 32
        height: 28
        spacing: 8
        Repeater {
            model: [
                { id: "all", label: I18n.tr("Suggestions") },
                { id: "system", label: I18n.tr("System") }
            ]
            delegate: FilterPill {
                required property var modelData
                label: modelData.label
                active: actionsBody.actionsTab === modelData.id
                darkMode: host.panelDarkMode
                reduceMotion: host.reduceMotion
                fgColor: barPal.fg
                fontFamily: host.fontForWeight(active ? Font.Medium : Font.Normal, barPal.fam)
                width: Math.floor((actionTabs.width - 8) / 2)
                height: 28
                onTriggered: actionsBody.tabSelected(modelData.id)
            }
        }
    }

    SectionHeader {
        y: 46
        title: panel.spQuery.trim() !== "" ? I18n.tr("Results")
            : (actionsBody.actionsTab === "system" ? I18n.tr("System") : I18n.tr("Suggestions"))
        fgColor: barPal.fg
        sepColor: barPal.sep
        fontFamily: host.fontForWeight(Font.DemiBold, barPal.fam)
    }

    ListView {
        id: actionsListView
        x: 10; y: 78
        width: parent.width - 20
        height: Math.max(0, parent.height - 86)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: actionsBody.filteredItems
        delegate: Item {
            id: ar
            required property var modelData
            required property int index
            readonly property bool sel: index === Math.min(panel.spSel, actionsBody.filteredItems.length - 1)
            readonly property bool armedNow: modelData && modelData.confirm === true && panel.armed === modelData.title
            width: ListView.view.width
            height: actionsBody.rowH

            Rectangle {
                anchors.fill: parent
                anchors.topMargin: 2; anchors.bottomMargin: 2
                radius: 12
                color: ar.armedNow ? "#FF453A" : host.accent
                opacity: ar.sel ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: host.reduceMotion ? 0 : Theme.fast } }
                Behavior on color { ColorAnimation { duration: host.reduceMotion ? 0 : Theme.fast } }
            }
            Rectangle {
                x: 12; anchors.verticalCenter: parent.verticalCenter
                width: 32; height: 32; radius: 8
                color: ar.sel ? Qt.rgba(1, 1, 1, 0.22) : actionsBody.badgeColor(ar.modelData ? ar.modelData.glyph : "")
                BarGlyph {
                    anchors.centerIn: parent
                    width: 18; height: 18
                    kind: (ar.modelData && ar.modelData.glyph) ? ar.modelData.glyph : "layers"
                    color: "white"
                }
            }
            Text {
                x: 56; y: 8
                width: parent.width - 56 - actionKeyChip.width - 24
                elide: Text.ElideRight
                text: ar.armedNow ? I18n.tr("Press Return again to confirm") : (ar.modelData ? ar.modelData.title : "")
                color: ar.sel ? "white" : barPal.fg
                font.family: host.fontForWeight(Font.Medium, barPal.fam); font.pixelSize: 14; font.weight: Font.Medium
            }
            Text {
                x: 56; y: 28
                width: parent.width - 56 - actionKeyChip.width - 24
                elide: Text.ElideRight
                text: actionsBody.rowCategory(ar.modelData)
                color: ar.sel ? Qt.rgba(1, 1, 1, 0.78) : barPal.fg3
                font.family: host.fontForWeight(Font.Normal, barPal.fam); font.pixelSize: 12
            }
            KeyHintChip {
                id: actionKeyChip
                anchors.right: parent.right; anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                inverted: ar.sel
                darkMode: host.panelDarkMode
                fgColor: barPal.fg2
                fontFamily: host.fontForWeight(Font.Normal, barPal.fam)
                label: ar.armedNow ? I18n.tr("Confirm \u21B5")
                    : (ar.modelData && ar.modelData.confirm === true ? I18n.tr("Confirm") : I18n.tr("\u21B5 Run"))
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onEntered: { if (panel.spSel !== ar.index) { panel.spHover = true; panel.spSel = ar.index; } }
                onClicked: {
                    if (!ar.modelData) return;
                    if (ar.modelData.confirm === true && panel.armed !== ar.modelData.title) { panel.armed = ar.modelData.title; return; }
                    panel.pop = "";
                    if (ar.modelData.run) ar.modelData.run();
                }
            }
        }
    }

    Text {
        visible: actionsBody.filteredItems.length === 0
        anchors.centerIn: actionsListView
        text: I18n.tr("No Results")
        color: barPal.fg2
        font.family: host.fontForWeight(Font.Normal, barPal.fam); font.pixelSize: 14
    }
}
