import QtQuick
import UI
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import LerpCore
import "../.."

Scope {
    id: screenScope

    required property var app
    required property var screenInfo

    property bool ctxActive: false
    property var ctxPending: null
    readonly property bool ctxOpen: ctxLoader.item ? ctxLoader.item.open : false

    function showCtx(targetItem, x, y) {
        ctxPending = { item: targetItem, x: x, y: y };
        ctxActive = true;
        if (ctxLoader.item && ctxPending) {
            var p = ctxPending;
            ctxPending = null;
            ctxLoader.item.show(p.item, p.x, p.y);
        }
    }

    function closeCtx() {
        ctxPending = null;
        if (ctxLoader.item) ctxLoader.item.item = undefined;
        if (!ctxLoader.item || !ctxLoader.item.visible) ctxActive = false;
    }

    PanelWindow {
        id: w
        readonly property var modelData: screenScope.screenInfo
        screen: screenScope.screenInfo
        readonly property var metrics: screenScope.app.screenSettings(modelData.name)
        readonly property int iconSize: metrics.iconSize
        readonly property int cellW: metrics.cellW
        readonly property int cellH: metrics.cellH
        readonly property bool primaryScreen: Quickshell.screens.length > 0 && modelData.name === Quickshell.screens[0].name
        property var layoutMap: {
            var _items = screenScope.app.items.length, _places = screenScope.app.places;
            return screenScope.app.computeLayout(modelData.name, width, height);
        }
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.namespace: "lerp-desktop"
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.keyboardFocus: (w.sheetOpen && !screenScope.app.picking) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

        property bool renameActive: false
        property var renamePending: null
        readonly property bool renameOpen: renameLoader.item ? renameLoader.item.sheet.open : false
        readonly property var renameItem: renameLoader.item ? renameLoader.item.sheet.item : null

        property bool previewActive: false
        property var previewPending: null
        readonly property bool previewOpen: previewLoader.item ? previewLoader.item.sheet.open : false

        property bool picActive: false
        property var picPending: null
        readonly property bool picOpen: picLoader.item ? picLoader.item.sheet.open : false

        property bool glyphActive: false
        property var glyphPending: null
        readonly property bool glyphOpen: glyphLoader.item ? glyphLoader.item.sheet.open : false

        property bool linkActive: false
        property bool linkPending: false
        readonly property bool linkOpen: linkLoader.item ? linkLoader.item.sheet.open : false

        readonly property bool sheetOpen: renameOpen || previewOpen || picOpen || linkOpen || glyphOpen
        readonly property bool sheetNeedsLayerFocus: (previewOpen || picOpen || glyphOpen) && !renameOpen && !linkOpen && !screenScope.app.picking
        onSheetNeedsLayerFocusChanged: if (sheetNeedsLayerFocus) iconLayer.forceActiveFocus()

        function openRename(it) {
            if (!it || !layoutMap[it.name]) return;
            renamePending = it;
            renameActive = true;
            if (renameLoader.item && renamePending) {
                var target = renamePending;
                renamePending = null;
                renameLoader.item.sheet.begin(target);
            }
        }
        function commitRename() {
            renamePending = null;
            if (renameLoader.item) renameLoader.item.sheet.commit();
            else renameActive = false;
        }
        function cancelRename() {
            renamePending = null;
            if (renameLoader.item) renameLoader.item.sheet.cancel();
            renameActive = false;
        }

        function openPreview(it) {
            if (!it) return;
            previewPending = it;
            previewActive = true;
            if (previewLoader.item && previewPending) {
                var target = previewPending;
                previewPending = null;
                previewLoader.item.sheet.begin(target);
            }
        }

        function openPic(it) {
            if (!it) return;
            picPending = it;
            picActive = true;
            if (picLoader.item && picPending) {
                var target = picPending;
                picPending = null;
                picLoader.item.sheet.begin(target);
            }
        }

        function openGlyph(paths) {
            if (!paths || paths.length === 0) return;
            glyphPending = paths;
            glyphActive = true;
            if (glyphLoader.item && glyphPending) {
                var target = glyphPending;
                glyphPending = null;
                glyphLoader.item.sheet.begin(target);
            }
        }

        function openLink() {
            linkPending = true;
            linkActive = true;
            if (linkLoader.item && linkPending) {
                linkPending = false;
                linkLoader.item.sheet.begin();
            }
        }
        function closeLink() {
            linkPending = false;
            if (linkLoader.item) linkLoader.item.sheet.open = false;
            if (!linkLoader.item || !linkLoader.item.sheet.visible) linkActive = false;
        }

        function closeSheets() {
            cancelRename();
            previewPending = null;
            if (previewLoader.item) {
                previewLoader.item.sheet.pending = false;
                previewLoader.item.sheet.open = false;
            }
            if (!previewLoader.item || !previewLoader.item.sheet.visible) previewActive = false;
            picPending = null;
            if (picLoader.item) {
                picLoader.item.sheet.pending = false;
                picLoader.item.sheet.open = false;
            }
            if (!picLoader.item || !picLoader.item.sheet.visible) picActive = false;
            closeLink();
            glyphPending = null;
            if (glyphLoader.item) glyphLoader.item.sheet.open = false;
            if (!glyphLoader.item || !glyphLoader.item.sheet.visible) glyphActive = false;
        }

        Connections {
            target: Hyprland
            function onRawEvent(ev) {
                if (!ev) return;
                var n = ev.name;
                var wsSwitch = (n === "workspace" || n === "workspacev2" || n === "activespecial");
                var winFocus = (n === "openwindow") || (n === "activewindow" && ev.data && ev.data !== ",");
                if (!wsSwitch && !winFocus) return;
                if (screenScope.ctxOpen) screenScope.closeCtx();
                if (w.renameOpen) w.cancelRename();
                if (w.linkOpen && !screenScope.app.picking) w.closeLink();
                if (wsSwitch && w.sheetOpen) w.closeSheets();
            }
        }

        function placeSheet(sh) {
            var top = screenScope.app.barBottom() + 8;
            var bottom = screenScope.app.freeBottom(modelData.name, width, height, (width - sh.width) / 2, (width + sh.width) / 2) - 8;
            var p = screenScope.app.placeNear(sh.width, sh.height, (width - sh.width) / 2, top + Math.max(0, (bottom - top - sh.height) / 2) - 16, modelData.name, width, height);
            sh.x = p.x; sh.y = p.y;
        }

        function placeCustomize(sh, paths) {
            var name = "";
            if (paths && paths.length > 0) {
                for (var i = 0; i < screenScope.app.items.length; i++) {
                    if (screenScope.app.items[i].path === paths[0]) { name = screenScope.app.items[i].name; break; }
                }
            }
            var anchor = name !== "" ? layoutMap[name] : null;
            if (!anchor) { placeSheet(sh); return; }
            var W = width, H = height, n = modelData.name;
            var gap = Math.round(12 * (screenScope.app.dock ? screenScope.app.dock.labelK : 1));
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

        function iconAt(x, y) {
            for (var i = 0; i < screenScope.app.items.length; i++) {
                var p = layoutMap[screenScope.app.items[i].name];
                if (p && x >= p.x + 4 && x <= p.x + w.cellW - 4 && y >= p.y + 2 && y <= p.y + w.cellH - 2) return screenScope.app.items[i];
            }
            return null;
        }

        function itemsInRect(x0, y0, x1, y1) {
            var l = Math.min(x0, x1), r = Math.max(x0, x1), t = Math.min(y0, y1), b = Math.max(y0, y1), out = [];
            for (var i = 0; i < screenScope.app.items.length; i++) {
                var p = layoutMap[screenScope.app.items[i].name];
                if (!p) continue;
                var bx = p.x + (w.cellW - (w.iconSize + 16)) / 2, bw = w.iconSize + 16;
                if (bx < r && bx + bw > l && p.y < b && p.y + w.cellH - 8 > t) out.push(screenScope.app.items[i]);
            }
            return out;
        }

        // Separate keyboard cursor avoids disrupting sheet focus order.
        property bool gridKeys: false
        property int iconFocus: -1

        function focusIcon(i) {
            if (i < 0 || i >= screenScope.app.items.length) return;
            var d = iconRepeater.itemAt(i);
            if (!d || !d.item) return;
            iconFocus = i;
            screenScope.app.selectOnly(d.item.path);
            d.forceActiveFocus();
        }

        // Drop delegate focus so Return cannot reactivate after Escape.
        function clearIconFocus() {
            if (iconFocus >= 0) {
                var d = iconRepeater.itemAt(iconFocus);
                if (d) d.focus = false;
            }
            iconFocus = -1;
            gridKeys = false;
        }

        function stepIcon(dx, dy) {
            var n = screenScope.app.items.length;
            if (n === 0) return;
            if (iconFocus < 0 || iconFocus >= n) { focusIcon(0); return; }
            var p = layoutMap[screenScope.app.items[iconFocus].name];
            if (!p) { focusIcon(0); return; }
            var best = -1, bestScore = Infinity;
            for (var i = 0; i < n; i++) {
                if (i === iconFocus) continue;
                var q = layoutMap[screenScope.app.items[i].name];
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

        function itemIndex(path) {
            for (var i = 0; i < screenScope.app.items.length; i++)
                if (screenScope.app.items[i].path === path) return i;
            return -1;
        }

        function finishDrag(px, py) {
            var moved = screenScope.app.selectedItems().filter(function (it) { return !!layoutMap[it.name]; });
            var dx = dragDX, dy = dragDY;
            dragActive = false; dragDX = 0; dragDY = 0; dropPath = "";
            if (moved.length === 0) return;
            var target = iconAt(px, py);
            if (target && screenScope.app.isSelected(target.path)) target = null;
            if (target && target.isDir) { screenScope.app.moveMany(moved.map(function (it) { return it.path; }), target.path); return; }
            if (target && moved.length === 1) { screenScope.app.combine(moved[0].path, target.path); return; }

            var layout = screenScope.app.cloneObj(layoutMap);
            var start = {};
            for (var i = 0; i < moved.length; i++) { start[moved[i].name] = layout[moved[i].name]; delete layout[moved[i].name]; }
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
            opacity: screenScope.app.revealFor(w.modelData.name)
            Behavior on opacity {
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
                    screenScope.app.trashMany(sel.map(function (s) { return s.path; }));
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
                var n = screenScope.app.items.length;
                w.focusIcon(n === 0 ? -1 : (w.iconFocus >= 0 ? (w.iconFocus + 1) % n : 0));
                e.accepted = true;
            }
            Keys.onBacktabPressed: (e) => {
                var n = screenScope.app.items.length;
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
                property string collapseTo: ""
                property var baseSel: ({})
                property bool moved: false

                onPressed: mouse => {
                    px = mouse.x; py = mouse.y; moved = false; collapseTo = "";
                    addMode = (mouse.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) !== 0;
                    pressedItem = w.iconAt(mouse.x, mouse.y);
                    if (mouse.button === Qt.LeftButton) {
                        w.gridKeys = true;
                        iconLayer.forceActiveFocus();
                        w.iconFocus = pressedItem ? w.itemIndex(pressedItem.path) : -1;
                    }
                    if (mouse.button === Qt.RightButton) {
                        if (pressedItem) { if (!screenScope.app.isSelected(pressedItem.path)) screenScope.app.selectOnly(pressedItem.path); }
                        else screenScope.app.clearSelection();
                        screenScope.showCtx(pressedItem, mouse.x, mouse.y);
                        return;
                    }
                    screenScope.closeCtx();
                    if (pressedItem) {
                        if (addMode) screenScope.app.toggleSelect(pressedItem.path);
                        else if (!screenScope.app.isSelected(pressedItem.path)) screenScope.app.selectOnly(pressedItem.path);
                        else if (screenScope.app.selectionCount > 1) collapseTo = pressedItem.path;
                    } else {
                        baseSel = addMode ? screenScope.app.selection : ({});
                        if (!addMode) screenScope.app.clearSelection();
                    }
                }
                onPositionChanged: mouse => {
                    if (!pressed || !(mouse.buttons & Qt.LeftButton)) return;
                    if (!moved && Math.abs(mouse.x - px) + Math.abs(mouse.y - py) < 6) return;
                    moved = true;
                    if (pressedItem) {
                        if (!screenScope.app.isSelected(pressedItem.path)) return;
                        w.dragActive = true;
                        w.dragDX = mouse.x - px;
                        w.dragDY = mouse.y - py;
                        var t = w.iconAt(mouse.x, mouse.y);
                        w.dropPath = (t && !screenScope.app.isSelected(t.path) && (t.isDir || screenScope.app.selectionCount === 1)) ? t.path : "";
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
                }
                onCanceled: { w.dragActive = false; w.dragDX = 0; w.dragDY = 0; w.dropPath = ""; w.marqueeActive = false; pressedItem = null; }
                onDoubleClicked: mouse => {
                    if (mouse.button !== Qt.LeftButton || addMode) return;
                    var it = w.iconAt(mouse.x, mouse.y);
                    if (it) { screenScope.app.openItem(it); w.clearIconFocus(); }
                }
            }

            Repeater {
                id: iconRepeater
                model: screenScope.app.items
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
                    fam: screenScope.app.fam
                    accent: screenScope.app.accent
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
                enabled: w.sheetOpen && !screenScope.app.picking
                acceptedButtons: Qt.AllButtons
                onPressed: {
                    if (w.renameOpen) w.commitRename();
                    else w.closeSheets();
                }
            }

            Loader {
                id: renameLoader
                anchors.fill: parent
                z: 60
                active: w.renameActive
                sourceComponent: Item {
                    readonly property alias sheet: inlineRename
                    DesktopInlineRename {
                        id: inlineRename
                        app: screenScope.app
                        surface: w
                        onCommitRequested: (path, newName) => screenScope.app.renameItem(path, newName)
                        Component.onCompleted: {
                            if (w.renamePending) {
                                var target = w.renamePending;
                                w.renamePending = null;
                                begin(target);
                            }
                        }
                        onOpenChanged: {
                            if (!open && !w.renamePending)
                                Qt.callLater(function () {
                                    if (!renameLoader.item || (!renameLoader.item.sheet.open && !w.renamePending))
                                        w.renameActive = false;
                                });
                        }
                    }
                }
            }

            Loader {
                id: previewLoader
                anchors.fill: parent
                z: 60
                active: w.previewActive
                sourceComponent: Item {
                    readonly property alias sheet: previewSheet
                    DesktopPreviewSheet {
                        id: previewSheet
                        app: screenScope.app
                        dark: screenScope.app.darkMode
                        fam: screenScope.app.fam
                        k: screenScope.app.dock ? screenScope.app.dock.labelK : 1
                        onPlacementNeeded: w.placeSheet(previewSheet)
                        Component.onCompleted: {
                            if (w.previewPending) {
                                var target = w.previewPending;
                                w.previewPending = null;
                                begin(target);
                            }
                        }
                        onVisibleChanged: {
                            if (!visible && !open && !pending && !w.previewPending)
                                Qt.callLater(function () {
                                    if (!previewLoader.item || (!previewLoader.item.sheet.visible && !previewLoader.item.sheet.open && !previewLoader.item.sheet.pending && !w.previewPending))
                                        w.previewActive = false;
                                });
                        }
                    }
                }
            }

            Loader {
                id: picLoader
                anchors.fill: parent
                z: 60
                active: w.picActive
                sourceComponent: Item {
                    readonly property alias sheet: picSheet
                    PictureSheet {
                        id: picSheet
                        z: 60
                        dark: screenScope.app.darkMode
                        fam: screenScope.app.fam
                        k: screenScope.app.dock ? screenScope.app.dock.labelK : 1
                        maxW: Math.round(w.width * 0.54) - 2 * pad
                        maxH: Math.round(w.height * 0.58) - headH - footH - pad - Math.round(4 * k)
                        property bool pending: false
                        onCloseRequested: open = false
                        onOpenRequested: {
                            if (!item) return;
                            var target = item;
                            open = false;
                            screenScope.app.openItem(target);
                        }
                        function begin(it) {
                            item = it;
                            var url = Paths.fileUrl(it.path);
                            pending = true;
                            pendTimer.restart();
                            freeTimer.stop();
                            if (source === url && loaded) { openNow(); return; }
                            if (source === url && status === Image.Error) { fallback(); return; }
                            source = url;
                        }
                        function openNow() {
                            pending = false; pendTimer.stop();
                            w.placeSheet(picSheet);
                            open = true;
                        }
                        function fallback() {
                            var it = item;
                            pending = false; pendTimer.stop();
                            if (it) w.openPreview(it);
                            if (!open && !visible && !w.picPending)
                                Qt.callLater(function () {
                                    if (!picLoader.item || (!picLoader.item.sheet.visible && !picLoader.item.sheet.open && !picLoader.item.sheet.pending && !w.picPending))
                                        w.picActive = false;
                                });
                        }
                        onPictureReady: if (pending) openNow()
                        onPictureFailed: if (pending) fallback()
                        Timer { id: pendTimer; interval: 3000; onTriggered: picSheet.fallback() }
                        Timer { id: freeTimer; interval: 600; onTriggered: if (!picSheet.open && !picSheet.pending) picSheet.source = "" }
                        onOpenChanged: { if (open) freeTimer.stop(); else freeTimer.restart(); }
                        Component.onCompleted: {
                            if (w.picPending) {
                                var target = w.picPending;
                                w.picPending = null;
                                begin(target);
                            }
                        }
                        onVisibleChanged: {
                            if (!visible && !open && !pending && !w.picPending)
                                Qt.callLater(function () {
                                    if (!picLoader.item || (!picLoader.item.sheet.visible && !picLoader.item.sheet.open && !picLoader.item.sheet.pending && !w.picPending))
                                        w.picActive = false;
                                });
                        }
                    }
                }
            }

            Loader {
                id: glyphLoader
                anchors.fill: parent
                z: 60
                active: w.glyphActive
                sourceComponent: Item {
                    readonly property alias sheet: glyphSheet
                    DesktopCustomizeSheet {
                        id: glyphSheet
                        app: screenScope.app
                        dark: screenScope.app.darkMode
                        fam: screenScope.app.fam
                        accent: screenScope.app.accent
                        k: screenScope.app.dock ? screenScope.app.dock.labelK : 1
                        onPlacementNeeded: paths => w.placeCustomize(glyphSheet, paths)
                        Component.onCompleted: {
                            if (w.glyphPending) {
                                var target = w.glyphPending;
                                w.glyphPending = null;
                                begin(target);
                            }
                        }
                        onVisibleChanged: {
                            if (!visible && !open && !w.glyphPending)
                                Qt.callLater(function () {
                                    if (!glyphLoader.item || (!glyphLoader.item.sheet.visible && !glyphLoader.item.sheet.open && !w.glyphPending))
                                        w.glyphActive = false;
                                });
                        }
                    }
                }
            }

            Loader {
                id: linkLoader
                anchors.fill: parent
                z: 60
                active: w.linkActive
                sourceComponent: Item {
                    readonly property alias sheet: linkSheet
                    DesktopLinkSheet {
                        id: linkSheet
                        app: screenScope.app
                        dark: screenScope.app.darkMode
                        fam: screenScope.app.fam
                        accent: screenScope.app.accent
                        k: screenScope.app.dock ? screenScope.app.dock.labelK : 1
                        onPlacementNeeded: w.placeSheet(linkSheet)
                        Component.onCompleted: {
                            if (w.linkPending) {
                                w.linkPending = false;
                                begin();
                            }
                        }
                        onVisibleChanged: {
                            if (!visible && !open && !w.linkPending)
                                Qt.callLater(function () {
                                    if (!linkLoader.item || (!linkLoader.item.sheet.visible && !linkLoader.item.sheet.open && !w.linkPending))
                                        w.linkActive = false;
                                });
                        }
                    }
                }
            }
        }
    }

    LazyLoader {
        id: ctxLoader
        active: screenScope.ctxActive

        DesktopContextOverlay {
            id: ctxWin
            app: screenScope.app
            surface: w
            screenInfo: screenScope.screenInfo
            Component.onCompleted: {
                if (screenScope.ctxPending) {
                    var p = screenScope.ctxPending;
                    screenScope.ctxPending = null;
                    show(p.item, p.x, p.y);
                }
            }
            onVisibleChanged: {
                if (!visible && !open && !screenScope.ctxPending)
                    Qt.callLater(function () {
                        if (!ctxLoader.item || (!ctxLoader.item.visible && !ctxLoader.item.open && !screenScope.ctxPending))
                            screenScope.ctxActive = false;
                    });
            }
            onActionRequested: (actionKey, item, sel) => {
                switch (actionKey) {
                case "open":      if (item) for (var i = 0; i < sel.length; i++) screenScope.app.openItem(sel[i]); break;
                case "info":      if (item) w.openPreview(item); break;
                case "ql":        if (item) { if (item.kind === "Image") w.openPic(item); else w.openPreview(item); } break;
                case "rename":    if (item) w.openRename(item); break;
                case "compress":  if (item) screenScope.app.compressItems(sel); break;
                case "duplicate": if (item) screenScope.app.duplicateItems(sel); break;
                case "alias":     if (item) screenScope.app.makeAliases(sel); break;
                case "link":      w.openLink(); break;
                case "settings":  Surfaces.openSettings("dock"); break;
                case "glyph":     w.openGlyph(screenScope.app.dirPaths(sel)); break;
                case "copy":      if (item) screenScope.app.copyItems(sel); break;
                case "share":     if (item) screenScope.app.shareItems(sel); break;
                case "trash":     if (item) screenScope.app.trashMany(sel.map(function (s) { return s.path; })); break;
                case "newfolder": screenScope.app.newFolder(); break;
                case "wallpaper": Surfaces.openSettings("wallpaper"); break;
                }
            }
        }
    }
}
