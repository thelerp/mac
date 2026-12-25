pragma ComponentBehavior: Bound
import QtQuick
import ".."
import UI
import Lerp.Core
import Lerp.System

Item {
    id: chrome
    required property bool solid
    required property int cornerRadius
    required property int bgHeight
    required property color paneColor
    required property bool dockDark
    required property bool frostActive
    required property bool nativeActive
    required property real glassOpacity
    required property bool gaming
    required property color menuBorderColor
    // Activate analytical BackdropShape immediately when the compositor binds lerp_blur_manager_v1
    // instead of waiting for GlassPolicy's async IPC probe (avoids a login blur_input_region box flash).
    readonly property bool nativeReady: bd.available && GlassPolicy.blurOn && !GlassPolicy.solid && !chrome.gaming
    readonly property bool useAnalytical: bd.available && (chrome.nativeReady
        || (!chrome.solid && GlassPolicy.nativeMaterial && (chrome.frostActive || chrome.nativeActive)))
    GlassDropShadow {
        visible: chrome.useAnalytical && chrome.width > 1 && chrome.height > 1
        targetWidth: chrome.width
        targetHeight: chrome.height
        radius: chrome.cornerRadius
        spread: 16
        offsetY: 4
        shadowAlpha: 0.12
    }

    BackdropShape {
        id: bd
        anchors.fill: parent
        radius: chrome.cornerRadius
        variant: "liquid_clear"
        active: chrome.useAnalytical
    }

    Rectangle {
        visible: chrome.useAnalytical || chrome.frostActive || chrome.nativeActive
        anchors.fill: parent
        radius: chrome.cornerRadius
        color: chrome.useAnalytical ? "transparent" : chrome.paneColor
        border.width: 0
        // Light-mode Dock keeps a subtle dark veil in Clear style so white glyphs stay readable.
        Rectangle {
            visible: (chrome.nativeActive || (chrome.nativeReady && GlassPolicy.mode === "liquid")) && !chrome.dockDark && Theme.iconStyle === "clear"
            anchors.fill: parent
            radius: chrome.cornerRadius
            color: Qt.rgba(8 / 255, 16 / 255, 28 / 255, 0.24)
            border.width: 0
        }
        Rectangle {
            visible: !chrome.useAnalytical && !chrome.nativeActive
            anchors.fill: parent
            radius: chrome.cornerRadius - 0.35
            color: "transparent"
            border.width: 0.25
            border.color: chrome.dockDark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.12)
        }
    }

    Rectangle {
        visible: !chrome.useAnalytical && !chrome.frostActive && !chrome.nativeActive
        anchors.fill: parent
        radius: chrome.cornerRadius
        color: chrome.solid
               ? (chrome.dockDark ? "#1b1b1d" : "#f3f3f5")
               : (chrome.dockDark ? Qt.rgba(0.10, 0.10, 0.11, chrome.glassOpacity)
                                  : Qt.rgba(1, 1, 1, chrome.glassOpacity * 0.55))
        border.width: 0

        Rectangle {
            anchors.fill: parent
            anchors.margins: 0
            radius: chrome.cornerRadius - 0.35
            color: "transparent"
            border.width: 0.25
            border.color: chrome.dockDark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.12)
        }
    }

    MenuBorder {
        visible: !Theme.glassCompositorRim && !chrome.useAnalytical
        anchors.fill: parent
        cornerR: chrome.cornerRadius
        dark: chrome.dockDark
        tint: chrome.menuBorderColor
        outline: false
    }

    // Two mirrored end caps paint the fading side hairline once instead of repainting a full-width Canvas on magnification.
    Repeater {
        model: (chrome.useAnalytical || chrome.nativeActive) ? 0 : 2
        delegate: Canvas {
            id: cap
            required property int index
            readonly property real fadeW: Math.min(chrome.cornerRadius, chrome.bgHeight / 2) * 1.05
            anchors.top: parent.top;       anchors.topMargin: -3
            anchors.bottom: parent.bottom; anchors.bottomMargin: -3
            width: Math.ceil(3 + fadeW) + 3
            antialiasing: true
            x: index === 0 ? -3 : parent.width + 3 - width
            transform: Scale { origin.x: cap.width / 2; xScale: cap.index === 0 ? 1 : -1 }
            readonly property real strength: chrome.dockDark ? 0.14 : 0.12
            onStrengthChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Connections { target: chrome; function onCornerRadiusChanged(): void { cap.requestPaint(); } }
            onPaint: {
                var ctx = getContext("2d");
                ctx.reset();
                var m = 3, H = height;
                var h = H - 2 * m;
                if (h < 4) return;
                var r = Math.max(2, Math.min(chrome.cornerRadius, h / 2));
                var fade = r * 1.05;
                var w = 2 * (fade + r) + 8;
                var g = ctx.createLinearGradient(m, 0, m + w, 0);
                var N = 24;
                for (var k = 0; k <= N; k++) {
                    var u = k / N, sm = u * u * u * (u * (u * 6 - 15) + 10), al = (strength * (1 - sm)).toFixed(4);
                    g.addColorStop(u * fade / w, "rgba(0,0,0," + al + ")");
                    g.addColorStop(1 - u * fade / w, "rgba(0,0,0," + al + ")");
                }
                ctx.strokeStyle = g;
                ctx.lineWidth = 1.6;
                ctx.beginPath();
                ctx.moveTo(m + r, m);
                ctx.lineTo(m + w - r, m);
                ctx.arc(m + w - r, m + r, r, 1.5 * Math.PI, 2 * Math.PI, false);
                ctx.lineTo(m + w, m + h - r);
                ctx.arc(m + w - r, m + h - r, r, 0, 0.5 * Math.PI, false);
                ctx.lineTo(m + r, m + h);
                ctx.arc(m + r, m + h - r, r, 0.5 * Math.PI, Math.PI, false);
                ctx.lineTo(m, m + r);
                ctx.arc(m + r, m + r, r, Math.PI, 1.5 * Math.PI, false);
                ctx.closePath();
                ctx.stroke();
            }
        }
    }

    Loader {
        anchors.fill: parent
        active: !chrome.useAnalytical && !chrome.nativeActive && !chrome.frostActive
        sourceComponent: CornerBorder {
            anchors.fill: parent
            cornerR: chrome.cornerRadius
            dark: chrome.dockDark
            tint: chrome.menuBorderColor
            amount: 0.12
            lineW: 0.35
            fade: false
        }
    }
}
