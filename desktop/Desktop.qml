pragma ComponentBehavior: Bound

import QtQuick
import Lerp.Files
import Quickshell
import Lerp.Core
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

    function cloneObj(src: var): var { return DesktopFormat.cloneObj(src); }
    function itemDisplayName(it: var): string { return DesktopFormat.itemDisplayName(it); }
    function dirCountText(f: var): string { return DesktopFormat.dirCountText(f, I18n.tr); }
    function dirPaths(sel: var): var { return DesktopFormat.dirPaths(sel); }
    function humanSize(n: real): string { return DesktopFormat.humanSize(n); }
    function fmtDate(sec: real): string { return DesktopFormat.fmtDate(sec); }
    function kindOf(it: var, f: var): string { return DesktopFormat.kindOf(it, f, I18n.tr); }

    DesktopFiles { id: filesModel; path: root.dir }

    readonly property bool enabled: dock ? dock.desktopIcons : true
    function screenSettings(name) { return DesktopLayout.screenMetrics(dock, name); }
    readonly property list<ShellScreen> enabledScreens: {
        var list = Quickshell.screens;
        var out = [];
        for (var i = 0; i < list.length; i++) {
            var s = list[i];
            if (root.screenSettings(s.name).enabled) out.push(s);
        }
        return out;
    }

    readonly property list<var> items: filesModel.entries
    onItemsChanged: {
        fileOps.requestThumbs(items);
        selectionStore.pruneForItems(items);
    }

    DesktopSelection { id: selectionStore; items: root.items }
    property alias selection: selectionStore.selection
    readonly property alias selectionCount: selectionStore.selectionCount
    function isSelected(path: string): bool { return selectionStore.isSelected(path); }
    function selectOnly(path: string): void { selectionStore.selectOnly(path); }
    function selectAll(): void { selectionStore.selectAll(); }
    function clearSelection(): void { selectionStore.clearSelection(); }
    function toggleSelect(path: string): void { selectionStore.toggleSelect(path); }
    function selectedItems(): var { return selectionStore.selectedItems(); }

    readonly property int cellW: Math.max(108, iconSize + 48)
    readonly property int cellH: iconSize + 52
    readonly property int gridTop: DesktopLayout.gridTop
    readonly property int gridBottom: DesktopLayout.gridBottom
    readonly property int gridSide: DesktopLayout.gridSide

    function layoutContext(): var {
        return { dock: dock, bar: bar, screens: Quickshell.screens };
    }
    function positionKey(screenName: string, name: string): string { return DesktopLayout.positionKey(screenName, name); }
    function rectanglesOverlap(x, y, width, height, r, gap) {
        return DesktopLayout.rectanglesOverlap(x, y, width, height, r, gap);
    }
    function dockRect(screenName, screenW, screenH) {
        return DesktopLayout.dockRect(layoutContext(), screenName, screenW, screenH);
    }
    function barBottom(): real { return DesktopLayout.barBottom(layoutContext()); }
    function freeBottom(screenName: string, screenW: real, screenH: real, x0: real, x1: real): real {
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
    function folderSwatchByName(name: string): var { return folderTheme.folderSwatchByName(name); }
    function folderTagColor(path: string): string { return folderTheme.folderTagColor(path); }
    function folderBadgeKind(path: string): string { return folderTheme.folderBadgeKind(path); }
    function folderBadgeEmoji(path: string): string { return folderTheme.folderBadgeEmoji(path); }
    function folderBadgeColor(path: string): color { return folderTheme.folderBadgeColor(path); }
    function folderPackColor(c: string): string { return folderTheme.folderPackColor(c); }
    function folderSvg(c: var): string { return folderTheme.folderSvg(c); }
    function writeFolderSvgs(): void { folderTheme.writeFolderSvgs(); }
    function setFolderGlyph(paths: var, name: string): void { folderTheme.setFolderGlyph(paths, name); }
    function glyphIcon(color: var, glyph: var): string { return folderTheme.glyphIcon(color, glyph); }
    function folderBaseIcon(color: var, px: real): string { return folderTheme.folderBaseIcon(color, px); }
    function setFolderColor(paths: var, name: string): void { folderTheme.setFolderColor(paths, name); }

    DesktopPlaceStore { id: placeStore; app: root }
    property alias places: placeStore.places
    function savePlaces(): void { placeStore.savePlaces(); }
    function setPlace(name: string, screenName: string, x: real, y: real): void { placeStore.setPlace(name, screenName, x, y); }
    function setPlaces(screenName: string, byName: var): void { placeStore.setPlaces(screenName, byName); }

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
    function requestThumbs(list: var): void { fileOps.requestThumbs(list); }
    function loadInfo(it: var): void { fileOps.loadInfo(it); }
    function linkFolder(path: string): void { fileOps.linkFolder(path); }
    function pickFolder(): void { fileOps.pickFolder(); }
    function iconSourceFor(m: var): string { return fileOps.iconSourceFor(m); }
    function appIcon(path: string): string { return fileOps.appIcon(path); }
    function scan(): void { filesModel.refresh(); }
    function openItem(it: var): void { fileOps.openItem(it); }
    function newFolder(): void { fileOps.newFolder(); }
    function combine(aPath: string, bPath: string): void { fileOps.combine(aPath, bPath); }
    function moveInto(srcPath: string, folderPath: string): void { fileOps.moveInto(srcPath, folderPath); }
    function moveMany(paths: var, folderPath: string): void { fileOps.moveMany(paths, folderPath); }
    function trash(path: string): void { fileOps.trash(path); }
    function trashMany(paths: var): void { fileOps.trashMany(paths); }
    function renameItem(path: string, newName: string): void { fileOps.renameItem(path, newName); }
    function compressItems(sel: var): void { fileOps.compressItems(sel); }
    function duplicateItems(sel: var): void { fileOps.duplicateItems(sel); }
    function makeAliases(sel: var): void { fileOps.makeAliases(sel); }
    function copyItems(sel: var): void { fileOps.copyItems(sel); }
    function shareItems(sel: var): void { fileOps.shareItems(sel); }

    readonly property bool gaming: GamingService.gaming
    readonly property var fullscreenNow: root.bar ? root.bar.screenFullscreen : ({})
    readonly property var hiddenScreens: {
        var now = root.fullscreenNow || ({}), out = {};
        for (var name in now) if (now[name] === true) out[name] = true;
        return out;
    }
    function revealFor(screenName: string): real {
        return (root.gaming || root.hiddenScreens[screenName] === true) ? 0 : 1;
    }

    Variants {
        model: root.enabledScreens
        DesktopSurface {
            required property ShellScreen modelData
            app: root
            screenInfo: modelData
        }
    }
}
