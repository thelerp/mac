import QtQuick
import Quickshell
import Quickshell.Io
import Lerp.Core
import Lerp.Files
import "DesktopFormat.js" as DesktopFormat

Scope {
    id: theme

    required property var app

    readonly property int appIconSize: app ? Number(app.iconSize) : 64
    readonly property string appHome: app ? String(app.home) : ""

    property var folderColors: ({})
    // Stored as "sym:<kind>", "emoji:<char>", or an icon-pack glyph name.
    property var folderGlyphs: ({})

    readonly property var folderPalette: DesktopFormat.FOLDER_PALETTE
    readonly property list<var> folderSwatches: DesktopFormat.FOLDER_SWATCHES
    readonly property list<var> extraFolderSwatches: DesktopFormat.EXTRA_FOLDER_SWATCHES
    readonly property list<var> symbolSections: DesktopFormat.SYMBOL_SECTIONS
    readonly property list<var> emojiSections: DesktopFormat.EMOJI_SECTIONS

    readonly property string cacheHome: Quickshell.env("XDG_CACHE_HOME") || (appHome + "/.cache")
    readonly property string folderDir: cacheHome + "/lerp/desktop-folders"
    property bool folderIconsReady: false

    function folderSwatchByName(name: var): var { return DesktopFormat.folderSwatchByName(name); }

    function folderTagColor(path: string): string {
        var sw = folderSwatchByName(folderColors[path]);
        return sw ? String(sw.color) : "";
    }

    function folderBadgeKind(path: string): string {
        var g = String(folderGlyphs[path] || "");
        return g.indexOf("sym:") === 0 ? g.substring(4) : "";
    }

    function folderBadgeEmoji(path: string): string {
        var g = String(folderGlyphs[path] || "");
        return g.indexOf("emoji:") === 0 ? g.substring(6) : "";
    }

    function folderBadgeColor(path: string): color {
        var pal = folderPalette;
        var p = pal[folderColors[path] || "blue"] || pal["blue"];
        return p[4] || Qt.rgba(0, 0, 0, 0.34);
    }

    function folderPackColor(c: var): string { return DesktopFormat.folderPackColor(c); }
    function folderSvg(c: var): string { return DesktopFormat.folderSvg(c); }

    function writeFolderSvgs(): void {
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

    function setFolderGlyph(paths: list<string>, name: string): void {
        var removeSet = {};
        if (name === "") {
            for (var r = 0; r < paths.length; r++) removeSet[paths[r]] = true;
        }
        var m = {};
        for (var k in folderGlyphs) {
            if (!removeSet[k]) m[k] = folderGlyphs[k];
        }
        if (name !== "") {
            for (var i = 0; i < paths.length; i++) m[paths[i]] = name;
        }
        folderGlyphs = m;
        AtomicFile.write(Paths.config("lerp/desktop-glyphs.json"), JSON.stringify(m));
    }

    function glyphIcon(color: var, glyph: var): string {
        if (!glyph) return "";
        var g = String(glyph);
        if (g.indexOf("sym:") === 0 || g.indexOf("emoji:") === 0) return "";
        return Icons.cached("folder_color_" + folderPackColor(color) + "_" + g, appIconSize);
    }

    function folderBaseIcon(color: var, px: real): string {
        var sz = px || appIconSize;
        if (color && folderPalette[color] !== undefined) {
            var pk = Icons.cached("folder_color_" + folderPackColor(color), sz);
            if (pk !== "") return pk;
            if (folderIconsReady) return Paths.fileUrl(folderDir + "/" + color + ".svg");
        }
        var d = app ? app.dock : null;
        return d && d.iconSrc ? d.iconSrc("folder", sz) : Icons.src("folder", sz);
    }

    function setFolderColor(paths: list<string>, name: string): void {
        var clear = name === "none" || name === "";
        var removeSet = {};
        if (clear) {
            for (var r = 0; r < paths.length; r++) removeSet[paths[r]] = true;
        }
        var m = {};
        for (var k in folderColors) {
            if (!removeSet[k]) m[k] = folderColors[k];
        }
        if (!clear) {
            for (var i = 0; i < paths.length; i++) m[paths[i]] = name;
        }
        folderColors = m;
        AtomicFile.write(Paths.config("lerp/desktop-colors.json"), JSON.stringify(m));
    }
}
