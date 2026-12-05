import QtQuick
import UI
import LerpFiles
import Quickshell.Io
import "../.."
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Login Items & Extensions")
    description: I18n.tr("Apps that open when you log in and background user services.")
    helpUrl: "https://wiki.archlinux.org/title/Autostarting"
    footerRight: [
        Button {
            text: I18n.tr("Refresh")
            onClicked: page.refresh()
        }
    ]

    property var autostartItems: []
    property var bgServices: []
    property bool bgAvailable: true
    property var installedApps: []
    property string appSearch: ""
    property string selectedAppPath: ""
    property string customName: ""
    property string customExec: ""
    property string actionError: ""

    readonly property var filteredApps: {
        var q = page.appSearch.trim().toLowerCase();
        var out = [];
        for (var i = 0; i < page.installedApps.length; i++) {
            var a = page.installedApps[i];
            if (q === "" || a.name.toLowerCase().indexOf(q) >= 0 || a.exec.toLowerCase().indexOf(q) >= 0) {
                out.push(a);
                if (out.length >= 40) break;
            }
        }
        return out;
    }

    function refresh() {
        autostartScan.running = true;
        bgScan.running = true;
    }

    function setAutostartEnabled(filePath, on) {
        page.actionError = "";
        autostartMutate.command = ["sh", "-c",
            "f=\"$1\"; val=\"$2\"; [ -f \"$f\" ] || exit 1; "
            + "if grep -q '^Hidden=' \"$f\"; then sed -i \"s/^Hidden=.*/Hidden=$val/\" \"$f\"; "
            + "else printf '\\nHidden=%s\\n' \"$val\" >> \"$f\"; fi; "
            + "if grep -q '^X-GNOME-Autostart-enabled=' \"$f\"; then "
            + "  en=$([ \"$val\" = true ] && echo false || echo true); "
            + "  sed -i \"s/^X-GNOME-Autostart-enabled=.*/X-GNOME-Autostart-enabled=$en/\" \"$f\"; "
            + "fi",
            "_", filePath, on ? "false" : "true"];
        autostartMutate.running = true;
    }

    function removeAutostart(filePath) {
        page.actionError = "";
        autostartMutate.command = ["rm", "-f", "--", filePath];
        autostartMutate.running = true;
    }

    function addAutostartEntry() {
        page.actionError = "";
        if (page.selectedAppPath !== "") {
            autostartMutate.command = ["sh", "-c",
                "dir=\"${XDG_CONFIG_HOME:-$HOME/.config}/autostart\"; mkdir -p \"$dir\"; "
                + "base=$(basename \"$1\"); dst=\"$dir/$base\"; cp \"$1\" \"$dst\"; "
                + "if grep -q '^Hidden=' \"$dst\"; then sed -i 's/^Hidden=.*/Hidden=false/' \"$dst\"; fi",
                "_", page.selectedAppPath];
            autostartMutate.running = true;
        } else if (page.customName.trim() !== "" && page.customExec.trim() !== "") {
            var cleanName = page.customName.replace(/[\r\n\0]+/g, " ").trim();
            var cleanExec = page.customExec.replace(/[\r\n\0]+/g, " ").trim();
            if (cleanName === "" || cleanExec === "") return;
            autostartMutate.command = ["sh", "-c",
                "dir=\"${XDG_CONFIG_HOME:-$HOME/.config}/autostart\"; mkdir -p \"$dir\"; "
                + "slug=$(printf '%s' \"$1\" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9' '-' | sed 's/^-//; s/-$//'); "
                + "[ -n \"$slug\" ] || slug=\"login-item\"; "
                + "dst=\"$dir/lerp-$slug.desktop\"; "
                + "printf '[Desktop Entry]\\nType=Application\\nName=%s\\nExec=%s\\nHidden=false\\n' \"$1\" \"$2\" > \"$dst\"",
                "_", cleanName, cleanExec];
            autostartMutate.running = true;
        }
    }

    Component.onCompleted: page.refresh()

    Process {
        id: autostartScan
        command: ["sh", "-c",
            "dir=\"${XDG_CONFIG_HOME:-$HOME/.config}/autostart\"; [ -d \"$dir\" ] || exit 0; "
            + "for f in \"$dir\"/*.desktop; do [ -f \"$f\" ] || continue; "
            + "  name=$(sed -n '/^\\[Desktop Entry\\]/,/^\\[/{s/^Name=//p}' \"$f\" | head -n1); "
            + "  exec_cmd=$(sed -n '/^\\[Desktop Entry\\]/,/^\\[/{s/^Exec=//p}' \"$f\" | head -n1); "
            + "  hidden=$(sed -n '/^\\[Desktop Entry\\]/,/^\\[/{s/^Hidden=//p}' \"$f\" | head -n1); "
            + "  gnome=$(sed -n '/^\\[Desktop Entry\\]/,/^\\[/{s/^X-GNOME-Autostart-enabled=//p}' \"$f\" | head -n1); "
            + "  en=1; [ \"$hidden\" = true ] && en=0; [ \"$gnome\" = false ] && en=0; "
            + "  [ -n \"$name\" ] || name=$(basename \"$f\" .desktop); "
            + "  printf '%s|%s|%s|%s\\n' \"$f\" \"$name\" \"$exec_cmd\" \"$en\"; "
            + "done"]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = String(text || "").trim().split("\n");
                var out = [];
                for (var i = 0; i < lines.length; i++) {
                    if (lines[i] === "") continue;
                    var p = lines[i].split("|");
                    if (p.length < 4) continue;
                    out.push({ file: p[0], name: p[1], exec: p[2], enabled: p[3] === "1" });
                }
                page.autostartItems = out;
            }
        }
    }

    Process {
        id: bgScan
        command: ["sh", "-c",
            "if ! systemctl --user list-unit-files --type=service --state=enabled --no-legend --no-pager 2>/dev/null; then "
            + "  echo '__UNAVAILABLE__'; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                var raw = String(text || "").trim();
                if (raw === "__UNAVAILABLE__") {
                    page.bgAvailable = false;
                    page.bgServices = [];
                    return;
                }
                page.bgAvailable = true;
                var lines = raw === "" ? [] : raw.split("\n");
                var out = [];
                for (var i = 0; i < lines.length; i++) {
                    var cols = lines[i].trim().split(/\s+/);
                    if (cols.length >= 2 && cols[0] !== "") {
                        out.push({ unit: cols[0], state: cols[1] });
                    }
                }
                page.bgServices = out;
            }
        }
    }

    function loadInstalledApps() {
        var entries = PathInfo.scanDesktopEntries([], { requireExec: true });
        var out = [];
        for (var i = 0; i < entries.length; i++) {
            var e = entries[i];
            if (e) out.push({ path: String(e.path || ""), name: String(e.name || ""), exec: String(e.exec || "") });
        }
        page.installedApps = out;
    }

    Process {
        id: autostartMutate
        command: []
        stderr: StdioCollector { onStreamFinished: if (String(text || "").trim() !== "") page.actionError = String(text || "").trim() }
        onExited: (code, status) => {
            if (code !== 0 && page.actionError === "") page.actionError = I18n.tr("Could not update login items.");
            autostartScan.running = true;
        }
    }

    Section {
        title: I18n.tr("Open at Login")
        footer: page.actionError !== "" ? page.actionError
                : I18n.tr("These items open automatically when you log in (~/.config/autostart).")
        headerAccessory: Button {
            size: "small"
            text: I18n.tr("Add\u2026")
            onClicked: {
                page.appSearch = "";
                page.selectedAppPath = "";
                page.customName = "";
                page.customExec = "";
                if (page.installedApps.length === 0) page.loadInstalledApps();
                addSheet.open();
            }
        }

        Repeater {
            model: page.autostartItems
            delegate: Field {
                required property var modelData
                title: modelData.name
                subtitle: modelData.exec
                Row {
                    spacing: 8
                    Toggle {
                        checked: modelData.enabled
                        anchors.verticalCenter: parent.verticalCenter
                        onToggled: v => page.setAutostartEnabled(modelData.file, v)
                    }
                    Button {
                        size: "small"
                        text: I18n.tr("Remove")
                        anchors.verticalCenter: parent.verticalCenter
                        onClicked: page.removeAutostart(modelData.file)
                    }
                }
            }
        }

        StatusRow {
            visible: page.autostartItems.length === 0
            title: I18n.tr("No login items")
            subtitle: I18n.tr("Click Add\u2026 to start an application automatically when you log in.")
        }
    }

    Section {
        title: I18n.tr("Allow in the Background")
        footer: I18n.tr("User systemd services currently enabled for your session (read-only).")

        Repeater {
            model: page.bgServices
            delegate: Field {
                required property var modelData
                title: modelData.unit
                Tag {
                    text: I18n.tr("Enabled")
                    variant: "success"
                }
            }
        }

        StatusRow {
            visible: !page.bgAvailable
            title: I18n.tr("Background services unavailable")
            subtitle: I18n.tr("systemd user session is not reachable.")
        }
        StatusRow {
            visible: page.bgAvailable && page.bgServices.length === 0
            title: I18n.tr("No enabled user services")
        }
    }

    Sheet {
        id: addSheet
        title: I18n.tr("Add Login Item")
        primaryText: I18n.tr("Add")
        secondaryText: I18n.tr("Cancel")
        primaryEnabled: page.selectedAppPath !== ""
                        || (page.customName.trim() !== "" && page.customExec.trim() !== "")
        onAccepted: page.addAutostartEntry()

        SearchField {
            width: parent.width
            placeholder: I18n.tr("Search installed applications")
            text: page.appSearch
            onTextChanged: page.appSearch = text
        }

        Card {
            visible: page.filteredApps.length > 0
            Repeater {
                model: page.filteredApps.slice(0, 8)
                delegate: Field {
                    required property var modelData
                    title: modelData.name
                    subtitle: modelData.exec
                    clickable: true
                    highlight: page.selectedAppPath === modelData.path
                    onClicked: page.selectedAppPath = (page.selectedAppPath === modelData.path ? "" : modelData.path)
                    Label {
                        visible: page.selectedAppPath === modelData.path
                        width: implicitWidth
                        secondary: false
                        text: "\u2713"
                        font.pixelSize: Theme.type.body
                    }
                }
            }
        }

        Section {
            title: I18n.tr("Or Custom Command")
            Field {
                title: I18n.tr("Name")
                TextField {
                    width: 220
                    placeholder: I18n.tr("Application name")
                    text: page.customName
                    onTextChanged: { page.customName = text; if (text !== "") page.selectedAppPath = ""; }
                }
            }
            Field {
                title: I18n.tr("Command")
                TextField {
                    width: 220
                    placeholder: I18n.tr("Command to run")
                    text: page.customExec
                    onTextChanged: { page.customExec = text; if (text !== "") page.selectedAppPath = ""; }
                }
            }
        }
    }
}
