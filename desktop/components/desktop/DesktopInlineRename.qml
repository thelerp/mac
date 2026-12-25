import QtQuick

Rectangle {
    id: inlineRename

    required property var app
    required property var surface

    readonly property bool darkMode: app ? Boolean(app.darkMode) : true
    readonly property color accent: app ? app.accent : "#0A84FF"
    readonly property string fam: app ? String(app.fam) : "Open Runde"
    readonly property int surfaceIconSize: surface ? Number(surface.iconSize) : 64
    readonly property int surfaceCellW: surface ? Number(surface.cellW) : 112
    readonly property real surfaceWidth: surface ? Number(surface.width) : 0

    z: 60
    property bool open: false
    property var item: null
    readonly property string itemName: item ? String(item.name) : ""
    readonly property string itemPath: item ? String(item.path) : ""
    readonly property var place: {
        var lm = surface ? surface.layoutMap : null;
        return (itemName !== "" && lm && lm[itemName]) ? lm[itemName] : null;
    }
    readonly property real placeX: place ? Number(place.x) : 0
    readonly property real placeY: place ? Number(place.y) : 0
    onPlaceChanged: if (open && place === null) cancel()
    readonly property bool isPicture: item !== null && item.kind === "Image"
    readonly property int iconH: isPicture ? Math.round(surfaceIconSize * 0.68) : surfaceIconSize
    readonly property int boxH: iconH + 10

    signal commitRequested(string path, string newName)

    visible: open && place !== null
    width: Math.max(Math.min(surfaceCellW, 120), Math.min(240, Math.ceil(renameInput.contentWidth) + 18))
    height: Math.max(22, Math.ceil(renameInput.contentHeight) + 6)
    x: place ? Math.max(8, Math.min(surfaceWidth - width - 8, Math.round(placeX + surfaceCellW / 2 - width / 2))) : 0
    y: place ? Math.round(placeY + 3 + boxH + 1) : 0
    radius: 4
    color: darkMode ? "#1e1e22" : "#ffffff"
    border.width: 2
    border.color: accent

    function focusRenameInput(): void {
        if (!item) return;
        renameInput.forceActiveFocus();
        var n = itemName;
        var dot = (!item.isDir && n.length > 1) ? n.lastIndexOf(".") : -1;
        if (dot > 0) renameInput.select(0, dot);
        else renameInput.selectAll();
    }

    function begin(it: var): void {
        if (!it || !surface.layoutMap[it.name]) return;
        item = it;
        renameInput.text = String(it.name);
        open = true;
        Qt.callLater(focusRenameInput);
    }

    function commit(): void {
        if (!open) return;
        var origName = itemName;
        var origPath = itemPath;
        var t = renameInput.text.trim();
        open = false;
        item = null;
        if (origPath !== "" && t !== "" && t !== origName) commitRequested(origPath, t);
    }

    function cancel(): void {
        open = false;
        item = null;
    }

    TextInput {
        id: renameInput
        anchors.fill: parent
        anchors.leftMargin: 6
        anchors.rightMargin: 6
        verticalAlignment: TextInput.AlignVCenter
        horizontalAlignment: TextInput.AlignHCenter
        color: inlineRename.darkMode ? "#ffffff" : "#1c1c1e"
        selectionColor: inlineRename.accent
        selectedTextColor: "#ffffff"
        font.family: inlineRename.fam
        font.pixelSize: 12
        font.weight: Font.DemiBold
        clip: true
        selectByMouse: true
        onAccepted: inlineRename.commit()
        Keys.onEscapePressed: (e) => { inlineRename.cancel(); e.accepted = true; }
    }
}
