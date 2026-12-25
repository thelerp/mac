.pragma library

var ccDefault = [
    "wifi", "nowplaying", "bluetooth", "record", "airplane", "keepawake",
    "darkmode", "nightshift", "focus", "display", "sound"
];

var categories = [
    { id: "all",          label: "All Controls",         glyph: "cc",       c1: "#8E8E93", c2: "#636366" },
    { id: "connectivity", label: "Connectivity",         glyph: "wifi",     c1: "#4FA8FF", c2: "#0A6CFF" },
    { id: "display",      label: "Display & Brightness", glyph: "sun",      c1: "#4FA8FF", c2: "#0A6CFF" },
    { id: "focus",        label: "Focus",                glyph: "moon",     c1: "#7D7AFF", c2: "#5E5CE6" },
    { id: "sound",        label: "Sound",                glyph: "speaker",  c1: "#FF6482", c2: "#FF2D55" },
    { id: "media",        label: "Now Playing",          glyph: "note",     c1: "#FF6482", c2: "#FF2D55" },
    { id: "capture",      label: "Screen & Capture",     glyph: "monitor",  c1: "#8E8E93", c2: "#636366" },
    { id: "gaming",       label: "Gaming",               glyph: "gamepad",  c1: "#4CD964", c2: "#28CD41" },
    { id: "plugins",      label: "Plugins",              glyph: "bolt",     c1: "#C77DFF", c2: "#AF52DE" }
];

var specs = [
    { id: "wifi",        label: "Wi-Fi",             glyph: "wifi",       category: "connectivity", w: 2, h: 1, sizes: [[1, 1], [2, 1], [2, 2]] },
    { id: "bluetooth",   label: "Bluetooth",         glyph: "bluetooth",  category: "connectivity", w: 2, h: 1, sizes: [[1, 1], [2, 1], [2, 2]] },
    { id: "airplane",    label: "Airplane Mode",     glyph: "airplane",   category: "connectivity", w: 1, h: 1, sizes: [[1, 1], [2, 1], [2, 2]] },
    { id: "focus",       label: "Do Not Disturb",    glyph: "moon",       category: "focus",        w: 2, h: 1, sizes: [[1, 1], [2, 1], [2, 2]] },
    { id: "nightshift",  label: "Night Shift",       glyph: "nightshift", category: "display",      w: 1, h: 1, sizes: [[1, 1], [2, 1], [2, 2]] },
    { id: "keepawake",   label: "Keep Awake",        glyph: "coffee",     category: "display",      w: 1, h: 1, sizes: [[1, 1], [2, 1], [2, 2]] },
    { id: "darkmode",    label: "Dark Mode",         glyph: "contrast",   category: "display",      w: 1, h: 1, sizes: [[1, 1], [2, 1], [2, 2]] },
    { id: "gaming",      label: "Game Mode",         glyph: "gamepad",    category: "gaming",       w: 2, h: 1, sizes: [[1, 1], [2, 1], [2, 2]] },
    { id: "record",      label: "Record Screen",     glyph: "record",     category: "capture",      w: 2, h: 1, sizes: [[1, 1], [2, 1], [2, 2]] },
    { id: "capture",     label: "Capture Screen",    glyph: "monitor",    category: "capture",      w: 2, h: 1, sizes: [[1, 1], [2, 1], [2, 2]] },
    { id: "capture_sel", label: "Capture Selection", glyph: "photo",      category: "capture",      w: 2, h: 1, sizes: [[1, 1], [2, 1], [2, 2]] },
    { id: "nowplaying",  label: "Now Playing",       glyph: "note",       category: "media",        w: 2, h: 2, sizes: [[2, 2], [4, 1], [4, 2]] },
    { id: "display",     label: "Display",           glyph: "sun",        category: "display",      w: 4, h: 1, sizes: [[4, 1], [2, 1], [1, 2]] },
    { id: "sound",       label: "Sound",             glyph: "speaker",    category: "sound",        w: 4, h: 1, sizes: [[4, 1], [2, 1], [1, 2]] }
];

