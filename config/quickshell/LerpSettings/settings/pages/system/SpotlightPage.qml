import QtQuick
import Quickshell.Io
import UI
import "../.."
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Spotlight")
    description: I18n.tr("What Spotlight searches and shows.")
    helpLabel: I18n.tr("Spotlight Help")
    footerRight: [
        Button {
            text: I18n.tr("Search Privacy\u2026")
            onClicked: privacySheet.open()
        }
    ]

    readonly property var bar: page.ctx ? page.ctx.bar : null
    readonly property bool spotOn: page.bar ? page.bar.spotlightEnabled !== false : true
    readonly property bool clipOn: page.bar ? page.bar.clipHistory !== false : true

    property bool clearApps: true
    property bool clearEmoji: false
    property string historyStatus: ""
    property string clipStatus: ""

    function clearSelectedHistory() {
        if (!page.ctx) return;
        if (page.clearApps) page.ctx.setState("appUsage", ({}));
        if (page.clearEmoji) page.ctx.setSpotlight("emojiRecent", []);
        page.historyStatus = (page.clearApps || page.clearEmoji)
            ? I18n.tr("Spotlight history cleared.") : "";
    }

    function clearClipboard() {
        if (clipClearProc.running) return;
        page.clipStatus = "";
        clipClearProc.running = true;
    }

    Process {
        id: clipClearProc
        command: ["sh", "-c",
            "d=\"${XDG_CACHE_HOME:-$HOME/.cache}/lerp/bar\"; "
            + "rm -rf \"$d/clip\" \"$d/clip-times\"; "
            + "if command -v cliphist >/dev/null 2>&1; then cliphist wipe; else echo missing; fi"]
        stdout: StdioCollector { id: clipClearOut }
        onExited: (code) => {
            if (code !== 0) page.clipStatus = I18n.tr("Could not clear clipboard history.");
            else if (clipClearOut.text.indexOf("missing") >= 0) page.clipStatus = I18n.tr("cliphist is not installed; local cache cleared.");
            else page.clipStatus = I18n.tr("Clipboard history cleared.");
        }
    }

    Card {
        PaneHeaderRow {
            wg: "search"
            title: I18n.tr("Spotlight")
            description: I18n.tr("Spotlight helps you quickly find apps, files, calculations, open windows and actions on your computer.")
            Toggle {
                large: true
                enabled: !(page.ctx && page.ctx.isLocked && page.ctx.isLocked("spotlight", "spotlightEnabled"))
                opacity: enabled ? 1 : 0.55
                checked: page.spotOn
                onToggled: v => { if (page.ctx) page.ctx.setSpotlight("spotlightEnabled", v); }
            }
        }
    }

    Card {
        Field {
            title: I18n.tr("Show Spotlight in Menu Bar")
            subtitle: I18n.tr("Display the search icon in the menu bar for quick access.")
            opacity: page.spotOn ? 1 : 0.45
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "showSearch"))
            Toggle {
                enabled: page.spotOn
                checked: page.bar ? page.bar.showSearch !== false : true
                onToggled: v => { if (page.ctx) page.ctx.setBar("showSearch", v); }
            }
        }
        Field {
            title: I18n.tr("Spotlight Search History")
            subtitle: page.historyStatus !== ""
                      ? page.historyStatus
                      : I18n.tr("Clear learned app suggestions and recent emoji from Spotlight.")
            Button {
                text: I18n.tr("Delete Search History\u2026")
                onClicked: clearHistorySheet.open()
            }
        }
    }

    Card {
        opacity: page.spotOn ? 1 : 0.55

        Field {
            title: I18n.tr("Results from System")
            subtitle: I18n.tr("Allows items and their content to appear in Spotlight.")
        }
        Field {
            title: I18n.tr("Apps")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("spotlight", "spotlightApps"))
            Toggle {
                enabled: page.spotOn
                checked: page.bar ? page.bar.spotlightApps !== false : true
                onToggled: v => { if (page.ctx) page.ctx.setSpotlight("spotlightApps", v); }
            }
        }
        Field {
            title: I18n.tr("Files & Folders")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("spotlight", "spotlightFiles"))
            Row {
                spacing: 8
                InfoButton {
                    anchors.verticalCenter: parent.verticalCenter
                    label: I18n.tr("About Files & Folders search")
                    onClicked: filesInfoSheet.open()
                }
                Toggle {
                    anchors.verticalCenter: parent.verticalCenter
                    enabled: page.spotOn
                    checked: page.bar ? page.bar.spotlightFiles !== false : true
                    onToggled: v => { if (page.ctx) page.ctx.setSpotlight("spotlightFiles", v); }
                }
            }
        }
        Field {
            title: I18n.tr("Calculator & Conversions")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("spotlight", "spotlightCalc"))
            Toggle {
                enabled: page.spotOn
                checked: page.bar ? page.bar.spotlightCalc !== false : true
                onToggled: v => { if (page.ctx) page.ctx.setSpotlight("spotlightCalc", v); }
            }
        }
        Field {
            title: I18n.tr("Actions")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("spotlight", "spotlightActions"))
            Toggle {
                enabled: page.spotOn
                checked: page.bar ? page.bar.spotlightActions !== false : true
                onToggled: v => { if (page.ctx) page.ctx.setSpotlight("spotlightActions", v); }
            }
        }
        Field {
            title: I18n.tr("Open Windows")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("spotlight", "spotlightWindows"))
            Toggle {
                enabled: page.spotOn
                checked: page.bar ? page.bar.spotlightWindows !== false : true
                onToggled: v => { if (page.ctx) page.ctx.setSpotlight("spotlightWindows", v); }
            }
        }
        Field {
            title: I18n.tr("Web Search")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("spotlight", "spotlightWeb"))
            Toggle {
                enabled: page.spotOn
                checked: page.bar ? page.bar.spotlightWeb !== false : true
                onToggled: v => { if (page.ctx) page.ctx.setSpotlight("spotlightWeb", v); }
            }
        }
    }

    Card {
        Field {
            title: I18n.tr("Results from Clipboard")
            subtitle: I18n.tr("Allow Spotlight to search and display items you've copied to your clipboard. Personal and sensitive information may appear in search results.")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("spotlight", "clipHistory"))
            Toggle {
                checked: page.clipOn
                onToggled: v => { if (page.ctx) page.ctx.setSpotlight("clipHistory", v); }
            }
        }
        Field {
            title: I18n.tr("Auto-paste selected item")
            subtitle: I18n.tr("Paste into the active window when choosing an item from clipboard history.")
            opacity: page.clipOn ? 1 : 0.45
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("spotlight", "clipAutoPaste"))
            Toggle {
                enabled: page.clipOn
                checked: page.bar ? page.bar.clipAutoPaste !== false : true
                onToggled: v => { if (page.ctx) page.ctx.setSpotlight("clipAutoPaste", v); }
            }
        }
        Field {
            title: page.clipStatus !== "" ? page.clipStatus : I18n.tr("Clipboard history is available in Spotlight")
            subtitle: page.clipOn ? I18n.tr("Backed by cliphist and wl-clipboard.") : I18n.tr("Turn on Results from Clipboard to record copied items.")
            Button {
                enabled: page.clipOn && !clipClearProc.running
                text: I18n.tr("Clear Clipboard History")
                onClicked: page.clearClipboard()
            }
        }
    }

    Sheet {
        id: clearHistorySheet
        title: I18n.tr("Delete Search History")
        primaryText: I18n.tr("Delete")
        primaryVariant: "destructive"
        primaryEnabled: page.clearApps || page.clearEmoji
        secondaryText: I18n.tr("Cancel")
        onAccepted: page.clearSelectedHistory()

        Card {
            Field {
                title: I18n.tr("App suggestions & launch history")
                subtitle: I18n.tr("Resets how often apps have been opened from Spotlight.")
                Checkbox {
                    checked: page.clearApps
                    onToggled: v => { page.clearApps = v; }
                }
            }
            Field {
                title: I18n.tr("Recent emoji")
                subtitle: I18n.tr("Clears the recently used list in Spotlight's Emoji tab.")
                Checkbox {
                    checked: page.clearEmoji
                    onToggled: v => { page.clearEmoji = v; }
                }
            }
        }
    }

    Sheet {
        id: filesInfoSheet
        title: I18n.tr("Files & Folders")
        primaryText: I18n.tr("Done")

        Card {
            Field {
                title: I18n.tr("Searching your home folder")
                subtitle: I18n.tr("Type “file ” (or click the Files button in Spotlight) to see recent files or search your home directory using fd or find.")
            }
        }
    }

    Sheet {
        id: privacySheet
        title: I18n.tr("Search Privacy")
        primaryText: I18n.tr("Done")

        Card {
            Field {
                title: I18n.tr("Local-first search")
                subtitle: I18n.tr("Apps, files, calculations, open windows, actions and clipboard history are searched entirely on this computer. Queries are only sent to a web search engine if you explicitly choose a Web Search result.")
            }
        }

        Section {
            title: I18n.tr("Excluded from file search")
            footer: I18n.tr("These folders are skipped automatically when Spotlight searches your home directory.")

            Field { title: "~/.cache" }
            Field { title: ".git" }
            Field { title: "node_modules" }
            Field { title: "~/.local/share/Trash" }
        }
    }
}
