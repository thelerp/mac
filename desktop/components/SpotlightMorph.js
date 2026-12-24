.pragma library

function clamp(x) {
    return x <= 0 ? 0 : (x >= 1 ? 1 : x);
}

function smoothstep(e0, e1, x) {
    var t = clamp((x - e0) / (e1 - e0));
    return t * t * (3 - 2 * t);
}

function outCubic(x) {
    var u = 1 - clamp(x);
    return 1 - u * u * u;
}

function spring(t, zeta, omega) {
    if (t <= 0) return 0;
    if (t >= 1) return 1;
    var root = Math.sqrt(Math.max(1e-6, 1 - zeta * zeta));
    var wd = omega * root;
    var raw = 1 - Math.exp(-zeta * omega * t)
        * (Math.cos(wd * t) + (zeta / root) * Math.sin(wd * t));
    return raw + (1 - raw) * smoothstep(0.85, 1.0, t);
}

// Evaluate open-split geometry and metaball blend radii at progress t in [0, 1]
// (0 = full-width search pill, 1 = settled pill + round nav buttons).
function evaluate(t, fullW, btnD, gap, count) {
    var p = clamp(t);
    var r = btnD * 0.5;
    var pitch = btnD + gap;
    var restPillW = fullW - count * pitch;

    // Clamp post-dip recoil so the pill edge never overshoots into the first button.
    var pU = spring(clamp(p / 0.85), 0.65, 10.6);
    if (p > 0.45 && pU < 1.0) pU = 1.0;
    var pillW = p >= 1 ? restPillW : fullW - (fullW - restPillW) * pU;

    // Buttons start tucked inside the wide pill and pinch off left-to-right.
    var cx = [], rad = [], iconA = [], iconBlur = [], iconScale = [];
    for (var i = 0; i < count; i++) {
        var endX = restPillW + gap + r + i * pitch;
        var startX = (restPillW - (r + 4)) + i * (r + 9);
        var posU = clamp((p - (0.04 + i * 0.042)) / (0.46 + i * 0.085));
        cx.push(p >= 1 ? endX : startX + (endX - startX) * spring(posU, 0.86, 9.5));

        var radU = clamp((p - (0.03 + i * 0.055)) / 0.34);
        rad.push(p >= 1 ? r : r * (0.64 + 0.36 * outCubic(radU)));

        var icoE = outCubic(clamp((p - (0.34 + i * 0.085)) / 0.28));
        iconA.push(p >= 1 ? 1 : icoE);
        iconBlur.push(p >= 1 ? 0 : 1 - icoE);
        iconScale.push(p >= 1 ? 1 : 0.76 + 0.24 * icoE);
    }

    // Zero at both ends for clean handoff; kBtn peaks at 19 px (pinch gap 9.5 px < 12 px resting gap).
    var kPill = 0, kBtn = 0;
    if (p > 0 && p < 1) {
        kPill = 21.0 * smoothstep(0.02, 0.14, p) * (1.0 - smoothstep(0.36, 0.56, p));
        kBtn  = 19.0 * smoothstep(0.02, 0.12, p) * (1.0 - smoothstep(0.76, 0.96, p));
    }

    return {
        pillW: pillW,
        cx: cx,
        rad: rad,
        iconA: iconA,
        iconBlur: iconBlur,
        iconScale: iconScale,
        kPill: kPill,
        kBtn: kBtn
    };
}