var COLS = 4;

function catalog(tr) {
    var fn = tr || function (s) { return s; };
    return specs.map(function (item) {
        var row = {
            id: item.id,
            label: fn(item.label),
            glyph: item.glyph,
            category: item.category || "connectivity",
            w: item.w,
            h: item.h
        };
        if (item.sizes) row.sizes = item.sizes;
        return row;
    });
}

function pluginControlId(pluginId) {
    return "plugin/" + String(pluginId || "");
}

function isPluginControlId(id) {
    return entryId(id).indexOf("plugin/") === 0;
}

function pluginIdOf(id) {
    var clean = entryId(id);
    return clean.indexOf("plugin/") === 0 ? clean.slice(7) : "";
}

function makePluginSpec(tileItem) {
    if (!tileItem || !tileItem.pluginId) return null;
    var kind = tileItem.kind ? String(tileItem.kind) : "toggle";
    var isSlider = kind === "slider";
    var rawSize = tileItem.size ? String(tileItem.size) : (isSlider ? "4x1" : "2x1");
    var w = isSlider ? 4 : 2;
    var h = 1;
    var m = /^(\d+)x(\d+)$/.exec(rawSize);
    if (m) {
        w = Math.max(1, Math.min(4, parseInt(m[1], 10)));
        h = Math.max(1, Math.min(2, parseInt(m[2], 10)));
    }
    var sizes = isSlider ? [[4, 1], [2, 1], [1, 2]] : [[1, 1], [2, 1], [2, 2]];
    var snapped = allowedSize({ w: isSlider ? 4 : 2, h: 1, sizes: sizes }, w, h);
    return {
        id: pluginControlId(tileItem.pluginId),
        pluginId: String(tileItem.pluginId),
        isPlugin: true,
        kind: kind,
        label: tileItem.title ? String(tileItem.title) : String(tileItem.pluginId),
        glyph: (tileItem.icon && String(tileItem.icon) !== "") ? String(tileItem.icon) : "bolt",
        category: "plugins",
        w: snapped[0],
        h: snapped[1],
        sizes: sizes
    };
}

function entryId(entry) {
    var s = String(entry || "");
    var c = s.indexOf(":");
    var a = s.indexOf("@");
    var i = c >= 0 && a >= 0 ? Math.min(c, a) : (c >= 0 ? c : a);
    return i >= 0 ? s.slice(0, i) : s;
}

function findDef(id, catalogList) {
    var clean = entryId(id);
    if (catalogList && catalogList.length) {
        for (var i = 0; i < catalogList.length; i++) {
            if (catalogList[i].id === clean) return catalogList[i];
        }
    }
    for (var j = 0; j < specs.length; j++) {
        if (specs[j].id === clean) return specs[j];
    }
    return null;
}

function allowedSize(def, w, h) {
    if (!def || !def.sizes || def.sizes.length === 0) return [def ? def.w : w, def ? def.h : h];
    for (var i = 0; i < def.sizes.length; i++) {
        if (def.sizes[i][0] === w && def.sizes[i][1] === h) return [w, h];
    }
    return [def.w, def.h];
}

function sizeLabel(w, h, tr) {
    var fn = tr || function (s) { return s; };
    if (w === 1 && h === 1) return fn("Small");
    if (w === 2 && h === 1) return fn("Medium");
    if (w === 2 && h === 2) return fn("Large");
    if (w === 4 && h === 1) return fn("Wide");
    if (w === 4 && h === 2) return fn("Extra Large");
    if (w === 1 && h === 2) return fn("Tall");
    return w + "\u00d7" + h;
}

