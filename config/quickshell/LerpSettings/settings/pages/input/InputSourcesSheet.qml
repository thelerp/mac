import QtQuick
import UI
import LerpCore.I18n

Sheet {
    id: sheet

    required property var backend

    property var editLayouts: []
    property int addLayoutIdx: 0

    function openEditor() {
        sheet.backend.actionError = "";
        var parts = String(sheet.backend.kbLayoutRaw || "us").split(",").map(function (s) { return s.trim(); }).filter(Boolean);
        sheet.editLayouts = parts.length > 0 ? parts : ["us"];
        sheet.addLayoutIdx = 0;
        sheet.backend.loadLayoutsIfNeeded();
        sheet.open();
    }

    function addSelectedLayout() {
        if (sheet.backend.availableLayouts.length === 0) return;
        var item = sheet.backend.availableLayouts[sheet.addLayoutIdx];
        if (!item || !item.code) return;
        if (sheet.editLayouts.indexOf(item.code) >= 0) return;
        var next = sheet.editLayouts.slice();
        next.push(item.code);
        sheet.editLayouts = next;
    }

    function removeEditLayout(code) {
        if (sheet.editLayouts.length <= 1) return;
        sheet.editLayouts = sheet.editLayouts.filter(function (c) { return c !== code; });
    }

    title: I18n.tr("Input Sources")
    primaryText: I18n.tr("Done")
    secondaryText: I18n.tr("Cancel")
    sheetWidth: 500
    onAccepted: sheet.backend.applyInputSources(sheet.editLayouts)

    Section {
        title: I18n.tr("Active Input Sources")
        Repeater {
            model: sheet.editLayouts
            delegate: Field {
                required property string modelData
                title: sheet.backend.friendlyLayout(modelData)
                subtitle: modelData
                Button {
                    text: I18n.tr("Remove")
                    enabled: sheet.editLayouts.length > 1
                    onClicked: sheet.removeEditLayout(modelData)
                }
            }
        }
    }

    Section {
        title: I18n.tr("Add Input Source")
        footer: I18n.tr("Changes apply live to Hyprland. Edit ~/.config/hypr/conf.d/99-local.lua to persist layouts across sessions.")
        Field {
            title: I18n.tr("Keyboard layout")
            Row {
                spacing: 8
                SPopUp {
                    model: sheet.backend.availableLayoutLabels
                    current: sheet.addLayoutIdx
                    onActivated: i => sheet.addLayoutIdx = i
                }
                Button {
                    text: I18n.tr("Add")
                    onClicked: sheet.addSelectedLayout()
                }
            }
        }
    }
}
