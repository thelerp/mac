import QtQuick
import UI
import LerpCore.I18n

Sheet {
    id: sheet

    required property var backend

    function openEditor() {
        sheet.backend.actionError = "";
        sheet.backend.syncModifierIndices();
        sheet.open();
    }

    title: I18n.tr("Modifier Keys")
    primaryText: I18n.tr("Done")
    secondaryText: I18n.tr("Cancel")
    leftText: I18n.tr("Restore Defaults")
    sheetWidth: 480
    onLeftClicked: sheet.backend.resetModifierDefaults()
    onAccepted: sheet.backend.applyModifiers()

    ModifierKeysForm {
        backend: sheet.backend
    }

    Label {
        text: I18n.tr("Applies XKB options live to Hyprland. Persist custom options in ~/.config/hypr/conf.d/99-local.lua.")
        secondary: true
        wrapMode: Text.WordWrap
    }
}