function parseEntry(entry, catalogList) {
    var s = String(entry || "");
    var colon = s.indexOf(":");
    var at = s.indexOf("@");
    var idEnd = colon >= 0 && at >= 0 ? Math.min(colon, at) : (colon >= 0 ? colon : at);
    var d = findDef(idEnd >= 0 ? s.slice(0, idEnd) : s, catalogList);
    if (!d) return null;
    var w = d.w, h = d.h;
    var hasPos = false, col = 0, row = 0;
    if (colon >= 0) {
        var sizePart = at > colon ? s.slice(colon + 1, at) : s.slice(colon + 1);
        var m = /^(\d+)x(\d+)$/.exec(sizePart);
        if (m) {
            var snapped = allowedSize(d, parseInt(m[1], 10), parseInt(m[2], 10));
            w = snapped[0];
            h = snapped[1];
        }
    }
    if (at >= 0) {
        var posPart = s.slice(at + 1);
        var pm = /^(\d+),(\d+)$/.exec(posPart);
        if (pm) {
            hasPos = true;
            col = Math.max(0, Math.min(COLS - w, parseInt(pm[1], 10)));
            row = Math.max(0, parseInt(pm[2], 10));
        }
    }
    return { id: d.id, w: w, h: h, hasPos: hasPos, col: col, row: row, def: d };
}

// Always keep ":" before "@" so external consumers splitting on ":" still extract the clean id.
function formatEntry(id, w, h, col, row, hasPos, catalogList) {
    var clean = entryId(id);
    var def = findDef(clean, catalogList);
    if (!def) return clean;
    var snapped = allowedSize(def, w, h);
    var nw = snapped[0], nh = snapped[1];
    if (hasPos) {
        var c = Math.max(0, Math.min(COLS - nw, col | 0));
        var r = Math.max(0, row | 0);
        return clean + ":" + nw + "x" + nh + "@" + c + "," + r;
    }
    return (nw === def.w && nh === def.h) ? clean : (clean + ":" + nw + "x" + nh);
}

function makeOcc() { return []; }

function occFree(occ, r, c, w, h) {
    if (c < 0 || r < 0 || c + w > COLS) return false;
    for (var y = r; y < r + h; y++)
        for (var x = c; x < c + w; x++)
            if (occ[y] && occ[y][x]) return false;
    return true;
}

function occMark(occ, r, c, w, h) {
    for (var y = r; y < r + h; y++) {
        if (!occ[y]) occ[y] = [];
        for (var x = c; x < c + w; x++) occ[y][x] = true;
    }
}

function findFirstFree(occ, w, h, startRow, startCol) {
    var sr = Math.max(0, startRow || 0);
    var sc = Math.max(0, startCol || 0);
    for (var r = sr; ; r++) {
        var c0 = r === sr ? sc : 0;
        for (var c = c0; c + w <= COLS; c++) {
            if (occFree(occ, r, c, w, h)) return { col: c, row: r };
        }
    }
}

function findNearestFree(occ, w, h, prefCol, prefRow) {
    var best = null;
    var bestScore = 1e18;
    var maxR = Math.max(occ.length + 2, prefRow + 4);
    for (var r = 0; r <= maxR; r++) {
        for (var c = 0; c + w <= COLS; c++) {
            if (!occFree(occ, r, c, w, h)) continue;
            var dc = c - prefCol;
            var dr = r - prefRow;
            var score = dr * dr * 4 + dc * dc + (r < prefRow ? 0.25 : 0);
            if (score < bestScore) {
                bestScore = score;
                best = { col: c, row: r };
            }
        }
    }
    return best || findFirstFree(occ, w, h, 0, 0);
}

