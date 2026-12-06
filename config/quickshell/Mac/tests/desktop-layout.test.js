// Desktop grid geometry: the pure helpers extracted into
// services/DesktopLayout.js are exercised with synthetic screens, docks,
// widgets and items. Desktop.qml must delegate to them instead of keeping a
// second copy of the layout math.
const fs = require('fs');
const path = require('path');
const { resolveAsset } = require('./_siblings');
const L = require(resolveAsset('services/DesktopLayout.js'));

const root = path.join(__dirname, '..');
const read = p => fs.readFileSync(resolveAsset(p), 'utf8');
let bad = 0;
const ok = (cond, msg) => { if (!cond) { console.error(msg); bad++; } };
const close = (a, b) => Math.abs(a - b) < 0.0001;

const screens = [{ name: 'DP-1' }, { name: 'HDMI-1' }];
const ctx = extra => Object.assign({ dock: null, bar: null, widgets: null, screens: screens }, extra || {});
const metricsOf = (dock, name) => L.screenMetrics(dock, name);

// ── metrics ───────────────────────────────────────────────────────────────
const plain = metricsOf(null, 'DP-1');
ok(plain.iconSize === 64 && plain.cellW === 112 && plain.cellH === 116, 'default metrics changed');
ok(plain.enabled === true, 'desktop icons are not enabled without a dock');

const dock = {
    desktopIconSize: 64,
    desktopIcons: true,
    dockForScreen: name => name === 'HDMI-1' ? { desktopIconSize: 100, desktopIcons: false } : ({})
};
const primary = metricsOf(dock, 'DP-1');
ok(primary.iconSize === 64 && primary.cellW === 112 && primary.cellH === 116 && primary.enabled === true,
   'dock fallback metrics changed');
const secondary = metricsOf(dock, 'HDMI-1');
ok(secondary.iconSize === 100 && secondary.cellW === 148 && secondary.cellH === 152 && secondary.enabled === false,
   'per-screen overlay metrics changed');
ok(metricsOf({ desktopIconSize: 500, desktopIcons: 1 }, 'DP-1').iconSize === 128, 'icon size is not clamped at 128');
ok(metricsOf({ desktopIconSize: 2, desktopIcons: 1 }, 'DP-1').iconSize === 32, 'icon size is not clamped at 32');
ok(metricsOf({ desktopIconSize: 2, desktopIcons: 1 }, 'DP-1').enabled === false,
   'enabled must stay strictly `=== true`');

// ── grid cells ────────────────────────────────────────────────────────────
const cells = L.gridCells(1000, 800, { cellW: 100, cellH: 100 });
ok(cells.length === 63, 'grid cell count changed (9 columns x 7 rows)');
ok(cells[0].x === 880 && cells[0].y === 44, 'the grid no longer starts at the rightmost column');
ok(cells[1].x === 880 && cells[1].y === 144, 'the grid no longer fills top to bottom');
ok(cells[6].x === 880 && cells[6].y === 644, 'the first column does not end at the bottom row');
ok(cells[7].x === 780 && cells[7].y === 44, 'the second column is not one cell to the left');
ok(L.gridCells(50, 50, { cellW: 100, cellH: 100 }).length === 0, 'a too-small screen must yield no cells');

// ── rectangles, dock, bar, blockers ──────────────────────────────────────
ok(L.rectanglesOverlap(0, 0, 10, 10, { x: 5, y: 5, width: 10, height: 10 }, 0) === true,
   'overlapping rectangles are missed');
ok(L.rectanglesOverlap(0, 0, 10, 10, { x: 10, y: 0, width: 10, height: 10 }, 0) === false,
   'touching rectangles count as overlapping without a gap');
ok(L.rectanglesOverlap(0, 0, 10, 10, { x: 10, y: 0, width: 10, height: 10 }, 1) === true,
   'a gap does not widen the overlap test');

const dockCtx = ctx({ dock: { dockEnabled: true, bgWidth: 600, bgHeight: 90, monitor: '' } });
const dr = L.dockRect(dockCtx, 'DP-1', 1920, 1080);
ok(dr && close(dr.x, 660) && close(dr.y, 980) && close(dr.width, 600) && close(dr.height, 100),
   'dock geometry changed');
