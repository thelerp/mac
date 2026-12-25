pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: border

    property color tint: "#8A9AB5"
    property bool dark: true
    property real cornerR: 14
    property real lineW: 0.8
    property real amount: 1
    property bool fade: true
    property bool capsuleRim: false

    property color drawnTint: tint
    Behavior on drawnTint {
        enabled: border.visible && border.amount > 0
        ColorAnimation { duration: Theme.reduceMotion ? 0 : 450; easing.type: Easing.OutCubic }
    }
    function schedulePaint() {
        var canvas = canvasLoader.item as Canvas;
        if (border.visible && border.amount > 0 && canvas)
            canvas.requestPaint();
    }
    onVisibleChanged: schedulePaint()
    onDrawnTintChanged: schedulePaint()
    onDarkChanged: schedulePaint()
    onCornerRChanged: schedulePaint()
    onLineWChanged: schedulePaint()
    onAmountChanged: schedulePaint()
    onFadeChanged: schedulePaint()
    onCapsuleRimChanged: schedulePaint()
    onWidthChanged: schedulePaint()
    onHeightChanged: schedulePaint()

    Loader {
        id: canvasLoader
        anchors.fill: parent
        active: border.visible && border.amount > 0
        sourceComponent: Component {
            Canvas {
                id: canvas
                anchors.fill: parent
                antialiasing: true

                onPaint: {
                    var ctx = getContext("2d");
                    var W = width;
                    var H = height;
                    var lw = border.lineW;
                    ctx.reset();
                    ctx.clearRect(0, 0, W, H);
                    if (W < 2 * lw || H < 2 * lw || border.amount <= 0)
                        return;

                    if (border.capsuleRim) {
                        var ra = Math.min(1, border.amount);
                        function strokeNormalRim(inset, strokeW, peakA) {
                            var rw = W - inset * 2;
                            var rh = H - inset * 2;
                            if (rw <= 1 || rh <= 1) return;
                            var rr = Math.max(0, Math.min(border.cornerR - inset, rw / 2, rh / 2));
                            var x0 = inset, y0 = inset, x1 = inset + rw, y1 = inset + rh;
                            ctx.lineWidth = strokeW;
                            ctx.lineCap = "butt";

                            // Horizontal top & bottom flats have |ny| = 1.0.
                            if (x1 - x0 > rr * 2 + 0.5) {
                                ctx.strokeStyle = "rgba(255,255,255," + (peakA * ra).toFixed(4) + ")";
                                ctx.beginPath();
                                ctx.moveTo(x0 + rr, y0);
                                ctx.lineTo(x1 - rr, y0);
                                ctx.stroke();

                                ctx.strokeStyle = "rgba(255,255,255," + (peakA * 0.94 * ra).toFixed(4) + ")";
                                ctx.beginPath();
                                ctx.moveTo(x0 + rr, y1);
                                ctx.lineTo(x1 - rr, y1);
                                ctx.stroke();
                            }

                            // Four corner arcs fall off smoothly as |sin(theta)|^3 to 0 at left/right extremes.
                            if (rr > 0.5) {
                                var corners = [
                                    [x0 + rr, y0 + rr, Math.PI, 1.5 * Math.PI],
                                    [x1 - rr, y0 + rr, 1.5 * Math.PI, 2.0 * Math.PI],
                                    [x1 - rr, y1 - rr, 0, 0.5 * Math.PI],
                                    [x0 + rr, y1 - rr, 0.5 * Math.PI, Math.PI]
                                ];
                                var steps = 18;
                                var stepA = (Math.PI * 0.5) / steps;
                                var padA = 0.012;
                                for (var ci = 0; ci < 4; ci++) {
                                    var cx = corners[ci][0], cy = corners[ci][1], aStart = corners[ci][2];
                                    for (var si = 0; si < steps; si++) {
                                        var a0 = aStart + si * stepA;
                                        var a1 = a0 + stepA;
                                        var mid = 0.5 * (a0 + a1);
                                        var ny = Math.sin(mid);
                                        var spec = Math.pow(Math.abs(ny), 3);
                                        var bias = ny < 0 ? 1.0 : 0.94;
                                        var alpha = peakA * bias * spec * ra;
                                        if (alpha < 0.004) continue;
                                        ctx.strokeStyle = "rgba(255,255,255," + alpha.toFixed(4) + ")";
                                        ctx.beginPath();
                                        ctx.arc(cx, cy, rr, a0 - (si > 0 ? padA : 0), a1 + (si < steps - 1 ? padA : 0));
                                        ctx.stroke();
                                    }
                                }
                            }
                        }
                        strokeNormalRim(1.7, 2.8, border.dark ? 0.055 : 0.14);
                        strokeNormalRim(lw / 2, lw, border.dark ? 0.20 : 0.42);
                        return;
                    }

                    var mix = border.dark ? 0.42 : 0.55;
                    var c = border.drawnTint;
                    function ch(v) { return Math.round((v + (1 - v) * mix) * 255); }
                    var rgb = ch(c.r) + "," + ch(c.g) + "," + ch(c.b);
                    var a = Math.min(1, 0.72 * border.amount);

                    var d = (W + H) / 4;
                    var grad = ctx.createLinearGradient(W / 2 + d, H / 2 - d, W / 2 - d, H / 2 + d);
                    var stops = border.fade
                        ? [[0, 0], [0.12, 0.25], [0.32, 1], [0.68, 1], [0.88, 0.25], [1, 0]]
                        : [[0, 1], [1, 1]];
                    for (var i = 0; i < stops.length; i++)
                        grad.addColorStop(stops[i][0], "rgba(" + rgb + "," + (a * stops[i][1]) + ")");

                    var half = lw / 2;
                    var w = W - lw;
                    var h = H - lw;
                    var rad = Math.max(0, Math.min(border.cornerR - half, w / 2, h / 2));

                    ctx.strokeStyle = grad;
                    ctx.lineWidth = lw;
                    ctx.beginPath();
                    if (rad > 0)
                        ctx.roundedRect(half, half, w, h, rad, rad);
                    else
                        ctx.rect(half, half, w, h);
                    ctx.stroke();
                }
            }
        }
    }
}