function layout(ids, cellH, gap, sliderGap, catalogList) {
    var occ = makeOcc(), out = [], seen = {}, rows = 0;
    var parsed = [];
    var list = ids || [];
    for (var i = 0; i < list.length; i++) {
        var p = parseEntry(list[i], catalogList);
        if (!p || seen[p.id]) continue;
        seen[p.id] = true;
        parsed.push(p);
    }

    // Place explicitly positioned items first so auto-placed additions never steal their slots.
    var placed = {};
    for (var i1 = 0; i1 < parsed.length; i1++) {
        var e = parsed[i1];
        if (!e.hasPos) continue;
        if (occFree(occ, e.row, e.col, e.w, e.h)) {
            occMark(occ, e.row, e.col, e.w, e.h);
            placed[e.id] = { id: e.id, col: e.col, row: e.row, w: e.w, h: e.h };
        }
    }
    for (var i2 = 0; i2 < parsed.length; i2++) {
        var e2 = parsed[i2];
        if (placed[e2.id]) continue;
        var slot = e2.hasPos
            ? findNearestFree(occ, e2.w, e2.h, e2.col, e2.row)
            : findFirstFree(occ, e2.w, e2.h, 0, 0);
        occMark(occ, slot.row, slot.col, e2.w, e2.h);
        placed[e2.id] = { id: e2.id, col: slot.col, row: slot.row, w: e2.w, h: e2.h };
    }
    for (var i3 = 0; i3 < parsed.length; i3++) {
        var item = placed[parsed[i3].id];
        if (!item) continue;
        out.push(item);
        rows = Math.max(rows, item.row + item.h);
    }

    var ch = cellH || 64;
    var g = gap !== undefined ? gap : 12;
    var sg = sliderGap !== undefined ? sliderGap : g;
    var sliderRow = [], ys = [];
    for (var k = 0; k < out.length; k++) {
        if (out[k].id === "display" || out[k].id === "sound")
            for (var rr = out[k].row; rr < out[k].row + out[k].h; rr++) sliderRow[rr] = true;
    }
    for (var r2 = 0; r2 < rows; r2++)
        ys[r2] = r2 === 0 ? 0 : ys[r2 - 1] + ch + ((sliderRow[r2] || sliderRow[r2 - 1]) ? sg : g);
    for (var m = 0; m < out.length; m++) {
        out[m].y = ys[out[m].row];
        out[m].hpx = ys[out[m].row + out[m].h - 1] + ch - ys[out[m].row];
    }
    return { items: out, rows: rows, total: rows > 0 ? ys[rows - 1] + ch : 0 };
}

function indexOf(controls, id) {
    var clean = entryId(id);
    var list = controls || [];
    for (var i = 0; i < list.length; i++) if (entryId(list[i]) === clean) return i;
    return -1;
}

function hasAnyPos(controls) {
    var list = controls || [];
    for (var i = 0; i < list.length; i++) {
        if (String(list[i] || "").indexOf("@") >= 0) return true;
    }
    return false;
}

function rectsOverlap(a, b) {
    return a.col < b.col + b.w && a.col + a.w > b.col
        && a.row < b.row + b.h && a.row + a.h > b.row;
}

function resolveVisible(controls, visibleFilter, catalogList) {
    var list = controls || [];
    var vis = [];
    var hidden = [];
    for (var i = 0; i < list.length; i++) {
        var cid = entryId(list[i]);
        if ((!visibleFilter || visibleFilter(cid)) && findDef(cid, catalogList)) vis.push(list[i]);
        else hidden.push(list[i]);
    }
    return { vis: vis, hidden: hidden, plan: layout(vis, 64, 12, 12, catalogList) };
}

function serializeWithHidden(items, hidden, catalogList) {
    var sorted = items.slice().sort(function (a, b) {
        return a.row !== b.row ? a.row - b.row : a.col - b.col;
    });
    var out = [];
    for (var i = 0; i < sorted.length; i++) {
        var it = sorted[i];
        out.push(formatEntry(it.id, it.w, it.h, it.col, it.row, true, catalogList));
    }
    for (var j = 0; j < hidden.length; j++) out.push(hidden[j]);
    return out;
}

