// Behaviour smoke for the real services/DesktopLayout.qml + DesktopLayout.js.
//
// Run by backend-desktop-layout.test.sh with a temporary import path:
//   QtQuick            fake Timer + TestClock (the 600 ms place write guard)
//   Quickshell         screen list
//   Quickshell.Hyprland socket path only
//   Quickshell.Io      FileView backed by an in-memory desktop.json
//   LerpTestServices   fake Settings (per-screen overlay) and Paths
//   LerpTestLayout     copied DesktopLayout.qml + DesktopLayout.js
//
// The layout module is pure; assertions are on returned values, the places map
// shape, desktop.json writes and the consumer store's parse/watch behaviour.
// No source-text or helper-name check is used.
import QtQml
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import LerpTestServices 1.0
import LerpTestLayout 1.0
import "DesktopLayout.js" as Pure

Scope {
    id: t

    property string filePath: ""
    property var failures: []
    property int checks: 0

    // The places consumer model from Desktop.qml, reduced to the observable
    // store contract: keyed writes, legacy reads, pretty JSON, watch guard.
    property var places: ({})

    function check(condition, message) {
        checks++;
        if (!condition) failures.push(message);
    }

    function eq(actual, expected, message) {
        checks++;
        var a = JSON.stringify(actual);
        var e = JSON.stringify(expected);
        if (a !== e)
            failures.push(message + " | expected " + e + " | got " + a);
    }

    function close(actual, expected, message) {
        checks++;
        if (Math.abs(actual - expected) > 0.0001)
            failures.push(message + " | expected " + expected + " | got " + actual);
    }

    function makeCtx(extra) {
        var c = {
            dock: null, bar: null, widgets: null,
            screens: [{ name: "DP-1" }, { name: "HDMI-1" }]
        };
        if (extra) for (var k in extra) c[k] = extra[k];
        return c;
    }

    function makeDock(size, on, overlays, extra) {
        var d = {
            desktopIconSize: size,
            desktopIcons: on,
            dockForScreen: function(name) {
                if (overlays && overlays[name] !== undefined) return overlays[name];
                return ({});
            }
        };
        if (extra) for (var k in extra) d[k] = extra[k];
        return d;
    }

    function makeWidgets(primary, entries) {
        return {
            primaryScreen: primary,
            model: {
                count: entries.length,
                get: function(i) { return entries[i]; }
            },
            dims: function(size) {
                return size === "large" ? [200, 150] : [96, 104];
            }
        };
    }

    function dockFromSettings() {
        return {
            desktopIconSize: Settings.dock ? Settings.dock.desktopIconSize : undefined,
            desktopIcons: Settings.dock ? Settings.dock.desktopIcons : undefined,
            dockEnabled: Settings.dock ? Settings.dock.dockEnabled : false,
            bgWidth: Settings.dock ? Settings.dock.bgWidth : undefined,
            bgHeight: Settings.dock ? Settings.dock.bgHeight : undefined,
            monitor: Settings.dock ? Settings.dock.monitor : undefined,
            dockForScreen: function(name) { return Settings.forScreen("dock", name); }
        };
    }

    // A consumer-shaped policy layer: the layout module must not read Settings;
    // Dock.qml's lite policy is applied before the effective dock is passed in.
    function consumerDock() {
        var d = dockFromSettings();
        var raw = d.dockForScreen;
        d.dockForScreen = function(name) {
            var out = raw(name);
            var copy = {};
            for (var k in out) copy[k] = out[k];
            if (Settings.bar && Settings.bar.profile === "lite")
                copy.desktopIcons = false;
            return copy;
        };
        return d;
    }

    function enabledScreens(dock) {
        var out = [];
        var screens = Quickshell.screens || [];
        for (var i = 0; i < screens.length; i++)
            if (DesktopLayout.screenMetrics(dock, screens[i].name).enabled)
                out.push(screens[i].name);
        return out;
    }

    function savePlaces() {
        placeFile.writingPlaces = true;
        placeFile.setText(JSON.stringify(places, null, 2));
        placeWriteGuard.restart();
    }

    function setPlace(name, screenName, x, y) {
        var m = {};
        for (var k in places) m[k] = places[k];
        m[DesktopLayout.positionKey(screenName, name)] = { x: x, y: y };
        places = m;
        savePlaces();
    }

    function setPlaces(screenName, byName) {
        var m = {};
        for (var k in places) m[k] = places[k];
        for (var n in byName) m[DesktopLayout.positionKey(screenName, n)] = byName[n];
        places = m;
        savePlaces();
    }

    FileView {
        id: placeFile
        path: Paths.config("lerp/desktop.json")
        watchChanges: true
        printErrors: false
        property bool writingPlaces: false
        property bool reloadPending: false
        onFileChanged: {
            if (writingPlaces) { reloadPending = true; return; }
            reload();
        }
        onLoaded: {
            try { t.places = JSON.parse(text()); }
            catch (e) { t.places = ({}); }
        }
    }

    Timer {
        id: placeWriteGuard
        interval: 600
        onTriggered: {
            placeFile.writingPlaces = false;
            if (placeFile.reloadPending) {
                placeFile.reloadPending = false;
                placeFile.reload();
            }
        }
    }

    function setup() {
        Quickshell.reset();
        Settings.reset();
        filePath = Paths.config("lerp/desktop.json");
        FileDisk.reset({});
        places = ({});
        // The smoke's own children complete after this handler in this
        // harness, so register the view explicitly before the first reload.
        FileDisk.register(placeFile);
        TestClock.flush();
    }

    // ── exports, constants, adapter surface ────────────────────────────────
    function testExports() {
        var constants = { GRID_TOP: 44, GRID_BOTTOM: 24, GRID_SIDE: 20 };
        for (var c in constants)
            check(Pure[c] === constants[c], "JS export " + c + " has the wrong value");
        check(DesktopLayout.gridTop === 44, "gridTop is not 44");
        check(DesktopLayout.gridBottom === 24, "gridBottom is not 24");
        check(DesktopLayout.gridSide === 20, "gridSide is not 20");

        var jsFns = ["screenMetrics", "positionKey", "primaryName", "rectanglesOverlap",
                     "widgetRects", "dockRect", "barBottom", "freeBottom", "widgetBlockers",
                     "blockers", "placeNear", "collidesWithWidget", "collidesWithDock",
                     "gridCells", "isCellFree", "computeLayout", "nearestFreePlace",
                     "pointOverWidget"];
        for (var i = 0; i < jsFns.length; i++)
            check(typeof Pure[jsFns[i]] === "function", "JS export " + jsFns[i] + " is missing");

        var qmlFns = ["screenMetrics", "positionKey", "rectanglesOverlap", "widgetRects",
                      "dockRect", "barBottom", "freeBottom", "blockers", "placeNear",
                      "collidesWithWidget", "collidesWithDock", "gridCells", "isCellFree",
                      "computeLayout", "nearestFreePlace", "pointOverWidget"];
        for (var q = 0; q < qmlFns.length; q++)
            check(typeof DesktopLayout[qmlFns[q]] === "function",
                  "QML adapter " + qmlFns[q] + " is missing");
        var arity = {
            screenMetrics: 2, positionKey: 2, rectanglesOverlap: 6, widgetRects: 2,
            dockRect: 4, barBottom: 1, freeBottom: 6, blockers: 4, placeNear: 8,
            collidesWithWidget: 4, collidesWithDock: 6, gridCells: 3, isCellFree: 7,
            computeLayout: 6, nearestFreePlace: 8, pointOverWidget: 3
        };
        for (var a in arity)
            eq(DesktopLayout[a].length, arity[a],
               "QML adapter " + a + " changed its parameter count");
        check(typeof DesktopLayout.primaryName === "undefined",
              "the adapter exposes JS-only primaryName");
        check(typeof DesktopLayout.widgetBlockers === "undefined",
              "the adapter exposes JS-only widgetBlockers");
        check(Pure.primaryName !== undefined && Pure.widgetBlockers !== undefined,
              "the JS-only seams are not exported");

        // No state is retained between calls.
        var m = { cellW: 100, cellH: 100 };
        eq(DesktopLayout.gridCells(1000, 800, m), DesktopLayout.gridCells(1000, 800, m),
           "gridCells retained state between calls");
        var c = makeCtx();
        var p1 = { "DP-1::a": { x: 24, y: 42 } };
        var p2 = { "DP-1::a": { x: 888, y: 42 } };
        var first = DesktopLayout.computeLayout(c, [{ name: "a" }], p1, "DP-1", 1000, 800);
        DesktopLayout.computeLayout(c, [{ name: "a" }], p2, "DP-1", 1000, 800);
        eq(DesktopLayout.computeLayout(c, [{ name: "a" }], p1, "DP-1", 1000, 800), first,
           "computeLayout retained state between calls");
    }

    // ── L1-L3: metrics, defaults and validation ────────────────────────────
    function testMetrics() {
        var plain = DesktopLayout.screenMetrics(null, "DP-1");
        eq(plain, { iconSize: 64, cellW: 112, cellH: 116, enabled: true },
           "no-dock defaults changed");
        eq(DesktopLayout.screenMetrics(makeDock(64, true, {}), "DP-1"),
           { iconSize: 64, cellW: 112, cellH: 116, enabled: true },
           "Dock global metrics changed");

        var dock = makeDock(64, true, {
            "HDMI-1": { desktopIconSize: 100, desktopIcons: false },
            "DP-1": {}
        });
        eq(DesktopLayout.screenMetrics(dock, "DP-1"),
           { iconSize: 64, cellW: 112, cellH: 116, enabled: true },
           "an empty overlay did not fall back to the Dock global values");
        eq(DesktopLayout.screenMetrics(dock, "HDMI-1"),
           { iconSize: 100, cellW: 148, cellH: 152, enabled: false },
           "per-screen overlay metrics changed");

        eq(DesktopLayout.screenMetrics(makeDock(64, true, { "HDMI-1": { desktopIconSize: 100 } }), "HDMI-1"),
           { iconSize: 100, cellW: 148, cellH: 152, enabled: true },
           "an overlay with only a size did not inherit desktopIcons");
        eq(DesktopLayout.screenMetrics(makeDock(64, true, { "HDMI-1": { desktopIcons: false } }), "HDMI-1"),
           { iconSize: 64, cellW: 112, cellH: 116, enabled: false },
           "an overlay with only desktopIcons did not inherit the size");

        // A Dock object that exists but omits the keys must not use the
        // no-Dock defaults: desktopIcons becomes false, size falls back to 64.
        var sparse = { dockForScreen: function() { return {}; } };
        eq(DesktopLayout.screenMetrics(sparse, "DP-1"),
           { iconSize: 64, cellW: 112, cellH: 116, enabled: false },
           "a sparse Dock did not yield false for a missing desktopIcons");

        var strict = [1, "true", null, 0, undefined];
        for (var i = 0; i < strict.length; i++)
            eq(DesktopLayout.screenMetrics(makeDock(64, strict[i], {}), "DP-1").enabled, false,
               "desktopIcons " + String(strict[i]) + " was treated as true");

        var sizes = [2, 500, NaN, null, 64.4, 0];
        var expected = [32, 128, 64, 64, 64, 64];
        for (var s = 0; s < sizes.length; s++) {
            var m = DesktopLayout.screenMetrics(makeDock(sizes[s], true, {}), "DP-1");
            eq(m.iconSize, expected[s], "icon size " + String(sizes[s]) + " was not normalised");
            eq(m.cellW, Math.max(108, expected[s] + 48), "cellW for size " + String(sizes[s]) + " changed");
            eq(m.cellH, expected[s] + 52, "cellH for size " + String(sizes[s]) + " changed");
        }

        // The fake facade metadata must not affect the metrics.
        Settings.reset();
        Settings.dock = ({ desktopIconSize: 64, desktopIcons: true });
        Settings.overlays = ({ "HDMI-1": { desktopIconSize: 100, desktopIcons: false } });
        eq(DesktopLayout.screenMetrics(dockFromSettings(), "HDMI-1"),
           { iconSize: 100, cellW: 148, cellH: 152, enabled: false },
           "forScreen metadata leaked into the metrics");
    }

    // ── L4-L5: grid math and empty grids ───────────────────────────────────
    function testGrid() {
        var g = DesktopLayout.gridCells(1000, 800, { cellW: 100, cellH: 100 });
        eq(g.length, 63, "1000x800 with 100x100 cells is not 9x7");
        eq(g[0], { x: 880, y: 44 }, "the grid does not start at the rightmost top cell");
        eq(g[1], { x: 880, y: 144 }, "the first column does not fill downwards");
        eq(g[6], { x: 880, y: 644 }, "the first column does not end at the bottom row");
        eq(g[7], { x: 780, y: 44 }, "the second column is not one cell to the left");
        eq(g[62], { x: 80, y: 644 }, "the last cell is not the leftmost bottom cell");
        check(g[0].x >= 20 && g[62].x >= 20, "the grid violates the 20 px side inset");
        check(g[6].y + 100 <= 800 - 24, "the grid violates the 24 px bottom inset");
        check(g[0].y === 44, "the grid does not start at the 44 px top inset");

        eq(DesktopLayout.gridCells(1000, 800, { cellW: 112, cellH: 116 }).length, 48,
           "the default 112x116 grid is not 8x6");
        eq(DesktopLayout.gridCells(50, 50, { cellW: 100, cellH: 100 }), [],
           "a screen too small for a cell did not yield an empty grid");
        eq(DesktopLayout.gridCells(1000, 50, { cellW: 100, cellH: 100 }), [],
           "a screen too short for a row did not yield an empty grid");
        eq(DesktopLayout.gridCells(1000, 800, {}), [],
           "missing cell metrics did not yield an empty grid");

        var items = [{ name: "a" }, { name: "b" }];
        var empty = DesktopLayout.computeLayout(makeCtx(), items, {}, "DP-1", 50, 50);
        eq(empty.a, null, "an item was placed on a screen with no cells");
        eq(empty.b, null, "a second item was placed on a screen with no cells");
        eq(DesktopLayout.nearestFreePlace(makeCtx(), "a", "DP-1", 0, 0, 50, 50, {}), null,
           "nearestFreePlace found a cell on an empty grid");
    }

    // ── L6-L8, L10: rectangles, Dock, bar, free band, blockers ─────────────
    function testGeometry() {
        eq(DesktopLayout.rectanglesOverlap(0, 0, 10, 10, { x: 5, y: 5, width: 10, height: 10 }, 0), true,
           "overlapping rectangles are missed");
        eq(DesktopLayout.rectanglesOverlap(0, 0, 10, 10, { x: 10, y: 0, width: 10, height: 10 }, 0), false,
           "touching rectangles count as overlapping at gap 0");
        eq(DesktopLayout.rectanglesOverlap(0, 0, 10, 10, { x: 10, y: 0, width: 10, height: 10 }, 1), true,
           "a positive gap did not widen the overlap test");

        var rects = [{ x: 100, y: 100, width: 200, height: 150 }];
        eq(DesktopLayout.pointOverWidget(rects, 100, 100), true, "the top-left edge is not inclusive");
        eq(DesktopLayout.pointOverWidget(rects, 300, 250), true, "the bottom-right edge is not inclusive");
        eq(DesktopLayout.pointOverWidget(rects, 301, 250), false, "a point right of the rect is inside");
        eq(DesktopLayout.pointOverWidget(rects, 300, 251), false, "a point below the rect is inside");

        var dockCtx = makeCtx({
            dock: { dockEnabled: true, bgWidth: 600, bgHeight: 90, monitor: "" }
        });
        eq(DesktopLayout.dockRect(dockCtx, "DP-1", 1920, 1080),
           { x: 660, y: 980, width: 600, height: 100 },
           "Dock geometry changed");
        eq(DesktopLayout.dockRect(makeCtx({ dock: { dockEnabled: false } }), "DP-1", 1920, 1080), null,
           "a disabled Dock still reserves space");
        eq(DesktopLayout.dockRect(makeCtx({ dock: { dockEnabled: true, monitor: "HDMI-1" } }),
                                  "DP-1", 1920, 1080), null,
           "a Dock pinned to another monitor still reserves space");
        eq(DesktopLayout.dockRect(makeCtx({ dock: { dockEnabled: true, bgWidth: 0, bgHeight: 0, monitor: "" } }),
                                  "DP-1", 1920, 1080),
           { x: 690, y: 982, width: 540, height: 98 },
           "zero bgWidth/bgHeight did not use the 540/88 fallbacks");
        eq(DesktopLayout.dockRect(makeCtx({ dock: { dockEnabled: true, bgWidth: 600, bgHeight: 90, monitor: "" } }),
                                  "DP-1", 400, 500),
           { x: 0, y: 400, width: 400, height: 100 },
           "a screen narrower than the Dock minimum was not clamped to the screen");

        eq(DesktopLayout.barBottom(makeCtx({ bar: { barEnabled: true, barH: 30 } })), 30,
           "barBottom ignored barH");
        eq(DesktopLayout.barBottom(makeCtx({ bar: { barEnabled: false, barH: 30 } })), 0,
           "barBottom ignored a disabled bar");
        eq(DesktopLayout.barBottom(makeCtx()), 0, "barBottom with no bar is not 0");

        eq(DesktopLayout.freeBottom(dockCtx, "DP-1", 1920, 1080, 500, 700), 980,
           "freeBottom did not stop above the Dock");
        eq(DesktopLayout.freeBottom(dockCtx, "DP-1", 1920, 1080, 1300, 1400), 1080,
           "freeBottom beside the Dock is not the screen height");
        eq(DesktopLayout.freeBottom(dockCtx, "DP-1", 1920, 1080, 500, 660), 1080,
           "a range merely touching the Dock's left edge counted as an intersection");
        eq(DesktopLayout.freeBottom(dockCtx, "DP-1", 1920, 1080, 1260, 1300), 1080,
           "a range merely touching the Dock's right edge counted as an intersection");
        eq(DesktopLayout.freeBottom(makeCtx(), "DP-1", 1920, 1080, 500, 700), 1080,
           "freeBottom without a Dock is not the screen height");

        var widgets = makeWidgets("DP-1", [
            { wx: 100, wy: 100, wsize: "medium" },
            { wx: 300, wy: 100, wsize: "large", wscreen: "DP-1" },
            { wx: 500, wy: 100, wsize: "medium", wscreen: "" },
            { wx: 700, wy: 100, wsize: "medium", wscreen: "HDMI-1" }
        ]);
        var wc = makeCtx({ widgets: widgets });
        eq(DesktopLayout.widgetRects(wc, "DP-1"),
           [{ x: 100, y: 100, width: 96, height: 104 },
            { x: 300, y: 100, width: 200, height: 150 },
            { x: 500, y: 100, width: 96, height: 104 }],
           "widgetRects did not keep matching footprints in model order");
        eq(DesktopLayout.widgetRects(wc, "HDMI-1"), [],
           "widgets were reserved on a non-primary screen");
        eq(DesktopLayout.widgetRects(makeCtx({ widgets: { primaryScreen: "DP-1" } }), "DP-1"), [],
           "a widgets context without a model produced footprints");

        var both = makeCtx({
            widgets: makeWidgets("DP-1", [{ wx: 100, wy: 100, wsize: "medium" }]),
            dock: { dockEnabled: true, bgWidth: 600, bgHeight: 90, monitor: "" },
            bar: { barEnabled: true, barH: 30 }
        });
        eq(DesktopLayout.blockers(both, "DP-1", 1000, 800),
           [{ x: 94, y: 94, width: 108, height: 116 },
            { x: 194, y: 694, width: 612, height: 112 }],
           "blockers are not padded by 6 px, widgets-first, Dock-last, bar-excluded");
        eq(DesktopLayout.blockers(makeCtx({ dock: { dockEnabled: false } }), "DP-1", 1000, 800), [],
           "a disabled Dock produced a blocker");
    }

    // ── L11: placeNear ─────────────────────────────────────────────────────
    function testPlaceNear() {
        var c = makeCtx();
        eq(DesktopLayout.placeNear(200, 100, 500, 400, c, "DP-1", 1000, 800),
           { x: 500, y: 400, score: 0 },
           "a free requested point was not returned as-is");
        // The requested point is outside the screen; the clamp lands on the
        // free (528,60), which is not on the 24 px scan. HEAD returns it
        // rather than the nearest scan point (512,60).
        var clampCtx = makeCtx({ bar: { barEnabled: true, barH: 52 } });
        eq(DesktopLayout.blockers(clampCtx, "DP-1", 1040, 248), [],
           "the free clamp case unexpectedly has a blocker");
        eq(DesktopLayout.placeNear(504, 270, 856, 328, clampCtx, "DP-1", 1040, 248),
           { x: 528, y: 60, score: 179408 },
           "a free off-grid clamped candidate was replaced by the 24 px scan");
        // Literal clamp example: 528,60 is outside the allowed x range and
        // must come back as 512,60, not a point near the request.
        eq(DesktopLayout.placeNear(200, 100, 528, 60, c, "DP-1", 720, 800),
           { x: 512, y: 60, score: 256 },
           "an in-bounds clamp did not return the clamped free point");
        eq(DesktopLayout.placeNear(200, 100, 500, 0,
                                   makeCtx({ bar: { barEnabled: true, barH: 30 } }),
                                   "DP-1", 1000, 800),
           { x: 500, y: 38, score: 1444 },
           "a point under the top bar was not clamped below it");
        eq(DesktopLayout.placeNear(100, 100, 10, 10, c, "DP-1", 50, 50),
           { x: 8, y: 8, score: 8 },
           "a tiny screen did not clamp the placement to the 8 px margin");
        eq(DesktopLayout.placeNear(2000, 2000, 10, 10, c, "DP-1", 1000, 800),
           { x: 8, y: 8, score: 8 },
           "an oversized box did not clamp to the 8 px margin");

        var dockCtx = makeCtx({ dock: { dockEnabled: true, bgWidth: 600, bgHeight: 90, monitor: "" } });
        eq(DesktopLayout.placeNear(200, 100, 500, 750, dockCtx, "DP-1", 1000, 800),
           { x: 488, y: 584, score: 27700 },
           "placeNear did not prefer a zero-overlap position over the Dock");
        var nearDock = DesktopLayout.placeNear(200, 100, 500, 750, dockCtx, "DP-1", 1000, 800);
        var dockPad = { x: 194, y: 694, width: 612, height: 112 };
        var overlapX = Math.min(nearDock.x + 200, dockPad.x + dockPad.width) - Math.max(nearDock.x, dockPad.x);
        var overlapY = Math.min(nearDock.y + 100, dockPad.y + dockPad.height) - Math.max(nearDock.y, dockPad.y);
        check(overlapX <= 0 || overlapY <= 0, "placeNear returned a box over the Dock blocker");

        var widgetCtx = makeCtx({
            widgets: makeWidgets("DP-1", [{ wx: 100, wy: 100, wsize: "medium" }])
        });
        eq(DesktopLayout.placeNear(200, 100, 150, 120, widgetCtx, "DP-1", 1000, 800),
           { x: 224, y: 128, score: 5540 },
           "placeNear did not prefer a zero-overlap position over a widget");
        var nearWidget = DesktopLayout.placeNear(200, 100, 150, 120, widgetCtx, "DP-1", 1000, 800);
        check(nearWidget.x >= 202 || nearWidget.y >= 210,
              "placeNear still overlapped the widget blocker");
    }

    // ── L12-L14: computeLayout, stored positions, collisions ───────────────
    function testLayout() {
        var c = makeCtx();
        var items = [{ name: "a" }, { name: "b" }, { name: "c" }];
        var layout = DesktopLayout.computeLayout(c, items, {}, "DP-1", 1000, 800);
        eq(layout.a, { x: 868, y: 44 }, "the first icon is not in the rightmost top cell");
        eq(layout.b, { x: 868, y: 160 }, "the second icon does not follow down the column");
        eq(layout.c, { x: 868, y: 276 }, "the third icon does not follow down the column");

        var wanted = DesktopLayout.computeLayout(c, items,
            { "DP-1::a": { x: 84, y: 44 } }, "DP-1", 1000, 800);
        eq(wanted.a, { x: 84, y: 44 }, "a stored position was not honoured");
        var lastRow = DesktopLayout.computeLayout(c, items,
            { "DP-1::a": { x: 868, y: 624 } }, "DP-1", 1000, 800);
        eq(lastRow.a, { x: 868, y: 624 }, "a position in the last row was not honoured");

        var many = [];
        for (var i = 0; i < 53; i++) many.push({ name: "i" + i });
        var full = DesktopLayout.computeLayout(c, many, {}, "DP-1", 1000, 800);
        var placed = 0, missing = 0;
        for (var k in full) { if (full[k]) placed++; else missing++; }
        eq(placed, 48, "an 8x6 grid did not place 48 items");
        eq(missing, 5, "more items than cells did not yield null for the overflow");
        eq(full.i52, null, "the last overflowing item was placed");

        // Negative x is measured from the right edge; negative y is not special.
        eq(DesktopLayout.computeLayout(c, [{ name: "a" }],
            { "DP-1::a": { x: -100, y: 44 } }, "DP-1", 1000, 800).a,
           { x: 868, y: 44 }, "a negative x was not measured from the right edge");
        eq(DesktopLayout.computeLayout(c, [{ name: "a" }],
            { "DP-1::a": { x: 868, y: -1000 } }, "DP-1", 1000, 800).a,
           { x: 868, y: 44 }, "a negative y was converted instead of treated as a point");
        eq(DesktopLayout.computeLayout(c, [{ name: "a" }],
            { "DP-1::a": { x: -999999, y: -999999 } }, "DP-1", 1000, 800).a,
           { x: 84, y: 44 }, "a huge negative point did not choose the nearest cell");
        eq(DesktopLayout.computeLayout(c, [{ name: "a" }],
            { "DP-1::a": { x: 999999, y: 999999 } }, "DP-1", 1000, 800).a,
           { x: 868, y: 624 }, "a huge positive point did not choose the nearest cell");
        eq(DesktopLayout.computeLayout(c, [{ name: "a" }],
            { "DP-1::a": { x: "bad", y: 44 } }, "DP-1", 1000, 800).a,
           null, "a non-numeric x was placed instead of yielding null");
        eq(DesktopLayout.computeLayout(c, [{ name: "a" }],
            { "DP-1::a": { x: 868, y: "bad" } }, "DP-1", 1000, 800).a,
           null, "a non-numeric y was placed instead of yielding null");

        // Two items wanting the same cell, and duplicate names.
        var shared = DesktopLayout.computeLayout(c, [{ name: "a" }, { name: "b" }],
            { "DP-1::a": { x: 868, y: 44 }, "DP-1::b": { x: 868, y: 44 } },
            "DP-1", 1000, 800);
        eq(shared.a, { x: 868, y: 44 }, "the first of two items wanting a cell did not get it");
        eq(shared.b, { x: 756, y: 44 }, "the second item did not get the next nearest free cell");
        check(shared.a.x !== shared.b.x || shared.a.y !== shared.b.y,
              "two items were placed in the same cell");

        var duplicate = DesktopLayout.computeLayout(c,
            [{ name: "a" }, { name: "a" }, { name: "b" }], {}, "DP-1", 1000, 800);
        eq(duplicate.a, { x: 868, y: 160 },
           "a duplicate name did not overwrite the result with its second cell");
        eq(duplicate.b, { x: 868, y: 276 },
           "a duplicate name did not consume two cells");

        var widgetCtx = makeCtx({
            widgets: makeWidgets("DP-1", [{ wx: 868, wy: 44, wsize: "medium" }])
        });
        var skipped = DesktopLayout.computeLayout(widgetCtx, items, {}, "DP-1", 1000, 800);
        eq(skipped.a, { x: 868, y: 160 }, "a widget did not move the first icon out of its cell");
        eq(skipped.b, { x: 868, y: 276 }, "the icon after a skipped first cell is misplaced");
        eq(skipped.c, { x: 868, y: 392 }, "the third icon after a skipped first cell is misplaced");

        // Malformed places: the pure contract currently throws on null.
        var threw = false;
        try { DesktopLayout.computeLayout(c, items, null, "DP-1", 1000, 800); }
        catch (e) { threw = true; }
        check(threw, "computeLayout with null places did not throw");
        threw = false;
        try { DesktopLayout.computeLayout(c, items, undefined, "DP-1", 1000, 800); }
        catch (e2) { threw = true; }
        check(threw, "computeLayout with missing places did not throw");

        // Screen names and item names are not escaped; :: is ambiguous.
        eq(DesktopLayout.positionKey("A::B", "c"), "A::B::c",
           "positionKey changed the screen-scoped separator");
        eq(DesktopLayout.positionKey("A", "B::c"), "A::B::c",
           "positionKey did not reproduce the :: ambiguity");
        eq(DesktopLayout.computeLayout(c, [{ name: "c" }],
            { "A::B::c": { x: 84, y: 44 } }, "A::B", 1000, 800).c,
           { x: 84, y: 44 }, "the ambiguous key did not apply to the first split");
        eq(DesktopLayout.computeLayout(c, [{ name: "B::c" }],
            { "A::B::c": { x: 84, y: 44 } }, "A", 1000, 800)["B::c"],
           { x: 84, y: 44 }, "the ambiguous key did not apply to the second split");
    }

    // ── L13: screen-scoped keys and isolation ─────────────────────────────
    function testLegacy() {
        var c = makeCtx();
        var items = [{ name: "a" }];
        eq(DesktopLayout.computeLayout(c, items, { a: { x: 84, y: 44 } }, "DP-1", 1000, 800).a,
           { x: 868, y: 44 }, "an unscoped key should not be read");
        eq(DesktopLayout.computeLayout(c, items, { a: { x: 84, y: 44 } }, "HDMI-1", 1000, 800).a,
           { x: 868, y: 44 }, "an unscoped key leaked to another screen");
        eq(DesktopLayout.computeLayout(c, items,
            { "DP-1::a": { x: 84, y: 44 } }, "DP-1", 1000, 800).a,
           { x: 84, y: 44 }, "a screen-scoped key was not read");
        eq(DesktopLayout.computeLayout(c, items,
            { "HDMI-1::a": { x: 84, y: 44 } }, "DP-1", 1000, 800).a,
           { x: 868, y: 44 }, "another screen's key leaked into this screen");
    }

    // ── L15: cell freedom, nearest-free search ─────────────────────────────
    function testCollisions() {
        var c = makeCtx();
        var metrics = DesktopLayout.screenMetrics(null, "DP-1");
        eq(DesktopLayout.isCellFree(c, metrics, { x: 868, y: 44 }, "DP-1", 1000, 800,
                                    [{ x: 868, y: 44, width: 112, height: 116 }]), false,
           "isCellFree ignored an occupied cell");
        eq(DesktopLayout.isCellFree(c, metrics, { x: 868, y: 160 }, "DP-1", 1000, 800,
                                    [{ x: 868, y: 44, width: 112, height: 116 }]), true,
           "isCellFree rejected a free cell");

        eq(DesktopLayout.collidesWithWidget(makeCtx({
              widgets: makeWidgets("DP-1", [{ wx: 100, wy: 100, wsize: "medium" }])
           }), 150, 120, "DP-1"), true, "a widget collision was missed");
        eq(DesktopLayout.collidesWithWidget(makeCtx(), 150, 120, "DP-1"), false,
           "a missing widgets context still collides");
        eq(DesktopLayout.collidesWithDock(makeCtx({
              dock: { dockEnabled: true, bgWidth: 600, bgHeight: 90, monitor: "" }
           }), 660, 980, "DP-1", 1920, 1080), true, "a Dock collision was missed");
        eq(DesktopLayout.collidesWithDock(makeCtx(), 660, 980, "DP-1", 1920, 1080), false,
           "a missing Dock still collides");

        eq(DesktopLayout.nearestFreePlace(c, "b", "DP-1", 868, 44, 1000, 800,
              { a: { x: 868, y: 44 }, c: { x: 868, y: 276 } }),
           { x: 756, y: 44 }, "nearestFreePlace did not find the nearest free cell");
        eq(DesktopLayout.nearestFreePlace(c, "a", "DP-1", 868, 44, 1000, 800,
              { a: { x: 868, y: 44 }, b: null }),
           { x: 868, y: 44 }, "nearestFreePlace did not ignore its own name");
        eq(DesktopLayout.nearestFreePlace(c, "c", "DP-1", 0, 0, 1000, 800,
              { a: { x: 868, y: 44 }, b: null }),
           { x: 84, y: 44 }, "nearestFreePlace did not ignore a null entry");
        var all = DesktopLayout.gridCells(1000, 800, DesktopLayout.screenMetrics(null, "DP-1"));
        var fullLayout = {};
        for (var i = 0; i < all.length; i++) fullLayout["c" + i] = all[i];
        eq(DesktopLayout.nearestFreePlace(c, "x", "DP-1", 868, 44, 1000, 800, fullLayout), null,
           "nearestFreePlace found a cell in a full grid");
    }

    // ── L16: primary precedence ────────────────────────────────────────────
    function testPrimary() {
        var widgets = makeWidgets("W", [{ wx: 500, wy: 500, wsize: "medium" }]);
        var c = makeCtx({ widgets: widgets, primary: "P", screens: [{ name: "S" }] });
        eq(DesktopLayout.widgetRects(c, "W").length, 1,
           "widgets.primaryScreen did not win the primary precedence");
        eq(DesktopLayout.widgetRects(c, "P"), [],
           "widgets.primaryScreen was overridden by ctx.primary");

        var emptyWidgets = makeWidgets("", [{ wx: 500, wy: 500, wsize: "medium" }]);
        var pc = makeCtx({ widgets: emptyWidgets, primary: "P", screens: [{ name: "S" }] });
        eq(DesktopLayout.widgetRects(pc, "P").length, 1,
           "an empty widgets.primaryScreen did not fall back to ctx.primary");
        eq(DesktopLayout.widgetRects(pc, "S"), [],
           "screens[0] was used before ctx.primary");

        var noPrimary = makeCtx({ widgets: makeWidgets("", [{ wx: 1, wy: 1, wsize: "medium" }]),
                                  primary: "", screens: [{ name: "S" }] });
        eq(DesktopLayout.widgetRects(noPrimary, "S").length, 1,
           "screens[0] was not the last-resort primary");

        var none = makeCtx({ widgets: null, primary: "", screens: [] });
        eq(DesktopLayout.widgetRects(none, "DP-1"), [],
           "widgets were reserved with no primary screen");

        var gone = makeCtx({ widgets: makeWidgets("GONE", [{ wx: 500, wy: 500, wsize: "medium" }]),
                             primary: "P", screens: [{ name: "S" }] });
        eq(DesktopLayout.widgetRects(gone, "GONE").length, 1,
           "a nonexistent primary screen lost its widget footprint");
    }

    // ── L18: QML/JS parity, wrapper arity and return shape ─────────────────
    function testAdapterParity() {
        var dock = makeDock(64, true, { "HDMI-1": { desktopIconSize: 100, desktopIcons: false } });
        var widgets = makeWidgets("DP-1", [{ wx: 100, wy: 100, wsize: "large" }]);
        var c = makeCtx({ dock: dock, bar: { barEnabled: true, barH: 30 }, widgets: widgets });
        var m = DesktopLayout.screenMetrics(dock, "DP-1");
        var items = [{ name: "a" }, { name: "b" }];
        var places = { "DP-1::a": { x: 24, y: 42 } };
        var layout = { a: { x: 888, y: 42 }, b: null };

        eq(DesktopLayout.screenMetrics(dock, "DP-1"), Pure.screenMetrics(dock, "DP-1"),
           "screenMetrics QML/JS parity failed");
        eq(DesktopLayout.positionKey("DP-1", "a"), Pure.positionKey("DP-1", "a"),
           "positionKey QML/JS parity failed");
        eq(DesktopLayout.rectanglesOverlap(0, 0, 10, 10, { x: 5, y: 5, width: 10, height: 10 }, 0),
           Pure.rectanglesOverlap(0, 0, 10, 10, { x: 5, y: 5, width: 10, height: 10 }, 0),
           "rectanglesOverlap QML/JS parity failed");
        eq(DesktopLayout.widgetRects(c, "DP-1"), Pure.widgetRects(c, "DP-1"),
           "widgetRects QML/JS parity failed");
        eq(DesktopLayout.dockRect(c, "DP-1", 1000, 800), Pure.dockRect(c, "DP-1", 1000, 800),
           "dockRect QML/JS parity failed");
        eq(DesktopLayout.barBottom(c), Pure.barBottom(c), "barBottom QML/JS parity failed");
        eq(DesktopLayout.freeBottom(c, "DP-1", 1000, 800, 100, 200),
           Pure.freeBottom(c, "DP-1", 1000, 800, 100, 200),
           "freeBottom QML/JS parity failed");
        eq(DesktopLayout.blockers(c, "DP-1", 1000, 800), Pure.blockers(c, "DP-1", 1000, 800),
           "blockers QML/JS parity failed");
        eq(DesktopLayout.placeNear(200, 100, 500, 750, c, "DP-1", 1000, 800),
           Pure.placeNear(200, 100, 500, 750, c, "DP-1", 1000, 800),
           "placeNear QML/JS parity failed");
        eq(DesktopLayout.collidesWithWidget(c, 150, 120, "DP-1"),
           Pure.collidesWithWidget(c, 150, 120, "DP-1"),
           "collidesWithWidget QML/JS parity failed");
        eq(DesktopLayout.collidesWithDock(c, 660, 980, "DP-1", 1000, 800),
           Pure.collidesWithDock(c, 660, 980, "DP-1", 1000, 800),
           "collidesWithDock QML/JS parity failed");
        eq(DesktopLayout.gridCells(1000, 800, m), Pure.gridCells(1000, 800, m),
           "gridCells QML/JS parity failed");
        eq(DesktopLayout.isCellFree(c, m, { x: 888, y: 42 }, "DP-1", 1000, 800, []),
           Pure.isCellFree(c, m, { x: 888, y: 42 }, "DP-1", 1000, 800, []),
           "isCellFree QML/JS parity failed");
        eq(DesktopLayout.computeLayout(c, items, places, "DP-1", 1000, 800),
           Pure.computeLayout(c, items, places, "DP-1", 1000, 800),
           "computeLayout QML/JS parity failed");
        eq(DesktopLayout.nearestFreePlace(c, "b", "DP-1", 888, 42, 1000, 800, layout),
           Pure.nearestFreePlace(c, "b", "DP-1", 888, 42, 1000, 800, layout),
           "nearestFreePlace QML/JS parity failed");
        eq(DesktopLayout.pointOverWidget([{ x: 100, y: 100, width: 200, height: 150 }], 150, 150),
           Pure.pointOverWidget([{ x: 100, y: 100, width: 200, height: 150 }], 150, 150),
           "pointOverWidget QML/JS parity failed");
    }

    // ── L20: desktop.json store, parse and write contract ──────────────────
    function testStore() {
        FileDisk.reset({});
        places = ({});
        FileDisk.reload(filePath);
        eq(places, {}, "a missing desktop.json did not leave places empty");
        eq(FileDisk.writes.length, 0, "a missing desktop.json was written on load");

        FileDisk.reset({});
        FileDisk.write(filePath, "");
        FileDisk.reload(filePath);
        eq(places, {}, "an empty desktop.json did not reset places to {}");

        FileDisk.write(filePath, "{ not json");
        var beforeParse = FileDisk.writes.length;
        FileDisk.reload(filePath);
        eq(places, {}, "malformed JSON did not reset places to {}");
        eq(FileDisk.writes.length, beforeParse, "a parse failure overwrote desktop.json");

        FileDisk.write(filePath, "null");
        FileDisk.reload(filePath);
        eq(places, null, "JSON null was not assigned as-is");
        FileDisk.write(filePath, "[]");
        FileDisk.reload(filePath);
        check(Array.isArray(places), "a JSON array was not assigned as-is");
        FileDisk.write(filePath, "5");
        FileDisk.reload(filePath);
        eq(places, 5, "a JSON number was not assigned as-is");

        FileDisk.write(filePath, JSON.stringify({
            "OLD::gone": { x: 1, y: 2 },
            "legacy": { x: 3, y: 4 }
        }));
        FileDisk.reload(filePath);
        eq(places["OLD::gone"], { x: 1, y: 2 }, "load dropped an old screen entry");
        eq(places.legacy, { x: 3, y: 4 }, "load dropped a legacy entry");

        var writes = FileDisk.writes.length;
        setPlace("a", "DP-1", 24, 42);
        eq(FileDisk.writes.length, writes + 1, "setPlace did not write exactly once");
        eq(places["DP-1::a"], { x: 24, y: 42 }, "setPlace did not add the screen-scoped key");
        eq(places["OLD::gone"], { x: 1, y: 2 }, "setPlace pruned an old screen entry");
        eq(places.legacy, { x: 3, y: 4 }, "setPlace deleted the legacy entry");

        var saved = JSON.parse(FileDisk.read(filePath));
        eq(saved["DP-1::a"], { x: 24, y: 42 }, "the saved file lost the new screen key");
        eq(saved["OLD::gone"], { x: 1, y: 2 }, "the saved file pruned an old screen key");
        eq(saved.legacy, { x: 3, y: 4 }, "the saved file deleted the legacy key");
        check(FileDisk.read(filePath).indexOf("\n  \"") >= 0,
              "desktop.json was not written as pretty JSON");

        writes = FileDisk.writes.length;
        setPlaces("DP-1", { b: { x: 120, y: 42 }, c: { x: 216, y: 42 } });
        eq(FileDisk.writes.length, writes + 1, "setPlaces did not coalesce into one write");
        eq(places["DP-1::b"], { x: 120, y: 42 }, "setPlaces lost the first key");
        eq(places["DP-1::c"], { x: 216, y: 42 }, "setPlaces lost the second key");

        // The write guard defers an external change for 600 ms.
        setPlace("a", "DP-1", 24, 42);
        check(placeFile.writingPlaces, "the write guard was not marked");
        FileDisk.write(filePath, JSON.stringify({ "EXT::x": { x: 9, y: 9 } }));
        FileDisk.notify(filePath);
        eq(places["DP-1::a"], { x: 24, y: 42 },
           "a fileChanged during the write guard reloaded immediately");
        check(placeFile.reloadPending, "the deferred reload was not queued");
        TestClock.advance(599);
        check(placeFile.writingPlaces, "the write guard expired before 600 ms");
        TestClock.advance(1);
        check(!placeFile.writingPlaces, "the write guard did not clear after 600 ms");
        eq(places["EXT::x"], { x: 9, y: 9 },
           "the deferred reload did not pick up the external change");

        FileDisk.write(filePath, JSON.stringify({ "NEXT::y": { x: 7, y: 8 } }));
        FileDisk.notify(filePath);
        eq(places["NEXT::y"], { x: 7, y: 8 },
           "an external change after the guard did not reload");

        FileDisk.write(filePath, "oops");
        FileDisk.notify(filePath);
        eq(places, {}, "a malformed external reload did not reset places to {}");
    }

    // ── L19, L21: per-screen policy and hotplug ────────────────────────────
    function testPerScreen() {
        Settings.reset();
        Settings.dock = ({ desktopIconSize: 64, desktopIcons: true,
                           dockEnabled: true, bgWidth: 600, bgHeight: 90, monitor: "" });
        Settings.overlays = ({ "HDMI-1": { desktopIconSize: 100, desktopIcons: false } });
        var d = dockFromSettings();
        eq(DesktopLayout.screenMetrics(d, "DP-1"),
           { iconSize: 64, cellW: 112, cellH: 116, enabled: true },
           "the global Dock metrics changed");
        eq(DesktopLayout.screenMetrics(d, "HDMI-1"),
           { iconSize: 100, cellW: 148, cellH: 152, enabled: false },
           "the per-screen overlay metrics changed");
        eq(enabledScreens(d), ["DP-1"], "a disabled overlay screen was still enabled");

        Settings.bar = ({ profile: "lite", reduceTransparency: false });
        eq(DesktopLayout.screenMetrics(dockFromSettings(), "DP-1").enabled, true,
           "screenMetrics read Settings.bar.profile directly");
        var cd = consumerDock();
        eq(DesktopLayout.screenMetrics(cd, "DP-1").enabled, false,
           "the lite consumer did not disable desktop icons");
        eq(DesktopLayout.screenMetrics(cd, "HDMI-1").enabled, false,
           "the lite consumer did not disable the overlay screen");
        eq(enabledScreens(cd), [], "the lite consumer left a screen enabled");
        eq(Settings.calls.length, 0, "applying the lite policy wrote settings");

        Settings.bar = ({ profile: "full", reduceTransparency: true });
        var rd = consumerDock();
        eq(DesktopLayout.screenMetrics(rd, "DP-1").enabled, true,
           "reduce transparency disabled desktop icons");
        eq(DesktopLayout.screenMetrics(rd, "HDMI-1").enabled, false,
           "reduce transparency changed the overlay enablement");

        var before = JSON.stringify(DesktopLayout.screenMetrics(dockFromSettings(), "DP-1"));
        Settings.generation++;
        eq(JSON.stringify(DesktopLayout.screenMetrics(dockFromSettings(), "DP-1")), before,
           "a Settings generation bump changed the metrics");

        // A disabled screen keeps its keys; re-enabling restores the position.
        var saved = { "HDMI-1::a": { x: 84, y: 44 }, "DP-1::a": { x: 868, y: 44 } };
        eq(DesktopLayout.computeLayout(makeCtx(), [{ name: "a" }], saved,
                                       "HDMI-1", 1000, 800).a,
           { x: 84, y: 44 }, "a disabled screen's stored position was not usable");
        eq(enabledScreens(dockFromSettings()).indexOf("HDMI-1"), -1,
           "the disabled screen is still in enabledScreens");
        Settings.overlays = ({});
        check(enabledScreens(dockFromSettings()).indexOf("HDMI-1") >= 0,
              "re-enabling the screen did not restore enabledScreens");
        eq(DesktopLayout.computeLayout(makeCtx(), [{ name: "a" }], saved,
                                       "HDMI-1", 1000, 800).a,
           { x: 84, y: 44 }, "re-enabling the screen did not restore its position");

        // Hotplug and an empty screen list must not crash or read legacy keys.
        Quickshell.screens = [{ name: "NEW-1" }];
        eq(enabledScreens(dockFromSettings()), ["NEW-1"],
           "a hotplugged screen was not picked up by enabledScreens");
        eq(DesktopLayout.computeLayout(makeCtx({ screens: Quickshell.screens }),
                                       [{ name: "a" }], {}, "NEW-1", 1000, 800).a,
           { x: 868, y: 44 }, "a hotplugged screen did not get a fresh layout");
        Quickshell.screens = [];
        eq(enabledScreens(dockFromSettings()), [],
           "an empty screen list still enabled a screen");
        eq(DesktopLayout.computeLayout(makeCtx({ screens: [] }), [{ name: "a" }],
                                       { a: { x: 84, y: 44 } }, "DP-1", 1000, 800).a,
           { x: 868, y: 44 }, "an empty screen list still read a legacy key");
    }

    function finish() {
        if (failures.length > 0) {
            console.error("backend-desktop-layout: FAIL " + failures.length
                          + " of " + checks + " checks");
            for (var i = 0; i < failures.length; i++)
                console.error("backend-desktop-layout: " + failures[i]);
            Qt.exit(1);
            return;
        }
        console.log("backend-desktop-layout: " + checks + " behaviour checks");
        Qt.exit(0);
    }

    function run() {
        setup();
        testExports();
        testMetrics();
        testGrid();
        testGeometry();
        testPlaceNear();
        testLayout();
        testLegacy();
        testCollisions();
        testPrimary();
        testAdapterParity();
        testStore();
        testPerScreen();
        finish();
    }

    Component.onCompleted: {
        try {
            run();
        } catch (e) {
            console.error("backend-desktop-layout: exception: " + e);
            Qt.exit(2);
        }
    }
}
