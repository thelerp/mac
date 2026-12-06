.pragma library

// Minimal ISO/IEC 18004 QR Code encoder (Byte mode, ECC Level L, versions 1-6).
// Zero external dependencies; handles up to 134 UTF-8 bytes (Wi-Fi credentials, URLs, etc.).

var CAPACITY_L = [0, 17, 32, 53, 78, 106, 134];
var TOTAL_CW   = [0, 26, 44, 70, 100, 134, 172];
var DATA_CW_L  = [0, 19, 34, 55, 80, 108, 136];
var EC_PER_BLK = [0, 7, 10, 15, 20, 26, 18];
var BLOCKS_L   = [0, 1, 1, 1, 1, 1, 2];
var ALIGN_POS  = [[], [], [6, 18], [6, 22], [6, 26], [6, 30], [6, 34]];

var GF_EXP = new Array(512);
var GF_LOG = new Array(256);
(function initGf() {
    var x = 1;
    for (var i = 0; i < 255; i++) {
        GF_EXP[i] = x;
        GF_LOG[x] = i;
        x <<= 1;
        if (x & 0x100) x ^= 0x11d;
    }
    for (var j = 255; j < 512; j++)
        GF_EXP[j] = GF_EXP[j - 255];
})();

function gfMul(a, b) {
    if (a === 0 || b === 0) return 0;
    return GF_EXP[GF_LOG[a] + GF_LOG[b]];
}

function rsGenerator(deg) {
    var poly = [1];
    for (var i = 0; i < deg; i++) {
        var next = new Array(poly.length + 1);
        for (var k = 0; k < next.length; k++) next[k] = 0;
        var root = GF_EXP[i];
        for (var j = 0; j < poly.length; j++) {
            next[j] ^= poly[j];
            next[j + 1] ^= gfMul(poly[j], root);
        }
        poly = next;
    }
    return poly;
}

function rsRemainder(data, ecLen) {
    var gen = rsGenerator(ecLen);
    var rem = new Array(ecLen);
    for (var i = 0; i < ecLen; i++) rem[i] = 0;
    for (var d = 0; d < data.length; d++) {
        var factor = data[d] ^ rem[0];
        rem.shift();
        rem.push(0);
        if (factor !== 0) {
            for (var j = 0; j < ecLen; j++)
                rem[j] ^= gfMul(gen[j + 1], factor);
        }
    }
    return rem;
}

function utf8Bytes(str) {
    var out = [];
    for (var i = 0; i < str.length; i++) {
        var c = str.charCodeAt(i);
        if (c < 0x80) {
            out.push(c);
        } else if (c < 0x800) {
            out.push(0xc0 | (c >> 6), 0x80 | (c & 0x3f));
        } else if (c >= 0xd800 && c <= 0xdbff && i + 1 < str.length) {
            var lo = str.charCodeAt(++i);
            var cp = 0x10000 + (((c - 0xd800) << 10) | (lo - 0xdc00));
            out.push(0xf0 | (cp >> 18), 0x80 | ((cp >> 12) & 0x3f),
                     0x80 | ((cp >> 6) & 0x3f), 0x80 | (cp & 0x3f));
        } else {
            out.push(0xe0 | (c >> 12), 0x80 | ((c >> 6) & 0x3f), 0x80 | (c & 0x3f));
        }
    }
    return out;
}

function makeCodewords(bytes, ver) {
    var bits = [];
    function pushBits(val, len) {
        for (var i = len - 1; i >= 0; i--) bits.push((val >> i) & 1);
    }
    pushBits(0x4, 4); // Byte mode
    pushBits(bytes.length, 8);
    for (var i = 0; i < bytes.length; i++) pushBits(bytes[i], 8);
    var capBits = DATA_CW_L[ver] * 8;
    var term = Math.min(4, capBits - bits.length);
    pushBits(0, term);
    while (bits.length % 8 !== 0) bits.push(0);

    var data = [];
    for (var b = 0; b < bits.length; b += 8) {
        var v = 0;
        for (var k = 0; k < 8; k++) v = (v << 1) | bits[b + k];
        data.push(v);
    }
    var pad = [0xec, 0x11];
    var pi = 0;
    while (data.length < DATA_CW_L[ver]) {
        data.push(pad[pi & 1]);
        pi++;
    }

    var nBlocks = BLOCKS_L[ver];
    var ecLen = EC_PER_BLK[ver];
    var blkSize = DATA_CW_L[ver] / nBlocks;
    var dBlocks = [];
    var eBlocks = [];
    for (var bl = 0; bl < nBlocks; bl++) {
        var slice = data.slice(bl * blkSize, (bl + 1) * blkSize);
        dBlocks.push(slice);
        eBlocks.push(rsRemainder(slice, ecLen));
    }
    var out = [];
    for (var i1 = 0; i1 < blkSize; i1++)
        for (var b1 = 0; b1 < nBlocks; b1++) out.push(dBlocks[b1][i1]);
    for (var i2 = 0; i2 < ecLen; i2++)
        for (var b2 = 0; b2 < nBlocks; b2++) out.push(eBlocks[b2][i2]);
    return out;
}

