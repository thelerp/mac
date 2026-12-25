import QtQuick
import Quickshell
import Lerp.Core
import "../.."

DesktopSheet {
    id: linkSheet
    required property var app
    property color accent: "#0A84FF"
    z: 60
    property string error: ""
    title: I18n.tr("Add Folder to Desktop")
    contentW: 420
    contentH: 128

    signal placementNeeded()

    onCloseRequested: open = false

    function focusPathInput(): void {
        pathIn.focusInput(false);
    }

    function begin(): void {
        error = "";
        pathIn.text = "";
        placementNeeded();
        open = true;
        Qt.callLater(focusPathInput);
    }

    function commit(): void {
        var t = pathIn.text.trim();
        if (t === "") { error = I18n.tr("Type or choose a folder."); return; }
        error = "";
        app.linkFolder(t);
    }

    Connections {
        target: linkSheet.app
        function onLinkFinished(code: int): void {
            if (!linkSheet.open) return;
            if (code === 0) linkSheet.open = false;
            else linkSheet.error = I18n.tr("That folder doesn't exist.");
        }
        function onPathPicked(p: string): void { if (linkSheet.open) { pathIn.text = p; linkSheet.error = ""; } }
    }

    Text {
        x: Math.round(18 * linkSheet.k); y: 0
        text: I18n.tr("Shows the folder on your desktop as a link. The original stays where it is.")
        width: linkSheet.width - 2 * x
        wrapMode: Text.Wrap
        color: linkSheet.fg2
        font.family: linkSheet.fam; font.pixelSize: Math.max(9, Math.round(12 * linkSheet.k))
    }

    DesktopSheetInput {
        id: pathIn
        k: linkSheet.k
        darkMode: linkSheet.dark
        accent: linkSheet.accent
        fam: linkSheet.fam
        x: Math.round(18 * linkSheet.k); y: Math.round(40 * linkSheet.k)
        width: linkSheet.width - 2 * x - chooseBtn.width - Math.round(8 * linkSheet.k)
        placeholder: "/home/" + (Quickshell.env("USER") || "user")
        placeholderColor: linkSheet.fg2
        onAccepted: linkSheet.commit()
        onEdited: linkSheet.error = ""
        onEscapePressed: linkSheet.open = false
    }

    Rectangle {
        id: chooseBtn
        x: pathIn.x + pathIn.width + Math.round(8 * linkSheet.k); y: pathIn.y
        width: Math.round(84 * linkSheet.k); height: pathIn.height
        radius: Math.round(11 * linkSheet.k)
        color: chMa.pressed ? linkSheet.tint(0.26, 0.16) : linkSheet.tint(0.16, 0.09)
        Text {
            anchors.centerIn: parent
            text: I18n.tr("Choose…")
            color: linkSheet.fg
            font.family: linkSheet.fam; font.pixelSize: Math.max(10, Math.round(13 * linkSheet.k))
        }
        MouseArea { id: chMa; anchors.fill: parent; onClicked: linkSheet.app.pickFolder() }
    }

    Text {
        x: Math.round(18 * linkSheet.k); y: Math.round(88 * linkSheet.k)
        width: linkSheet.width - 2 * x - addBtn.width - Math.round(10 * linkSheet.k)
        text: linkSheet.error
        color: "#FF6A5F"
        font.family: linkSheet.fam; font.pixelSize: Math.max(9, Math.round(12 * linkSheet.k))
        elide: Text.ElideRight
    }

    Rectangle {
        id: addBtn
        x: linkSheet.width - width - Math.round(18 * linkSheet.k); y: Math.round(84 * linkSheet.k)
        width: Math.round(84 * linkSheet.k); height: Math.round(34 * linkSheet.k)
        radius: Math.round(11 * linkSheet.k)
        color: addMa.pressed ? Qt.darker(linkSheet.accent, 1.2) : linkSheet.accent
        Text {
            anchors.centerIn: parent
            text: I18n.tr("Add")
            color: "white"
            font.family: linkSheet.fam; font.weight: Font.DemiBold; font.pixelSize: Math.max(10, Math.round(13 * linkSheet.k))
        }
        MouseArea { id: addMa; anchors.fill: parent; onClicked: linkSheet.commit() }
    }
}
