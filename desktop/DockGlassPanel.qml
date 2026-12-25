pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import UI
import Lerp.Core
import Lerp.System
import "components"
import "GlassShape.js" as GS

Item {
    id: gp

    property bool frosted: false
    property bool dark: false
    property bool analytical: true
    property string variant: GlassPolicy.mode === "liquid" ? "liquid" : "default"
    property real shadowDark: 0.50
    property real shadowLight: 0.26
    property real k: 1
    property real radius: 16
    property real bodyH: 28
    property real tailW: 0
    property real tailH: 0
    property real tailTipR: 3
    property real tailX: width / 2

    default property alias content: body.data

    height: bodyH + tailH

    readonly property real sp: 48
    readonly property real hp: 2
    readonly property bool solid: GlassPolicy.panelSolid
    readonly property bool nativeLiquidSkin: !gp.frosted && !gp.solid && Theme.glassCompositorRim
    readonly property bool useAnalytical: gp.analytical && bd.available && gp.nativeLiquidSkin && GlassPolicy.nativeMaterial
    readonly property string shapeKey: nativeLiquidSkin
        ? ""
        : [width, bodyH, tailW, tailH, tailTipR, tailX, radius, dark, frosted, solid, nativeLiquidSkin, k, shadowDark, shadowLight].join("|")

    GlassDropShadow {
        visible: gp.useAnalytical && gp.width > 1 && gp.bodyH > 1
        targetWidth: gp.width
        targetHeight: gp.bodyH
        radius: gp.radius
        spread: gp.bodyH <= 76 ? 13 : 20
        offsetY: gp.bodyH <= 76 ? 3.5 : 5.5
        shadowAlpha: gp.bodyH <= 76 ? (gp.dark ? 0.12 : 0.07) : (gp.dark ? 0.16 : 0.09)
    }

    BackdropShape {
        id: bd
        x: 0; y: 0
        width: gp.width
        height: gp.bodyH
        radius: gp.radius
        variant: gp.variant
        active: gp.analytical && gp.nativeLiquidSkin && GlassPolicy.nativeMaterial
    }

    component ShapeCanvas: Canvas {
        property real pad: 0
        x: -pad; y: -pad
        width: gp.width + 2 * pad
        height: gp.height + 2 * pad
        function paintIfActive() { if (gp.visible && visible) requestPaint(); }
        onVisibleChanged: paintIfActive()
        onWidthChanged: paintIfActive()
        onHeightChanged: paintIfActive()
        Component.onCompleted: paintIfActive()
    }

    function repaintCanvases(): void {
        var it = fallbackCanvases.item as CanvasHost;
        if (gp.visible && !gp.nativeLiquidSkin && it)
            it.repaintAll();
    }

    onVisibleChanged: repaintCanvases()
    onShapeKeyChanged: repaintCanvases()

    component CanvasHost: Item {
        anchors.fill: parent

        function repaintAll(): void {
            shadowCv.requestPaint();
            skin.requestPaint();
        }

        ShapeCanvas {
            id: shadowCv
            pad: gp.sp
            onPaint: {
                var ctx = getContext("2d");
                ctx.reset();
                if (gp.width < 2 || gp.bodyH < 2) return;
                var sa = gp.dark
                    ? (gp.frosted ? Math.min(gp.shadowDark, 0.20) : gp.shadowDark)
                    : (gp.frosted ? Math.min(gp.shadowLight, 0.16) : gp.shadowLight);
                ctx.shadowColor = "rgba(0,0,0," + sa + ")";
                ctx.shadowBlur = 20 * gp.k;
                ctx.shadowOffsetX = 0;
                ctx.shadowOffsetY = 6 * gp.k;
                ctx.fillStyle = "#000000";
                GS.build(ctx, gp.sp, gp.sp, gp.width, gp.bodyH, gp.radius, gp.tailX, gp.tailW, gp.tailH, gp.tailTipR);
                ctx.fill();
                ctx.shadowColor = "rgba(0,0,0,0)";
                ctx.shadowBlur = 0;
                ctx.shadowOffsetY = 0;
                ctx.globalCompositeOperation = "destination-out";
                GS.build(ctx, gp.sp, gp.sp, gp.width, gp.bodyH, gp.radius, gp.tailX, gp.tailW, gp.tailH, gp.tailTipR);
                ctx.fill();
            }
        }

        ShapeCanvas {
            id: skin
            pad: gp.hp
            onPaint: {
                var ctx = getContext("2d");
                ctx.reset();
                var W = gp.width, H = gp.bodyH, pd = gp.hp, TH = gp.tailH;
                if (W < 2 || H < 2) return;
                function outline() { GS.build(ctx, pd, pd, W, H, gp.radius, gp.tailX, gp.tailW, TH, gp.tailTipR); }

                outline();
                ctx.lineWidth = 2;
                ctx.strokeStyle = gp.frosted
                    ? (gp.dark ? "rgba(0,0,0,0.42)" : "rgba(0,0,0,0.14)")
                    : (gp.dark ? "rgba(0,0,0,0.40)" : "rgba(0,0,0,0.13)");
                ctx.stroke();
                ctx.globalCompositeOperation = "destination-out";
                outline();
                ctx.fillStyle = "#000000";
                ctx.fill();
                ctx.globalCompositeOperation = "source-over";

                var g = ctx.createLinearGradient(0, pd, 0, pd + H + TH);
                if (gp.solid) {
                    var sc = gp.dark ? "#1b1b1d" : "#f3f3f5";
                    g.addColorStop(0, sc);
                    g.addColorStop(1, sc);
                } else if (gp.frosted) {
                    if (gp.dark) {
                        g.addColorStop(0, "rgba(72,72,78,0.52)");
                        g.addColorStop(1, "rgba(50,50,56,0.56)");
                    } else {
                        g.addColorStop(0, "rgba(248,248,252,0.72)");
                        g.addColorStop(1, "rgba(238,238,244,0.76)");
                    }
                } else if (gp.dark) {
                    g.addColorStop(0, "rgba(56,56,62,0.50)");
                    g.addColorStop(1, "rgba(30,30,34,0.58)");
                } else {
                    g.addColorStop(0, "rgba(255,255,255,0.44)");
                    g.addColorStop(1, "rgba(255,255,255,0.36)");
                }
                outline();
                ctx.fillStyle = g;
                ctx.fill();

                ctx.save();
                outline();
                ctx.clip();
                outline();
                ctx.lineWidth = 2;
                if (gp.frosted) {
                    ctx.strokeStyle = gp.dark ? "rgba(255,255,255,0.16)" : "rgba(255,255,255,0.65)";
                } else {
                    var rg = ctx.createLinearGradient(0, pd, 0, pd + H);
                    if (gp.dark) {
                        rg.addColorStop(0.00, "rgba(255,255,255,0.30)");
                        rg.addColorStop(0.30, "rgba(255,255,255,0.10)");
                        rg.addColorStop(0.70, "rgba(255,255,255,0.08)");
                        rg.addColorStop(1.00, "rgba(255,255,255,0.18)");
                    } else {
                        rg.addColorStop(0.00, "rgba(255,255,255,0.55)");
                        rg.addColorStop(0.30, "rgba(255,255,255,0.18)");
                        rg.addColorStop(0.70, "rgba(255,255,255,0.12)");
                        rg.addColorStop(1.00, "rgba(255,255,255,0.22)");
                    }
                    ctx.strokeStyle = rg;
                }
                ctx.stroke();
                ctx.restore();
            }
        }
    }

    Loader {
        id: fallbackCanvases
        anchors.fill: parent
        active: !gp.nativeLiquidSkin
        sourceComponent: Component { CanvasHost {} }
    }

    Shape {
        id: nativeKeyShape
        visible: gp.nativeLiquidSkin && !gp.useAnalytical
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: Qt.rgba(128 / 255, 128 / 255, 128 / 255, 61 / 255)
            strokeColor: "transparent"
            strokeWidth: -1
            PathSvg {
                path: (gp.nativeLiquidSkin && !gp.useAnalytical && gp.width >= 2 && gp.bodyH >= 2)
                      ? GS.svg(0, 0, gp.width, gp.bodyH, gp.radius, gp.tailX, gp.tailW, gp.tailH, gp.tailTipR)
                      : ""
            }
        }
    }

    Item {
        id: body
        width: gp.width
        height: gp.bodyH
    }
}
