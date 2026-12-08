import QtQuick
import Quickshell
import Quickshell.Io
import UI
import "PluginCli.js" as PluginCli
import LerpCore.I18n

// Manages user plugins via bounded lerp-plugin CLI calls and verifies shell registry reload.
Column {
    id: manager
    property var host: null
    property var plugins: []
    property bool listing: false
    property bool busy: false
    property bool reloading: false
    property bool awaitingVerify: false
    property string status: ""
    property string error: ""
    property string confirmId: ""
    property string lastOutput: ""
    property string lastError: ""
    property string actionKind: ""
    property string actionId: ""
    property int verifyTries: 0
    property var shellRows: []
    property bool shellRowsValid: false

    readonly property string tool: PluginCli.toolPath(
        host && host.settings ? host.settings.configHome : "",
        ({
            HOME: Quickshell.env("HOME") || "",
            XDG_CONFIG_HOME: Quickshell.env("XDG_CONFIG_HOME") || "",
            XDG_BIN_HOME: Quickshell.env("XDG_BIN_HOME") || "",
            LERP_CORE_DIR: Quickshell.env("LERP_CORE_DIR") || ""
        }))
    readonly property bool working: listing || busy || reloading
    readonly property var listCommand: PluginCli.listCommand(manager.tool)

    width: parent ? parent.width : 0
    spacing: 10

    function rowById(id) { return manager.plugins.find(r => r.id === id) || null; }
    function canRemove(id) { return PluginCli.canRemove(manager.rowById(id), manager.working); }
    function canUpdate(id) { return PluginCli.canUpdate(manager.rowById(id), manager.working); }
    function shellRow(id) { return manager.shellRows.find(r => r.id === id) || null; }

    // Confirm shell registry matches on-disk list after async reload.
    function registrySettled() {
        var live = manager.shellRow(manager.actionId);
        if (manager.actionKind === "remove") return live === null;
        var disk = manager.rowById(manager.actionId);
        return disk !== null && live !== null
            && live.version === disk.version && live.error === disk.error;
    }
    function beginVerify() {
        manager.verifyTries = 0;
        manager.shellRows = [];
        manager.shellRowsValid = false;
        manager.reloading = true;
        verifyDelay.interval = 250;
        verifyDelay.restart();
    }
    function verifyFailed(message) {
        manager.reloading = false;
        manager.error = message;
    }

    function refresh(keepMessage) {
        if (manager.working) return;
        manager.listing = true;
        manager.lastError = "";
        if (keepMessage !== true) {
            manager.status = "";
            manager.error = "";
            manager.confirmId = "";
        }
        listProc.running = true;
    }
    function parseRows(text) {
        var parsed = PluginCli.parseList(text);
        manager.plugins = parsed.rows;
        manager.listing = false;
        if (!parsed.ok) {
            manager.error = I18n.tr("Could not read the plugin list from lerp-plugin.");
        }
    }
    function runAction(args, message, kind, id) {
        if (manager.working) return;
        manager.busy = true;
        manager.confirmId = "";
        manager.status = message;
        manager.error = "";
        manager.lastOutput = "";
        manager.lastError = "";
        manager.actionKind = kind;
        manager.actionId = id;
        actionProc.command = PluginCli.command(manager.tool, args);
        actionProc.running = true;
    }
    function askRemove(id) {
        if (!manager.canRemove(id)) return;
        manager.confirmId = id;
        manager.status = "";
        manager.error = "";
    }
    function cancelRemove() { manager.confirmId = ""; }
    function confirmRemove() {
        var id = manager.confirmId;
        manager.confirmId = "";
        if (!manager.canRemove(id)) return;
        manager.runAction(PluginCli.removeArgs(id), I18n.tr("Removing…"), "remove", id);
    }
    function update(id) {
        if (!manager.canUpdate(id)) return;
        manager.runAction(PluginCli.updateArgs(id), I18n.tr("Updating…"), "update", id);
    }

    Component.onCompleted: manager.refresh(false)

    Process {
        id: listProc
        running: false
        command: manager.listCommand
        stdout: StdioCollector {
            onStreamFinished: manager.parseRows(text)
        }
        stderr: StdioCollector {
            onStreamFinished: manager.lastError = String(text || "").trim()
        }
        onExited: (code, status) => {
            manager.listing = false;
            if (code !== 0 && manager.error === "") {
                manager.error = manager.lastError
                    || I18n.tr("lerp-plugin could not list user plugins.");
            }
            if (manager.awaitingVerify) {
                manager.awaitingVerify = false;
                if (code === 0 && manager.error === "") manager.beginVerify();
                else manager.reloading = false;
            }
        }
    }

    Process {
        id: actionProc
        running: false
        command: []
        stdout: StdioCollector {
            onStreamFinished: manager.lastOutput = String(text || "").trim()
        }
        stderr: StdioCollector {
            onStreamFinished: manager.lastError = String(text || "").trim()
        }
        onExited: (code, status) => {
            manager.busy = false;
            if (code === 0) {
                manager.status = manager.lastOutput || I18n.tr("Plugin list updated.");
                manager.error = "";
                manager.reloading = true;
                reloadProc.running = true;
            } else {
                manager.status = "";
                manager.error = manager.lastError
                    || manager.lastOutput
                    || I18n.tr("The plugin action failed.");
                manager.refresh(true);
            }
        }
    }

    // Plugins.reload() triggers an async rescan; exit 0 only means IPC was accepted.
    Process {
        id: reloadProc
        running: false
        command: ["timeout", "3", "qs", "-c", "Lerp", "ipc", "call", "plugins", "reload"]
        stderr: StdioCollector {
            onStreamFinished: manager.lastError = String(text || "").trim()
        }
        onExited: (code, status) => {
            if (code !== 0) {
                manager.reloading = false;
                manager.error = manager.lastError
                    || I18n.tr("The plugin list changed, but the desktop shell did not accept the reload.");
                manager.refresh(true);
                return;
            }
            manager.awaitingVerify = true;
            manager.listing = true;
            listProc.running = true;
        }
    }

    Timer {
        id: verifyDelay
        interval: 250
        repeat: false
        onTriggered: {
            manager.shellRowsValid = false;
            manager.shellRows = [];
            manager.lastError = "";
            verifyProc.running = true;
        }
    }

    // Bounded verification loop until the shell registry reflects the change.
    Process {
        id: verifyProc
        running: false
        command: ["timeout", "3", "qs", "-c", "Lerp", "ipc", "call", "plugins", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                var parsed = PluginCli.parseList(text);
                manager.shellRowsValid = parsed.ok;
                manager.shellRows = parsed.ok ? parsed.rows : [];
            }
        }
        stderr: StdioCollector {
            onStreamFinished: manager.lastError = String(text || "").trim()
        }
        onExited: (code, status) => {
            if (code !== 0) {
                manager.verifyFailed(manager.lastError
                    || I18n.tr("The plugin list changed, but the desktop shell did not answer the registry query."));
                return;
            }
            if (!manager.shellRowsValid) {
                manager.verifyFailed(I18n.tr("The desktop shell returned an unreadable plugin registry."));
                return;
            }
            if (manager.registrySettled()) {
                manager.reloading = false;
                manager.status = manager.lastOutput || I18n.tr("Plugin list updated.");
                if (manager.host && manager.host.sourceBar && typeof manager.host.sourceBar.refreshPlugins === "function")
                    manager.host.sourceBar.refreshPlugins();
                return;
            }
            if (++manager.verifyTries >= 3) {
                manager.verifyFailed(I18n.tr("The shell still reports an old plugin registry. Restart the desktop shell to finish the reload."));
                return;
            }
            manager.shellRowsValid = false;
            manager.shellRows = [];
            verifyDelay.interval = Math.min(1000, verifyDelay.interval * 2);
            verifyDelay.restart();
        }
    }

    Section {
        title: I18n.tr("Installed User Plugins")
        footer: I18n.tr("Remove and update run lerp-plugin and never touch built-in or required plugins. " +
                        "Install a new plugin from a terminal with lerp-plugin add GIT-URL.")
        headerAccessory: Row {
            spacing: 8
            Spinner {
                anchors.verticalCenter: parent.verticalCenter
                visible: manager.working
                running: manager.working
            }
            Button {
                text: I18n.tr("Refresh")
                enabled: !manager.working
                onClicked: manager.refresh(false)
            }
        }

        Repeater {
            model: manager.plugins
            delegate: Column {
                id: pluginRow
                required property var modelData
                width: parent ? parent.width : 0
                spacing: 0

                Field {
                    title: (pluginRow.modelData.name || pluginRow.modelData.id)
                           + (pluginRow.modelData.version !== "" ? " · v" + pluginRow.modelData.version : "")
                    subtitle: pluginRow.modelData.id
                              + (pluginRow.modelData.enabled ? " · enabled" : " · disabled")
                              + (pluginRow.modelData.git ? " · git" : " · not a git checkout")
                              + (pluginRow.modelData.error !== "" ? " · " + pluginRow.modelData.error : "")
                    Row {
                        spacing: 8
                        Button {
                            text: I18n.tr("Update")
                            description: I18n.tr("Update this git-managed plugin")
                            enabled: manager.canUpdate(pluginRow.modelData.id)
                            visible: pluginRow.modelData.git
                            onClicked: manager.update(pluginRow.modelData.id)
                        }
                        Button {
                            text: I18n.tr("Remove")
                            description: I18n.tr("Remove this user plugin")
                            variant: "destructive"
                            enabled: manager.canRemove(pluginRow.modelData.id)
                            onClicked: manager.askRemove(pluginRow.modelData.id)
                        }
                    }
                }

                Field {
                    visible: manager.confirmId === pluginRow.modelData.id
                    title: I18n.tr("Remove") + " “"
                           + (pluginRow.modelData.name || pluginRow.modelData.id) + "”?"
                    subtitle: I18n.tr("This deletes the plugin from the user plugin folder and disables it. " +
                                      "Built-in plugins are never removed.")
                    Row {
                        spacing: 8
                        Button {
                            text: I18n.tr("Cancel")
                            onClicked: manager.cancelRemove()
                        }
                        Button {
                            text: I18n.tr("Remove plugin")
                            variant: "destructive"
                            enabled: manager.canRemove(pluginRow.modelData.id)
                            onClicked: manager.confirmRemove()
                        }
                    }
                }
            }
        }

        Field {
            visible: manager.plugins.length === 0 && !manager.working && manager.error === ""
            title: I18n.tr("No user plugins installed")
            subtitle: I18n.tr("Built-in plugins are managed by the shell. " +
                              "Use lerp-plugin add in a terminal to install a user plugin.")
        }
        Field {
            visible: manager.plugins.length === 0 && manager.working
            title: I18n.tr("Reading installed plugins…")
            subtitle: I18n.tr("Checking user plugins with lerp-plugin.")
        }
    }

    Label {
        visible: !manager.working && manager.status !== ""
        text: manager.status
        secondary: true
        wrapMode: Text.WordWrap
    }
    Label {
        visible: manager.error !== ""
        text: manager.error
        color: Theme.colors.danger
        wrapMode: Text.WordWrap
    }
}