function placeLocked(items, lockedItem, oldRect) {
    var occ = makeOcc();
    occMark(occ, lockedItem.row, lockedItem.col, lockedItem.w, lockedItem.h);
    var result = [lockedItem];
    var colliding = [];
    var staying = [];

    for (var i = 0; i < items.length; i++) {
        var it = items[i];
        if (it.id === lockedItem.id) continue;
        if (rectsOverlap(it, lockedItem)) colliding.push(it);
        else staying.push(it);
    }

    for (var s = 0; s < staying.length; s++) {
        var st = staying[s];
        occMark(occ, st.row, st.col, st.w, st.h);
        result.push({ id: st.id, col: st.col, row: st.row, w: st.w, h: st.h });
    }

    if (oldRect && colliding.length === 1) {
        var other = colliding[0];
        var swapCol = Math.max(0, Math.min(COLS - other.w, oldRect.col));
        var swapRow = Math.max(0, oldRect.row);
        if (occFree(occ, swapRow, swapCol, other.w, other.h)) {
            occMark(occ, swapRow, swapCol, other.w, other.h);
            result.push({ id: other.id, col: swapCol, row: swapRow, w: other.w, h: other.h });
            return result;
        }
    }

    colliding.sort(function (a, b) {
        return a.row !== b.row ? a.row - b.row : a.col - b.col;
    });

    for (var c = 0; c < colliding.length; c++) {
        var colItem = colliding[c];
        var slot = null;
        if (oldRect && occFree(occ, oldRect.row, Math.min(COLS - colItem.w, oldRect.col), colItem.w, colItem.h)) {
            slot = { col: Math.min(COLS - colItem.w, oldRect.col), row: oldRect.row };
        } else {
            slot = findNearestFree(occ, colItem.w, colItem.h, colItem.col, colItem.row);
        }
        occMark(occ, slot.row, slot.col, colItem.w, colItem.h);
        result.push({ id: colItem.id, col: slot.col, row: slot.row, w: colItem.w, h: colItem.h });
    }
    return result;
}

function compactEmptyRows(controls, visibleFilter, catalogList) {
    if (!hasAnyPos(controls)) return (controls || []).slice();
    var rv = resolveVisible(controls, visibleFilter, catalogList);
    var items = rv.plan.items;
    if (items.length === 0) return rv.hidden.slice();

    var maxRow = 0;
    var rowUsed = {};
    for (var i = 0; i < items.length; i++) {
        for (var r = items[i].row; r < items[i].row + items[i].h; r++) {
            rowUsed[r] = true;
            if (r > maxRow) maxRow = r;
        }
    }
    var remap = {};
    var nextR = 0;
    for (var rr = 0; rr <= maxRow; rr++) {
        if (rowUsed[rr]) remap[rr] = nextR++;
    }
    var out = [];
    for (var j = 0; j < items.length; j++) {
        var it = items[j];
        out.push({ id: it.id, col: it.col, row: remap[it.row], w: it.w, h: it.h });
    }
    return serializeWithHidden(out, rv.hidden, catalogList);
}

function moveTo(controls, id, targetCol, targetRow, visibleFilter, catalogList) {
    var clean = entryId(id);
    if (indexOf(controls, clean) < 0) return null;
    var rv = resolveVisible(controls, visibleFilter, catalogList);
    var items = rv.plan.items;
    var cur = null;
    for (var i = 0; i < items.length; i++) {
        if (items[i].id === clean) { cur = items[i]; break; }
    }
    if (!cur) return null;
    var nc = Math.max(0, Math.min(COLS - cur.w, Math.round(targetCol)));
    var nr = Math.max(0, Math.round(targetRow));
    if (nc === cur.col && nr === cur.row && hasAnyPos(controls)) return null;
    var locked = { id: cur.id, col: nc, row: nr, w: cur.w, h: cur.h };
    var nextItems = placeLocked(items, locked, cur);
    return serializeWithHidden(nextItems, rv.hidden, catalogList);
}

