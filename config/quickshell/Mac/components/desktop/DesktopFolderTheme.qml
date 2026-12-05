import QtQuick
import Quickshell
import Quickshell.Io
import LerpCore
import LerpFiles
import "DesktopFormat.js" as DesktopFormat

Scope {
    id: theme

    required property var app

    property var folderColors: ({})
    // Stored as "sym:<kind>", "emoji:<char>", or an icon-pack glyph name.
    property var folderGlyphs: ({})

    readonly property var folderPalette: DesktopFormat.FOLDER_PALETTE
    readonly property var folderSwatches: DesktopFormat.FOLDER_SWATCHES
    readonly property var extraFolderSwatches: DesktopFormat.EXTRA_FOLDER_SWATCHES
    readonly property var symbolSections: DesktopFormat.SYMBOL_SECTIONS
    readonly property var emojiSections: DesktopFormat.EMOJI_SECTIONS

    readonly property string cacheHome: Quickshell.env("XDG_CACHE_HOME") || (app.home + "/.cache")
    readonly property string folderDir: cacheHome + "/lerp/desktop-folders"
    property bool folderIconsReady: false

    function folderSwatchByName(name) { return DesktopFormat.folderSwatchByName(name); }

    function folderTagColor(path) {
        var sw = folderSwatchByName(folderColors[path]);
        return sw ? sw.color : "";
    }

    function folderBadgeKind(path) {
        var g = folderGlyphs[path] || "";
        return g.indexOf("sym:") === 0 ? g.substring(4) : "";
    }

    function folderBadgeEmoji(path) {
        var g = folderGlyphs[path] || "";
        return g.indexOf("emoji:") === 0 ? g.substring(6) : "";
    }

    function folderBadgeColor(path) {
        var p = folderPalette[folderColors[path] || "blue"] || folderPalette.blue;
        return p[4] || Qt.rgba(0, 0, 0, 0.34);
    }

    function folderPackColor(c) { return DesktopFormat.folderPackColor(c); }
    function folderSvg(c) { return DesktopFormat.folderSvg(c); }

    function writeFolderSvgs() {
        for (var n in folderPalette)
            AtomicFile.write(folderDir + "/" + n + ".svg", folderSvg(folderPalette[n]));
        folderIconsReady = true;
    }

    Component.onCompleted: writeFolderSvgs()

    FileView {
        id: colorFile
        path: Paths.config("lerp/desktop-colors.json")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { theme.folderColors = JSON.parse(text()); } catch (e) { theme.folderColors = ({}); } }
    }

    FileView {
        id: glyphFile
        path: Paths.config("lerp/desktop-glyphs.json")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { theme.folderGlyphs = JSON.parse(text()); } catch (e) { theme.folderGlyphs = ({}); } }
    }

    function setFolderGlyph(paths, name) {
        var m = DesktopFormat.cloneObj(folderGlyphs);
        for (var i = 0; i < paths.length; i++) {
            if (name === "") delete m[paths[i]];
            else m[paths[i]] = name;
        }
        folderGlyphs = m;
        AtomicFile.write(Paths.config("lerp/desktop-glyphs.json"), JSON.stringify(m));
    }

    function glyphIcon(color, glyph) {
        if (!glyph || glyph.indexOf("sym:") === 0 || glyph.indexOf("emoji:") === 0) return "";
        return Icons.cached("folder_color_" + folderPackColor(color) + "_" + glyph, app.iconSize);
    }

    function folderBaseIcon(color, px) {
        var sz = px || app.iconSize;
        if (color && folderPalette[color] !== undefined) {
            var pk = Icons.cached("folder_color_" + folderPackColor(color), sz);
            if (pk !== "") return pk;
            if (folderIconsReady) return Paths.fileUrl(folderDir + "/" + color + ".svg");
        }
        return app.dock && app.dock.iconSrc ? app.dock.iconSrc("folder", sz) : Icons.src("folder", sz);
    }

    function setFolderColor(paths, name) {
        var m = DesktopFormat.cloneObj(folderColors);
        for (var i = 0; i < paths.length; i++) {
            if (name === "none" || name === "") delete m[paths[i]];
            else m[paths[i]] = name;
        }
        folderColors = m;
        AtomicFile.write(Paths.config("lerp/desktop-colors.json"), JSON.stringify(m));
    }
}
