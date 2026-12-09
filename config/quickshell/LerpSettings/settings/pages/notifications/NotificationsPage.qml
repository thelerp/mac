import QtQuick
import UI
import LerpFiles
import Quickshell
import Quickshell.Io
import "../.."
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Notifications")
    description: I18n.tr("Banners, sounds and Notification Centre.")
    helpLabel: I18n.tr("Notifications Help")

    readonly property var bar: page.ctx ? page.ctx.bar : null
    readonly property bool dnd: page.bar ? page.bar.notifDnd === true : false
    readonly property bool uiSounds: page.bar ? page.bar.uiSounds !== false : true
    readonly property bool notificationsEnabled: {
        if (!page.ctx || !page.ctx.settings) return true;
        page.ctx.settings.generation;
        return page.ctx.settings.get("notifications", "notificationsEnabled") !== false;
    }

    property var apps: []
    property bool appsLoaded: false
    property var selectedApp: null
    property string appActionError: ""

    function parseApps(rawPerms) {
        var permByApp = {};
        var lines = String(rawPerms || "").split("\n");
        for (var i = 0; i < lines.length; i++) {
            var cols = lines[i].split("\t");
            if (cols.length >= 4 && cols[2]) {
                var val = String(cols[3] || "");
                if (val.indexOf("no") >= 0) permByApp[cols[2]] = "off";
                else if (val.indexOf("yes") >= 0) permByApp[cols[2]] = "on";
            }
        }
        var entries = PathInfo.scanDesktopEntries([], { includeFlatpak: true, limit: 36 });
        var out = [];
        for (var j = 0; j < entries.length; j++) {
            var e = entries[j];
            if (!e) continue;
            var fp = String(e.flatpak || "");
            out.push({
                name: String(e.name || ""),
                desktopId: String(e.id || ""),
                icon: String(e.icon || ""),
                flatpakId: fp,
                portalState: (fp !== "" && permByApp[fp]) ? permByApp[fp] : "default"
            });
        }
        page.apps = out;
        page.appsLoaded = true;
    }

    function appSummary(app) {
        if (!app) return "";
        if (!page.notificationsEnabled) return I18n.tr("Off");
        if (app.portalState === "off") return I18n.tr("Off");
        return page.uiSounds ? I18n.tr("Banners, Sounds") : I18n.tr("Banners");
    }

    function openAppSheet(app) {
        page.selectedApp = app;
        page.appActionError = "";
        appSheet.open();
    }

    function setFlatpakNotif(app, allow) {
        if (!app || !app.flatpakId) return;
        page.appActionError = "";
        permSetProc.targetId = app.flatpakId;
        permSetProc.targetAllow = allow;
        permSetProc.command = ["flatpak", "permission-set", "notifications", "notification", app.flatpakId, allow ? "yes" : "no"];
        permSetProc.running = true;
    }

    Component.onCompleted: appScanProc.running = true

    Process {
        id: appScanProc
        command: ["timeout", "3", "flatpak", "permissions", "notifications"]
        stdout: StdioCollector { id: appPermOut }
        onExited: page.parseApps(appPermOut.text)
    }

    Process {
        id: permSetProc
        property string targetId: ""
        property bool targetAllow: true
        command: []
        stderr: StdioCollector {
            onStreamFinished: {
                var err = String(text || "").trim();
                if (err !== "") page.appActionError = err;
            }
        }
        onExited: code => {
            if (code !== 0 && page.appActionError === "") {
                page.appActionError = I18n.tr("Could not update notification permission.");
            } else if (code === 0 && page.selectedApp && page.selectedApp.flatpakId === permSetProc.targetId) {
                var updated = Object.assign({}, page.selectedApp, { portalState: permSetProc.targetAllow ? "on" : "off" });
                page.selectedApp = updated;
            }
            appScanProc.running = true;
        }
    }

    Card {
        PaneHeaderRow {
            wg: "bell"
            c1: page.route ? page.route.c1 : Theme.colors.danger
            c2: page.route ? page.route.c2 : Theme.colors.danger
            title: I18n.tr("Notifications")
            description: I18n.tr("Customise when and how notifications appear, if they play a sound and which apps can send them.")
        }
    }

    Section {
        title: I18n.tr("Notification Centre")
        subtitle: I18n.tr("Notification Centre shows your notifications in the top-right corner of your screen. You can show and hide Notification Centre by clicking the clock in the menu bar.")

        Field {
            title: I18n.tr("Allow notifications")
            subtitle: I18n.tr("Receive desktop notifications through the built-in notification daemon")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("notifications", "notificationsEnabled"))
            Toggle {
                checked: page.notificationsEnabled
                onToggled: v => { if (page.ctx) page.ctx.setNotifications("notificationsEnabled", v); }
            }
        }
        Field {
            title: I18n.tr("Do Not Disturb")
            subtitle: page.dnd
                      ? I18n.tr("On — notification banners are silenced")
                      : I18n.tr("Off — notification banners are shown")
            chevron: true
            onClicked: if (page.ctx) page.ctx.push("focus")
            Label {
                width: implicitWidth
                text: page.dnd ? I18n.tr("On") : I18n.tr("Off")
                color: Theme.colors.text2
            }
        }
        Field {
            title: I18n.tr("Play interface sounds")
            subtitle: I18n.tr("Notifications, volume changes, screenshots and the lock screen")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("system", "uiSounds"))
            Toggle {
                checked: page.uiSounds
                onToggled: v => { if (page.ctx) page.ctx.setSystem("uiSounds", v); }
            }
        }
        Field {
            title: I18n.tr("Screenshot notifications")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("system", "screenshotNotify"))
            Toggle {
                checked: page.bar ? page.bar.screenshotNotify !== false : true
                onToggled: v => { if (page.ctx) page.ctx.setSystem("screenshotNotify", v); }
            }
        }
    }

    Item {
        width: parent.width
        height: 26
        Row {
            anchors.right: parent.right
            spacing: 8
            Button {
                text: I18n.tr("Send Test Notification")
                onClicked: Quickshell.execDetached(["notify-send", "-a", I18n.tr("System Settings"), I18n.tr("Test notification"), I18n.tr("Notifications are working")])
            }
            Button {
                text: I18n.tr("Clear Notification Centre")
                onClicked: if (page.bar) page.bar.notifClearAnimated()
            }
        }
    }

    Section {
        title: I18n.tr("Application Notifications")

        Field {
            visible: page.appsLoaded && page.apps.length === 0
            title: I18n.tr("No desktop applications found")
            subtitle: I18n.tr("Installed applications with desktop entries appear here.")
        }
        Repeater {
            model: page.apps
            delegate: Field {
                required property var modelData
                title: modelData.name
                subtitle: page.appSummary(modelData)
                chevron: true
                onClicked: page.openAppSheet(modelData)
                leading: Item {
                    width: 24; height: 24
                    Icon {
                        id: appIc
                        anchors.fill: parent
                        name: modelData.icon
                        visible: resolved !== ""
                    }
                    Glyph {
                        anchors.fill: parent
                        visible: !appIc.visible
                        wg: "bell"
                        c1: Theme.colors.text2
                        c2: Theme.colors.text3
                    }
                }
            }
        }
    }

    Sheet {
        id: appSheet
        title: page.selectedApp ? page.selectedApp.name : ""
        primaryText: I18n.tr("Done")

        Card {
            Field {
                visible: !!(page.selectedApp && page.selectedApp.flatpakId !== "")
                title: I18n.tr("Allow notifications")
                subtitle: I18n.tr("Controlled through the Flatpak desktop portal")
                Toggle {
                    checked: page.selectedApp ? page.selectedApp.portalState !== "off" : true
                    onToggled: v => page.setFlatpakNotif(page.selectedApp, v)
                }
            }
            Field {
                visible: !(page.selectedApp && page.selectedApp.flatpakId !== "")
                title: I18n.tr("Notification style")
                subtitle: I18n.tr("Native desktop applications follow Notification Centre and Do Not Disturb settings.")
                Label {
                    width: implicitWidth
                    text: page.appSummary(page.selectedApp)
                    color: Theme.colors.text2
                }
            }
            Field {
                title: I18n.tr("Sound for notifications")
                subtitle: I18n.tr("Controlled by Play interface sounds")
                Label {
                    width: implicitWidth
                    text: page.uiSounds ? I18n.tr("On") : I18n.tr("Off")
                    color: Theme.colors.text2
                }
            }
            Field {
                title: I18n.tr("Test notification")
                Button {
                    text: I18n.tr("Send Test")
                    onClicked: {
                        if (!page.selectedApp) return;
                        Quickshell.execDetached(["notify-send", "-a", page.selectedApp.name, page.selectedApp.name, I18n.tr("Sample notification")]);
                    }
                }
            }
        }

        Label {
            visible: page.appActionError !== ""
            width: parent.width
            text: page.appActionError
            color: Theme.colors.danger
        }
    }
}