function nearestSize(id, desiredCols, desiredRows, catalogList) {
    var def = findDef(id, catalogList);
    if (!def || !def.sizes || def.sizes.length === 0) return def ? [def.w, def.h] : [1, 1];
    var best = def.sizes[0];
    var bestDist = 1e18;
    for (var i = 0; i < def.sizes.length; i++) {
        var sw = def.sizes[i][0], sh = def.sizes[i][1];
        var dw = sw - desiredCols;
        var dh = sh - desiredRows;
        var d = dw * dw + dh * dh;
        if (d < bestDist) {
            bestDist = d;
            best = [sw, sh];
        }
    }
    return best;
}

function setSize(controls, id, newW, newH, visibleFilter, catalogList) {
    var clean = entryId(id);
    var idx = indexOf(controls, clean);
    var def = findDef(clean, catalogList);
    if (idx < 0 || !def || !def.sizes || def.sizes.length < 2) return null;
    var snapped = allowedSize(def, newW, newH);
    var nw = snapped[0], nh = snapped[1];
    var rv = resolveVisible(controls, visibleFilter, catalogList);
    var items = rv.plan.items;
    var cur = null;
    for (var i = 0; i < items.length; i++) {
        if (items[i].id === clean) { cur = items[i]; break; }
    }
    if (!cur) return null;
    if (cur.w === nw && cur.h === nh) return null;
    var nc = Math.max(0, Math.min(COLS - nw, cur.col));
    var locked = { id: cur.id, col: nc, row: cur.row, w: nw, h: nh };
    var nextItems = placeLocked(items, locked, null);
    return serializeWithHidden(nextItems, rv.hidden, catalogList);
}

function resize(controls, id, visibleFilter, catalogList) {
    var clean = entryId(id);
    var idx = indexOf(controls, clean);
    var def = findDef(clean, catalogList);
    if (idx < 0 || !def || !def.sizes || def.sizes.length < 2) return null;
    var cur = parseEntry(controls[idx], catalogList);
    var nextIdx = 0;
    for (var i = 0; i < def.sizes.length; i++) {
        if (def.sizes[i][0] === cur.w && def.sizes[i][1] === cur.h) {
            nextIdx = (i + 1) % def.sizes.length;
            break;
        }
    }
    return setSize(controls, clean, def.sizes[nextIdx][0], def.sizes[nextIdx][1], visibleFilter, catalogList);
}

function add(controls, id, visibleFilter, catalogList) {
    var clean = entryId(id);
    var def = findDef(clean, catalogList);
    var list = controls || [];
    if (!def || indexOf(list, clean) >= 0) return null;
    if (!hasAnyPos(list)) return list.concat([clean]);
    var rv = resolveVisible(list, visibleFilter, catalogList);
    var occ = makeOcc();
    for (var i = 0; i < rv.plan.items.length; i++) {
        var it = rv.plan.items[i];
        occMark(occ, it.row, it.col, it.w, it.h);
    }
    var slot = findFirstFree(occ, def.w, def.h, 0, 0);
    var nextItems = rv.plan.items.concat([{ id: clean, col: slot.col, row: slot.row, w: def.w, h: def.h }]);
    return serializeWithHidden(nextItems, rv.hidden, catalogList);
}

function addAt(controls, id, targetCol, targetRow, visibleFilter, catalogList) {
    var clean = entryId(id);
    var def = findDef(clean, catalogList);
    var list = controls || [];
    if (!def || indexOf(list, clean) >= 0) return null;
    var rv = resolveVisible(list, visibleFilter, catalogList);
    var nc = Math.max(0, Math.min(COLS - def.w, Math.round(targetCol)));
    var nr = Math.max(0, Math.round(targetRow));
    var locked = { id: clean, col: nc, row: nr, w: def.w, h: def.h };
    var nextItems = placeLocked(rv.plan.items, locked, null);
    return serializeWithHidden(nextItems, rv.hidden, catalogList);
}

function remove(controls, id, visibleFilter, catalogList) {
    var clean = entryId(id);
    var next = (controls || []).filter(function (x) { return entryId(x) !== clean; });
    return compactEmptyRows(next, visibleFilter, catalogList);
}
