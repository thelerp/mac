import QtQuick
import UI
import Quickshell
import "../.."
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Transfer or Reset")
    description: I18n.tr("Restore desktop settings to their defaults or inspect configuration files.")
    helpUrl: "https://wiki.archlinux.org/title/XDG_Base_Directory"

    property bool resetDone: false

    Card {
        PaneHeaderRow {
            wg: "reset"
            c1: Theme.colors.ctrlSel
            c2: Theme.colors.surfaceHigh
            title: I18n.tr("Reset Settings")
            description: I18n.tr("Restore appearance, Dock, Menu Bar, widgets, lock screen and input settings to their defaults. Pinned apps and your widget layout are kept.")
            Button {
                variant: "destructive"
                text: I18n.tr("Reset\u2026")
                onClicked: confirmSheet.open()
            }
        }
        Field {
            visible: page.resetDone
            title: I18n.tr("Defaults restored")
            subtitle: I18n.tr("All desktop settings have been returned to their default values.")
            Tag {
                text: I18n.tr("Done")
                variant: "success"
            }
        }
    }

    Section {
        title: I18n.tr("Configuration")
        Field {
            title: I18n.tr("Configuration Folder")
            subtitle: page.ctx ? page.ctx.configDir : ""
            Button {
                text: I18n.tr("Open")
                onClicked: if (page.ctx) Quickshell.execDetached(["xdg-open", page.ctx.configDir])
            }
        }
        Field {
            title: I18n.tr("Configuration Health")
            subtitle: I18n.tr("Validation, quarantine and migration notes from the settings store")
            chevron: true
            onClicked: if (page.ctx) page.ctx.push("diagnostics")
        }
    }

    Sheet {
        id: confirmSheet
        title: I18n.tr("Reset Settings?")
        primaryText: I18n.tr("Reset")
        primaryVariant: "destructive"
        secondaryText: I18n.tr("Cancel")
        onAccepted: {
            if (page.ctx) {
                page.ctx.resetAll();
                page.resetDone = true;
            }
        }

        Card {
            Field {
                title: I18n.tr("What will be reset")
                subtitle: I18n.tr("Appearance, glass material, Menu Bar, Dock preferences, widgets options, tokens, plugins and window titlebars return to defaults.")
            }
            Field {
                title: I18n.tr("What is kept")
                subtitle: I18n.tr("Pinned Dock applications, your desktop widget layout, wallpapers and custom overrides in 99-local.lua are preserved.")
            }
        }
    }
}