ok(L.dockRect(ctx({ dock: { dockEnabled: false } }), 'DP-1', 1920, 1080) === null,
   'a disabled dock still reserves space');
ok(L.dockRect(ctx({ dock: { dockEnabled: true, monitor: 'HDMI-1' } }), 'DP-1', 1920, 1080) === null,
   'a dock pinned to another monitor still reserves space');
ok(L.freeBottom(dockCtx, 'DP-1', 1920, 1080, 500, 700) === 980, 'freeBottom does not stop above the dock');
ok(L.freeBottom(dockCtx, 'DP-1', 1920, 1080, 1300, 1400) === 1080,
   'freeBottom is not full height beside the dock');
ok(L.barBottom(ctx({ bar: { barEnabled: true, barH: 30 } })) === 30, 'barBottom ignores the bar height');
ok(L.barBottom(ctx({ bar: { barEnabled: false, barH: 30 } })) === 0, 'barBottom ignores barEnabled');

const widget = { wx: 100, wy: 100, wsize: 'medium' };
const widgets = {
    model: { count: 1, get: () => widget },
    dims: () => [200, 150]
};
const widgetCtx = ctx({ widgets: widgets });
ok(JSON.stringify(L.widgetRects(widgetCtx, 'DP-1')) === JSON.stringify([{ x: 100, y: 100, width: 200, height: 150 }]),
   'widget rects changed');
ok(L.widgetRects(widgetCtx, 'HDMI-1').length === 0, 'widgets are reserved on a non-primary screen');
const bl = L.blockers(widgetCtx, 'DP-1', 1000, 800);
ok(bl.length === 1 && bl[0].x === 94 && bl[0].y === 94 && bl[0].width === 212 && bl[0].height === 162,
   'widget blockers are not padded by 6 px');
const dockBl = L.blockers(dockCtx, 'DP-1', 1920, 1080);
ok(dockBl.length === 1 && dockBl[0].x === 654 && dockBl[0].y === 974 && dockBl[0].width === 612 && dockBl[0].height === 112,
   'dock blockers are not padded by 6 px');

// ── placement ─────────────────────────────────────────────────────────────
const free = L.placeNear(200, 100, 500, 400, ctx(), 'DP-1', 1000, 800);
ok(free.x === 500 && free.y === 400 && free.score === 0, 'a free point was not used as-is');
const underBar = L.placeNear(200, 100, 500, 0, ctx({ bar: { barEnabled: true, barH: 30 } }), 'DP-1', 1000, 800);
ok(underBar.y >= 38, 'a sheet can still land under the top bar');
const nearDock = L.placeNear(200, 100, 500, 750, dockCtx, 'DP-1', 1000, 800);
const dockPad = { x: 274, y: 696, width: 452, height: 110 };
const boxOverlap = (a, b) => Math.max(0, Math.min(a.x + 200, b.x + b.width) - Math.max(a.x, b.x))
    * Math.max(0, Math.min(a.y + 100, b.y + b.height) - Math.max(a.y, b.y));
ok(boxOverlap(nearDock, dockPad) === 0, 'placeNear returned a box on top of the dock');

// ── collisions ────────────────────────────────────────────────────────────
ok(L.collidesWithWidget(widgetCtx, 150, 120, 'DP-1') === true, 'widget collision is missed');
ok(L.collidesWithWidget(widgetCtx, 500, 500, 'DP-1') === false, 'widget collision is reported too far away');
ok(L.collidesWithWidget(widgetCtx, 150, 120, 'HDMI-1') === false, 'widget collision leaked to a non-primary screen');
ok(L.collidesWithDock(dockCtx, 660, 980, 'DP-1', 1920, 1080) === true, 'dock collision is missed');
ok(L.collidesWithDock(dockCtx, 100, 100, 'DP-1', 1920, 1080) === false, 'dock collision is reported too far away');
ok(L.collidesWithDock(ctx(), 660, 980, 'DP-1', 1920, 1080) === false, 'a missing dock still collides');

