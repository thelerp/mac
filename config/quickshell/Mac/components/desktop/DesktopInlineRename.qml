import QtQuick

Rectangle {
    id: inlineRename

    required property var app
    required property var surface

    z: 60
    property bool open: false
    property var item: null
    readonly property var place: (item && surface.layoutMap[item.name]) ? surface.layoutMap[item.name] : null
    onPlaceChanged: if (open && place === null) cancel()
    readonly property bool isPicture: item !== null && item.kind === "Image"
    readonly property int iconH: isPicture ? Math.round(surface.iconSize * 0.68) : surface.iconSize
    readonly property int boxH: iconH + 10

    signal commitRequested(string path, string newName)

    visible: open && place !== null
    width: Math.max(Math.min(surface.cellW, 120), Math.min(240, Math.ceil(renameInput.contentWidth) + 18))
    height: Math.max(22, Math.ceil(renameInput.contentHeight) + 6)
    x: place ? Math.max(8, Math.min(surface.width - width - 8, Math.round(place.x + surface.cellW / 2 - width / 2))) : 0
    y: place ? Math.round(place.y + 3 + boxH + 1) : 0
    radius: 4
    color: app.darkMode ? "#1e1e22" : "#ffffff"
    border.width: 2
    border.color: app.accent

    function begin(it) {
        if (!it || !surface.layoutMap[it.name]) return;
        item = it;
        renameInput.text = it.name;
        open = true;
        Qt.callLater(function () {
            renameInput.forceActiveFocus();
            var n = it.name;
            var dot = (!it.isDir && n.length > 1) ? n.lastIndexOf(".") : -1;
            if (dot > 0) renameInput.select(0, dot);
            else renameInput.selectAll();
        });
    }

    function commit() {
        if (!open) return;
        var it = item, t = renameInput.text.trim();
        open = false;
        item = null;
        if (it && t !== "" && t !== it.name) commitRequested(it.path, t);
    }

    function cancel() {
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
        color: inlineRename.app.darkMode ? "#ffffff" : "#1c1c1e"
        selectionColor: inlineRename.app.accent
        selectedTextColor: "#ffffff"
        font.family: inlineRename.app.fam
        font.pixelSize: 12
        font.weight: Font.DemiBold
        clip: true
        selectByMouse: true
        onAccepted: inlineRename.commit()
        Keys.onEscapePressed: (e) => { inlineRename.cancel(); e.accepted = true; }
    }
}
