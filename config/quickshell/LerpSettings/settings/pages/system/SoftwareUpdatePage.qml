import QtQuick
import UI
import "../.."
import "../../PageHelpers.js" as Helpers
import LerpCore
import LerpCore.I18n
import LerpSettingsBackend

PageBase {
    id: page
    title: I18n.tr("Software Update")
    description: I18n.tr("Keep the system and Lerp up to date.")
    helpUrl: "https://wiki.archlinux.org/title/System_maintenance"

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
    property string desktopInstallMode: "none"
    property string desktopChannel: ""
    property bool desktopCanSwitchChannel: false
    property string desktopUpdateCommand: ""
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

    readonly property string desktopInstallModeLabel: {
        if (page.desktopInstallMode === "native-pacman") return I18n.tr("Native (Arch / pacman)");
        if (page.desktopInstallMode === "native-dnf") return I18n.tr("Native (Fedora / DNF)");
        if (page.desktopInstallMode === "native-zypper") return I18n.tr("Native (openSUSE / zypper)");
        if (page.desktopInstallMode === "native-apt") return I18n.tr("Native (Ubuntu / apt)");
        if (page.desktopInstallMode === "nix") return I18n.tr("Nix / NixOS Flake");
        if (page.desktopInstallMode === "lerp-up") return I18n.tr("Bundled (lerp-up)");
        if (page.desktopInstallMode === "git-checkout") return I18n.tr("Git Checkout");
        return "";
    }
    readonly property string defaultDesktopSubtitle: {
        if (page.desktopInstallMode === "lerp-up") return I18n.tr("Managed by lerp-up.");
        if (page.desktopInstallMode.startsWith("native-"))
            return I18n.tr("Managed by your distribution package manager.");
        if (page.desktopInstallMode === "nix")
            return I18n.tr("Managed declaratively by Nix.");
        return I18n.tr("Check for updates to the Lerp desktop shell.");
    }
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

    function toArray(raw) {
        if (!raw || typeof raw !== "object" || typeof raw.length !== "number")
            return [];
        var out = [];
        for (var i = 0; i < raw.length; i++)
            out.push(raw[i]);
        return out;
    }

    function checkNow() {
        page.checking = true;
        UpdatesBridge.checkAll(false);
    }

    function checkDesktop() {
        page.desktopChecking = true;
        page.desktopStatus = I18n.tr("Checking\u2026");
        UpdatesBridge.checkDesktop();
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
        if ((page.desktopInstallMode.startsWith("native-") || page.desktopInstallMode === "nix")
                && page.desktopUpdateCommand !== "") {
            page.ctx.openTerminal(page.desktopUpdateCommand);
            return;
        }
        if (page.desktopInstallMode === "lerp-up") {
            page.ctx.openTerminal(
                "if command -v lerp-up >/dev/null 2>&1; then lerp-up update; "
                + "elif [ -x \"/opt/lerp/current/bin/lerp-up\" ]; then /opt/lerp/current/bin/lerp-up update; "
                + "else lerp update; fi"
            );
            return;
        }
        var cli = Paths.bin("lerp");
        var helper = Paths.bin("lerp-update");
        page.ctx.openTerminal(
            "if command -v lerp >/dev/null 2>&1; then lerp update; "
            + "elif [ -x \"" + cli + "\" ]; then \"" + cli + "\" update; "
            + "elif command -v lerp-update >/dev/null 2>&1; then lerp-update; "
            + "else \"" + helper + "\"; fi"
        );
    }

    function switchDesktopChannel(target) {
        if (!page.ctx || !page.desktopCanSwitchChannel) return;
        if (target !== "stable" && target !== "nightly") return;
        if (target === page.desktopChannel) return;
        page.ctx.openTerminal(
            "if command -v lerp-up >/dev/null 2>&1; then lerp-up channel set " + target + " && lerp-up update; "
            + "elif [ -x \"/opt/lerp/current/bin/lerp-up\" ]; then /opt/lerp/current/bin/lerp-up channel set " + target + " && /opt/lerp/current/bin/lerp-up update; fi"
        );
    }

    function refreshAutoTimer() {
        if (!page.systemdOk || page.autoUnit === "") return;
        SystemdBridge.refreshUnitStatus(page.autoUnit);
    }

    function toggleAutoTimer(on) {
        if (!page.systemdOk || page.autoBusy || page.autoUnit === "") return;
        page.autoError = "";
        page.autoWanted = on;
        page.autoBusy = true;
        SystemdBridge.setUnitEnabled(page.autoUnit, on, true);
    }

    Component.onCompleted: page.checkNow()
    Component.onDestruction: SystemdBridge.cancelPending()

    Connections {
        target: UpdatesBridge
        function onCheckFinished(info) {
            var d = info || ({});
            if (d.os) page.osName = String(d.os);
            if ("kernel" in d) page.kernel = String(d.kernel || "");
            if ("pkgMgr" in d) page.pkgMgr = String(d.pkgMgr || "none");
            if ("pkgCount" in d) page.pkgCount = Number(d.pkgCount) || 0;
            page.pkgItems = page.toArray(d.pkgItems);
            if ("flatpakCount" in d) page.flatpakCount = Number(d.flatpakCount) || 0;
            page.flatpakItems = page.toArray(d.flatpakItems);
            if ("lerpVersion" in d) page.desktopVersion = String(d.lerpVersion || "");
            if ("lerpMode" in d) page.desktopMode = String(d.lerpMode || "none");
            if ("lerpInstallMode" in d) page.desktopInstallMode = String(d.lerpInstallMode || "none");
            if ("lerpChannel" in d) page.desktopChannel = String(d.lerpChannel || "");
            if ("lerpCanSwitchChannel" in d) page.desktopCanSwitchChannel = d.lerpCanSwitchChannel === true;
            if ("lerpUpdateCommand" in d) page.desktopUpdateCommand = String(d.lerpUpdateCommand || "");
            if ("lerpAvailable" in d) page.desktopAvailable = d.lerpAvailable === true;
            if ("lerpBehind" in d) page.desktopBehind = d.lerpBehind === true;
            if ("lerpStatus" in d) {
                var status = String(d.lerpStatus || "");
                page.desktopStatus = status === "error: timed out"
                    ? I18n.tr("The update check timed out.")
                    : status;
            }
            if ("systemdOk" in d) page.systemdOk = d.systemdOk === true;
            if ("autoUnit" in d) page.autoUnit = String(d.autoUnit || "");
            if ("autoEnabled" in d) page.autoEnabled = d.autoEnabled === true;
            if (page.systemdOk && page.autoUnit !== "") SystemdBridge.subscribe();
            page.lastChecked = I18n.tr("Last checked today at ") + Helpers.formatTime(new Date(), true, false);
            page.checking = false;
        }
        function onDesktopCheckFinished(info) {
            var d = info || ({});
            if ("lerpVersion" in d) page.desktopVersion = String(d.lerpVersion || "");
            if ("lerpMode" in d) page.desktopMode = String(d.lerpMode || "none");
            if ("lerpInstallMode" in d) page.desktopInstallMode = String(d.lerpInstallMode || "none");
            if ("lerpChannel" in d) page.desktopChannel = String(d.lerpChannel || "");
            if ("lerpCanSwitchChannel" in d) page.desktopCanSwitchChannel = d.lerpCanSwitchChannel === true;
            if ("lerpUpdateCommand" in d) page.desktopUpdateCommand = String(d.lerpUpdateCommand || "");
            if ("lerpAvailable" in d) page.desktopAvailable = d.lerpAvailable === true;
            if ("lerpBehind" in d) page.desktopBehind = d.lerpBehind === true;
            var status = String(d.lerpStatus || "");
            if (status === "error: timed out") status = I18n.tr("The update check timed out.");
            page.desktopStatus = status !== "" ? status : I18n.tr("Up to date");
            page.desktopChecking = false;
        }
    }

    Connections {
        target: SystemdBridge
        function onUnitStatusReady(unit, status) {
            if (page.autoUnit !== "" && unit === page.autoUnit && status)
                page.autoEnabled = status.enabled === true;
        }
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
                : page.defaultDesktopSubtitle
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
        Field {
            visible: page.desktopInstallMode !== "none"
            title: I18n.tr("Install Mode")
            subtitle: page.desktopUpdateCommand !== ""
                ? page.desktopInstallModeLabel + " \u00b7 " + page.desktopUpdateCommand
                : page.desktopInstallModeLabel
            Tag {
                visible: page.desktopChannel !== "" && !page.desktopCanSwitchChannel
                text: page.desktopChannel === "nightly" ? I18n.tr("Nightly") : I18n.tr("Stable")
                variant: page.desktopChannel === "nightly" ? "accent" : "neutral"
            }
        }
        Field {
            visible: page.desktopCanSwitchChannel
            title: I18n.tr("Release Channel")
            subtitle: I18n.tr("Stable tracks soak-tested releases; Nightly tracks daily builds.")
            Segmented {
                label: I18n.tr("Release Channel")
                model: [I18n.tr("Stable"), I18n.tr("Nightly")]
                current: page.desktopChannel === "nightly" ? 1 : 0
                onPicked: i => page.switchDesktopChannel(i === 1 ? "nightly" : "stable")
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
