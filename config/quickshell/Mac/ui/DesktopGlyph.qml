import QtQuick
import "CanvasDraw.js" as CD

Canvas {
    id: dg
    property string kind: ""
    property color color: "white"
    width: 16; height: 16
    antialiasing: true
    function paintIfVisible() {
        if (visible && width > 0 && height > 0)
            requestPaint();
    }
    onKindChanged: paintIfVisible()
    onColorChanged: paintIfVisible()
    onWidthChanged: paintIfVisible()
    onHeightChanged: paintIfVisible()
    onVisibleChanged: paintIfVisible()

    onPaint: {
        var ctx = getContext("2d");
        ctx.reset();
        if (width < 2 || height < 2 || kind === "") return;
        var s = Math.min(width, height) / 18;
        ctx.scale(s, s);
        ctx.strokeStyle = color;
        ctx.fillStyle = color;
        ctx.lineWidth = 1.45;
        ctx.lineCap = "round";
        ctx.lineJoin = "round";
        var PI = Math.PI;

        if (kind === "check") ctx.lineWidth = 1.9;
        if (CD.drawSharedGlyph(ctx, kind === "share" ? "sharebox" : kind, 3, {
            filledSun: true, filledLock: false, infoRadius: 6.6
        })) return;

        switch (kind) {
        case "openext":
            CD.roundRect(ctx, 2.4, 2.4, 13.2, 13.2, 3, false);
            CD.line(ctx, 6.4, 11.6, 11.8, 6.2);
            CD.poly(ctx, [7.8, 6.2, 11.8, 6.2, 11.8, 10.2], false);
            break;
        case "trash":
            CD.roundRect(ctx, 6.8, 2.4, 4.4, 2.6, 1, false);
            CD.poly(ctx, [4.4, 5, 5.2, 15.2, 12.8, 15.2, 13.6, 5], false);
            CD.lines(ctx, [3, 5, 15, 5, 7.4, 7.6, 7.4, 12.8, 10.6, 7.6, 10.6, 12.8]);
            break;
        case "pencil":
            CD.poly(ctx, [12.6, 3.0, 15.0, 5.4, 6.4, 14.0, 3.4, 14.6, 4.0, 11.6, 12.6, 3.0], false);
            break;
        case "archive":
            CD.roundRect(ctx, 4.0, 2.4, 10.0, 13.2, 2, false);
            CD.lines(ctx, [9, 2.6, 9, 15.4, 7.2, 5.4, 10.8, 5.4, 7.2, 8.0, 10.8, 8.0, 7.2, 10.6, 10.8, 10.6]);
            break;
        case "duplicate":
            CD.roundRect(ctx, 2.6, 2.6, 8.6, 8.6, 2, false);
            CD.roundRect(ctx, 6.8, 6.8, 8.6, 8.6, 2, false);
            CD.lines(ctx, [11.1, 9.2, 11.1, 13.0, 9.2, 11.1, 13.0, 11.1]);
            break;
        case "alias":
            ctx.beginPath(); ctx.moveTo(3.2, 14.0); ctx.quadraticCurveTo(4.0, 7.4, 13.8, 7.4); ctx.stroke();
            CD.poly(ctx, [10.4, 4.4, 14.2, 7.4, 10.4, 10.4], false);
            break;
        case "eye":
            ctx.beginPath();
            ctx.moveTo(1.8, 9); ctx.quadraticCurveTo(9, 3.0, 16.2, 9); ctx.quadraticCurveTo(9, 15.0, 1.8, 9);
            ctx.stroke();
            CD.circ(ctx, 9, 9, 2.4, true);
            break;
        case "copy":
            CD.roundRect(ctx, 5.8, 2.6, 9.2, 10.6, 2, false);
            ctx.beginPath(); ctx.moveTo(5.8, 5.6); ctx.lineTo(4.2, 5.6);
            ctx.arcTo(2.8, 5.6, 2.8, 7.0, 1.4); ctx.lineTo(2.8, 14.2);
            ctx.arcTo(2.8, 15.6, 4.2, 15.6, 1.4); ctx.lineTo(11.0, 15.6);
            ctx.arcTo(12.4, 15.6, 12.4, 14.2, 1.4); ctx.lineTo(12.4, 13.2); ctx.stroke();
            break;
        case "tag":
        case "tagslash":
            CD.poly(ctx, [9.4, 2.8, 15.2, 2.8, 15.2, 8.6, 8.2, 15.6, 2.4, 9.8, 9.4, 2.8], false);
            CD.circ(ctx, 12.2, 5.8, kind === "tag" ? 1.0 : 0.9, true);
            if (kind === "tagslash") CD.line(ctx, 2.4, 2.4, 15.6, 15.6);
            break;
        case "gear":
            CD.circ(ctx, 9, 9, 2.5, false);
            CD.rays(ctx, 8, 5.2, 7.4);
            CD.circ(ctx, 9, 9, 5.2, false);
            break;
        case "plus":
            CD.lines(ctx, [9, 4.0, 9, 14.0, 4.0, 9, 14.0, 9]);
            break;
        case "sparkle":
            ctx.beginPath();
            ctx.moveTo(9, 2.0); ctx.quadraticCurveTo(9, 9, 16.0, 9);
            ctx.quadraticCurveTo(9, 9, 9, 16.0); ctx.quadraticCurveTo(9, 9, 2.0, 9);
            ctx.quadraticCurveTo(9, 9, 9, 2.0); ctx.fill();
            break;
        case "code":
            CD.poly(ctx, [6.2, 5.0, 2.4, 9.0, 6.2, 13.0], false);
            CD.poly(ctx, [11.8, 5.0, 15.6, 9.0, 11.8, 13.0], false);
            CD.line(ctx, 10.2, 4.2, 7.8, 13.8);
            break;
        case "terminal":
            CD.roundRect(ctx, 2.2, 3.4, 13.6, 11.2, 2.2, false);
            CD.poly(ctx, [5.0, 7.0, 7.6, 9.2, 5.0, 11.4], false);
            CD.line(ctx, 9.2, 11.4, 12.8, 11.4);
            break;
        case "book":
            ctx.beginPath(); ctx.moveTo(9, 4.6); ctx.quadraticCurveTo(6.0, 3.2, 2.4, 4.2);
            ctx.lineTo(2.4, 13.8); ctx.quadraticCurveTo(6.0, 12.8, 9, 14.4);
            ctx.quadraticCurveTo(12.0, 12.8, 15.6, 13.8); ctx.lineTo(15.6, 4.2);
            ctx.quadraticCurveTo(12.0, 3.2, 9, 4.6); ctx.stroke();
            CD.line(ctx, 9, 4.6, 9, 14.4);
            break;
        case "globe":
            CD.circ(ctx, 9, 9, 6.6, false);
            ctx.beginPath(); ctx.ellipse(6.0, 2.4, 6.0, 13.2); ctx.stroke();
            CD.line(ctx, 2.6, 9, 15.4, 9);
            break;
        case "briefcase":
            CD.roundRect(ctx, 2.4, 5.6, 13.2, 9.4, 2.0, false);
            CD.roundRect(ctx, 6.4, 3.2, 5.2, 2.4, 1.0, false);
            CD.line(ctx, 2.6, 9.8, 15.4, 9.8);
            break;
        case "key":
            CD.circ(ctx, 6.2, 9.0, 3.4, false);
            CD.lines(ctx, [9.6, 9.0, 15.6, 9.0, 13.2, 9.0, 13.2, 11.6, 15.2, 9.0, 15.2, 11.2]);
            break;
        case "cloud":
            ctx.beginPath();
            ctx.arc(6.6, 10.4, 3.0, PI * 0.5, PI * 1.65);
            ctx.arc(10.0, 8.2, 3.6, PI * 1.1, PI * 1.95);
            ctx.arc(13.0, 10.8, 2.6, PI * 1.5, PI * 0.5);
            ctx.closePath(); ctx.stroke();
            break;
        case "video":
            CD.roundRect(ctx, 2.0, 4.6, 9.6, 8.8, 2.0, false);
            CD.poly(ctx, [11.6, 7.4, 16.0, 5.2, 16.0, 12.8, 11.6, 10.6], false);
            break;
        case "gamepad":
            CD.roundRect(ctx, 2.2, 5.4, 13.6, 7.8, 3.6, false);
            CD.lines(ctx, [5.8, 7.8, 5.8, 10.8, 4.3, 9.3, 7.3, 9.3]);
            CD.circ(ctx, 11.8, 8.5, 0.9, true); CD.circ(ctx, 13.4, 10.1, 0.9, true);
            break;
        case "star":
            var sp = [];
            for (var si = 0; si < 10; si++) {
                var sr = (si % 2 === 0) ? 6.6 : 2.9, sa = -PI / 2 + si * PI / 5;
                sp.push(9 + Math.cos(sa) * sr, 9.2 + Math.sin(sa) * sr);
            }
            CD.poly(ctx, sp, true);
            break;
        case "heart":
            ctx.beginPath(); ctx.moveTo(9, 14.8);
            ctx.bezierCurveTo(2.4, 10.6, 2.2, 4.4, 5.8, 4.0);
            ctx.bezierCurveTo(7.6, 3.8, 8.6, 5.0, 9, 6.2);
            ctx.bezierCurveTo(9.4, 5.0, 10.4, 3.8, 12.2, 4.0);
            ctx.bezierCurveTo(15.8, 4.4, 15.6, 10.6, 9, 14.8);
            ctx.fill();
            break;
        case "flame":
            ctx.beginPath(); ctx.moveTo(9.4, 2.2);
            ctx.bezierCurveTo(13.8, 6.0, 14.6, 11.4, 9.0, 15.6);
            ctx.bezierCurveTo(3.4, 12.8, 4.2, 7.6, 7.4, 5.4);
            ctx.bezierCurveTo(7.0, 7.6, 8.4, 8.4, 9.2, 7.2);
            ctx.bezierCurveTo(9.8, 5.6, 9.4, 3.6, 9.4, 2.2);
            ctx.fill();
            break;
        case "compass":
            CD.circ(ctx, 9, 9, 6.6, false);
            CD.poly(ctx, [11.8, 6.2, 10.0, 10.0, 6.2, 11.8, 8.0, 8.0], true);
            break;
        case "leaf":
            ctx.beginPath(); ctx.moveTo(3.4, 14.6);
            ctx.quadraticCurveTo(3.4, 4.2, 14.8, 3.4);
            ctx.quadraticCurveTo(14.2, 14.6, 3.4, 14.6);
            ctx.stroke(); CD.line(ctx, 3.4, 14.6, 10.4, 7.6);
            break;
        case "droplet":
            ctx.beginPath(); ctx.moveTo(9, 2.4);
            ctx.bezierCurveTo(13.8, 8.2, 14.0, 15.2, 9, 15.4);
            ctx.bezierCurveTo(4.0, 15.2, 4.2, 8.2, 9, 2.4);
            ctx.fill();
            break;
        case "snowflake":
            for (var sf = 0; sf < 3; sf++) {
                var sfa = sf * PI / 3;
                CD.line(ctx, 9 - Math.cos(sfa) * 6.4, 9 - Math.sin(sfa) * 6.4, 9 + Math.cos(sfa) * 6.4, 9 + Math.sin(sfa) * 6.4);
            }
            CD.circ(ctx, 9, 9, 1.8, false);
            break;
        case "home":
            CD.poly(ctx, [2.6, 8.8, 9, 3.0, 15.4, 8.8], false);
            CD.poly(ctx, [4.6, 8.0, 4.6, 15.0, 13.4, 15.0, 13.4, 8.0], false);
            break;
        case "user":
            CD.circ(ctx, 9, 6.0, 2.8, true);
            ctx.beginPath(); ctx.arc(9, 15.2, 5.2, PI * 1.15, PI * 1.85); ctx.stroke();
            break;
        case "inbox":
            CD.roundRect(ctx, 2.4, 3.6, 13.2, 10.8, 2.2, false);
            CD.poly(ctx, [2.6, 10.2, 6.2, 10.2, 7.4, 12.0, 10.6, 12.0, 11.8, 10.2, 15.4, 10.2], false);
            break;
        case "calendar":
            CD.roundRect(ctx, 2.6, 3.8, 12.8, 11.6, 2.2, false);
            CD.lines(ctx, [2.8, 7.4, 15.2, 7.4, 6.2, 2.2, 6.2, 4.8, 11.8, 2.2, 11.8, 4.8]);
            break;
        case "clock":
            CD.circ(ctx, 9, 9, 6.6, false);
            CD.lines(ctx, [9, 5.2, 9, 9.0, 9, 9.0, 12.0, 10.6]);
            break;
        case "gift":
            CD.roundRect(ctx, 2.6, 6.6, 12.8, 8.8, 1.8, false);
            CD.lines(ctx, [9, 6.6, 9, 15.4, 2.6, 10.2, 15.4, 10.2]);
            CD.circ(ctx, 7.0, 4.6, 1.8, false); CD.circ(ctx, 11.0, 4.6, 1.8, false);
            break;
        case "trophy":
            ctx.beginPath(); ctx.moveTo(5.0, 3.2); ctx.lineTo(13.0, 3.2);
            ctx.quadraticCurveTo(13.0, 10.6, 9, 11.0); ctx.quadraticCurveTo(5.0, 10.6, 5.0, 3.2); ctx.stroke();
            CD.lines(ctx, [9, 11.0, 9, 14.8, 5.8, 14.8, 12.2, 14.8]);
            break;
        case "rocket":
            ctx.beginPath(); ctx.moveTo(14.8, 3.2);
            ctx.quadraticCurveTo(9.0, 3.8, 5.6, 9.2); ctx.lineTo(8.8, 12.4);
            ctx.quadraticCurveTo(14.2, 9.0, 14.8, 3.2); ctx.stroke();
            CD.line(ctx, 4.0, 14.0, 6.8, 11.2);
            break;
        case "paw":
            CD.circ(ctx, 5.0, 6.6, 1.4, true); CD.circ(ctx, 7.6, 4.8, 1.4, true);
            CD.circ(ctx, 10.6, 4.8, 1.4, true); CD.circ(ctx, 13.2, 6.6, 1.4, true);
            ctx.beginPath(); ctx.ellipse(5.7, 8.8, 6.8, 5.6); ctx.fill();
            break;
        }
    }
}
