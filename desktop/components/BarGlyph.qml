import QtQuick

Canvas {
    id: root

    width: 18; height: 18
    antialiasing: true

    property string kind: ""
    property color color: "white"
    property real level: 3
    property bool flag: false

    readonly property var kinds: [
        "arch", "wifi", "bluetooth", "airplane", "moon", "sun", "nightshift", "coffee",
        "speaker", "airplayaudio", "record", "stoprec", "mic", "keyboard", "headphones", "monitor", "camera",
        "gamepad", "ethernet", "mouse", "phone",
        "play", "pause", "next", "prev", "note", "search", "cc",
        "volume", "bolt", "appstore", "folder", "layers", "clipboard", "smile", "doc", "link",
        "photo", "return", "dots", "lock", "shield", "power", "restart", "logout", "contrast", "check",
        "chevL", "chevR", "bell", "close", "gear",
        "m_about", "m_settings", "m_sleep", "m_restart", "m_power", "m_lock", "m_logout"
    ]

    readonly property bool knownKind: kinds.indexOf(kind) >= 0
    property var warnedKinds: []

    property bool _dirty: true

    function markDirty() {
        _dirty = true;
        if (visible && width > 0 && height > 0) {
            _dirty = false;
            requestPaint();
        }
    }

    onKindChanged: {
        if (kind !== "" && !knownKind && warnedKinds.indexOf(kind) < 0) {
            warnedKinds.push(kind);
            console.warn("[bar-glyph] unknown kind:", kind);
        }
        if (typeof visible === "undefined" || (visible && width > 0 && height > 0)) {
            if (typeof _dirty !== "undefined") _dirty = false;
            requestPaint();
        } else if (typeof _dirty !== "undefined") {
            _dirty = true;
        }
    }
    onColorChanged: markDirty()
    onLevelChanged: markDirty()
    onFlagChanged: markDirty()
    onWidthChanged: markDirty()
    onHeightChanged: markDirty()
    onVisibleChanged: {
        if (visible && _dirty && width > 0 && height > 0) {
            _dirty = false;
            requestPaint();
        }
    }

    onPaint: {
        _dirty = false;
        var ctx = getContext("2d");
        ctx.reset();

        var s = Math.min(width, height) / 18;
        if (s <= 0)
            return;

        ctx.scale(s, s);
        ctx.strokeStyle = color;
        ctx.fillStyle = color;
        ctx.lineWidth = 1.5;
        ctx.lineCap = "round";
        ctx.lineJoin = "round";

        function dot(x, y, r) { ctx.beginPath(); ctx.arc(x, y, r, 0, Math.PI * 2); ctx.fill(); }
        function ring(x, y, r, a0, a1) {
            ctx.beginPath();
            ctx.arc(x, y, r, a0 === undefined ? 0 : a0, a1 === undefined ? Math.PI * 2 : a1);
            ctx.stroke();
        }
        function seg(x1, y1, x2, y2) { ctx.beginPath(); ctx.moveTo(x1, y1); ctx.lineTo(x2, y2); ctx.stroke(); }
        function path(pts, fill) {
            ctx.beginPath();
            ctx.moveTo(pts[0], pts[1]);
            for (var i = 2; i < pts.length; i += 2)
                ctx.lineTo(pts[i], pts[i + 1]);
            if (fill) ctx.closePath();
            if (fill === true || fill === "both") ctx.fill();
            if (!fill || fill === "stroke" || fill === "both") ctx.stroke();
        }
        function box(x, y, w, h, r, fill) {
            var rad = Math.min(r, w / 2, h / 2);
            ctx.beginPath();
            ctx.moveTo(x + rad, y);
            ctx.lineTo(x + w - rad, y);
            ctx.arcTo(x + w, y, x + w, y + rad, rad);
            ctx.lineTo(x + w, y + h - rad);
            ctx.arcTo(x + w, y + h, x + w - rad, y + h, rad);
            ctx.lineTo(x + rad, y + h);
            ctx.arcTo(x, y + h, x, y + h - rad, rad);
            ctx.lineTo(x, y + rad);
            ctx.arcTo(x, y, x + rad, y, rad);
            ctx.closePath();
            if (fill) ctx.fill(); else ctx.stroke();
        }
        function slash() {
            ctx.save();
            ctx.globalAlpha = 1;
            ctx.globalCompositeOperation = "destination-out";
            ctx.lineWidth = 2.6;
            seg(2.5, 2.5, 15.5, 15.5);
            ctx.globalCompositeOperation = "source-over";
            ctx.lineWidth = 1.35;
            seg(2.5, 2.5, 15.5, 15.5);
            ctx.restore();
        }

        var k = kind;

        if (k === "arch") {
            ctx.beginPath();
            ctx.moveTo(9, 2.2);
            ctx.quadraticCurveTo(8.1, 4.8, 6.8, 7.2);
            ctx.lineTo(8.4, 8.2);
            ctx.lineTo(6.4, 7.9);
            ctx.quadraticCurveTo(4.8, 11.4, 3.0, 15.5);
            ctx.quadraticCurveTo(5.1, 14.3, 6.9, 14.1);
            ctx.quadraticCurveTo(6.8, 12.6, 7.5, 11.4);
            ctx.quadraticCurveTo(8.2, 10.2, 9.0, 10.2);
            ctx.quadraticCurveTo(9.8, 10.2, 10.5, 11.4);
            ctx.quadraticCurveTo(11.2, 12.6, 11.1, 14.1);
            ctx.quadraticCurveTo(12.9, 14.3, 15.0, 15.5);
            ctx.quadraticCurveTo(12.2, 9.4, 9.0, 2.2);
            ctx.closePath();
            ctx.fill();
            return;
        }
        if (k === "wifi") {
            var a0 = -0.75 * Math.PI, a1 = -0.25 * Math.PI;
            var wr = [8.2, 5.5, 2.8];
            ctx.lineWidth = 1.7;
            for (var wi = 0; wi < 3; wi++) {
                ctx.globalAlpha = level >= 3 - wi ? 1.0 : 0.28;
                ring(9, 13.8, wr[wi], a0, a1);
            }
            ctx.globalAlpha = level > 0 ? 1.0 : 0.28;
            dot(9, 14.0, 1.2);
            ctx.globalAlpha = 1.0;
            ctx.lineWidth = 1.5;
            if (flag) slash();
            return;
        }
        if (k === "bluetooth") {
            ctx.lineWidth = 1.35;
            path([5.1, 5.8, 12.9, 12.1, 9.0, 15.6, 9.0, 2.4, 12.9, 5.9, 5.1, 12.2]);
            ctx.lineWidth = 1.5;
            if (flag) slash();
            return;
        }
        if (k === "airplane") {
            path([
                9.0, 2.2, 10.0, 4.6, 10.0, 6.8, 15.4, 10.6, 15.4, 12.0,
                10.0, 10.2, 10.0, 13.2, 12.3, 14.8, 12.3, 15.8, 9.0, 14.8,
                5.7, 15.8, 5.7, 14.8, 8.0, 13.2, 8.0, 10.2, 2.6, 12.0,
                2.6, 10.6, 8.0, 6.8, 8.0, 4.6
            ], true);
            return;
        }
        if (k === "moon") {
            dot(8.8, 9.2, 5.2);
            ctx.globalCompositeOperation = "destination-out";
            dot(11.4, 6.8, 3.9);
            ctx.globalCompositeOperation = "source-over";
            return;
        }
        if (k === "sun") {
            var lvSun = Math.max(0.5, Math.min(3, level));
            var sr = lvSun <= 1.5 ? 2.4 : 3.2;
            var r1 = sr + (lvSun <= 1.5 ? 1.8 : 2.1);
            var r2 = r1 + (lvSun <= 1.5 ? 0.9 : 1.7);
            dot(9, 9, sr);
            ctx.lineWidth = lvSun <= 1.5 ? 1.45 : 1.55;
            for (var i = 0; i < 8; i++) {
                var a = i * Math.PI / 4;
                seg(9 + Math.cos(a) * r1, 9 + Math.sin(a) * r1, 9 + Math.cos(a) * r2, 9 + Math.sin(a) * r2);
            }
            ctx.lineWidth = 1.5;
            return;
        }
        if (k === "nightshift") {
            ring(9, 11.2, 3.5, Math.PI, 0);
            var rays = [-Math.PI / 2, -Math.PI / 2 - 0.65, -Math.PI / 2 + 0.65];
            for (var j = 0; j < rays.length; j++) {
                var ra = rays[j];
                seg(9 + Math.cos(ra) * 5.2, 11.2 + Math.sin(ra) * 5.2, 9 + Math.cos(ra) * 6.8, 11.2 + Math.sin(ra) * 6.8);
            }
            seg(2.5, 11.2, 15.5, 11.2);
            seg(4.6, 14.0, 13.4, 14.0);
            return;
        }
        if (k === "coffee") {
            ctx.beginPath();
            ctx.moveTo(3.5, 7.6); ctx.lineTo(11.5, 7.6); ctx.lineTo(11.5, 12.5);
            ctx.quadraticCurveTo(11.5, 14.5, 9.5, 14.5); ctx.lineTo(5.5, 14.5);
            ctx.quadraticCurveTo(3.5, 14.5, 3.5, 12.5); ctx.closePath(); ctx.stroke();
            ring(11.5, 10.2, 2.2, -Math.PI / 2, Math.PI / 2);
            ctx.beginPath();
            ctx.moveTo(6.0, 5.4); ctx.quadraticCurveTo(5.2, 4.0, 6.2, 2.6);
            ctx.moveTo(9.0, 5.4); ctx.quadraticCurveTo(8.2, 4.0, 9.2, 2.6);
            ctx.stroke();
            return;
        }
        if (k === "speaker" || k === "volume") {
            var lv = k === "volume" ? 3 : level;
            ctx.lineWidth = 1.1;
            path([2.4, 7.2, 4.7, 7.2, 8.2, 4.1, 8.2, 13.9, 4.7, 10.8, 2.4, 10.8], "both");
            ctx.lineWidth = 1.35;
            if (lv <= 0) {
                seg(11.0, 6.8, 15.2, 11.2);
                seg(15.2, 6.8, 11.0, 11.2);
            } else if (lv >= 2) {
                ring(8.6, 9.0, 2.7, -0.35 * Math.PI, 0.35 * Math.PI);
                if (lv >= 2.5) ring(8.6, 9.0, 5.0, -0.37 * Math.PI, 0.37 * Math.PI);
                if (lv >= 3) ring(8.6, 9.0, 7.2, -0.38 * Math.PI, 0.38 * Math.PI);
            }
            ctx.lineWidth = 1.5;
            return;
        }
        if (k === "airplayaudio") {
            ctx.lineWidth = 1.35;
            var ar = [2.9, 5.1, 7.3];
            for (var ai = 0; ai < ar.length; ai++) ring(9, 9.8, ar[ai], 0.78 * Math.PI, 2.22 * Math.PI);
            ctx.lineWidth = 1.2;
            path([9.0, 10.6, 6.2, 15.0, 11.8, 15.0], "both");
            ctx.lineWidth = 1.5;
            return;
        }
        if (k === "record") { ring(9, 9, 6.4); dot(9, 9, 3.0); return; }
        if (k === "stoprec") { ring(9, 9, 6.4); box(6.4, 6.4, 5.2, 5.2, 1.0, true); return; }
        if (k === "mic") {
            box(7.1, 2.5, 3.8, 7.0, 1.9);
            ring(9, 7.6, 4.0, 0, Math.PI);
            seg(9, 11.6, 9, 15.2);
            seg(6.2, 15.2, 11.8, 15.2);
            if (flag) slash();
            return;
        }
        if (k === "keyboard") {
            box(2.2, 4.5, 13.6, 9.0, 1.8);
            var cols = [4.6, 7.5, 10.5, 13.4];
            for (var ki = 0; ki < cols.length; ki++) {
                seg(cols[ki] - 0.3, 7.2, cols[ki] + 0.3, 7.2);
                seg(cols[ki] - 0.3, 9.4, cols[ki] + 0.3, 9.4);
            }
            seg(5.8, 11.5, 12.2, 11.5);
            return;
        }
        if (k === "headphones") {
            ctx.beginPath();
            ctx.moveTo(3.2, 11.2); ctx.lineTo(3.2, 9.2);
            ctx.arc(9, 9.2, 5.8, Math.PI, 0);
            ctx.lineTo(14.8, 11.2);
            ctx.stroke();
            box(2.5, 9.8, 2.4, 4.8, 1.1, true);
            box(13.1, 9.8, 2.4, 4.8, 1.1, true);
            return;
        }
        if (k === "monitor") {
            box(2.4, 3.4, 13.2, 8.8, 1.4);
            seg(9, 12.2, 9, 14.8);
            seg(5.8, 14.8, 12.2, 14.8);
            return;
        }
        if (k === "camera") {
            box(2.5, 5.2, 13.0, 9.4, 1.8);
            path([5.8, 5.2, 6.8, 3.4, 11.2, 3.4, 12.2, 5.2]);
            ring(9, 9.9, 2.5);
            return;
        }
        if (k === "gamepad") {
            ctx.beginPath();
            ctx.moveTo(5.6, 5.6); ctx.lineTo(12.4, 5.6);
            ctx.quadraticCurveTo(14.6, 5.6, 15.2, 9.0);
            ctx.quadraticCurveTo(15.6, 12.8, 13.8, 13.2);
            ctx.quadraticCurveTo(12.4, 13.4, 11.4, 11.2);
            ctx.lineTo(6.6, 11.2);
            ctx.quadraticCurveTo(5.6, 13.4, 4.2, 13.2);
            ctx.quadraticCurveTo(2.4, 12.8, 2.8, 9.0);
            ctx.quadraticCurveTo(3.4, 5.6, 5.6, 5.6);
            ctx.closePath(); ctx.stroke();
            seg(4.6, 8.6, 7.0, 8.6); seg(5.8, 7.4, 5.8, 9.8);
            dot(11.4, 9.3, 0.75); dot(13.0, 7.9, 0.75);
            return;
        }
        if (k === "ethernet") {
            path([5.6, 5.4, 2.5, 9.0, 5.6, 12.6]);
            path([12.4, 5.4, 15.5, 9.0, 12.4, 12.6]);
            var ex = [6.6, 9.0, 11.4];
            for (var ei = 0; ei < ex.length; ei++) dot(ex[ei], 9.0, 0.85);
            return;
        }
        if (k === "mouse") { box(5.0, 2.6, 8.0, 12.8, 4.0); box(8.2, 4.8, 1.6, 3.0, 0.8, true); return; }
        if (k === "phone") { box(4.8, 2.2, 8.4, 13.6, 1.6); seg(7.6, 4.2, 10.4, 4.2); dot(9.0, 13.5, 0.8); return; }
        if (k === "play") { ctx.lineWidth = 1.6; path([5.2, 4.0, 14.0, 9.0, 5.2, 14.0], "both"); ctx.lineWidth = 1.5; return; }
        if (k === "pause") { box(4.8, 4.0, 2.8, 10.0, 1.0, true); box(10.4, 4.0, 2.8, 10.0, 1.0, true); return; }
        if (k === "next") { ctx.lineWidth = 1.4; path([2.0, 4.6, 8.2, 9.0, 2.0, 13.4], "both"); path([9.8, 4.6, 16.0, 9.0, 9.8, 13.4], "both"); ctx.lineWidth = 1.5; return; }
        if (k === "prev") { ctx.lineWidth = 1.4; path([16.0, 4.6, 9.8, 9.0, 16.0, 13.4], "both"); path([8.2, 4.6, 2.0, 9.0, 8.2, 13.4], "both"); ctx.lineWidth = 1.5; return; }
        if (k === "note") {
            dot(5.4, 13.2, 1.9); dot(12.6, 11.8, 1.9);
            seg(7.0, 13.2, 7.0, 4.6); seg(14.2, 11.8, 14.2, 3.2);
            ctx.lineWidth = 2.2;
            seg(7.0, 4.6, 14.2, 3.2);
            return;
        }
        if (k === "search") {
            ctx.lineWidth = 1.45;
            ring(7.6, 7.6, 4.9);
            seg(11.2, 11.2, 15.5, 15.5);
            ctx.lineWidth = 1.5;
            return;
        }
        if (k === "cc") {
            ctx.lineWidth = 1.25;
            box(2.0, 2.7, 14.0, 5.4, 2.7);
            dot(4.8, 5.4, 1.75);
            box(2.0, 9.9, 14.0, 5.4, 2.7, true);
            ctx.globalCompositeOperation = "destination-out";
            dot(13.2, 12.6, 1.85);
            ctx.globalCompositeOperation = "source-over";
            ctx.lineWidth = 1.5;
            return;
        }
        if (k === "bolt") { path([10.2, 2.2, 4.4, 9.8, 8.8, 9.8, 7.8, 15.8, 13.6, 8.2, 9.2, 8.2], true); return; }
        if (k === "appstore") {
            seg(9.7, 3.2, 3.8, 13.8);
            seg(3.0, 11.4, 15.0, 11.4);
            ctx.globalCompositeOperation = "destination-out";
            ctx.lineWidth = 3.2;
            seg(8.3, 3.2, 14.2, 13.8);
            ctx.globalCompositeOperation = "source-over";
            ctx.lineWidth = 1.5;
            seg(8.3, 3.2, 14.2, 13.8);
            return;
        }
        if (k === "folder") {
            ctx.beginPath();
            ctx.moveTo(3.6, 4.2); ctx.lineTo(7.2, 4.2); ctx.lineTo(8.6, 5.8); ctx.lineTo(14.4, 5.8);
            ctx.quadraticCurveTo(15.5, 5.8, 15.5, 6.9); ctx.lineTo(15.5, 13.0);
            ctx.quadraticCurveTo(15.5, 14.1, 14.4, 14.1); ctx.lineTo(3.6, 14.1);
            ctx.quadraticCurveTo(2.5, 14.1, 2.5, 13.0); ctx.lineTo(2.5, 5.3);
            ctx.quadraticCurveTo(2.5, 4.2, 3.6, 4.2); ctx.closePath(); ctx.stroke();
            return;
        }
        if (k === "layers") {
            path([9.0, 3.0, 15.0, 6.2, 9.0, 9.4, 3.0, 6.2], "stroke");
            path([3.0, 9.2, 9.0, 12.4, 15.0, 9.2]);
            path([3.0, 12.2, 9.0, 15.4, 15.0, 12.2]);
            return;
        }
        if (k === "clipboard") {
            box(4.2, 4.0, 9.6, 11.5, 1.4);
            ctx.globalCompositeOperation = "destination-out";
            box(6.2, 2.4, 5.6, 2.8, 1.0, true);
            ctx.globalCompositeOperation = "source-over";
            box(6.6, 2.6, 4.8, 2.4, 0.8);
            return;
        }
        if (k === "smile") {
            ring(9, 9, 6.2);
            dot(6.8, 7.5, 0.85); dot(11.2, 7.5, 0.85);
            ring(9, 9.2, 3.2, 0.18 * Math.PI, 0.82 * Math.PI);
            return;
        }
        if (k === "doc") {
            path([4.0, 2.5, 10.5, 2.5, 14.0, 6.0, 14.0, 15.5, 4.0, 15.5], "stroke");
            path([10.5, 2.5, 10.5, 6.0, 14.0, 6.0]);
            seg(6.4, 9.5, 11.6, 9.5);
            seg(6.4, 12.2, 10.2, 12.2);
            return;
        }
        if (k === "link") {
            ctx.save();
            ctx.translate(9, 9);
            ctx.rotate(-Math.PI / 4);
            ring(-3.6, 0, 2.2, Math.PI / 2, 1.5 * Math.PI);
            seg(-3.6, -2.2, -0.8, -2.2); seg(-3.6, 2.2, -0.8, 2.2);
            ring(3.6, 0, 2.2, -Math.PI / 2, Math.PI / 2);
            seg(3.6, 2.2, 0.8, 2.2); seg(3.6, -2.2, 0.8, -2.2);
            seg(-2.2, 0, 2.2, 0);
            ctx.restore();
            return;
        }
        if (k === "photo") {
            box(2.8, 3.5, 12.4, 11.0, 1.6);
            path([3.2, 13.0, 7.2, 8.8, 10.0, 11.6, 12.2, 9.4, 14.8, 13.0]);
            dot(6.2, 6.6, 1.0);
            return;
        }
        if (k === "return") {
            path([14.2, 4.5, 14.2, 10.5, 4.5, 10.5]);
            path([7.2, 7.8, 4.2, 10.5, 7.2, 13.2]);
            return;
        }
        if (k === "dots") {
            var dx = [4.2, 9.0, 13.8];
            for (var d = 0; d < dx.length; d++) dot(dx[d], 9.0, 1.3);
            return;
        }
        if (k === "lock") {
            box(4.2, 8.2, 9.6, 7.2, 1.4);
            ctx.beginPath();
            ctx.moveTo(6.0, 8.2); ctx.lineTo(6.0, 5.8);
            ctx.arc(9.0, 5.8, 3.0, Math.PI, 0);
            ctx.lineTo(12.0, 8.2); ctx.stroke();
            dot(9.0, 11.8, 1.0);
            return;
        }
        if (k === "shield") {
            ctx.beginPath();
            ctx.moveTo(9, 1.6);
            ctx.bezierCurveTo(11, 3, 13.4, 3.6, 15.4, 3.8);
            ctx.lineTo(15.4, 8.4);
            ctx.bezierCurveTo(15.4, 12.4, 12.8, 15, 9, 16.6);
            ctx.bezierCurveTo(5.2, 15, 2.6, 12.4, 2.6, 8.4);
            ctx.lineTo(2.6, 3.8);
            ctx.bezierCurveTo(4.6, 3.6, 7, 3, 9, 1.6);
            ctx.closePath();
            ctx.fill();
            return;
        }
        if (k === "power") { ring(9.0, 9.5, 5.5, -0.32 * Math.PI, 1.32 * Math.PI); seg(9.0, 2.5, 9.0, 8.5); return; }
        if (k === "restart") { ring(9.0, 9.0, 5.4, -0.25 * Math.PI, 1.45 * Math.PI); path([12.8, 3.6, 13.4, 6.2, 10.8, 5.8]); return; }
        if (k === "logout") {
            path([9.5, 3.2, 4.2, 3.2, 4.2, 14.8, 9.5, 14.8]);
            seg(8.0, 9.0, 14.8, 9.0);
            path([12.2, 6.2, 15.0, 9.0, 12.2, 11.8]);
            return;
        }
        if (k === "contrast") {
            ctx.lineWidth = 1.75;
            ring(9, 9, 6.2);
            ctx.beginPath(); ctx.arc(9, 9, 4.3, Math.PI / 2, 1.5 * Math.PI); ctx.closePath(); ctx.fill();
            ctx.lineWidth = 1.5;
            return;
        }
        if (k === "check") { path([3.8, 9.4, 7.4, 13.0, 14.2, 5.2]); return; }
        if (k === "chevL") { path([11.2, 4.2, 6.2, 9.0, 11.2, 13.8]); return; }
        if (k === "chevR") { path([6.8, 4.2, 11.8, 9.0, 6.8, 13.8]); return; }
        if (k === "bell") {
            seg(9.0, 2.2, 9.0, 2.8);
            ctx.beginPath();
            ctx.moveTo(5.4, 6.4);
            ctx.arc(9.0, 6.4, 3.6, Math.PI, 0);
            ctx.quadraticCurveTo(12.6, 10.4, 14.6, 12.6);
            ctx.lineTo(3.4, 12.6);
            ctx.quadraticCurveTo(5.4, 10.4, 5.4, 6.4);
            ctx.closePath(); ctx.stroke();
            ring(9.0, 13.2, 1.6, 0, Math.PI);
            return;
        }
        if (k === "close") { seg(4.5, 4.5, 13.5, 13.5); seg(13.5, 4.5, 4.5, 13.5); return; }
        if (k === "gear") {
            ring(9, 9, 2.3); ring(9, 9, 4.5);
            for (var gi = 0; gi < 8; gi++) {
                var ga = gi * Math.PI / 4;
                seg(9 + Math.cos(ga) * 4.7, 9 + Math.sin(ga) * 4.7, 9 + Math.cos(ga) * 6.4, 9 + Math.sin(ga) * 6.4);
            }
            return;
        }
        if (k.indexOf("m_") === 0) {
            if (k === "m_about") {
                ctx.beginPath();
                ctx.moveTo(6.4, 6.8);
                ctx.arc(9.0, 5.2, 2.6, Math.PI, 0);
                ctx.quadraticCurveTo(13.2, 9.6, 13.0, 13.2);
                ctx.quadraticCurveTo(9.0, 15.2, 5.0, 13.2);
                ctx.quadraticCurveTo(4.8, 9.6, 6.4, 6.8);
                ctx.closePath(); ctx.stroke();
                ring(9.0, 11.4, 2.2, Math.PI, 0);
                dot(9.0, 5.6, 0.85);
                return;
            }
            if (k === "m_settings") {
                ring(9, 9, 6.2); ring(9, 9, 3.2);
                ctx.beginPath(); ctx.arc(9, 9, 3.2, -Math.PI / 2, Math.PI / 2); ctx.closePath(); ctx.fill();
                return;
            }
            if (k === "m_sleep") {
                ring(9, 9, 6.2);
                ctx.beginPath(); ctx.arc(9, 9, 6.2, 0, Math.PI); ctx.closePath(); ctx.fill();
                return;
            }
            if (k === "m_restart") { path([13.2, 4.0, 4.4, 9.0, 13.2, 14.0], "both"); return; }
            if (k === "m_power") { ring(9.0, 9.5, 5.2, -0.32 * Math.PI, 1.32 * Math.PI); seg(9.0, 2.6, 9.0, 8.4); return; }
            if (k === "m_lock") {
                box(4.4, 8.2, 9.2, 7.0, 1.4);
                ctx.beginPath();
                ctx.moveTo(6.2, 8.2); ctx.lineTo(6.2, 5.8);
                ctx.arc(9.0, 5.8, 2.8, Math.PI, 0);
                ctx.lineTo(11.8, 8.2); ctx.stroke();
                dot(9.0, 11.7, 1.0);
                return;
            }
            if (k === "m_logout") {
                ring(9, 9, 6.2); ring(9.0, 7.0, 1.9);
                ring(9.0, 14.2, 3.8, -0.82 * Math.PI, -0.18 * Math.PI);
                return;
            }
        }
    }
}
