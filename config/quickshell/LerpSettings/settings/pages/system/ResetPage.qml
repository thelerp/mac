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

    readonly property var modifiedSummary: {
        var s = page.ctx ? page.ctx.settings : null;
        if (!s || typeof s.modifiedSummary !== "function")
            return ({});
        void s.generation;
        return s.modifiedSummary();
    }
    readonly property int modifiedSectionCount: Object.keys(page.modifiedSummary || {}).length
    readonly property int modifiedKeyCount: {
        var summary = page.modifiedSummary || {};
        var total = 0;
        var sections = Object.keys(summary);
        for (var i = 0; i < sections.length; ++i) {
            var list = summary[sections[i]];
            if (list && list.length)
                total += list.length;
        }
        return total;
    }

    readonly property var resettableSections: [
        { id: "appearance", label: I18n.tr("Appearance") },
        { id: "glass", label: I18n.tr("Glass Material") },
        { id: "bar", label: I18n.tr("Menu Bar") },
        { id: "dock", label: I18n.tr("Dock") },
        { id: "widgets", label: I18n.tr("Widgets") },
        { id: "input", label: I18n.tr("Input") },
        { id: "power", label: I18n.tr("Power & Lock Screen") },
        { id: "notifications", label: I18n.tr("Notifications") },
        { id: "spotlight", label: I18n.tr("Spotlight") },
        { id: "system", label: I18n.tr("System") },
        { id: "tokens", label: I18n.tr("Design Tokens") },
        { id: "plugins", label: I18n.tr("Plugins") },
        { id: "titlebars", label: I18n.tr("Window Titlebars") }
    ]

    function resetSection(sectionId) {
        if (!sectionId)
            return;
        var store = page.ctx ? page.ctx.settings : null;
        if (!store)
            return;
        var layout = sectionId === "widgets" && store.widgets && Array.isArray(store.widgets.widgets)
            ? store.widgets.widgets : null;
        store.reset(sectionId);
        if (layout !== null)
            store.patch("widgets", { widgets: layout });
    }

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
            title: I18n.tr("Customized Settings")
            subtitle: page.modifiedKeyCount === 0
                      ? I18n.tr("All sections currently match their defaults.")
                      : (page.modifiedKeyCount === 1
                         ? I18n.tr("1 setting customized across 1 section.")
                         : page.modifiedKeyCount + I18n.tr(" settings customized across ")
                           + page.modifiedSectionCount
                           + (page.modifiedSectionCount === 1 ? I18n.tr(" section.") : I18n.tr(" sections.")))
            Tag {
                text: page.modifiedKeyCount === 0 ? I18n.tr("Defaults") : String(page.modifiedKeyCount)
                variant: page.modifiedKeyCount === 0 ? "success" : "accent"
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
        title: I18n.tr("Settings by Section")

        Repeater {
            model: page.resettableSections
            delegate: Field {
                required property var modelData
                readonly property int modifiedCount: {
                    var s = page.ctx ? page.ctx.settings : null;
                    if (!s || typeof s.modifiedKeys !== "function")
                        return 0;
                    void s.generation;
                    var keys = s.modifiedKeys(modelData.id);
                    return keys && keys.length ? keys.length : 0;
                }

                title: modelData.label
                subtitle: modifiedCount === 0
                          ? I18n.tr("Using defaults")
                          : (modifiedCount === 1
                             ? I18n.tr("1 modified setting")
                             : modifiedCount + I18n.tr(" modified settings"))

                Row {
                    spacing: 8
                    Tag {
                        anchors.verticalCenter: parent.verticalCenter
                        text: modifiedCount === 0 ? I18n.tr("Default") : String(modifiedCount)
                        variant: modifiedCount === 0 ? "neutral" : "accent"
                    }
                    Button {
                        visible: modifiedCount > 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.tr("Reset")
                        onClicked: page.resetSection(modelData.id)
                    }
                }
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
