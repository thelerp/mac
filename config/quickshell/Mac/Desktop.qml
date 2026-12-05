import QtQuick
import LerpFiles
import Quickshell
import LerpCore
import "components/desktop"
import "components/desktop/DesktopFormat.js" as DesktopFormat

Scope {
    id: root
    property var hub: null
    readonly property var dock: hub ? hub.dock : null
    readonly property var bar: hub ? hub.bar : null
    readonly property string fam: dock ? dock.fontFamily : "Open Runde"
    readonly property color accent: dock ? dock.accent : "#0A84FF"
    readonly property bool darkMode: dock ? dock.darkMode : true
    readonly property int iconSize: dock ? Math.max(32, Math.min(128, Math.round(dock.desktopIconSize || 64))) : 64
    readonly property string home: Quickshell.env("HOME")
    readonly property string dir: XdgDirs.desktopDir

    function cloneObj(src) { return DesktopFormat.cloneObj(src); }
    function itemDisplayName(it) { return DesktopFormat.itemDisplayName(it); }
    function dirCountText(f) { return DesktopFormat.dirCountText(f, I18n.tr); }
    function dirPaths(sel) { return DesktopFormat.dirPaths(sel); }
    function humanSize(n) { return DesktopFormat.humanSize(n); }
    function fmtDate(sec) { return DesktopFormat.fmtDate(sec); }
    function kindOf(it, f) { return DesktopFormat.kindOf(it, f, I18n.tr); }

    DesktopFiles { id: filesModel; path: root.dir }

    readonly property bool enabled: dock ? dock.desktopIcons : true
    function screenSettings(name) { return DesktopLayout.screenMetrics(dock, name); }
    readonly property var enabledScreens: Quickshell.screens.filter(function (s) {
        return root.screenSettings(s.name).enabled;
    })

    readonly property var items: filesModel.entries
    onItemsChanged: {
        fileOps.requestThumbs(items);
        selectionStore.pruneForItems(items);
    }

    DesktopSelection { id: selectionStore; items: root.items }
    property alias selection: selectionStore.selection
    readonly property alias selectionCount: selectionStore.selectionCount
    function isSelected(path) { return selectionStore.isSelected(path); }
    function selectOnly(path) { selectionStore.selectOnly(path); }
    function selectAll() { selectionStore.selectAll(); }
    function clearSelection() { selectionStore.clearSelection(); }
    function toggleSelect(path) { selectionStore.toggleSelect(path); }
    function selectedItems() { return selectionStore.selectedItems(); }

    readonly property int cellW: Math.max(108, iconSize + 48)
    readonly property int cellH: iconSize + 52
    readonly property int gridTop: DesktopLayout.gridTop
    readonly property int gridBottom: DesktopLayout.gridBottom
    readonly property int gridSide: DesktopLayout.gridSide

    function layoutContext() {
        return { dock: dock, bar: bar, screens: Quickshell.screens };
    }
    function positionKey(screenName, name) { return DesktopLayout.positionKey(screenName, name); }
    function rectanglesOverlap(x, y, width, height, r, gap) {
        return DesktopLayout.rectanglesOverlap(x, y, width, height, r, gap);
    }
    function dockRect(screenName, screenW, screenH) {
        return DesktopLayout.dockRect(layoutContext(), screenName, screenW, screenH);
    }
    function barBottom() { return DesktopLayout.barBottom(layoutContext()); }
    function freeBottom(screenName, screenW, screenH, x0, x1) {
        return DesktopLayout.freeBottom(layoutContext(), screenName, screenW, screenH, x0, x1);
    }
    function blockers(screenName, screenW, screenH) {
        return DesktopLayout.blockers(layoutContext(), screenName, screenW, screenH);
    }
    function placeNear(w, h, px, py, screenName, screenW, screenH) {
        return DesktopLayout.placeNear(w, h, px, py, layoutContext(), screenName, screenW, screenH);
    }
    function collidesWithDock(x, y, screenName, screenW, screenH) {
        return DesktopLayout.collidesWithDock(layoutContext(), x, y, screenName, screenW, screenH);
    }
    function gridCells(screenW, screenH, screenName) {
        return DesktopLayout.gridCells(screenW, screenH, screenSettings(screenName));
    }
    function isCellFree(cell, screenName, screenW, screenH, occupied) {
        return DesktopLayout.isCellFree(layoutContext(), screenSettings(screenName), cell, screenName, screenW, screenH, occupied);
    }
    function computeLayout(screenName, screenW, screenH) {
        return DesktopLayout.computeLayout(layoutContext(), items, places, screenName, screenW, screenH);
    }
    function nearestFreePlace(name, screenName, x, y, screenW, screenH, layout) {
        return DesktopLayout.nearestFreePlace(layoutContext(), name, screenName, x, y, screenW, screenH, layout);
    }

    DesktopFolderTheme { id: folderTheme; app: root }
    property alias folderColors: folderTheme.folderColors
    property alias folderGlyphs: folderTheme.folderGlyphs
    readonly property alias folderPalette: folderTheme.folderPalette
    readonly property alias folderSwatches: folderTheme.folderSwatches
    readonly property alias extraFolderSwatches: folderTheme.extraFolderSwatches
    readonly property alias symbolSections: folderTheme.symbolSections
    readonly property alias emojiSections: folderTheme.emojiSections
    readonly property alias cacheHome: folderTheme.cacheHome
    readonly property alias folderDir: folderTheme.folderDir
    property alias folderIconsReady: folderTheme.folderIconsReady
    function folderSwatchByName(name) { return folderTheme.folderSwatchByName(name); }
    function folderTagColor(path) { return folderTheme.folderTagColor(path); }
    function folderBadgeKind(path) { return folderTheme.folderBadgeKind(path); }
    function folderBadgeEmoji(path) { return folderTheme.folderBadgeEmoji(path); }
    function folderBadgeColor(path) { return folderTheme.folderBadgeColor(path); }
    function folderPackColor(c) { return folderTheme.folderPackColor(c); }
    function folderSvg(c) { return folderTheme.folderSvg(c); }
    function writeFolderSvgs() { folderTheme.writeFolderSvgs(); }
    function setFolderGlyph(paths, name) { folderTheme.setFolderGlyph(paths, name); }
    function glyphIcon(color, glyph) { return folderTheme.glyphIcon(color, glyph); }
    function folderBaseIcon(color, px) { return folderTheme.folderBaseIcon(color, px); }
    function setFolderColor(paths, name) { folderTheme.setFolderColor(paths, name); }

    DesktopPlaceStore { id: placeStore; app: root }
    property alias places: placeStore.places
    function savePlaces() { placeStore.savePlaces(); }
    function setPlace(name, screenName, x, y) { placeStore.setPlace(name, screenName, x, y); }
    function setPlaces(screenName, byName) { placeStore.setPlaces(screenName, byName); }

    signal linkFinished(int code)
    signal pathPicked(string path)

    DesktopFileOps {
        id: fileOps
        app: root
        desktopFiles: filesModel
        onLinkFinished: code => root.linkFinished(code)
        onPathPicked: path => root.pathPicked(path)
    }
    property alias thumbs: fileOps.thumbs
    property alias thumbRevision: fileOps.thumbRevision
    property alias thumbRequest: fileOps.thumbRequest
    property alias info: fileOps.info
    property alias appIconNames: fileOps.appIconNames
    readonly property alias picking: fileOps.picking
    function requestThumbs(list) { fileOps.requestThumbs(list); }
    function loadInfo(it) { fileOps.loadInfo(it); }
    function linkFolder(path) { fileOps.linkFolder(path); }
    function pickFolder() { fileOps.pickFolder(); }
    function iconSourceFor(m) { return fileOps.iconSourceFor(m); }
    function appIcon(path) { return fileOps.appIcon(path); }
    function scan() { filesModel.refresh(); }
    function openItem(it) { fileOps.openItem(it); }
    function newFolder() { fileOps.newFolder(); }
    function combine(aPath, bPath) { fileOps.combine(aPath, bPath); }
    function moveInto(srcPath, folderPath) { fileOps.moveInto(srcPath, folderPath); }
    function moveMany(paths, folderPath) { fileOps.moveMany(paths, folderPath); }
    function trash(path) { fileOps.trash(path); }
    function trashMany(paths) { fileOps.trashMany(paths); }
    function renameItem(path, newName) { fileOps.renameItem(path, newName); }
    function compressItems(sel) { fileOps.compressItems(sel); }
    function duplicateItems(sel) { fileOps.duplicateItems(sel); }
    function makeAliases(sel) { fileOps.makeAliases(sel); }
    function copyItems(sel) { fileOps.copyItems(sel); }
    function shareItems(sel) { fileOps.shareItems(sel); }

    // Keep desktop layers mapped across workspace switches; fade per screen on fullscreen transitions only.
    readonly property var fullscreenNow: root.bar ? root.bar.screenFullscreen : ({})
    readonly property var hiddenScreens: {
        var now = root.fullscreenNow || ({}), out = {};
        for (var name in now) if (now[name] === true) out[name] = true;
        return out;
    }
    function revealFor(screenName) { return root.hiddenScreens[screenName] === true ? 0 : 1; }

    Variants {
        model: root.enabledScreens
        DesktopSurface {
            required property var modelData
            app: root
            screenInfo: modelData
        }
    }
}