function formatBits(mask) {
    // ECC L = 01
    var data = (1 << 3) | (mask & 7);
    var rem = data;
    for (var i = 0; i < 10; i++)
        rem = (rem << 1) ^ ((rem >> 9) ? 0x537 : 0);
    return (((data << 10) | rem) ^ 0x5412) & 0x7fff;
}

function encode(text) {
    var bytes = utf8Bytes(String(text || ""));
    var ver = 0;
    for (var v = 1; v < CAPACITY_L.length; v++) {
        if (bytes.length <= CAPACITY_L[v]) { ver = v; break; }
    }
    if (ver === 0)
        return { size: 0, modules: [] };

    var size = 17 + ver * 4;
    var grid = [];
    var isFunc = [];
    for (var r = 0; r < size; r++) {
        grid.push(new Array(size).fill(0));
        isFunc.push(new Array(size).fill(false));
    }

    function setFunc(row, col, val) {
        if (row < 0 || row >= size || col < 0 || col >= size) return;
        grid[row][col] = val ? 1 : 0;
        isFunc[row][col] = true;
    }

    function drawFinder(r0, c0) {
        for (var dr = -1; dr <= 7; dr++) {
            for (var dc = -1; dc <= 7; dc++) {
                var dark = dr >= 0 && dr <= 6 && dc >= 0 && dc <= 6 &&
                    (dr === 0 || dr === 6 || dc === 0 || dc === 6 ||
                     (dr >= 2 && dr <= 4 && dc >= 2 && dc <= 4));
                setFunc(r0 + dr, c0 + dc, dark);
            }
        }
    }

    drawFinder(0, 0);
    drawFinder(0, size - 7);
    drawFinder(size - 7, 0);

    // Timing patterns
    for (var t = 8; t < size - 8; t++) {
        setFunc(6, t, t % 2 === 0);
        setFunc(t, 6, t % 2 === 0);
    }

    // Alignment patterns
    var ap = ALIGN_POS[ver];
    for (var ai = 0; ai < ap.length; ai++) {
        for (var aj = 0; aj < ap.length; aj++) {
            var ar = ap[ai], ac = ap[aj];
            if ((ar === 6 && ac === 6) || (ar === 6 && ac === size - 7) || (ar === size - 7 && ac === 6))
                continue;
            for (var dr2 = -2; dr2 <= 2; dr2++)
                for (var dc2 = -2; dc2 <= 2; dc2++)
                    setFunc(ar + dr2, ac + dc2, Math.max(Math.abs(dr2), Math.abs(dc2)) !== 1);
        }
    }

    // Reserve format areas + dark module
    for (var f = 0; f <= 8; f++) {
        setFunc(8, f, false);
        setFunc(f, 8, false);
    }
    for (var f2 = size - 8; f2 < size; f2++) {
        setFunc(8, f2, false);
        setFunc(f2, 8, false);
    }
    setFunc(size - 8, 8, true);

    // Place codewords
    var cw = makeCodewords(bytes, ver);
    var bitIdx = 0;
    var totalBits = cw.length * 8;
    for (var col = size - 1; col >= 1; col -= 2) {
        if (col === 6) col = 5;
        var upward = (((col + 1) >> 1) & 1) === 0;
        for (var step = 0; step < size; step++) {
            var row = upward ? (size - 1 - step) : step;
            for (var dx = 0; dx < 2; dx++) {
                var c = col - dx;
                if (isFunc[row][c]) continue;
                var bit = 0;
                if (bitIdx < totalBits)
                    bit = (cw[bitIdx >> 3] >> (7 - (bitIdx & 7))) & 1;
                bitIdx++;
                // Mask 0: (row + col) % 2 === 0
                grid[row][c] = bit ^ (((row + c) % 2 === 0) ? 1 : 0);
            }
        }
    }

    // Write format info for mask 0
    var fb = formatBits(0);
    for (var i = 0; i <= 5; i++) setFunc(8, i, (fb >> (14 - i)) & 1);
    setFunc(8, 7, (fb >> 8) & 1);
    setFunc(8, 8, (fb >> 7) & 1);
    setFunc(7, 8, (fb >> 6) & 1);
    for (var j = 9; j < 15; j++) setFunc(14 - j, 8, (fb >> (14 - j)) & 1);
    for (var k = 0; k < 8; k++) setFunc(8, size - 1 - k, (fb >> k) & 1);
    for (var m = 0; m < 7; m++) setFunc(size - 1 - m, 8, (fb >> (14 - m)) & 1);

    return { size: size, modules: grid };
}

function wifiPayload(ssid, password, security) {
    function esc(s) {
        return String(s || "").replace(/([\\;,:"])/g, "\\$1");
    }
    var sec = password ? (security || "WPA") : "nopass";
    return "WIFI:T:" + sec + ";S:" + esc(ssid) + ";P:" + esc(password) + ";;";
}

function toSvgPath(encoded, quiet) {
    if (!encoded || !encoded.size) return "";
    var q = quiet || 0;
    var s = encoded.size;
    var m = encoded.modules;
    var parts = [];
    for (var r = 0; r < s; r++) {
        var row = m[r];
        var c = 0;
        while (c < s) {
            if (!row[c]) { c++; continue; }
            var start = c;
            while (c < s && row[c]) c++;
            var run = c - start;
            parts.push("M" + (start + q) + " " + (r + q) + "h" + run + "v1h-" + run + "Z");
        }
    }
    return parts.join("");
}
