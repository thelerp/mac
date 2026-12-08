import QtQuick
import UI
import Quickshell.Io
import "../.."
import "../../PageHelpers.js" as Helpers
import LerpCore
import LerpCore.I18n
import LerpSystem

PageBase {
    id: page
    title: I18n.tr("Software Update")
    description: I18n.tr("Keep the system and Lerp up to date.")
    helpUrl: "https://wiki.archlinux.org/title/System_maintenance"

    readonly property string updateScript: Paths.asset("update-info.sh")

    property bool checking: true
    property string osName: "Linux"
    property string kernel: ""
    property string pkgMgr: "none"
    property int pkgCount: 0
    property var pkgItems: []
    property int flatpakCount: 0
    property var flatpakItems: []
    property string desktopStatus: ""
    property string desktopVersion: ""
    property string desktopMode: "none"
    property bool desktopAvailable: false
    property bool desktopBehind: false
    property bool desktopChecking: false
    property bool systemdOk: false
    property string autoUnit: ""
    property bool autoEnabled: false
    property bool autoBusy: false
    property bool autoWanted: false
    property string autoError: ""
    property string lastChecked: ""

    readonly property int totalUpdates: page.pkgCount + page.flatpakCount
    readonly property string updateHeadline: {
        if (page.totalUpdates === 1) return I18n.tr("1 Update Available");
        return page.totalUpdates + I18n.tr(" Updates Available");
    }
    readonly property string updateSummary: {
        var parts = [];
        if (page.pkgCount > 0) parts.push(page.pkgCount + (page.pkgCount === 1 ? I18n.tr(" system package") : I18n.tr(" system packages")));
        if (page.flatpakCount > 0) parts.push(page.flatpakCount + (page.flatpakCount === 1 ? I18n.tr(" Flatpak app") : I18n.tr(" Flatpak apps")));
        return parts.join(" \u00b7 ");
    }

    function checkNow() {
        page.checking = true;
        updateCheck.running = true;
    }

    function checkDesktop() {
        page.desktopChecking = true;
        page.desktopStatus = I18n.tr("Checking\u2026");
        desktopCheckProc.command = page.desktopMode === "release"
            ? ["sh", "-c", "timeout 30 lerp update --dry-run 2>&1 || { [ $? -ne 124 ] || echo 'error: timed out'; }"]
            : ["sh", "-c", "timeout 30 lerp-update --check 2>&1 || { [ $? -ne 124 ] || echo 'error: timed out'; }"];
        desktopCheckProc.running = true;
    }

    function runSystemUpdate() {
        var cmds = [];
        if (page.pkgCount > 0) {
            if (page.pkgMgr === "pacman")
                cmds.push("if command -v paru >/dev/null 2>&1; then paru -Syu; elif command -v yay >/dev/null 2>&1; then yay -Syu; else sudo pacman -Syu; fi");
            else if (page.pkgMgr === "dnf")
                cmds.push("sudo dnf upgrade");
            else if (page.pkgMgr === "apt")
                cmds.push("sudo apt-get update && sudo apt-get upgrade");
            else if (page.pkgMgr === "zypper")
                cmds.push("sudo zypper dup");
        }
        if (page.flatpakCount > 0) cmds.push("flatpak update");
        if (cmds.length === 0 || !page.ctx) return;
        page.ctx.openTerminal(cmds.join(" && "));
    }

    function runDesktopUpdate() {
        if (!page.ctx) return;
        var cli = Paths.bin("lerp");
        var helper = Paths.bin("lerp-update");
        page.ctx.openTerminal(
            "if command -v lerp >/dev/null 2>&1; then lerp update; "
            + "elif [ -x \"" + cli + "\" ]; then \"" + cli + "\" update; "
            + "elif command -v lerp-update >/dev/null 2>&1; then lerp-update; "
            + "else \"" + helper + "\"; fi"
        );
    }

    function refreshAutoTimer() {
        if (!page.systemdOk || page.autoUnit === "") return;
        var st = SystemdBridge.unitStatus(page.autoUnit);
        page.autoEnabled = st.enabled === true;
    }

    function toggleAutoTimer(on) {
        if (!page.systemdOk || page.autoBusy || page.autoUnit === "") return;
        page.autoError = "";
        page.autoWanted = on;
        page.autoBusy = true;
        SystemdBridge.setUnitEnabled(page.autoUnit, on, true);
    }

    function parseUpdateInfo(text) {
        var kv = Helpers.parseKeyValues(text, ["pkg_item", "flatpak_item"]);
        if (kv.os) page.osName = kv.os;
        if ("kernel" in kv) page.kernel = kv.kernel;
        if ("pkg_mgr" in kv) page.pkgMgr = kv.pkg_mgr;
        if ("pkg_count" in kv) page.pkgCount = Number(kv.pkg_count) || 0;
        if ("flatpak_count" in kv) page.flatpakCount = Number(kv.flatpak_count) || 0;
        if ("lerp_version" in kv) page.desktopVersion = kv.lerp_version;
        if ("lerp_mode" in kv) page.desktopMode = kv.lerp_mode;
        if ("lerp_available" in kv) page.desktopAvailable = kv.lerp_available === "1";
        if ("lerp_behind" in kv) page.desktopBehind = kv.lerp_behind === "1";
        if ("lerp_status" in kv) page.desktopStatus = kv.lerp_status;
        if ("systemd_ok" in kv) page.systemdOk = kv.systemd_ok === "1";
        if ("auto_unit" in kv) page.autoUnit = kv.auto_unit;
        if ("auto_enabled" in kv) page.autoEnabled = kv.auto_enabled === "1";
        if (page.systemdOk && page.autoUnit !== "") SystemdBridge.subscribe();
        page.pkgItems = kv.pkg_item.map(function(v) {
            var p = v.split("|");
            return { name: p[0] || "", detail: p[1] || "" };
        });
        page.flatpakItems = kv.flatpak_item.map(function(v) {
            var p = v.split("|");
            return { name: p[0] || "", detail: p[1] || "" };
        });
        page.lastChecked = I18n.tr("Last checked today at ") + Helpers.formatTime(new Date(), true, false);
        page.checking = false;
    }

    Component.onCompleted: page.checkNow()

    Process {
        id: updateCheck
        command: ["sh", page.updateScript]
        stdout: StdioCollector { onStreamFinished: page.parseUpdateInfo(text) }
        onExited: (code, status) => { if (page.checking) page.checking = false; }
    }

    Process {
        id: desktopCheckProc
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                var raw = String(text || "").trim();
                var lines = raw.split("\n").filter(function(l) { return l.trim() !== ""; });
                var reason = "";
                for (var i = 0; i < lines.length; i++)
                    if (lines[i].indexOf("warning:") === 0 || lines[i].indexOf("error:") === 0) reason = lines[i];
                if (reason === "error: timed out") reason = I18n.tr("The update check timed out.");
                var lower = raw.toLowerCase();
                var upToDate = lower.indexOf("up to date") >= 0 || lower.indexOf("already current") >= 0 || lower.indexOf("no update") >= 0;
                page.desktopBehind = !upToDate && (lower.indexOf("behind") >= 0 || lower.indexOf("available") >= 0 || lower.indexOf("->") >= 0);
                page.desktopStatus = reason || (lines.length ? lines[lines.length - 1] : I18n.tr("Up to date"));
                page.desktopChecking = false;
            }
        }
        onExited: (code, status) => { page.desktopChecking = false; }
    }

    Connections {
        target: SystemdBridge
        function onUnitChanged(unit) {
            if (page.systemdOk && page.autoUnit !== "" && (!unit || unit === "" || unit === page.autoUnit))
                page.refreshAutoTimer();
        }
        function onOperationFinished(op, ok, error) {
            if (op !== "setUnitEnabled" || !page.autoBusy) return;
            page.autoBusy = false;
            if (ok) {
                page.autoEnabled = page.autoWanted;
                page.autoError = "";
            } else {
                page.autoError = (error && error !== "")
                    ? error
                    : I18n.tr("Could not change the automatic update timer.");
            }
            page.refreshAutoTimer();
        }
    }

    Card {
        Field {
            visible: page.checking
            title: I18n.tr("Checking for updates\u2026")
            Spinner {
                size: 16
                running: page.checking
            }
        }
        Field {
            visible: !page.checking && page.totalUpdates > 0
            title: page.updateHeadline
            subtitle: page.updateSummary
            leading: Glyph {
                width: 26; height: 26; radius: 7
                wg: "update"
                c1: Theme.colors.ctrlSel; c2: Theme.colors.surfaceHigh
            }
            Row {
                spacing: 8
                Button {
                    text: I18n.tr("Update Now")
                    onClicked: page.runSystemUpdate()
                }
                InfoButton {
                    label: I18n.tr("Update details")
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: detailsSheet.open()
                }
            }
        }
        Field {
            visible: !page.checking && page.totalUpdates === 0
            title: I18n.tr("Your system is up to date")
            subtitle: page.lastChecked !== "" ? page.lastChecked : ""
            Button {
                text: I18n.tr("Check Again")
                onClicked: page.checkNow()
            }
        }
    }

    Card {
        Field {
            title: I18n.tr("Installed")
            Label {
                width: implicitWidth
                secondary: true
                text: page.osName + (page.kernel !== "" ? " \u00b7 " + page.kernel : "")
                font.pixelSize: Theme.type.body
            }
        }
    }

    Card {
        Field {
            title: I18n.tr("Automatic Updates")
            subtitle: page.autoUnit !== "" ? page.autoUnit : ""
            Row {
                spacing: 8
                Label {
                    width: implicitWidth
                    secondary: true
                    text: page.autoEnabled ? I18n.tr("On") : I18n.tr("Off")
                    font.pixelSize: Theme.type.body
                    anchors.verticalCenter: parent.verticalCenter
                }
                InfoButton {
                    label: I18n.tr("Automatic Updates options")
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: autoSheet.open()
                }
            }
        }
    }

    Section {
        title: I18n.tr("Lerp Shell")
        Field {
            title: page.desktopVersion !== "" ? (I18n.tr("Lerp") + " " + page.desktopVersion) : I18n.tr("Lerp")
            subtitle: page.desktopStatus !== ""
                ? page.desktopStatus
                : (page.desktopMode === "release"
                    ? I18n.tr("Managed by lerp-up.")
                    : I18n.tr("Check for updates to the Lerp desktop shell."))
            leading: Glyph {
                width: 26; height: 26; radius: 7
                wg: "update"
                c1: page.desktopBehind ? Theme.accent : Theme.colors.ctrlSel
                c2: page.desktopBehind ? Theme.accent : Theme.colors.surfaceHigh
            }
            Row {
                spacing: 8
                Tag {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: page.desktopBehind && !page.desktopChecking
                    text: I18n.tr("Update Available")
                    variant: "accent"
                }
                Button {
                    anchors.verticalCenter: parent.verticalCenter
                    enabled: page.desktopAvailable && !page.desktopChecking
                    text: I18n.tr("Check")
                    onClicked: page.checkDesktop()
                }
                Button {
                    anchors.verticalCenter: parent.verticalCenter
                    enabled: page.desktopAvailable
                    variant: page.desktopBehind ? "primary" : "secondary"
                    text: I18n.tr("Update Now")
                    onClicked: page.runDesktopUpdate()
                }
            }
        }
    }

    Label {
        width: parent.width
        topPadding: 8
        horizontalAlignment: Text.AlignHCenter
        text: I18n.tr("System updates run in your terminal using your distribution's package manager.")
        font.pixelSize: Theme.type.footnote
    }

    Sheet {
        id: detailsSheet
        title: page.updateHeadline
        primaryText: I18n.tr("Update Now")
        secondaryText: I18n.tr("Done")
        onAccepted: page.runSystemUpdate()

        Card {
            visible: page.pkgItems.length > 0
            Repeater {
                model: page.pkgItems
                delegate: Field {
                    required property var modelData
                    title: modelData.name
                    Label {
                        width: implicitWidth
                        secondary: true
                        text: modelData.detail
                        font.pixelSize: Theme.type.footnote
                    }
                }
            }
        }

        Section {
            visible: page.flatpakItems.length > 0
            title: I18n.tr("Flatpak")
            Repeater {
                model: page.flatpakItems
                delegate: Field {
                    required property var modelData
                    title: modelData.name
                    Label {
                        width: implicitWidth
                        secondary: true
                        text: modelData.detail
                        font.pixelSize: Theme.type.footnote
                    }
                }
            }
        }
    }

    Sheet {
        id: autoSheet
        title: I18n.tr("Automatically")
        primaryText: I18n.tr("Done")

        Card {
            Field {
                visible: page.systemdOk && page.autoUnit !== ""
                enabled: !page.autoBusy
                title: I18n.tr("Check for updates in the background")
                subtitle: page.autoError !== "" ? page.autoError : page.autoUnit
                Toggle {
                    checked: page.autoEnabled
                    onToggled: v => page.toggleAutoTimer(v)
                }
            }
            Field {
                visible: !page.systemdOk || page.autoUnit === ""
                title: I18n.tr("Background update timer")
                subtitle: !page.systemdOk
                          ? I18n.tr("systemd is not reachable in this session.")
                          : I18n.tr("No automatic update systemd timer is installed on this system.")
            }
        }
    }
}
