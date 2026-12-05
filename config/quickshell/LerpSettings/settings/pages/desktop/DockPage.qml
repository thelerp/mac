import QtQuick
import UI
import LerpFiles
import Quickshell.Io
import "../../panes"
import "../.."
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Desktop & Dock")
    description: I18n.tr("The Dock, desktop items and window behaviour.")
    helpLabel: I18n.tr("Desktop & Dock Help")
    footerRight: [
        Button {
            text: I18n.tr("Shortcuts…")
            onClicked: if (page.ctx) page.ctx.push("keyboard")
        }
    ]

    property var browserIds: []
    property var browserNames: []
    property string currentBrowserId: ""
    property bool browsersLoaded: false
    property bool xdgAvailable: false
    property string browserError: ""
    readonly property int currentBrowserIndex: {
        var idx = page.browserIds.indexOf(page.currentBrowserId);
        return idx >= 0 ? idx : 0;
    }

    property bool gapsAvailable: false
    property bool gapsEnabled: true
    property string gapsError: ""

    ConfirmTimer { id: unpinConfirm }

    function setBrowser(idx) {
        if (idx < 0 || idx >= page.browserIds.length) return;
        var id = page.browserIds[idx];
        if (!id || id === page.currentBrowserId) return;
        page.browserError = "";
        page.currentBrowserId = id;
        browserSetProc.targetId = id;
        browserSetProc.running = true;
    }

    function setGaps(on) {
        if (!page.gapsAvailable) return;
        page.gapsError = "";
        page.gapsEnabled = on;
        gapsSetProc.targetMode = on ? "on" : "off";
        gapsSetProc.running = true;
    }

    function parseAppList(s) {
        return s.split(",").map(x => x.trim()).filter(x => x !== "");
    }

    Component.onCompleted: {
        browserProbe.running = true;
        gapsProbe.running = true;
    }

    Label {
        header: true
        text: I18n.tr("Dock")
    }

    Card {
        padding: 10
        Row {
            width: parent.width
            spacing: 20

            Column {
                width: Math.floor((parent.width - 20) / 2)
                spacing: 4
                Label {
                    secondary: false
                    leftPadding: 0
                    font.pixelSize: Theme.type.body
                    text: I18n.tr("Size")
                }
                Slider {
                    width: parent.width
                    from: 32
                    to: 128
                    stepSize: 1
                    value: ctx.dock ? ctx.dock.iconSize : 52
                    label: I18n.tr("Size")
                    leftLabel: I18n.tr("Small")
                    rightLabel: I18n.tr("Large")
                    onMoved: v => ctx.setDock("iconSize", Math.round(v))
                }
            }

            Column {
                width: Math.floor((parent.width - 20) / 2)
                spacing: 4
                Label {
                    secondary: false
                    leftPadding: 0
                    font.pixelSize: Theme.type.body
                    text: I18n.tr("Magnification")
                }
                Slider {
                    width: parent.width
                    from: 1.0
                    to: 2.5
                    stepSize: 0.05
                    value: ctx.dock && ctx.dock.magnificationEnabled ? ctx.dock.magnification : 1.0
                    label: I18n.tr("Magnification")
                    leftLabel: I18n.tr("Off   Small")
                    rightLabel: I18n.tr("Large")
                    onMoved: v => {
                        if (v <= 1.05) {
                            ctx.setDock("magnificationEnabled", false);
                        } else {
                            if (ctx.dock && !ctx.dock.magnificationEnabled)
                                ctx.setDock("magnificationEnabled", true);
                            ctx.setDock("magnification", Math.max(1.1, Math.round(v * 20) / 20));
                        }
                    }
                }
            }
        }
    }

    BehaviorPane {
        width: parent.width
        ctx: page.ctx
        compact: true
    }

    Item {
        width: parent.width
        height: 26
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Button {
                text: I18n.tr("Dock Appearance…")
                onClicked: if (page.ctx) page.ctx.push("dock-appearance")
            }
            Button {
                text: I18n.tr("Dock Behaviour…")
                onClicked: if (page.ctx) page.ctx.push("dock-behavior")
            }
            Button {
                text: I18n.tr("Dock Apps…")
                onClicked: if (page.ctx) page.ctx.push("apps")
            }
        }
    }

    Section {
        title: I18n.tr("Desktop & Windows")

        Field {
            title: I18n.tr("Show items")
            subtitle: I18n.tr("Files, folders, images and .desktop shortcuts automatically avoid desktop widgets.")
            Checkbox {
                text: I18n.tr("On Desktop")
                checked: ctx.dock ? ctx.dock.desktopIcons : true
                onToggled: v => ctx.setDock("desktopIcons", v)
            }
        }
        Field {
            title: I18n.tr("Desktop icon size")
            subtitle: (ctx.dock ? ctx.dock.desktopIconSize : 64) + " px"
            Slider {
                from: 32
                to: 128
                stepSize: 2
                value: ctx.dock ? ctx.dock.desktopIconSize : 64
                label: I18n.tr("Desktop icon size")
                leftLabel: I18n.tr("Small")
                rightLabel: I18n.tr("Large")
                resetValue: 64
                onMoved: v => ctx.setDock("desktopIconSize", Math.round(v / 2) * 2)
            }
        }
        Field {
            title: I18n.tr("Default web browser")
            subtitle: page.browserError !== "" ? page.browserError
                      : (page.browsersLoaded && !page.xdgAvailable ? I18n.tr("xdg-settings is not available") : "")
            SPopUp {
                label: I18n.tr("Default web browser")
                enabled: page.xdgAvailable && page.browserNames.length > 0
                opacity: enabled ? 1 : 0.55
                model: page.browserNames.length > 0 ? page.browserNames : [I18n.tr("Unavailable")]
                current: page.currentBrowserIndex
                onActivated: i => page.setBrowser(i)
            }
        }
    }

    Card {
        Field {
            title: I18n.tr("Pinned folders")
            subtitle: I18n.tr("Folders next to the Trash. Click one and its contents fan up out of the Dock.")
            Button {
                text: I18n.tr("Add Folder…")
                onClicked: { if (ctx.dock) ctx.dock.pickFolderToPin(); }
            }
        }
        Repeater {
            model: ctx.dock ? ctx.dock.pinnedFolders : []
            delegate: Field {
                id: folderRow
                required property var modelData
                title: String(modelData).split("/").pop()
                subtitle: String(modelData)
                Button {
                    text: unpinConfirm.isArmed(String(modelData)) ? I18n.tr("Confirm Remove") : I18n.tr("Remove")
                    onClicked: {
                        if (!unpinConfirm.check(String(modelData))) return;
                        if (ctx.dock) ctx.dock.unpinFolder(folderRow.modelData);
                    }
                }
            }
        }
    }

    Section {
        title: I18n.tr("Windows")

        Field {
            title: I18n.tr("Tiled windows have margins")
            subtitle: page.gapsError !== "" ? page.gapsError
                      : (page.gapsAvailable
                         ? I18n.tr("Keep Hyprland inner and outer gaps around tiled windows")
                         : I18n.tr("Available in a Hyprland session with lerp-appearance"))
            Toggle {
                enabled: page.gapsAvailable
                checked: page.gapsEnabled
                onToggled: v => page.setGaps(v)
            }
        }
    }

    Card {
        Field {
            title: I18n.tr("Always show the compositor bar for these apps")
            subtitle: I18n.tr("The protocol's default is used otherwise. Comma-separated app ids.")
            TextField {
                width: 220
                text: ctx.settings ? (ctx.settings.get("titlebars", "forced") || []).join(", ") : ""
                placeholder: "org.example.App, …"
                onEditingFinished: if (ctx.settings) ctx.setTitlebars("forced", page.parseAppList(text))
            }
        }
        Field {
            title: I18n.tr("Hide the compositor bar for these apps")
            subtitle: I18n.tr("Apps that draw their own title bar are recognised from the window protocol, so this is only for taking the bar off an app that asked for one. Comma-separated app ids.")
            TextField {
                width: 220
                text: ctx.settings ? (ctx.settings.get("titlebars", "hidden") || []).join(", ") : ""
                placeholder: "org.example.App, …"
                onEditingFinished: if (ctx.settings) ctx.setTitlebars("hidden", page.parseAppList(text))
            }
        }
    }

    Item { width: parent.width; height: 10 }
    Label { header: true; text: I18n.tr("Window Placement") }
    Card {
        Field {
            visible: ctx.bar ? ctx.bar.windowPlacementSupported === true : false
            title: I18n.tr("Center new windows")
            subtitle: I18n.tr("New floating windows open in the middle of the screen. Off uses Hyprland's smart placement.")
            Toggle {
                checked: ctx.bar ? ctx.bar.centerNewWindows !== false : true
                onToggled: v => { if (ctx.bar) ctx.setBar("centerNewWindows", v); }
            }
        }
        Field {
            visible: ctx.bar ? ctx.bar.windowPlacementSupported !== true : false
            title: I18n.tr("Center new windows")
            subtitle: I18n.tr("Needs the Lerp compositor (hyprland-lerp). Stock Hyprland has no placement option, so nothing is changed here.")
        }
    }

    Process {
        id: browserProbe
        command: ["xdg-settings", "get", "default-web-browser"]
        stdout: StdioCollector {
            onStreamFinished: {
                var cur = String(text || "").trim();
                var entries = PathInfo.scanDesktopEntries([], { mimeRegex: "x-scheme-handler/https?;" });
                var ids = [], names = [], seen = {};
                for (var i = 0; i < entries.length; i++) {
                    var e = entries[i];
                    if (!e || !e.id) continue;
                    var id = String(e.id).trim() + ".desktop";
                    var nm = String(e.name || "").trim();
                    if (!seen[id]) {
                        seen[id] = true;
                        ids.push(id);
                        names.push(nm);
                    }
                }
                if (cur !== "" && !seen[cur]) {
                    ids.unshift(cur);
                    names.unshift(cur.replace(/\.desktop$/, ""));
                }
                page.currentBrowserId = cur;
                page.browserIds = ids;
                page.browserNames = names;
                page.xdgAvailable = true;
                page.browsersLoaded = true;
            }
        }
        onExited: code => {
            if (code !== 0) {
                page.xdgAvailable = false;
                page.browsersLoaded = true;
            }
        }
    }

    Process {
        id: browserSetProc
        property string targetId: ""
        command: ["xdg-settings", "set", "default-web-browser", targetId]
        onExited: code => {
            if (code !== 0) {
                page.browserError = I18n.tr("Could not change default browser");
                browserProbe.running = true;
            }
        }
    }

    Process {
        id: gapsProbe
        command: ["sh", "-c",
            "if [ -n \"${HYPRLAND_INSTANCE_SIGNATURE:-}\" ] && command -v lerp-appearance >/dev/null 2>&1; then\n"
            + "  lerp-appearance status 2>/dev/null\n"
            + "else\n"
            + "  exit 1\n"
            + "fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                var raw = text.trim();
                if (raw === "") return;
                try {
                    var st = JSON.parse(raw);
                    page.gapsEnabled = (Number(st.gaps_in) > 0 || Number(st.gaps_out) > 0);
                    page.gapsAvailable = true;
                } catch (e) {
                    page.gapsAvailable = false;
                }
            }
        }
        onExited: code => {
            if (code !== 0) page.gapsAvailable = false;
        }
    }

    Process {
        id: gapsSetProc
        property string targetMode: "on"
        command: ["lerp-appearance", "gaps", targetMode]
        onExited: code => {
            if (code !== 0) {
                page.gapsError = I18n.tr("Could not update Hyprland window margins");
                gapsProbe.running = true;
            }
        }
    }
}
