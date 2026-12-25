pragma ComponentBehavior: Bound
import QtQuick
import UI
import Lerp.Core
import ".."

Item {
    id: dctx
    required property var app
    required property real surfaceWidth
    required property real surfaceHeight
    required property string screenName

    readonly property color appAccent: app ? app.accent : "#0A84FF"
    readonly property string appFam: app ? String(app.fam) : "Open Runde"
    readonly property list<var> swatches: app ? app.folderSwatches : []

    property bool dark: true
    property var item: undefined
    readonly property bool open: item !== undefined
    property real prog: open ? 1 : 0
    visible: prog > 0.01
    z: 50

    property real menuScale: 1
    property real clickX: 0
    property real clickY: 0

    signal actionRequested(string actionKey, var targetItem, var selection)

    readonly property real k: menuScale
    readonly property real radius: 14 * k
    readonly property real pad: Math.round(6 * k)
    width: Math.round(248 * k)
    height: col.height + 2 * pad

    LGlass {
        anchors.fill: parent
        dark: dctx.dark
        cornerR: dctx.radius
        tint: GlassPolicy.mode === "frost" ? 0.58 : GlassPolicy.opacity
    }

    MenuBorder {
        z: 2
        cornerR: dctx.radius
        dark: dctx.dark
    }

    MouseArea {
        anchors.fill: parent
        z: 1
        acceptedButtons: Qt.AllButtons
    }

    readonly property string activeDirColor: {
        var sel = dctx.app.selectedItems();
        for (var i = 0; i < sel.length; i++) {
            if (sel[i].isDir) return String(dctx.app.folderColors[sel[i].path] || "");
        }
        return "";
    }

    function positionAt(): void {
        var W = surfaceWidth, H = surfaceHeight, n = screenName;
        var opts = [app.placeNear(width, height, clickX - width, clickY, n, W, H),
                    app.placeNear(width, height, clickX, clickY, n, W, H),
                    app.placeNear(width, height, clickX - width, clickY - height, n, W, H),
                    app.placeNear(width, height, clickX, clickY - height, n, W, H)];
        var r = opts[0];
        for (var i = 1; i < opts.length; i++) if (opts[i].score < r.score) r = opts[i];
        x = r.x; y = r.y;
    }

    // Snapshot rows on open so dismissing doesn't swap to the empty-desktop menu mid-fade.
    property list<var> menuModel: []
    function buildModel(it: var): list<var> {
        var a = dctx.app, sel = a.selectedItems();
        var hasDir = false;
        for (var i = 0; i < sel.length; i++) {
            if (sel[i].isDir) { hasDir = true; break; }
        }
        if (!it) {
            return [
                { t: I18n.tr("New Folder"), k: "newfolder", ic: "folder" },
                { t: I18n.tr("Add Folder to Desktop\u2026"), k: "link", ic: "link" },
                { t: "sep" },
                { t: I18n.tr("Change Wallpaper\u2026"), k: "wallpaper", ic: "photo" },
                { t: I18n.tr("Desktop Settings\u2026"), k: "settings", ic: "gear" }
            ];
        }
        var single = a.selectionCount <= 1;
        var labelName = String(a.itemDisplayName(it));
        var shortName = labelName.length > 18 ? labelName.slice(0, 17) + "\u2026" : labelName;
        var compressLabel = single
            ? (I18n.tr("Compress") + " \u201C" + shortName + "\u201D")
            : (I18n.tr("Compress") + " " + sel.length + " " + I18n.tr("Items"));
        var m = [
            { t: I18n.tr("Open"), k: "open", ic: "openext" },
            { t: "sep" },
            { t: I18n.tr("Move to Trash"), k: "trash", ic: "trash" },
            { t: "sep" }
        ];
        if (single) m.push({ t: I18n.tr("Get Info"), k: "info", ic: "info" });
        if (single) m.push({ t: I18n.tr("Rename"), k: "rename", ic: "pencil" });
        m.push({ t: compressLabel, k: "compress", ic: "archive" });
        m.push({ t: I18n.tr("Duplicate"), k: "duplicate", ic: "duplicate" });
        m.push({ t: I18n.tr("Make Alias"), k: "alias", ic: "alias" });
        if (single) m.push({ t: I18n.tr("Quick Look"), k: "ql", ic: "eye" });
        m.push({ t: "sep" });
        m.push({ t: I18n.tr("Copy"), k: "copy", ic: "copy" });
        m.push({ t: I18n.tr("Share\u2026"), k: "share", ic: "share" });
        if (hasDir) {
            m.push({ t: "sep" });
            m.push({ t: "colors" });
            m.push({ t: I18n.tr("Customize Folder\u2026"), k: "glyph", ic: "tag" });
        }
        return m;
    }

    function show(it: var, mx: real, my: real): void {
        menuModel = buildModel(it);
        item = it;
        clickX = mx; clickY = my;
        Qt.callLater(positionAt);
    }

    function run(k: string): void {
        var a = dctx.app, it = dctx.item, sel = a.selectedItems();
        dctx.item = undefined;
        if (k.indexOf("color:") === 0) {
            var targetColor = k.substring(6), dirs = a.dirPaths(sel);
            var allSame = dirs.length > 0;
            for (var i = 0; i < dirs.length; i++) {
                if ((a.folderColors[dirs[i]] || "") !== targetColor) { allSame = false; break; }
            }
            a.setFolderColor(dirs, allSame ? "none" : targetColor);
            return;
        }
        actionRequested(k, it, sel);
    }

    Column {
        id: col
        z: 3
        x: dctx.pad; y: dctx.pad; width: dctx.width - 2 * dctx.pad
        Repeater {
            model: dctx.menuModel
            delegate: Item {
                id: mrow
                required property var modelData
                readonly property bool sep: modelData.t === "sep"
                readonly property bool colors: modelData.t === "colors"
                width: parent.width
                height: sep ? Math.round(11 * dctx.k) : (colors ? Math.round(30 * dctx.k) : Math.round(26 * dctx.k))

                Rectangle {
                    visible: mrow.sep
                    anchors.verticalCenter: parent.verticalCenter
                    x: Math.round(8 * dctx.k); width: parent.width - Math.round(16 * dctx.k); height: 1
                    color: dctx.dark ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(0, 0, 0, 0.12)
                }
                Rectangle {
                    visible: !mrow.sep && !mrow.colors && mMa.containsMouse
                    anchors.fill: parent
                    radius: Math.round(6 * dctx.k)
                    color: dctx.appAccent
                }
                Row {
                    visible: mrow.colors
                    x: Math.round(32 * dctx.k)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Math.round(8 * dctx.k)
                    Repeater {
                        model: dctx.swatches
                        delegate: DesktopColorDot {
                            required property var modelData
                            swatchColor: modelData.color
                            active: dctx.activeDirColor === modelData.name
                            dotSize: Math.round(18 * dctx.k)
                            glyphSize: Math.round(11 * dctx.k)
                            activeBorderAlpha: 0.85
                            onClicked: dctx.run("color:" + modelData.name)
                        }
                    }
                }
                DesktopGlyph {
                    visible: !mrow.sep && !mrow.colors && !!mrow.modelData.ic
                    x: Math.round(10 * dctx.k)
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.round(15 * dctx.k); height: width
                    kind: mrow.modelData.ic || ""
                    color: mMa.containsMouse ? "white"
                           : (dctx.dark ? Qt.rgba(1, 1, 1, 0.88) : Qt.rgba(0, 0, 0, 0.78))
                }
                Text {
                    visible: !mrow.sep && !mrow.colors
                    x: Math.round(33 * dctx.k)
                    width: parent.width - x - Math.round(10 * dctx.k)
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: mrow.modelData.t
                    color: mMa.containsMouse ? "white"
                           : (dctx.dark ? Qt.rgba(1, 1, 1, 0.92) : Qt.rgba(0, 0, 0, 0.86))
                    font.family: dctx.appFam; font.pixelSize: Math.max(9, Math.round(13 * dctx.k))
                    font.weight: Font.Normal
                }
                MouseArea {
                    id: mMa
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !mrow.sep && !mrow.colors
                    onClicked: dctx.run(mrow.modelData.k)
                }
            }
        }
    }
}