// ── layout ────────────────────────────────────────────────────────────────
const items = [{ name: 'a' }, { name: 'b' }, { name: 'c' }];
const layout = L.computeLayout(ctx(), items, {}, 'DP-1', 1000, 800);
ok(layout.a.x === 868 && layout.a.y === 44, 'the first icon no longer fills the rightmost top cell');
ok(layout.b.x === 868 && layout.b.y === 160, 'the second icon does not follow down the column');
ok(layout.c.x === 868 && layout.c.y === 276, 'the third icon does not follow down the column');
const seen = {};
let unique = true;
for (const key in layout) {
    const sig = layout[key].x + ',' + layout[key].y;
    if (seen[sig]) unique = false;
    seen[sig] = true;
}
ok(unique, 'two icons were placed in the same cell');

const wanted = L.computeLayout(ctx(), items, { 'DP-1::a': { x: 84, y: 44 } }, 'DP-1', 1000, 800);
ok(wanted.a.x === 84 && wanted.a.y === 44, 'a stored position is not honoured');
const negative = L.computeLayout(ctx(), items, { 'DP-1::a': { x: -100, y: 44 } }, 'DP-1', 1000, 800);
ok(negative.a.x === 868 && negative.a.y === 44, 'a negative x is not measured from the right edge');
const unscoped = L.computeLayout(ctx(), items, { a: { x: 84, y: 44 } }, 'DP-1', 1000, 800);
ok(unscoped.a.x === 868 && unscoped.a.y === 44, 'an unscoped place key should be ignored');

const firstCellWidget = {
    model: { count: 1, get: () => ({ wx: 868, wy: 44, wsize: 'small' }) },
    dims: () => [112, 116]
};
const skip = L.computeLayout(ctx({ widgets: firstCellWidget }), items, {}, 'DP-1', 1000, 800);
ok(!(skip.a.x === 868 && skip.a.y === 44), 'a widget does not move the icon out of its cell');
const empty = L.computeLayout(ctx(), items, {}, 'DP-1', 50, 50);
ok(empty.a === null, 'an icon is placed on a screen with no cells');

const nearest = L.nearestFreePlace(ctx(), 'b', 'DP-1', 868, 44, 1000, 800,
    { a: { x: 868, y: 44 }, c: { x: 868, y: 276 } });
ok(nearest.x === 756 && nearest.y === 44, 'nearestFreePlace does not skip occupied cells');
ok(L.nearestFreePlace(ctx(), 'a', 'DP-1', 868, 44, 1000, 800, {}) !== null,
   'a sole icon cannot be placed again');

// ── hit testing ───────────────────────────────────────────────────────────
const rects = [{ x: 100, y: 100, width: 200, height: 150 }];
ok(L.pointOverWidget(rects, 150, 150) === true, 'a point inside a widget is missed');
ok(L.pointOverWidget(rects, 300, 150) === true, 'the widget edge is excluded');
ok(L.pointOverWidget(rects, 301, 150) === false, 'a point outside a widget counts as inside');

// ── Desktop delegates; the math is not duplicated ────────────────────────
const desktop = read('Desktop.qml');
const layoutQml = read('services/DesktopLayout.qml');
const qmldir = read('services/qmldir');
ok(/import (?:"services"|LerpCore)/.test(desktop), 'Desktop does not import LerpCore');
ok(/function\s+screenSettings\(name\)\s*\{\s*return DesktopLayout\.screenMetrics\(dock, name\);/.test(desktop),
   'Desktop no longer delegates screenSettings');
for (const fn of ['computeLayout', 'nearestFreePlace', 'placeNear', 'gridCells', 'dockRect',
                  'collidesWithDock', 'blockers', 'rectanglesOverlap', 'isCellFree']) {
    ok(new RegExp('function\\s+' + fn + '\\s*\\([^)]*\\)\\s*\\{[^}]*DesktopLayout\\.' + fn + '\\s*\\(').test(desktop),
       'Desktop.' + fn + ' is not a delegation');
}
ok(!/dist < bestDistance/.test(desktop), 'Desktop still contains the nearest-cell search');
ok(!/overlapArea/.test(desktop), 'Desktop still contains the placement search');
ok(/^singleton DesktopLayout 1\.0 DesktopLayout\.qml$/m.test(qmldir),
   'services/qmldir does not export DesktopLayout');
ok(/^pragma Singleton$/m.test(layoutQml), 'DesktopLayout.qml is not a singleton');
ok(/Pure\.computeLayout/.test(layoutQml), 'DesktopLayout.qml does not use the pure module');

if (bad) process.exit(1);
console.log('desktop-layout: ok');
