import QtQuick
import UI
import "../.."
import LerpCore.I18n
import LerpSettingsBackend

PageBase {
    id: page
    title: I18n.tr("Privacy & Security")
    description: I18n.tr("App permissions and security settings.")
    helpLabel: I18n.tr("Privacy & Security Help")

    property bool loaded: false
    property bool portalAvailable: false
    property var permsByCategory: ({
        location: [], camera: [], microphone: [],
        screencast: [], files: [], background: [], notifications: []
    })
    property bool luksOn: false
    property string luksDevs: ""
    property string fwBackend: "none"
    property bool fwActive: false
    property string sbState: "unknown"

    property string sheetCat: ""
    property string sheetTitle: ""
    property string sheetDesc: ""
    property string revokeError: ""

    readonly property var sheetItems: page.permsByCategory[page.sheetCat] || []

    function countFor(cat) {
        var list = page.permsByCategory[cat];
        return list ? list.length : 0;
    }

    function openCategory(cat, title, desc) {
        page.sheetCat = cat;
        page.sheetTitle = title;
        page.sheetDesc = desc;
        page.revokeError = "";
        permSheet.open();
    }

    function revokeGrant(item) {
        if (!item) return;
        page.revokeError = "";
        SecurityBridge.revokePortalPermission(item.table, item.permId, item.appId);
    }

    function applyPrivacy(info) {
        var cats = {
            location: [], camera: [], microphone: [],
            screencast: [], files: [], background: [], notifications: []
        };
        var d = info || ({});
        page.portalAvailable = d.portalAvailable === true;
        page.luksOn = d.luks === true;
        page.luksDevs = String(d.luksDevs || "");
        page.fwBackend = String(d.fwBackend || "none");
        page.fwActive = d.fwActive === true;
        page.sbState = String(d.sbState || "unknown");
        var perms = d.permissions || [];
        for (var i = 0; i < perms.length; i++) {
            var p = perms[i];
            if (p && cats[p.category]) {
                cats[p.category].push({
                    category: String(p.category || ""),
                    table: String(p.table || ""),
                    permId: String(p.permId || ""),
                    appId: String(p.appId || ""),
                    perms: String(p.perms || "")
                });
            }
        }
        page.permsByCategory = cats;
        page.loaded = true;
    }

    function refreshInfo() {
        SecurityBridge.refreshPrivacy();
    }

    readonly property string luksSummary: !page.loaded ? I18n.tr("Checking volumes\u2026")
        : (page.luksOn ? I18n.tr("Encrypted with LUKS") + (page.luksDevs !== "" ? " (" + page.luksDevs + ")" : "")
                       : I18n.tr("No LUKS encrypted volumes detected"))

    readonly property string fwStatusText: !page.loaded ? I18n.tr("Checking\u2026")
        : (page.fwBackend === "none" ? I18n.tr("Unavailable")
           : (page.fwActive ? I18n.tr("Active") : I18n.tr("Inactive")))

    readonly property string fwDetailText: page.fwBackend === "none"
        ? I18n.tr("No supported firewall service detected")
        : I18n.tr("Managed via ") + page.fwBackend

    readonly property string sbStatusText: !page.loaded ? I18n.tr("Checking\u2026")
        : (page.sbState === "enabled" ? I18n.tr("On")
           : (page.sbState === "disabled" ? I18n.tr("Off") : I18n.tr("Unknown")))

    readonly property string sbDetailText: page.sbState === "enabled"
        ? I18n.tr("UEFI Secure Boot is enabled in firmware")
        : (page.sbState === "disabled"
           ? I18n.tr("UEFI Secure Boot is disabled in firmware")
           : I18n.tr("Secure Boot state could not be read from firmware"))

    Component.onCompleted: {
        SecurityBridge.subscribe();
        page.refreshInfo();
    }
    Component.onDestruction: SecurityBridge.cancelPending()

    Connections {
        target: SecurityBridge
        function onPrivacyReady(info) { page.applyPrivacy(info); }
        function onPrivacyChanged() { page.refreshInfo(); }
        function onFirewallChanged() { page.refreshInfo(); }
        function onOperationFinished(op, ok, error) {
            if (op !== "revokePortalPermission") return;
            if (!ok) {
                var detail = String(error || "").trim();
                page.revokeError = detail !== "" ? detail : I18n.tr("Could not revoke that permission.");
                page.refreshInfo();
            }
        }
    }

    Card {
        PaneHeaderRow {
            wg: "hand"
            c1: page.route ? page.route.c1 : Theme.accent
            c2: page.route ? page.route.c2 : Theme.accent
            title: I18n.tr("Privacy")
            description: I18n.tr("Control which apps can access your data, location, camera and microphone, and manage safety protections.")
        }
    }

    Card {
        Field {
            title: I18n.tr("Location Services")
            chevron: true
            onClicked: page.openCategory("location", I18n.tr("Location Services"),
                I18n.tr("Sandboxed apps granted location access through the desktop portal."))
            leading: Glyph {
                width: 24; height: 24
                wg: "globe"
                c1: Theme.accent
                c2: Theme.accent
            }
            Label {
                width: implicitWidth
                text: String(page.countFor("location"))
                color: Theme.colors.text2
            }
        }
    }

    Card {
        Repeater {
            model: [
                { key: "camera", title: I18n.tr("Camera"), desc: I18n.tr("Apps granted camera access through the desktop portal."), wg: "camera", c1: Theme.colors.ok, c2: Theme.colors.ok },
                { key: "microphone", title: I18n.tr("Microphone"), desc: I18n.tr("Apps granted microphone access through the desktop portal."), wg: "mic", c1: Theme.colors.warn, c2: Theme.colors.warn },
                { key: "screencast", title: I18n.tr("Screen & System Audio Recording"), desc: I18n.tr("Apps granted screen capture access through the desktop portal."), wg: "record", c1: Theme.colors.danger, c2: Theme.colors.danger },
                { key: "files", title: I18n.tr("Files & Folders"), desc: I18n.tr("Sandboxed apps granted document portal access to files or folders."), wg: "folder", c1: Theme.accent, c2: Theme.accent },
                { key: "background", title: I18n.tr("Background Apps"), desc: I18n.tr("Sandboxed apps allowed to run in the background through the desktop portal."), wg: "layers", c1: Theme.colors.text2, c2: Theme.colors.text3 }
            ]
            delegate: Field {
                required property var modelData
                title: modelData.title
                chevron: true
                onClicked: page.openCategory(modelData.key, modelData.title, modelData.desc)
                leading: Glyph {
                    width: 24; height: 24
                    wg: modelData.wg
                    c1: modelData.c1
                    c2: modelData.c2
                }
                Label {
                    width: implicitWidth
                    text: String(page.countFor(modelData.key))
                    color: Theme.colors.text2
                }
            }
        }
    }

    Section {
        title: I18n.tr("Security")

        Field {
            title: I18n.tr("Disk Encryption")
            subtitle: page.luksSummary
            leading: Glyph {
                width: 24; height: 24
                wg: "lock"
                c1: Theme.colors.text2
                c2: Theme.colors.text3
            }
            Label {
                width: implicitWidth
                text: page.luksOn ? I18n.tr("On") : I18n.tr("Off")
                color: page.luksOn ? Theme.colors.ok : Theme.colors.text2
            }
        }
        Field {
            title: I18n.tr("Firewall")
            subtitle: page.fwDetailText
            chevron: true
            onClicked: if (page.ctx) page.ctx.push("firewall")
            leading: Glyph {
                width: 24; height: 24
                wg: "shield"
                c1: Theme.colors.danger
                c2: Theme.colors.danger
            }
            Label {
                width: implicitWidth
                text: page.fwStatusText
                color: page.fwActive ? Theme.colors.ok : Theme.colors.text2
            }
        }
        Field {
            title: I18n.tr("Secure Boot")
            subtitle: page.sbDetailText
            leading: Glyph {
                width: 24; height: 24
                wg: "lockscreen"
                c1: Theme.accent
                c2: Theme.accent
            }
            Label {
                width: implicitWidth
                text: page.sbStatusText
                color: page.sbState === "enabled" ? Theme.colors.ok : Theme.colors.text2
            }
        }
    }

    Sheet {
        id: permSheet
        title: page.sheetTitle
        primaryText: I18n.tr("Done")

        Label {
            visible: page.sheetDesc !== ""
            width: parent.width
            text: page.sheetDesc
        }

        Card {
            Field {
                visible: page.sheetItems.length === 0
                title: I18n.tr("No applications granted access")
                subtitle: page.portalAvailable
                          ? I18n.tr("Apps that request this permission through the desktop portal will appear here.")
                          : I18n.tr("Portal permission tracking uses Flatpak and xdg-desktop-portal. Native apps run without portal sandboxing.")
            }
            Repeater {
                model: page.sheetItems
                delegate: Field {
                    required property var modelData
                    title: modelData.appId
                    subtitle: modelData.perms !== "" ? modelData.perms : modelData.permId
                    Button {
                        text: I18n.tr("Revoke")
                        variant: "destructive"
                        onClicked: page.revokeGrant(modelData)
                    }
                }
            }
        }

        Label {
            visible: page.revokeError !== ""
            width: parent.width
            text: page.revokeError
            color: Theme.colors.danger
        }
    }
}
