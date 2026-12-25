pragma ComponentBehavior: Bound
// Native Lerp AppChooser ("Open With…") dialog backed by PortalBridge.
import QtQuick
import Quickshell
import Quickshell.Io
import UI
import Lerp.Core
import Lerp.Core.I18n

Scope {
    id: root

    property bool open: false
    property string requestId: ""
    property string filename: ""
    property string contentType: ""
    property var choices: []
    property string selectedId: ""
    property string query: ""
    property bool rememberDefault: false

    readonly property var filteredChoices: {
        var q = String(query || "").trim().toLowerCase();
        if (!Array.isArray(choices)) return [];
        if (q === "") return choices;
        var out = [];
        for (var i = 0; i < choices.length; i++) {
            var c = choices[i];
            var hay = (String(c.name || "") + " " + String(c.id || "")).toLowerCase();
            if (hay.indexOf(q) >= 0) out.push(c);
        }
        return out;
    }

    function openPrompt(msg) {
        requestId = String(msg && msg.requestId ? msg.requestId : "");
        filename = String(msg && msg.filename ? msg.filename : "");
        contentType = String(msg && msg.contentType ? msg.contentType : "");
        choices = (msg && Array.isArray(msg.choices)) ? msg.choices : [];
        query = "";
        rememberDefault = false;
        var preferred = String(msg && msg.lastChoice ? msg.lastChoice : "");
        selectedId = "";
        if (preferred !== "") {
            for (var i = 0; i < choices.length; i++) {
                if (String(choices[i].id || "") === preferred) {
                    selectedId = preferred;
                    break;
                }
            }
        }
        if (selectedId === "" && choices.length > 0)
            selectedId = String(choices[0].id || "");
        open = true;
    }

    function finish(accepted) {
        var req = requestId;
        var chosen = accepted ? selectedId : "";
        open = false;
        requestId = "";
        if (req !== "")
            PortalBridge.sendAppChooserResult(req, accepted && chosen !== "", chosen, rememberDefault);
    }

    Connections {
        target: PortalBridge
        function onAppChooserRequested(msg) { root.openPrompt(msg); }
        function onPromptClosed(reqId) {
            if (reqId !== "" && reqId === root.requestId) {
                root.open = false;
                root.requestId = "";
            }
        }
    }

    IpcHandler {
        target: "appchooser"
        function open(): void {
            root.openPrompt({
                requestId: "",
                filename: "document.pdf",
                contentType: "application/pdf",
                choices: [
                    { id: "org.gnome.Evince", name: "Document Viewer", icon: "org.gnome.Evince" },
                    { id: "zen-browser", name: "Zen Browser", icon: "zen-browser" },
                    { id: "okular", name: "Okular", icon: "okular" }
                ]
            });
        }
        function close(): void { root.finish(false); }
    }

    DeferredLoader {
        wantOpen: root.open

        SystemModal {
            open: root.open
        modalWidth: 440
        modalMaxHeight: 480
        contentHeight: mainCol.implicitHeight
        accessibleName: I18n.tr("Open With")
        acceptOnEnter: root.selectedId !== ""
        onDismissed: root.finish(false)
        onAccepted: if (root.selectedId !== "") root.finish(true)

        Column {
            id: mainCol
            width: parent.width
            spacing: 0

            Column {
                width: parent.width
                padding: 20
                spacing: 12

                Row {
                    width: parent.width - 40
                    spacing: 12

                    Glyph {
                        width: 40
                        height: 40
                        kind: "apps"
                    }

                    Column {
                        width: parent.width - 52
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        Label {
                            title: true
                            leftPadding: 0
                            width: parent.width
                            elide: Text.ElideRight
                            text: root.filename !== ""
                                ? I18n.tr("Open") + " “" + root.filename + "” " + I18n.tr("with…")
                                : I18n.tr("Choose an Application")
                        }
                        Label {
                            leftPadding: 0
                            visible: root.contentType !== ""
                            text: root.contentType
                            elide: Text.ElideRight
                            width: parent.width
                        }
                    }
                }

                SearchField {
                    width: parent.width - 40
                    placeholder: I18n.tr("Filter applications…")
                    text: root.query
                    onTextChanged: root.query = text
                }

                Flickable {
                    width: parent.width - 40
                    height: Math.min(220, Math.max(96, listCol.implicitHeight))
                    clip: true
                    contentHeight: listCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: listCol
                        width: parent.width
                        spacing: 4

                        Repeater {
                            model: root.filteredChoices
                            delegate: Rectangle {
                                id: appRow
                                required property var modelData
                                readonly property bool selected: root.selectedId === String(modelData.id || "")
                                width: listCol.width
                                height: 46
                                radius: 12
                                color: selected
                                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                                    : (rowMa.containsMouse
                                        ? (Theme.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05))
                                        : "transparent")
                                border.width: selected ? 1.5 : 0
                                border.color: Theme.accent

                                Row {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    Icon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 28
                                        height: 28
                                        source: Icons.resolve(String(appRow.modelData.icon || appRow.modelData.id || ""))
                                    }

                                    Column {
                                        width: parent.width - 40
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 1
                                        Label {
                                            secondary: false
                                            leftPadding: 0
                                            width: parent.width
                                            elide: Text.ElideRight
                                            font.weight: Font.Medium
                                            text: String(appRow.modelData.name || appRow.modelData.id || "")
                                        }
                                        Label {
                                            leftPadding: 0
                                            width: parent.width
                                            elide: Text.ElideRight
                                            font.pixelSize: Theme.type.small
                                            text: String(appRow.modelData.id || "")
                                        }
                                    }
                                }

                                MouseArea {
                                    id: rowMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.selectedId = String(appRow.modelData.id || "")
                                    onDoubleClicked: {
                                        root.selectedId = String(appRow.modelData.id || "");
                                        root.finish(true);
                                    }
                                }
                            }
                        }

                        Label {
                            visible: root.filteredChoices.length === 0
                            width: listCol.width
                            leftPadding: 0
                            topPadding: 28
                            horizontalAlignment: Text.AlignHCenter
                            text: I18n.tr("No matching applications")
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
                    visible: root.contentType !== ""
                    anchors.left: parent.left
                    anchors.leftMargin: 20
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.tr("Always use for this file type")
                    checked: root.rememberDefault
                    onToggled: v => root.rememberDefault = v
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
                        text: I18n.tr("Open")
                        variant: "primary"
                        enabled: root.selectedId !== ""
                        onClicked: root.finish(true)
                    }
                }
            }
        }
    }
    }
}
