pragma ComponentBehavior: Bound
import QtQuick
import UI
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Lerp.Core

Scope {
    id: screenScope

    required property var app
    required property ShellScreen screenInfo

    readonly property bool darkMode: app ? Boolean(app.darkMode) : true
    readonly property string fam: app ? String(app.fam) : "Open Runde"
    readonly property color accent: app ? app.accent : "#0A84FF"
    readonly property real labelK: (app && app.dock) ? Number(app.dock.labelK) : 1
    readonly property bool picking: app ? Boolean(app.picking) : false
    readonly property int selectionCount: app ? Number(app.selectionCount) : 0
    readonly property list<var> desktopItems: app ? app.items : []

    property bool ctxActive: false
    property bool ctxHasPending: false
    property var ctxPendingItem: null
    property real ctxPendingX: 0
    property real ctxPendingY: 0
    property bool ctxOpen: false
    readonly property var ctxObj: ctxLoader.item

    function extractPaths(list: list<var>): list<string> {
        var out = [];
        if (!list) return out;
        for (var i = 0; i < list.length; i++) out.push(String(list[i].path));
        return out;
    }

    function showCtx(targetItem: var, x: real, y: real): void {
        ctxPendingItem = targetItem;
        ctxPendingX = x;
        ctxPendingY = y;
        ctxHasPending = true;
        ctxActive = true;
        if (ctxObj && ctxHasPending) {
            var it = ctxPendingItem;
            var px = ctxPendingX;
            var py = ctxPendingY;
            ctxHasPending = false;
            ctxPendingItem = null;
            ctxObj.show(it, px, py);
            ctxOpen = Boolean(ctxObj.open);
        }
    }

    function closeCtx(): void {
        ctxHasPending = false;
        ctxPendingItem = null;
        if (ctxObj) ctxObj.item = undefined;
        if (!ctxObj || !ctxObj.visible) ctxActive = false;
    }

    function maybeUnloadCtx(): void {
        if (!ctxObj || (!ctxObj.visible && !ctxOpen && !ctxHasPending))
            ctxActive = false;
    }

    function handleCtxAction(actionKey: string, item: var, sel: list<var>): void {
        switch (actionKey) {
        case "open":
            if (item && sel) {
                for (var i = 0; i < sel.length; i++) app.openItem(sel[i]);
            }
            break;
        case "info":      if (item) w.openPreview(item); break;
        case "ql":        if (item) { if (item.kind === "Image") w.openPic(item); else w.openPreview(item); } break;
        case "rename":    if (item) w.openRename(item); break;
        case "compress":  if (item) app.compressItems(sel); break;
        case "duplicate": if (item) app.duplicateItems(sel); break;
        case "alias":     if (item) app.makeAliases(sel); break;
        case "link":      w.openLink(); break;
        case "settings":  Surfaces.openSettings("dock"); break;
        case "glyph":     w.openGlyph(app.dirPaths(sel)); break;
        case "copy":      if (item) app.copyItems(sel); break;
        case "share":     if (item) app.shareItems(sel); break;
        case "trash":     if (item) app.trashMany(extractPaths(sel)); break;
        case "newfolder": app.newFolder(); break;
        case "wallpaper": Surfaces.openSettings("wallpaper"); break;
        }
    }

    PanelWindow {
        id: w
        readonly property ShellScreen modelData: screenScope.screenInfo
        screen: screenScope.screenInfo
        readonly property var metrics: screenScope.app.screenSettings(modelData.name)
        readonly property int iconSize: metrics.iconSize
        readonly property int cellW: metrics.cellW
        readonly property int cellH: metrics.cellH
        readonly property bool primaryScreen: {
            var ps = DisplayService.primaryScreen();
            if (ps && ps.name) return modelData.name === ps.name;
            return Quickshell.screens.length > 0 && modelData.name === Quickshell.screens[0].name;
        }
        property var layoutMap: {
            var _items = screenScope.desktopItems.length, _places = screenScope.app.places;
            return screenScope.app.computeLayout(modelData.name, width, height);
        }
        property int hyprMonitorRev: 0
        readonly property HyprlandMonitor hyprMonitor: {
            void hyprMonitorRev;
            return Hyprland.monitorFor(screenScope.screenInfo);
        }
        readonly property HyprlandWorkspace activeWs: hyprMonitor ? hyprMonitor.activeWorkspace : null
        readonly property bool workspaceFullscreen: activeWs !== null && activeWs.hasFullscreen === true
        readonly property bool occluded: GamingService.gaming || workspaceFullscreen
        readonly property bool dragging: dragActive || marqueeActive
        readonly property bool interactiveOpen: sheetOpen
            || renameActive || previewActive || picActive || glyphActive || linkActive
            || screenScope.ctxOpen || screenScope.ctxHasPending
            || dragging

        visible: !occluded || interactiveOpen
        anchors { top: true; bottom: true; left: true; right: true }

        Connections {
            target: Hyprland.monitors
            function onValuesChanged(): void { w.hyprMonitorRev += 1; }
        }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.namespace: "lerp-desktop"
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.keyboardFocus: (w.sheetOpen && !screenScope.picking) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

        readonly property var renameObj: renameLoader.item
        readonly property var previewObj: previewLoader.item
        readonly property var picObj: picLoader.item
        readonly property var glyphObj: glyphLoader.item
        readonly property var linkObj: linkLoader.item

        readonly property real picMaxW: Math.round(w.width * 0.54) - 2 * Math.round(14 * screenScope.labelK)
        readonly property real picMaxH: Math.round(w.height * 0.58) - Math.round(44 * screenScope.labelK) - Math.round(26 * screenScope.labelK) - Math.round(14 * screenScope.labelK) - Math.round(4 * screenScope.labelK)

        property bool renameActive: false
        property var renamePending: null
        property bool renameOpen: false
        property var renameItem: null

        property bool previewActive: false
        property var previewPending: null
        property bool previewOpen: false

        property bool picActive: false
        property var picPending: null
        property bool picWaiting: false
        property bool picOpen: false

        property bool glyphActive: false
        property var glyphPending: null
        property bool glyphOpen: false

        property bool linkActive: false
        property bool linkPending: false
        property bool linkOpen: false

        readonly property bool sheetOpen: renameOpen || previewOpen || picOpen || linkOpen || glyphOpen
        readonly property bool sheetNeedsLayerFocus: (previewOpen || picOpen || glyphOpen) && !renameOpen && !linkOpen && !screenScope.picking
        onSheetNeedsLayerFocusChanged: if (sheetNeedsLayerFocus) iconLayer.forceActiveFocus()

        function openRename(it: var): void {
            if (!it || !layoutMap[it.name]) return;
            renamePending = it;
            renameActive = true;
            if (renameObj && renamePending) {
                var target = renamePending;
                renamePending = null;
                renameObj.begin(target);
                renameOpen = Boolean(renameObj.open);
                renameItem = renameObj.item;
            }
        }
        function commitRename(): void {
            renamePending = null;
            if (renameObj) renameObj.commit();
            else renameActive = false;
        }
        function cancelRename(): void {
            renamePending = null;
            if (renameObj) renameObj.cancel();
            renameActive = false;
        }
        function maybeUnloadRename(): void {
            if (!renameLoader.item || (!renameOpen && !renamePending))
                renameActive = false;
        }

        function openPreview(it: var): void {
            if (!it) return;
            previewPending = it;
            previewActive = true;
            if (previewObj && previewPending) {
                var target = previewPending;
                previewPending = null;
                previewObj.begin(target);
                previewOpen = Boolean(previewObj.open);
            }
        }
        function maybeUnloadPreview(): void {
            if (!previewObj || (!previewObj.visible && !previewOpen && !previewObj.pending && !previewPending))
                previewActive = false;
        }

        function openPic(it: var): void {
            if (!it) return;
            picPending = it;
            picActive = true;
            if (picObj && picPending) {
                var target = picPending;
                picPending = null;
                beginPic(target);
            }
        }
        function beginPic(it: var): void {
            var sh = picObj;
            if (!sh || !it) return;
            sh.item = it;
            var url = Paths.fileUrl(String(it.path));
            picWaiting = true;
            picPendTimer.restart();
            picFreeTimer.stop();
            var curSrc = String(sh.source);
            if (curSrc === url && sh.loaded) { openPicNow(); return; }
            if (curSrc === url && sh.status === Image.Error) { fallbackPic(); return; }
            sh.source = url;
        }
        function openPicNow(): void {
            var sh = picObj;
            picWaiting = false;
            picPendTimer.stop();
            if (!sh) return;
            placeSheet(sh);
            sh.open = true;
            picOpen = true;
        }
        function fallbackPic(): void {
            var sh = picObj;
            var it = sh ? sh.item : null;
            picWaiting = false;
            picPendTimer.stop();
            if (it) openPreview(it);
            if (!sh || (!picOpen && !sh.visible && !picPending))
                Qt.callLater(maybeUnloadPic);
        }
        function maybeUnloadPic(): void {
            if (!picObj || (!picObj.visible && !picOpen && !picWaiting && !picPending))
                picActive = false;
        }

        function openGlyph(paths: list<string>): void {
            if (!paths || paths.length === 0) return;
            glyphPending = paths;
            glyphActive = true;
            if (glyphObj && glyphPending) {
                var target = glyphPending;
                glyphPending = null;
                glyphObj.begin(target);
                glyphOpen = Boolean(glyphObj.open);
            }
        }
        function maybeUnloadGlyph(): void {
            if (!glyphObj || (!glyphObj.visible && !glyphOpen && !glyphPending))
                glyphActive = false;
        }

        function openLink(): void {
            linkPending = true;
            linkActive = true;
            if (linkObj && linkPending) {
                linkPending = false;
                linkObj.begin();
                linkOpen = Boolean(linkObj.open);
            }
        }
        function closeLink(): void {
            linkPending = false;
            if (linkObj) linkObj.open = false;
            if (!linkObj || !linkObj.visible) linkActive = false;
        }
        function maybeUnloadLink(): void {
            if (!linkObj || (!linkObj.visible && !linkOpen && !linkPending))
                linkActive = false;
        }

        function closeSheets(): void {
            cancelRename();
            previewPending = null;
            if (previewObj) {
                previewObj.pending = false;
                previewObj.open = false;
            }
            if (!previewObj || !previewObj.visible) previewActive = false;
            picPending = null;
            picWaiting = false;
            picPendTimer.stop();
            if (picObj) picObj.open = false;
            if (!picObj || !picObj.visible) picActive = false;
            closeLink();
            glyphPending = null;
            if (glyphObj) glyphObj.open = false;
            if (!glyphObj || !glyphObj.visible) glyphActive = false;
        }

        Timer {
            id: picPendTimer
            interval: 3000
            onTriggered: w.fallbackPic()
        }
        Timer {
            id: picFreeTimer
            interval: 600
            onTriggered: {
                if (w.picObj && !w.picOpen && !w.picWaiting)
                    w.picObj.source = "";
            }
        }

        Connections {
            target: Hyprland
            function onRawEvent(ev: HyprlandEvent): void {
                if (!ev) return;
                var n = ev.name;
                var wsSwitch = (n === "workspace" || n === "workspacev2" || n === "activespecial");
                var winFocus = (n === "openwindow") || (n === "activewindow" && ev.data && ev.data !== ",");
                if (!wsSwitch && !winFocus) return;
                if (screenScope.ctxOpen) screenScope.closeCtx();
                if (w.renameOpen) w.cancelRename();
                if (w.linkOpen && !screenScope.picking) w.closeLink();
                if (wsSwitch && w.sheetOpen) w.closeSheets();
            }
        }

        function placeSheet(sh: var): void {
            var top = screenScope.app.barBottom() + 8;
            var bottom = screenScope.app.freeBottom(modelData.name, width, height, (width - sh.width) / 2, (width + sh.width) / 2) - 8;
            var p = screenScope.app.placeNear(sh.width, sh.height, (width - sh.width) / 2, top + Math.max(0, (bottom - top - sh.height) / 2) - 16, modelData.name, width, height);
            sh.x = p.x; sh.y = p.y;
        }

        function placeCustomize(sh: var, paths: list<string>): void {
            var name = "";
            var list = screenScope.desktopItems;
            if (paths && paths.length > 0) {
                var targetPath = paths[0];
                for (var i = 0; i < list.length; i++) {
                    if (list[i].path === targetPath) { name = String(list[i].name); break; }
                }
            }
            var anchor = name !== "" ? layoutMap[name] : null;
            if (!anchor) { placeSheet(sh); return; }
            var W = width, H = height, n = modelData.name;
            var gap = Math.round(12 * screenScope.labelK);
            var leftOpt = screenScope.app.placeNear(sh.width, sh.height, anchor.x - sh.width - gap, anchor.y - 4, n, W, H);
            var rightOpt = screenScope.app.placeNear(sh.width, sh.height, anchor.x + w.cellW + gap, anchor.y - 4, n, W, H);
            var chosen = (anchor.x - sh.width - gap >= 8 && leftOpt.score <= rightOpt.score) ? leftOpt : rightOpt;
            sh.x = chosen.x; sh.y = chosen.y;
        }

        property bool dragActive: false
        property real dragDX: 0
        property real dragDY: 0
        property string dropPath: ""
        property bool marqueeActive: false
        property real mqX0: 0
        property real mqY0: 0
        property real mqX1: 0
        property real mqY1: 0

        function iconAt(x: real, y: real): var {
            var list = screenScope.desktopItems;
            for (var i = 0; i < list.length; i++) {
                var it = list[i];
                var p = layoutMap[it.name];
                if (p && x >= p.x + 4 && x <= p.x + w.cellW - 4 && y >= p.y + 2 && y <= p.y + w.cellH - 2) return it;
            }
            return null;
        }

        function itemsInRect(x0: real, y0: real, x1: real, y1: real): list<var> {
            var l = Math.min(x0, x1), r = Math.max(x0, x1), t = Math.min(y0, y1), b = Math.max(y0, y1), out = [];
            var list = screenScope.desktopItems;
            for (var i = 0; i < list.length; i++) {
                var it = list[i];
                var p = layoutMap[it.name];
                if (!p) continue;
                var bx = p.x + (w.cellW - (w.iconSize + 16)) / 2, bw = w.iconSize + 16;
                if (bx < r && bx + bw > l && p.y < b && p.y + w.cellH - 8 > t) out.push(it);
            }
            return out;
        }

        // Separate keyboard cursor avoids disrupting sheet focus order.
        property bool gridKeys: false
        property int iconFocus: -1

        function focusIcon(i: int): void {
            if (i < 0 || i >= screenScope.desktopItems.length) return;
            var d = iconRepeater.itemAt(i) as DesktopIcon;
            if (!d || !d.item) return;
            iconFocus = i;
            screenScope.app.selectOnly(d.item.path);
            d.forceActiveFocus();
        }

        // Drop delegate focus so Return cannot reactivate after Escape.
        function clearIconFocus(): void {
            if (iconFocus >= 0) {
                var d = iconRepeater.itemAt(iconFocus);
                if (d) d.focus = false;
            }
            iconFocus = -1;
            gridKeys = false;
        }

        function stepIcon(dx: int, dy: int): void {
            var list = screenScope.desktopItems;
            var n = list.length;
            if (n === 0) return;
            if (iconFocus < 0 || iconFocus >= n) { focusIcon(0); return; }
            var p = layoutMap[list[iconFocus].name];
            if (!p) { focusIcon(0); return; }
            var best = -1, bestScore = Infinity;
            for (var i = 0; i < n; i++) {
                if (i === iconFocus) continue;
                var q = layoutMap[list[i].name];
                if (!q) continue;
                var along = dx !== 0 ? q.x - p.x : q.y - p.y;
                if (dx > 0 ? along <= 1 : dx < 0 ? along >= -1 : false) continue;
                if (dy > 0 ? along <= 1 : dy < 0 ? along >= -1 : false) continue;
                var across = dx !== 0 ? Math.abs(q.y - p.y) : Math.abs(q.x - p.x);
                var score = Math.abs(along) + across * 0.6;
                if (score < bestScore) { bestScore = score; best = i; }
            }
            if (best >= 0) focusIcon(best);
        }

        function itemIndex(path: string): int {
            var list = screenScope.desktopItems;
            for (var i = 0; i < list.length; i++)
                if (list[i].path === path) return i;
            return -1;
        }

        function finishDrag(px: real, py: real): void {
            var sel = screenScope.app.selectedItems();
            var moved = [];
            for (var m = 0; m < sel.length; m++) {
                if (layoutMap[sel[m].name]) moved.push(sel[m]);
            }
            var dx = dragDX, dy = dragDY;
            dragActive = false; dragDX = 0; dragDY = 0; dropPath = "";
            if (moved.length === 0) return;
            var target = iconAt(px, py);
            if (target && screenScope.app.isSelected(target.path)) target = null;
            if (target && target.isDir) { screenScope.app.moveMany(screenScope.extractPaths(moved), target.path); return; }
            if (target && moved.length === 1) { screenScope.app.combine(moved[0].path, target.path); return; }

            var movedSet = {};
            var start = {};
            for (var i = 0; i < moved.length; i++) {
                var nm = moved[i].name;
                movedSet[nm] = true;
                start[nm] = layoutMap[nm];
            }
            var layout = {};
            for (var k in layoutMap) {
                if (!movedSet[k]) layout[k] = layoutMap[k];
            }
            var result = {}, any = false;
            for (var j = 0; j < moved.length; j++) {
                var n = moved[j].name, o = start[n];
                var f = screenScope.app.nearestFreePlace(n, modelData.name, o.x + dx, o.y + dy, width, height, layout);
                if (f) { layout[n] = f; result[n] = { x: f.x, y: f.y }; any = true; }
                else layout[n] = o;
            }
            if (any) screenScope.app.setPlaces(modelData.name, result);
        }

        Item {
            id: iconLayer
            anchors.fill: parent
            opacity: w.interactiveOpen ? 1 : (w.visible ? screenScope.app.revealFor(w.modelData.name) : 0)
            Behavior on opacity {
                enabled: w.visible
                NumberAnimation { duration: Settings.bar.reduceMotion === true ? 0 : 120; easing.type: Easing.OutCubic }
            }
            focus: w.gridKeys || w.sheetNeedsLayerFocus
            Keys.onPressed: (e) => {
                var ctrl = (e.modifiers & Qt.ControlModifier) !== 0;
                var shift = (e.modifiers & Qt.ShiftModifier) !== 0;

                if (e.key === Qt.Key_Escape) {
                    if (screenScope.ctxOpen) screenScope.closeCtx();
                    else if (w.sheetOpen) w.closeSheets();
                    else { screenScope.app.clearSelection(); w.clearIconFocus(); }
                    e.accepted = true;
                    return;
                }
                if (e.key === Qt.Key_Space && (w.previewOpen || w.picOpen)) {
                    w.closeSheets();
                    e.accepted = true;
                    return;
                }
                if (w.sheetOpen || screenScope.ctxOpen) return;

                var sel = screenScope.app.selectedItems();
                if (e.key === Qt.Key_Left) { w.stepIcon(-1, 0); e.accepted = true; }
                else if (e.key === Qt.Key_Right) { w.stepIcon(1, 0); e.accepted = true; }
                else if (e.key === Qt.Key_Up) { w.stepIcon(0, -1); e.accepted = true; }
                else if (e.key === Qt.Key_Down) { w.stepIcon(0, 1); e.accepted = true; }
                else if (e.key === Qt.Key_Space && sel.length === 1) {
                    if (sel[0].kind === "Image") w.openPic(sel[0]);
                    else w.openPreview(sel[0]);
                    e.accepted = true;
                }
                else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && sel.length > 0) {
                    for (var i = 0; i < sel.length; i++) screenScope.app.openItem(sel[i]);
                    w.clearIconFocus();
                    e.accepted = true;
                }
                else if ((e.key === Qt.Key_Delete || (ctrl && e.key === Qt.Key_Backspace)) && sel.length > 0) {
                    screenScope.app.trashMany(screenScope.extractPaths(sel));
                    w.clearIconFocus();
                    e.accepted = true;
                }
                else if (e.key === Qt.Key_F2 && sel.length === 1) {
                    w.openRename(sel[0]);
                    e.accepted = true;
                }
                else if (ctrl && e.key === Qt.Key_A) {
                    screenScope.app.selectAll();
                    e.accepted = true;
                }
                else if (ctrl && e.key === Qt.Key_C && sel.length > 0) {
                    screenScope.app.copyItems(sel);
                    e.accepted = true;
                }
                else if (ctrl && e.key === Qt.Key_D && sel.length > 0) {
                    screenScope.app.duplicateItems(sel);
                    e.accepted = true;
                }
                else if (ctrl && e.key === Qt.Key_I && sel.length === 1) {
                    w.openPreview(sel[0]);
                    e.accepted = true;
                }
                else if (ctrl && shift && e.key === Qt.Key_N) {
                    screenScope.app.newFolder();
                    e.accepted = true;
                }
                else if ((e.key === Qt.Key_Menu || (shift && e.key === Qt.Key_F10)) && sel.length > 0) {
                    var pos = w.layoutMap[sel[0].name];
                    screenScope.showCtx(sel[0], pos ? pos.x + w.cellW / 2 : w.width / 2, pos ? pos.y + w.cellH / 2 : w.height / 2);
                    e.accepted = true;
                }
            }
            Keys.onTabPressed: (e) => {
                var n = screenScope.desktopItems.length;
                w.focusIcon(n === 0 ? -1 : (w.iconFocus >= 0 ? (w.iconFocus + 1) % n : 0));
                e.accepted = true;
            }
            Keys.onBacktabPressed: (e) => {
                var n = screenScope.desktopItems.length;
                w.focusIcon(n === 0 ? -1 : (w.iconFocus >= 0 ? (w.iconFocus - 1 + n) % n : n - 1));
                e.accepted = true;
            }

            MouseArea {
                id: ptr
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                property real px: 0
                property real py: 0
                property bool addMode: false
                property var pressedItem: null
                property string pressedPath: ""
                property string collapseTo: ""
                property var baseSel: ({})
                property bool moved: false

                onPressed: mouse => {
                    px = mouse.x; py = mouse.y; moved = false; collapseTo = "";
                    addMode = (mouse.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) !== 0;
                    var hit = w.iconAt(mouse.x, mouse.y);
                    pressedItem = hit;
                    pressedPath = hit ? String(hit.path) : "";
                    if (mouse.button === Qt.LeftButton) {
                        w.gridKeys = true;
                        iconLayer.forceActiveFocus();
                        w.iconFocus = pressedPath !== "" ? w.itemIndex(pressedPath) : -1;
                    }
                    if (mouse.button === Qt.RightButton) {
                        if (pressedPath !== "") { if (!screenScope.app.isSelected(pressedPath)) screenScope.app.selectOnly(pressedPath); }
                        else screenScope.app.clearSelection();
                        screenScope.showCtx(pressedItem, mouse.x, mouse.y);
                        return;
                    }
                    screenScope.closeCtx();
                    if (pressedPath !== "") {
                        if (addMode) screenScope.app.toggleSelect(pressedPath);
                        else if (!screenScope.app.isSelected(pressedPath)) screenScope.app.selectOnly(pressedPath);
                        else if (screenScope.selectionCount > 1) collapseTo = pressedPath;
                    } else {
                        baseSel = addMode ? screenScope.app.selection : ({});
                        if (!addMode) screenScope.app.clearSelection();
                    }
                }
                onPositionChanged: mouse => {
                    if (!pressed || !(mouse.buttons & Qt.LeftButton)) return;
                    if (!moved && Math.abs(mouse.x - px) + Math.abs(mouse.y - py) < 6) return;
                    moved = true;
                    if (pressedPath !== "") {
                        if (!screenScope.app.isSelected(pressedPath)) return;
                        w.dragActive = true;
                        w.dragDX = mouse.x - px;
                        w.dragDY = mouse.y - py;
                        var t = w.iconAt(mouse.x, mouse.y);
                        var tPath = t ? String(t.path) : "";
                        w.dropPath = (tPath !== "" && !screenScope.app.isSelected(tPath) && (t.isDir || screenScope.selectionCount === 1)) ? tPath : "";
                    } else {
                        w.marqueeActive = true;
                        w.mqX0 = px; w.mqY0 = py; w.mqX1 = mouse.x; w.mqY1 = mouse.y;
                        var hit = w.itemsInRect(px, py, mouse.x, mouse.y), m = screenScope.app.cloneObj(baseSel);
                        for (var i = 0; i < hit.length; i++) m[hit[i].path] = true;
                        screenScope.app.selection = m;
                    }
                }
                onReleased: mouse => {
                    if (w.dragActive) w.finishDrag(mouse.x, mouse.y);
                    else if (!moved && collapseTo !== "") screenScope.app.selectOnly(collapseTo);
                    w.marqueeActive = false;
                    pressedItem = null;
                    pressedPath = "";
                }
                onCanceled: { w.dragActive = false; w.dragDX = 0; w.dragDY = 0; w.dropPath = ""; w.marqueeActive = false; pressedItem = null; pressedPath = ""; }
                onDoubleClicked: mouse => {
                    if (mouse.button !== Qt.LeftButton || addMode) return;
                    var it = w.iconAt(mouse.x, mouse.y);
                    if (it) { screenScope.app.openItem(it); w.clearIconFocus(); }
                }
            }

            Repeater {
                id: iconRepeater
                model: screenScope.desktopItems
                delegate: DesktopIcon {
                    required property var modelData
                    readonly property var place: w.layoutMap[modelData.name] || null
                    readonly property bool moving: w.dragActive && selected
                    visible: place !== null
                    x: (place ? place.x : 0) + (moving ? w.dragDX : 0)
                    y: (place ? place.y : 0) + (moving ? w.dragDY : 0)
                    width: w.cellW; height: w.cellH
                    z: moving ? 10 : 1
                    item: modelData
                    fam: screenScope.fam
                    accent: screenScope.accent
                    iconSize: w.iconSize
                    selected: screenScope.app.isSelected(modelData.path)
                    renaming: w.renameOpen && w.renameItem !== null && w.renameItem.path === modelData.path
                    dropTarget: w.dropPath === modelData.path
                    dragging: moving
                    source: screenScope.app.iconSourceFor(modelData)
                    hasTag: modelData.isDir && screenScope.app.folderTagColor(modelData.path) !== ""
                    tagColor: screenScope.app.folderTagColor(modelData.path) || "transparent"
                    badgeKind: modelData.isDir ? screenScope.app.folderBadgeKind(modelData.path) : ""
                    badgeEmoji: modelData.isDir ? screenScope.app.folderBadgeEmoji(modelData.path) : ""
                    badgeColor: screenScope.app.folderBadgeColor(modelData.path)
                    keyboardFocusable: true
                    onActivated: { screenScope.app.openItem(modelData); w.clearIconFocus(); }
                }
            }

            Repeater {
                model: w.primaryScreen ? Plugins.desktopWidgets : []
                delegate: PluginLoader {
                    id: desktopPlugin
                    required property var modelData
                    readonly property var cfg: (modelData.manifest && modelData.manifest.desktopWidget) || ({})
                    x: cfg.x !== undefined ? Number(cfg.x) : 40
                    y: cfg.y !== undefined ? Number(cfg.y) : 40
                    width: cfg.width !== undefined ? Math.max(40, Number(cfg.width)) : 280
                    height: cfg.height !== undefined ? Math.max(40, Number(cfg.height)) : 160
                    z: 6
                    descriptor: modelData
                    entryUrl: modelData.desktopEntryUrl
                    fillItem: true
                }
            }

            Rectangle {
                visible: w.marqueeActive
                x: Math.min(w.mqX0, w.mqX1); y: Math.min(w.mqY0, w.mqY1)
                width: Math.abs(w.mqX1 - w.mqX0); height: Math.abs(w.mqY1 - w.mqY0)
                radius: 4
                color: Qt.rgba(1, 1, 1, 0.12)
                border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.45)
                z: 5
            }

            MouseArea {
                anchors.fill: parent
                z: 55
                visible: w.sheetOpen
                enabled: w.sheetOpen && !screenScope.picking
                acceptedButtons: Qt.AllButtons
                onPressed: {
                    if (w.renameOpen) w.commitRename();
                    else w.closeSheets();
                }
            }

            Loader {
                id: renameLoader
                z: 60
                active: w.renameActive
                onActiveChanged: {
                    if (active)
                        setSource(Qt.resolvedUrl("DesktopInlineRename.qml"), {
                            app: screenScope.app,
                            surface: w
                        });
                    else {
                        w.renameOpen = false;
                        w.renameItem = null;
                        setSource("");
                    }
                }
                onLoaded: {
                    if (w.renamePending && w.renameObj) {
                        var target = w.renamePending;
                        w.renamePending = null;
                        w.renameObj.begin(target);
                        w.renameOpen = Boolean(w.renameObj.open);
                        w.renameItem = w.renameObj.item;
                    }
                }
            }
            Connections {
                target: renameLoader.item
                ignoreUnknownSignals: true
                function onCommitRequested(path: string, newName: string): void {
                    screenScope.app.renameItem(path, newName);
                }
                function onOpenChanged(): void {
                    var sh = w.renameObj;
                    var isOpen = Boolean(sh && sh.open);
                    w.renameOpen = isOpen;
                    if (sh && !isOpen && !w.renamePending)
                        Qt.callLater(w.maybeUnloadRename);
                }
                function onItemChanged(): void {
                    var sh = w.renameObj;
                    w.renameItem = sh ? sh.item : null;
                }
            }

            Loader {
                id: previewLoader
                z: 60
                active: w.previewActive
                onActiveChanged: {
                    if (active)
                        setSource(Qt.resolvedUrl("DesktopPreviewSheet.qml"), {
                            app: screenScope.app,
                            dark: screenScope.darkMode,
                            fam: screenScope.fam,
                            k: screenScope.labelK
                        });
                    else {
                        w.previewOpen = false;
                        setSource("");
                    }
                }
                onLoaded: {
                    if (w.previewPending && w.previewObj) {
                        var target = w.previewPending;
                        w.previewPending = null;
                        w.previewObj.begin(target);
                        w.previewOpen = Boolean(w.previewObj.open);
                    }
                }
            }
            Binding { target: previewLoader.item; property: "dark"; value: screenScope.darkMode; when: previewLoader.item !== null }
            Binding { target: previewLoader.item; property: "fam"; value: screenScope.fam; when: previewLoader.item !== null }
            Binding { target: previewLoader.item; property: "k"; value: screenScope.labelK; when: previewLoader.item !== null }
            Connections {
                target: previewLoader.item
                ignoreUnknownSignals: true
                function onPlacementNeeded(): void {
                    if (w.previewObj) w.placeSheet(w.previewObj);
                }
                function onOpenChanged(): void {
                    var sh = w.previewObj;
                    w.previewOpen = Boolean(sh && sh.open);
                }
                function onVisibleChanged(): void {
                    var sh = w.previewObj;
                    if (sh && !sh.visible && !w.previewOpen && !sh.pending && !w.previewPending)
                        Qt.callLater(w.maybeUnloadPreview);
                }
            }

            Loader {
                id: picLoader
                z: 60
                active: w.picActive
                onActiveChanged: {
                    if (active)
                        setSource(Qt.resolvedUrl("../../PictureSheet.qml"), {
                            dark: screenScope.darkMode,
                            fam: screenScope.fam,
                            k: screenScope.labelK,
                            maxW: w.picMaxW,
                            maxH: w.picMaxH
                        });
                    else {
                        w.picOpen = false;
                        w.picWaiting = false;
                        picPendTimer.stop();
                        picFreeTimer.stop();
                        setSource("");
                    }
                }
                onLoaded: {
                    if (w.picPending) {
                        var target = w.picPending;
                        w.picPending = null;
                        w.beginPic(target);
                    }
                }
            }
            Binding { target: picLoader.item; property: "dark"; value: screenScope.darkMode; when: picLoader.item !== null }
            Binding { target: picLoader.item; property: "fam"; value: screenScope.fam; when: picLoader.item !== null }
            Binding { target: picLoader.item; property: "k"; value: screenScope.labelK; when: picLoader.item !== null }
            Binding { target: picLoader.item; property: "maxW"; value: w.picMaxW; when: picLoader.item !== null }
            Binding { target: picLoader.item; property: "maxH"; value: w.picMaxH; when: picLoader.item !== null }
            Connections {
                target: picLoader.item
                ignoreUnknownSignals: true
                function onCloseRequested(): void {
                    if (w.picObj) w.picObj.open = false;
                }
                function onOpenRequested(): void {
                    var sh = w.picObj;
                    var target = sh ? sh.item : null;
                    if (!target) return;
                    sh.open = false;
                    screenScope.app.openItem(target);
                }
                function onPictureReady(): void {
                    if (w.picWaiting) w.openPicNow();
                }
                function onPictureFailed(): void {
                    if (w.picWaiting) w.fallbackPic();
                }
                function onOpenChanged(): void {
                    var sh = w.picObj;
                    var isOpen = Boolean(sh && sh.open);
                    w.picOpen = isOpen;
                    if (isOpen) picFreeTimer.stop();
                    else picFreeTimer.restart();
                }
                function onVisibleChanged(): void {
                    var sh = w.picObj;
                    if (sh && !sh.visible && !w.picOpen && !w.picWaiting && !w.picPending)
                        Qt.callLater(w.maybeUnloadPic);
                }
            }

            Loader {
                id: glyphLoader
                z: 60
                active: w.glyphActive
                onActiveChanged: {
                    if (active)
                        setSource(Qt.resolvedUrl("DesktopCustomizeSheet.qml"), {
                            app: screenScope.app,
                            dark: screenScope.darkMode,
                            fam: screenScope.fam,
                            accent: screenScope.accent,
                            k: screenScope.labelK
                        });
                    else {
                        w.glyphOpen = false;
                        setSource("");
                    }
                }
                onLoaded: {
                    if (w.glyphPending && w.glyphObj) {
                        var target = w.glyphPending;
                        w.glyphPending = null;
                        w.glyphObj.begin(target);
                        w.glyphOpen = Boolean(w.glyphObj.open);
                    }
                }
            }
            Binding { target: glyphLoader.item; property: "dark"; value: screenScope.darkMode; when: glyphLoader.item !== null }
            Binding { target: glyphLoader.item; property: "fam"; value: screenScope.fam; when: glyphLoader.item !== null }
            Binding { target: glyphLoader.item; property: "accent"; value: screenScope.accent; when: glyphLoader.item !== null }
            Binding { target: glyphLoader.item; property: "k"; value: screenScope.labelK; when: glyphLoader.item !== null }
            Connections {
                target: glyphLoader.item
                ignoreUnknownSignals: true
                function onPlacementNeeded(targetPaths: list<string>): void {
                    if (w.glyphObj) w.placeCustomize(w.glyphObj, targetPaths);
                }
                function onOpenChanged(): void {
                    var sh = w.glyphObj;
                    w.glyphOpen = Boolean(sh && sh.open);
                }
                function onVisibleChanged(): void {
                    var sh = w.glyphObj;
                    if (sh && !sh.visible && !w.glyphOpen && !w.glyphPending)
                        Qt.callLater(w.maybeUnloadGlyph);
                }
            }

            Loader {
                id: linkLoader
                z: 60
                active: w.linkActive
                onActiveChanged: {
                    if (active)
                        setSource(Qt.resolvedUrl("DesktopLinkSheet.qml"), {
                            app: screenScope.app,
                            dark: screenScope.darkMode,
                            fam: screenScope.fam,
                            accent: screenScope.accent,
                            k: screenScope.labelK
                        });
                    else {
                        w.linkOpen = false;
                        setSource("");
                    }
                }
                onLoaded: {
                    if (w.linkPending && w.linkObj) {
                        w.linkPending = false;
                        w.linkObj.begin();
                        w.linkOpen = Boolean(w.linkObj.open);
                    }
                }
            }
            Binding { target: linkLoader.item; property: "dark"; value: screenScope.darkMode; when: linkLoader.item !== null }
            Binding { target: linkLoader.item; property: "fam"; value: screenScope.fam; when: linkLoader.item !== null }
            Binding { target: linkLoader.item; property: "accent"; value: screenScope.accent; when: linkLoader.item !== null }
            Binding { target: linkLoader.item; property: "k"; value: screenScope.labelK; when: linkLoader.item !== null }
            Connections {
                target: linkLoader.item
                ignoreUnknownSignals: true
                function onPlacementNeeded(): void {
                    if (w.linkObj) w.placeSheet(w.linkObj);
                }
                function onOpenChanged(): void {
                    var sh = w.linkObj;
                    w.linkOpen = Boolean(sh && sh.open);
                }
                function onVisibleChanged(): void {
                    var sh = w.linkObj;
                    if (sh && !sh.visible && !w.linkOpen && !w.linkPending)
                        Qt.callLater(w.maybeUnloadLink);
                }
            }
        }
    }

    LazyLoader {
        id: ctxLoader
        active: screenScope.ctxActive
        source: Qt.resolvedUrl("DesktopContextOverlay.qml").toString()
        initialProperties: ({
            app: screenScope.app,
            surface: w,
            screenInfo: screenScope.screenInfo
        })
        onItemChanged: {
            var c = screenScope.ctxObj;
            if (!c) {
                screenScope.ctxOpen = false;
                return;
            }
            if (screenScope.ctxHasPending) {
                var it = screenScope.ctxPendingItem;
                var px = screenScope.ctxPendingX;
                var py = screenScope.ctxPendingY;
                screenScope.ctxHasPending = false;
                screenScope.ctxPendingItem = null;
                c.show(it, px, py);
            }
            screenScope.ctxOpen = Boolean(c.open);
        }
    }
    Connections {
        target: ctxLoader.item
        ignoreUnknownSignals: true
        function onOpenChanged(): void {
            var c = screenScope.ctxObj;
            screenScope.ctxOpen = Boolean(c && c.open);
        }
        function onVisibleChanged(): void {
            var c = screenScope.ctxObj;
            if (c && !c.visible && !screenScope.ctxOpen && !screenScope.ctxHasPending)
                Qt.callLater(screenScope.maybeUnloadCtx);
        }
        function onActionRequested(actionKey: string, targetItem: var, sel: list<var>): void {
            screenScope.handleCtxAction(actionKey, targetItem, sel);
        }
    }
}
