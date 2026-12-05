import QtQuick

Canvas {
    id: gl
    property string kind: ""
    property color color: "white"
    property real level: 3
    property bool flag: false
    width: 18
    height: 18
    antialiasing: true

    onKindChanged: requestPaint()
    onColorChanged: requestPaint()
    onLevelChanged: requestPaint()
    onFlagChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        var ctx = getContext("2d");
        ctx.reset();
        var s = Math.min(width, height) / 18;
        ctx.scale(s, s);
        ctx.strokeStyle = gl.color;
        ctx.fillStyle = gl.color;
        ctx.lineWidth = 1.5;
        ctx.lineCap = "round";
        ctx.lineJoin = "round";

        var PI = Math.PI;
        function circ(x, y, r) { ctx.beginPath(); ctx.arc(x, y, r, 0, PI * 2); }
        function line(x1, y1, x2, y2) { ctx.beginPath(); ctx.moveTo(x1, y1); ctx.lineTo(x2, y2); ctx.stroke(); }
        function rpoly(p, r) {
            var n = p.length / 2;
            ctx.beginPath();
            ctx.moveTo((p[0] + p[2 * (n - 1)]) / 2, (p[1] + p[2 * (n - 1) + 1]) / 2);
            for (var q = 0; q < n; q++) {
                var x = p[2 * q];
                var y = p[2 * q + 1];
                var nx = p[2 * ((q + 1) % n)];
                var ny = p[2 * ((q + 1) % n) + 1];
                ctx.arcTo(x, y, (x + nx) / 2, (y + ny) / 2, r);
            }
            ctx.closePath();
            ctx.fill();
        }
        function rrect(x, y, w, h, r) {
            ctx.beginPath();
            ctx.moveTo(x + r, y);
            ctx.lineTo(x + w - r, y);
            ctx.arcTo(x + w, y, x + w, y + r, r);
            ctx.lineTo(x + w, y + h - r);
            ctx.arcTo(x + w, y + h, x + w - r, y + h, r);
            ctx.lineTo(x + r, y + h);
            ctx.arcTo(x, y + h, x, y + h - r, r);
            ctx.lineTo(x, y + r);
            ctx.arcTo(x, y, x + r, y, r);
            ctx.closePath();
        }

        switch (gl.kind) {
        case "ethernet":
            ctx.beginPath();
            ctx.moveTo(5.2, 4.6); ctx.lineTo(1.6, 9); ctx.lineTo(5.2, 13.4);
            ctx.moveTo(12.8, 4.6); ctx.lineTo(16.4, 9); ctx.lineTo(12.8, 13.4);
            ctx.stroke();
            circ(6.5, 9, 1.1); ctx.fill();
            circ(9.0, 9, 1.1); ctx.fill();
            circ(11.5, 9, 1.1); ctx.fill();
            break;

        case "wifi":
            var radii = [3.8, 7.2, 10.6];
            for (var i = 0; i < 3; i++) {
                ctx.globalAlpha = i < gl.level ? 1 : 0.3;
                ctx.beginPath();
                ctx.arc(9, 14.6, radii[i], -PI * 0.75, -PI * 0.25);
                ctx.stroke();
            }
            ctx.globalAlpha = 1;
            circ(9, 14.6, 1.3); ctx.fill();
            if (gl.flag) line(2.5, 2.5, 15.5, 15.5);
            break;

        case "note":
            line(7, 12.5, 7, 3.5);
            line(7, 3.5, 14, 2.2);
            line(14, 2.2, 14, 11);
            circ(5.2, 13, 2); ctx.fill();
            circ(12.2, 11.6, 2); ctx.fill();
            break;

        case "play":
            rpoly([5, 3.2, 15, 9, 5, 14.8], 0.8);
            break;

        case "pause":
            rrect(4.2, 3.4, 3.4, 11.2, 0.7); ctx.fill();
            rrect(10.4, 3.4, 3.4, 11.2, 0.7); ctx.fill();
            break;

        case "next":
            rpoly([1.8, 4, 8.6, 9, 1.8, 14], 0.6);
            rpoly([9.4, 4, 16.2, 9, 9.4, 14], 0.6);
            break;

        case "prev":
            rpoly([16.2, 4, 9.4, 9, 16.2, 14], 0.6);
            rpoly([8.6, 4, 1.8, 9, 8.6, 14], 0.6);
            break;

        case "keyboard":
            ctx.beginPath();
            ctx.roundedRect(2.0, 4.4, 14.0, 9.2, 2.0, 2.0);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(5.0, 7.6); ctx.lineTo(6.0, 7.6);
            ctx.moveTo(8.5, 7.6); ctx.lineTo(9.5, 7.6);
            ctx.moveTo(12.0, 7.6); ctx.lineTo(13.0, 7.6);
            ctx.moveTo(5.5, 10.6); ctx.lineTo(12.5, 10.6);
            ctx.stroke();
            break;

        case "sleep":
        case "moon":
            ctx.beginPath();
            ctx.arc(9.8, 9, 5.6, 0.35 * PI, 1.68 * PI, false);
            ctx.arc(12.2, 7.6, 4.4, 1.52 * PI, 0.56 * PI, true);
            ctx.closePath();
            ctx.stroke();
            break;

        case "sun":
            circ(9, 9, 3.1); ctx.stroke();
            for (var r = 0; r < 8; r++) {
                var a = r * PI / 4;
                line(9 + Math.cos(a) * 5.2, 9 + Math.sin(a) * 5.2,
                     9 + Math.cos(a) * 6.9, 9 + Math.sin(a) * 6.9);
            }
            break;

        case "accessibility":
            circ(9, 9, 7.1); ctx.stroke();
            circ(9, 5.4, 1.15); ctx.fill();
            line(5.4, 8.2, 12.6, 8.2);
            line(9, 8.2, 9, 10.8);
            line(9, 10.8, 6.7, 14.1);
            line(9, 10.8, 11.3, 14.1);
            break;

        case "eye":
            ctx.beginPath();
            ctx.moveTo(2.0, 9.0);
            ctx.quadraticCurveTo(9.0, 2.8, 16.0, 9.0);
            ctx.quadraticCurveTo(9.0, 15.2, 2.0, 9.0);
            ctx.closePath();
            ctx.stroke();
            circ(9.0, 9.0, 2.2); ctx.stroke();
            break;

        case "eye-off":
            ctx.beginPath();
            ctx.moveTo(2.0, 9.0);
            ctx.quadraticCurveTo(9.0, 2.8, 16.0, 9.0);
            ctx.quadraticCurveTo(9.0, 15.2, 2.0, 9.0);
            ctx.closePath();
            ctx.stroke();
            circ(9.0, 9.0, 2.0); ctx.stroke();
            line(3.0, 15.0, 15.0, 3.0);
            break;

        case "session":
            ctx.beginPath();
            ctx.roundedRect(2.6, 3.2, 12.8, 8.6, 1.8, 1.8);
            ctx.stroke();
            line(6.2, 14.6, 11.8, 14.6);
            line(9.0, 11.8, 9.0, 14.6);
            break;

        case "chevron-down":
            ctx.beginPath();
            ctx.moveTo(4.8, 7.2); ctx.lineTo(9.0, 11.4); ctx.lineTo(13.2, 7.2);
            ctx.stroke();
            break;

        case "close":
            line(4.8, 4.8, 13.2, 13.2);
            line(13.2, 4.8, 4.8, 13.2);
            break;

        case "backspace":
            ctx.beginPath();
            ctx.moveTo(6.2, 4.5); ctx.lineTo(15.2, 4.5); ctx.lineTo(15.2, 13.5);
            ctx.lineTo(6.2, 13.5); ctx.lineTo(2.4, 9.0); ctx.closePath();
            ctx.stroke();
            line(8.6, 7.0, 12.4, 11.0);
            line(12.4, 7.0, 8.6, 11.0);
            break;

        case "shift":
            ctx.beginPath();
            ctx.moveTo(9, 3.2); ctx.lineTo(15.0, 9.6); ctx.lineTo(11.8, 9.6);
            ctx.lineTo(11.8, 14.6); ctx.lineTo(6.2, 14.6); ctx.lineTo(6.2, 9.6);
            ctx.lineTo(3.0, 9.6); ctx.closePath();
            if (gl.flag) ctx.fill();
            ctx.stroke();
            break;

        case "restart":
            ctx.beginPath();
            ctx.arc(9, 9.2, 5.3, -0.35 * PI, 1.4 * PI, false);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(11.3, 3.0); ctx.lineTo(14.5, 4.3); ctx.lineTo(13.2, 7.3);
            ctx.stroke();
            break;

        case "shutdown":
            ctx.beginPath();
            ctx.arc(9, 9.6, 5.3, -0.28 * PI, 1.28 * PI, false);
            ctx.stroke();
            line(9, 2.8, 9, 8.8);
            break;

        case "check":
            ctx.beginPath();
            ctx.moveTo(3.8, 9.5); ctx.lineTo(7.4, 13.0); ctx.lineTo(14.4, 5.4);
            ctx.stroke();
            break;

        case "user":
            circ(9, 6.2, 2.9); ctx.stroke();
            ctx.beginPath();
            ctx.arc(9, 15.4, 5.4, 1.15 * PI, 1.85 * PI);
            ctx.stroke();
            break;

        case "capslock":
            ctx.beginPath();
            ctx.moveTo(9, 2.2); ctx.lineTo(15.6, 9.2); ctx.lineTo(12, 9.2); ctx.lineTo(12, 12.4);
            ctx.lineTo(6, 12.4); ctx.lineTo(6, 9.2); ctx.lineTo(2.4, 9.2);
            ctx.closePath();
            ctx.stroke();
            line(6, 15.4, 12, 15.4);
            break;

        case "arrow":
            line(5.0, 9.0, 13.0, 9.0);
            ctx.beginPath();
            ctx.moveTo(9.5, 5.6); ctx.lineTo(13.0, 9.0); ctx.lineTo(9.5, 12.4);
            ctx.stroke();
            break;
        }
    }
}
