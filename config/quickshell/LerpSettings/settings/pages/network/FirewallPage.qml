import QtQuick
import UI
import "../.."
import LerpCore.I18n
import LerpSettingsBackend

PageBase {
    id: page
    title: I18n.tr("Firewall")
    description: I18n.tr("Incoming connections and the system firewall.")
    helpUrl: "https://wiki.archlinux.org/title/Firewalls"
    footerRight: [
        Button {
            text: I18n.tr("Options…")
            enabled: page.loaded && page.backend !== "none" && page.active && !page.busy
            onClicked: page.openOptions()
        }
    ]

    property string backend: "none"
    property bool active: false
    property bool blockAll: true
    property bool stealth: false
    property bool logging: false
    property string zone: ""
    property bool loaded: false
    property bool busy: false
    property string actionError: ""

    property bool optBlockAll: true
    property bool optStealth: false
    property bool optLogging: false

    readonly property string backendLabel: page.backend === "ufw" ? "UFW"
        : (page.backend === "firewalld" ? "firewalld" : "")

    function applyFirewall(info) {
        var st = info || ({});
        page.backend = String(st.backend || "none");
        page.active = st.active === true;
        page.blockAll = st.blockAll !== undefined ? st.blockAll === true : true;
        page.stealth = st.stealth === true;
        page.logging = st.logging === true;
        page.zone = String(st.zone || "");
        page.loaded = true;
    }
    function refresh() {
        SecurityBridge.refreshFirewall();
    }
    function setFirewallEnabled(on) {
        if (page.backend === "none" || page.busy || on === page.active) return;
        page.actionError = "";
        page.busy = true;
        SecurityBridge.setFirewallEnabled(page.backend, on);
    }
    function openOptions() {
        page.optBlockAll = page.blockAll;
        page.optStealth = page.stealth;
        page.optLogging = page.logging;
        optionsSheet.open();
    }
    function applyOptions() {
        if (page.backend === "none" || page.busy) return;
        if (page.optBlockAll === page.blockAll
                && page.optStealth === page.stealth
                && page.optLogging === page.logging) return;
        page.actionError = "";
        page.busy = true;
        SecurityBridge.setFirewallOptions(page.backend, page.optBlockAll, page.optStealth, page.optLogging);
    }

    Component.onCompleted: {
        SecurityBridge.subscribe();
        page.refresh();
    }
    Component.onDestruction: SecurityBridge.cancelPending()

    Connections {
        target: SecurityBridge
        function onFirewallChanged() { page.refresh(); }
        function onFirewallReady(info) { page.applyFirewall(info); }
        function onOperationFinished(op, ok, error) {
            if (op !== "setFirewallEnabled" && op !== "setFirewallOptions") return;
            page.busy = false;
            if (!ok) {
                var detail = String(error || "").replace(/\s+/g, " ").trim();
                if (detail === "Authentication was cancelled.")
                    page.actionError = I18n.tr("Authentication was cancelled.");
                else
                    page.actionError = detail !== "" ? detail : I18n.tr("Could not update firewall settings.");
                page.refresh();
            }
        }
    }

    Card {
        PaneHeaderRow {
            wg: "shield"
            c1: Qt.rgba(1.0, 0.62, 0.04, 1)
            c2: Qt.rgba(0.92, 0.44, 0.0, 1)
            title: I18n.tr("Firewall")
            description: !page.loaded
                         ? I18n.tr("Checking firewall status…")
                         : (page.backend === "none"
                            ? I18n.tr("No supported firewall (ufw or firewalld) is installed. Install ufw or firewalld to filter incoming connections.")
                            : (page.active
                               ? I18n.tr("This computer\u2019s firewall is turned on and actively filtering incoming connections.")
                                 + (page.backendLabel !== "" ? " (" + page.backendLabel
                                    + (page.zone !== "" ? " · " + page.zone : "") + ")" : "")
                               : I18n.tr("This computer\u2019s firewall is currently turned off. All incoming connections to this computer are allowed.")))
            Toggle {
                large: true
                enabled: page.loaded && page.backend !== "none" && !page.busy
                checked: page.active
                onToggled: v => page.setFirewallEnabled(v)
            }
        }
    }

    Label {
        visible: page.actionError !== ""
        text: page.actionError
        secondary: false
    }

    Sheet {
        id: optionsSheet
        title: I18n.tr("Firewall Options")
        primaryText: I18n.tr("OK")
        secondaryText: I18n.tr("Cancel")
        onAccepted: page.applyOptions()

        Card {
            Field {
                title: I18n.tr("Block all incoming connections")
                subtitle: page.backend === "ufw"
                    ? I18n.tr("Deny unsolicited incoming network connections by default. Turning this off allows all incoming connections.")
                    : I18n.tr("Deny unsolicited incoming network connections by default.")
                Toggle {
                    checked: page.optBlockAll
                    onToggled: v => { page.optBlockAll = v; }
                }
            }
            Field {
                title: I18n.tr("Enable stealth mode")
                subtitle: I18n.tr("Don\u2019t respond to or acknowledge attempts to access this computer from the network using ICMP, such as Ping.")
                Toggle {
                    checked: page.optStealth
                    onToggled: v => { page.optStealth = v; }
                }
            }
            Field {
                title: I18n.tr("Enable firewall logging")
                subtitle: I18n.tr("Record blocked incoming connections in the system log.")
                Toggle {
                    checked: page.optLogging
                    onToggled: v => { page.optLogging = v; }
                }
            }
        }
    }
}
