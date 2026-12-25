pragma ComponentBehavior: Bound
// Native Lerp ScreenCast picker dialog (invoked by xdg-desktop-portal-hyprland
// through bin/lerp-share-picker -> PortalBridge, or via IPC for preview).
import QtQuick
import Quickshell
import Quickshell.Io
import UI
import Lerp.Core
import Lerp.Core.I18n
import "ScreenShareModel.js" as ShareModel

Scope {
    id: root

    property bool open: false
    property string requestId: ""
    property string appName: ""
    property var displays: []
    property var windows: []
    property string activeTab: "displays"
    property string selectedDisplay: ""
    property string selectedWindow: ""
    property string windowQuery: ""
    property bool allowRestore: true
    property bool pickingRegion: false

    readonly property var tabIds: ["displays", "windows", "region"]
    readonly property var filteredWindows: ShareModel.filterWindows(windows, windowQuery)
    readonly property bool canShare: (activeTab === "displays" && selectedDisplay !== "")
        || (activeTab === "windows" && selectedWindow !== "")

    function openPrompt(msg) {
        pickingRegion = false;
        slurpProc.running = false;
        slurpProc.buf = "";
        requestId = String(msg && msg.requestId ? msg.requestId : "");
        appName = String(msg && msg.appName ? msg.appName : "");
        allowRestore = !(msg && msg.allowRestore === false);
        windowQuery = "";
        activeTab = "displays";

        var mons = [];
        if (msg && Array.isArray(msg.monitors) && msg.monitors.length > 0) {
            mons = msg.monitors;
        } else {
            var screens = Quickshell.screens;
            for (var i = 0; i < screens.length; i++) {
                var s = screens[i];
                mons.push({
                    name: s.name,
                    description: s.name,
                    width: s.width,
                    height: s.height,
                    refreshRate: 60,
                    scale: s.devicePixelRatio || 1,
                    focused: i === 0
                });
            }
        }
        displays = mons;
        selectedDisplay = mons.length > 0 ? String(mons[0].name || "") : "";

        var wins = [];
        if (msg && Array.isArray(msg.windows)) {
            wins = msg.windows;
        } else if (msg && typeof msg.windowList === "string") {
            wins = ShareModel.parseWindowList(msg.windowList);
        }
        windows = wins;
        selectedWindow = wins.length > 0 ? String(wins[0].id || "") : "";
        pickingRegion = false;
        open = true;
    }

    function finish(accepted, overrideKind, overrideTarget) {
        var req = requestId;
        var kind = overrideKind || (activeTab === "displays" ? "screen" : "window");
        var target = overrideTarget || (kind === "screen" ? selectedDisplay : selectedWindow);
        var sel = accepted ? ShareModel.formatSelection(kind, target, allowRestore) : "";
        open = false;
        pickingRegion = false;
        slurpProc.running = false;
        requestId = "";
        if (req !== "")
            PortalBridge.sendScreenShareResult(req, accepted && sel !== "", sel, allowRestore);
    }

    function startRegionPick() {
        pickingRegion = true;
        open = false;
        slurpProc.buf = "";
        slurpProc.running = true;
    }

    Process {
        id: slurpProc
        property string buf: ""
        command: ["slurp", "-f", "%o@%x,%y,%w,%h"]
        stdout: SplitParser { splitMarker: ""; onRead: data => slurpProc.buf += data }
        onExited: code => {
            var geom = slurpProc.buf.trim();
            slurpProc.buf = "";
            if (!root.pickingRegion) return;
            if (code === 0 && geom !== "") {
                root.finish(true, "region", geom);
            } else {
                root.pickingRegion = false;
                root.open = true;
            }
        }
    }

    Connections {
        target: PortalBridge
        function onScreenShareRequested(msg) { root.openPrompt(msg); }
        function onPromptClosed(reqId) {
            if (reqId !== "" && reqId === root.requestId) {
                root.open = false;
                root.pickingRegion = false;
                slurpProc.running = false;
                root.requestId = "";
            }
        }
    }

    IpcHandler {
        target: "screenshare"
        function open(): void {
            root.openPrompt({
                requestId: "",
                appName: "Screen Share",
                windows: [
                    { id: "preview-1", appClass: "kitty", title: "Terminal" },
                    { id: "preview-2", appClass: "zen-browser", title: "Browser" }
                ]
            });
        }
        function close(): void { root.finish(false); }
    }

    DeferredLoader {
        wantOpen: root.open

        SystemModal {
            id: modal
            open: root.open
        modalWidth: 500
        modalMaxHeight: 540
        contentHeight: mainCol.implicitHeight
        accessibleName: I18n.tr("Share Screen")
        acceptOnEnter: root.canShare && root.activeTab !== "region"
        onDismissed: root.finish(false)
        onAccepted: if (root.canShare) root.finish(true)

        Column {
            id: mainCol
            width: parent.width
            spacing: 0

            Column {
                width: parent.width
                padding: 20
                spacing: 14

                Row {
                    width: parent.width - 40
                    spacing: 12

                    Glyph {
                        width: 40
                        height: 40
                        kind: "monitor"
                    }

                    Column {
                        width: parent.width - 52
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        Label {
                            title: true
                            leftPadding: 0
                            text: root.appName !== ""
                                ? root.appName + " — " + I18n.tr("Share Screen")
                                : I18n.tr("Choose what to share")
                            elide: Text.ElideRight
                            width: parent.width
                        }
                        Label {
                            leftPadding: 0
                            text: I18n.tr("Select a display, window, or region to stream.")
                            elide: Text.ElideRight
                            width: parent.width
                        }
                    }
                }

                GlassSegmented {
                    readonly property real innerW: parent.width - 40
                    anchors.horizontalCenter: parent.horizontalCenter
                    dark: Theme.dark
                    segWidth: Math.floor((innerW - 6) / 3)
                    model: [I18n.tr("Displays"), I18n.tr("Windows"), I18n.tr("Region")]
                    current: Math.max(0, root.tabIds.indexOf(root.activeTab))
                    onPicked: idx => root.activeTab = root.tabIds[idx] || "displays"
                }

                // Displays tab
                Grid {
                    visible: root.activeTab === "displays"
                    width: parent.width - 40
                    columns: root.displays.length === 1 ? 1 : 2
                    spacing: 10

                    Repeater {
                        model: root.displays
                        delegate: Rectangle {
                            id: dTile
                            required property var modelData
                            readonly property bool selected: root.selectedDisplay === String(modelData.name || "")
                            readonly property bool single: root.displays.length === 1
                            width: single ? parent.width : Math.floor((parent.width - 10) / 2)
                            height: single ? 176 : 138
                            radius: 14
                            color: selected
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                                : (Theme.dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.04))
                            border.width: selected ? 1.5 : 1
                            border.color: selected ? Theme.accent : (Theme.dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.08))

                            Column {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 8

                                Rectangle {
                                    width: parent.width
                                    height: dTile.single ? 114 : 76
                                    radius: 9
                                    clip: true
                                    color: Theme.dark ? Qt.rgba(0, 0, 0, 0.32) : Qt.rgba(0, 0, 0, 0.08)
                                    border.width: 1
                                    border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.10)

                                    Image {
                                        anchors.fill: parent
                                        source: WallpaperService.wallpaperPath ? Paths.fileUrl(WallpaperService.wallpaperPath) : ""
                                        sourceSize.width: 420
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        visible: status === Image.Ready
                                    }

                                    Tag {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.margins: 8
                                        text: String(dTile.modelData.name || "")
                                    }
                                }

                                Row {
                                    width: parent.width
                                    spacing: 8
                                    Label {
                                        secondary: false
                                        leftPadding: 0
                                        text: String(dTile.modelData.description || dTile.modelData.name || "")
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                        width: parent.width - metaLbl.implicitWidth - 8
                                    }
                                    Label {
                                        id: metaLbl
                                        leftPadding: 0
                                        width: implicitWidth
                                        font.pixelSize: Theme.type.small
                                        text: String(dTile.modelData.width || 0) + "×" + String(dTile.modelData.height || 0)
                                            + (dTile.modelData.refreshRate ? " · " + Math.round(dTile.modelData.refreshRate) + " Hz" : "")
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectedDisplay = String(dTile.modelData.name || "")
                                onDoubleClicked: {
                                    root.selectedDisplay = String(dTile.modelData.name || "");
                                    root.finish(true);
                                }
                            }
                        }
                    }
                }

                // Windows tab
                Column {
                    visible: root.activeTab === "windows"
                    width: parent.width - 40
                    spacing: 10

                    SearchField {
                        width: parent.width
                        placeholder: I18n.tr("Filter open windows…")
                        text: root.windowQuery
                        onTextChanged: root.windowQuery = text
                    }

                    Flickable {
                        width: parent.width
                        height: 200
                        clip: true
                        contentHeight: winCol.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: winCol
                            width: parent.width
                            spacing: 6

                            Repeater {
                                model: root.filteredWindows
                                delegate: Rectangle {
                                    id: wRow
                                    required property var modelData
                                    readonly property bool selected: root.selectedWindow === String(modelData.id || "")
                                    width: winCol.width
                                    height: 46
                                    radius: 12
                                    color: selected
                                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                                        : (wMa.containsMouse
                                            ? (Theme.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05))
                                            : (Theme.dark ? Qt.rgba(1, 1, 1, 0.03) : Qt.rgba(0, 0, 0, 0.02)))
                                    border.width: selected ? 1.5 : 1
                                    border.color: selected ? Theme.accent : (Theme.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.06))

                                    Row {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 10

                                        Icon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 26
                                            height: 26
                                            source: Icons.resolve(String(wRow.modelData.appClass || ""))
                                        }
                                        Column {
                                            width: parent.width - 36
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 1
                                            Label {
                                                secondary: false
                                                leftPadding: 0
                                                text: String(wRow.modelData.title || wRow.modelData.appClass || "")
                                                font.weight: Font.Medium
                                                elide: Text.ElideRight
                                                width: parent.width
                                            }
                                            Label {
                                                leftPadding: 0
                                                font.pixelSize: Theme.type.small
                                                text: String(wRow.modelData.appClass || "")
                                                elide: Text.ElideRight
                                                width: parent.width
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: wMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.selectedWindow = String(wRow.modelData.id || "")
                                        onDoubleClicked: {
                                            root.selectedWindow = String(wRow.modelData.id || "");
                                            root.finish(true);
                                        }
                                    }
                                }
                            }

                            Label {
                                visible: root.filteredWindows.length === 0
                                width: winCol.width
                                leftPadding: 0
                                horizontalAlignment: Text.AlignHCenter
                                topPadding: 32
                                text: I18n.tr("No matching windows")
                            }
                        }
                    }
                }

                // Region tab
                Rectangle {
                    visible: root.activeTab === "region"
                    width: parent.width - 40
                    height: 156
                    radius: 14
                    color: Theme.dark ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.04)
                    border.width: 1
                    border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.08)

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 40
                        spacing: 10

                        Label {
                            secondary: false
                            leftPadding: 0
                            anchors.horizontalCenter: parent.horizontalCenter
                            horizontalAlignment: Text.AlignHCenter
                            font.weight: Font.DemiBold
                            text: I18n.tr("Select a custom region")
                        }
                        Label {
                            leftPadding: 0
                            anchors.horizontalCenter: parent.horizontalCenter
                            horizontalAlignment: Text.AlignHCenter
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: I18n.tr("This dialog hides while you drag a rectangle on screen.")
                        }
                        DialogButton {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: I18n.tr("Select Region on Screen…")
                            variant: "primary"
                            onClicked: root.startRegionPick()
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.dark ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(0, 0, 0, 0.08)
            }

            Item {
                width: parent.width
                height: 58

                Checkbox {
                    anchors.left: parent.left
                    anchors.leftMargin: 20
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.tr("Allow restoring session")
                    checked: root.allowRestore
                    onToggled: v => root.allowRestore = v
                }

                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 20
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    DialogButton {
                        text: I18n.tr("Cancel")
                        onClicked: root.finish(false)
                    }
                    DialogButton {
                        text: I18n.tr("Share")
                        variant: "primary"
                        enabled: root.canShare
                        onClicked: root.finish(true)
                    }
                }
            }
        }
    }
    }
}
