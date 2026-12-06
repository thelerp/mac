import QtQuick
import UI
import "../.."
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Plugins")
    description: I18n.tr("Installed plugins, capabilities, settings and themes.")
    helpLabel: I18n.tr("Plugins Help")
    onHelpClicked: pluginsHelpSheet.open()

    readonly property var pluginHost: page.ctx && page.ctx.sourceBar ? page.ctx.sourceBar : null
    readonly property bool pluginsAvailable: page.pluginHost ? page.pluginHost.pluginsAvailable === true : false

    IpcWaiter {
        id: pluginWaiter
        process: page.pluginHost ? page.pluginHost.pluginQuery : null
        hasData: page.pluginsAvailable
        failOnEmptyExit: true
    }

    function refreshPlugins() {
        if (!page.pluginHost) return;
        pluginWaiter.start();
        page.pluginHost.refreshPlugins();
    }

    Component.onCompleted: page.refreshPlugins()

    Card {
        PaneHeaderRow {
            kind: "apps"
            c1: Theme.colors.ctrlSel
            c2: Theme.colors.surfaceHigh
            title: I18n.tr("Plugins")
            description: I18n.tr("Plugins extend the menu bar, Dock, widgets and UI tokens inside the shell process. Built-ins live in plugins/builtin/ and user plugins in ~/.config/lerp/plugins/. Only enable plugins whose code you trust.")
            Button {
                text: I18n.tr("Reload")
                enabled: !pluginWaiter.pending
                onClicked: page.refreshPlugins()
            }
        }
    }

    Card {
        visible: pluginWaiter.pending && !page.pluginsAvailable
        StatusRow {
            width: parent.width
            busy: true
            title: I18n.tr("Reading plugins…")
            subtitle: I18n.tr("Waiting for the shell's plugin list.")
        }
    }
    Card {
        visible: pluginWaiter.failed
        StatusRow {
            width: parent.width
            variant: "warning"
            title: I18n.tr("Plugin list unavailable")
            subtitle: I18n.tr("The shell did not answer its plugin query. Enable state and themes are unknown; installed user plugins can still be managed below.")
            Button { text: I18n.tr("Retry"); onClicked: page.refreshPlugins() }
        }
    }

    PluginList {
        width: parent.width
        host: page.ctx
    }

    Sheet {
        id: pluginsHelpSheet
        title: I18n.tr("About Plugins")
        primaryText: I18n.tr("Done")
        sheetWidth: 480

        Card {
            Field {
                title: I18n.tr("Installing user plugins")
                subtitle: I18n.tr("Install from a terminal with: lerp-plugin add <git-url>. Built-in plugins are bundled with the desktop and cannot be removed.")
            }
            Field {
                title: I18n.tr("Capabilities & trust")
                subtitle: I18n.tr("Plugins run inside the shell process and are not sandboxed. Review each plugin's declared capabilities and source code before enabling it.")
            }
        }
    }
}
