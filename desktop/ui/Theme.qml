pragma Singleton
// Writable design tokens fed by the shell from Settings so ui/ stays decoupled from the store.
import QtQuick
import "Fonts.js" as Fonts

QtObject {
    id: root

    property bool dark: true
    property color accent: "#FF402C"
    property bool reduceMotion: false
    property bool reduceTransparency: false
    property bool highContrast: false
    property string fontFamily: "Inter"
    property string iconStyle: "default"    // "default" | "dark" | "clear" | "tinted"
    property url iconTintShaderUrl: ""
    readonly property var accentPalette: [
        { key: "blue",     name: "Blue",     c: "#0a84ff" },
        { key: "purple",   name: "Purple",   c: "#bf5af2" },
        { key: "pink",     name: "Pink",     c: "#ff375f" },
        { key: "red",      name: "Red",      c: "#ff453a" },
        { key: "orange",   name: "Orange",   c: "#ff9f0a" },
        { key: "yellow",   name: "Yellow",   c: "#ffd60a" },
        { key: "green",    name: "Green",    c: "#30d158" },
        { key: "graphite", name: "Graphite", c: "#8e8e93" }
    ]
    readonly property var autoHighlight: ({ start: "#8796f4", end: "#f28b88" })

    function readableOn(cVal: var): string {
        var c = Qt.color(cVal);
        var l = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
        return l > 0.55 ? "#000000" : "#ffffff";
    }

    property bool glassEnabled: false
    property string glassStyle: "liquid"      // "liquid" | "frost"
    property bool glassBlur: true
    property real glassBlurPx: 7
    property real glassBlurAmount: 0.11       // normalised 0..1 for MultiEffect kernels
    property url glassShaderUrl: ""
    property real glassLiquid: 1.0
    property real glassDepth: 36
    property real glassDispersion: 0.09
    property real glassRim: 0.45
    property real glassSplay: 0.55
    property real glassGrain: 0.03
    property real glassTint: 0.42
    property bool glassCompositorRim: false
    property color glassBorder: "#8A9AB5"

    property var space: ({ xs: 4, sm: 8, md: 12, lg: 16, xl: 24, xxl: 32 })
    property var radius: ({ sm: 8, md: 12, lg: 18, xl: 22, pill: 999 })
    property var motion: ({ fast: 120, base: 180, slow: 280, easeOut: "OutCubic", easeInOut: "InOutCubic" })
    property var type: ({ caption: 10, small: 11, footnote: 12, body: 13, nav: 14, title: 15, large: 18 })
    property var size: ({ small: 22, regular: 28, large: 32, tag: 18, iconSmall: 24 })
    // Control layout metrics (1 pt = 1 px): row/button heights, insets, and corner radii.
    property var control: ({ row: 40, inset: 10, radius: 10, iconRadius: 7, navHeight: 34, navRadius: 9, cardRadius: 12, buttonRadius: 6, buttonHeight: 24, navRowHeight: 49, popupCircle: 20, helpButton: 24 })

    readonly property var tones: ({
        accent: accent,
        success: colors.ok,
        warning: colors.warn,
        danger: colors.danger,
        neutral: colors.text2,
        text: colors.text
    })
    function tone(name: string): color {
        var t = tones[name];
        return t !== undefined ? t : accent;
    }

    readonly property var tileDark: ({ top: "#1c1c1c", bottom: "#101010", ink: "#d6d6d6" })
    readonly property var glyph: ({ c1: "#4FA8FF", c2: "#0A6CFF" })

    property string trafficLights: "liquid"   // "liquid" | "flat"

    // Matches the compositor decoration:lerp_titlebars button defaults.
    readonly property var windowButtons: ({
        close: "#FF4D61", minimize: "#FFC72E", zoom: "#2AD845",
        inactive: highContrast
            ? (dark ? Qt.rgba(1, 1, 1, 0.62) : Qt.rgba(0, 0, 0, 0.52))
            : (dark ? Qt.rgba(1, 1, 1, 0.24) : Qt.rgba(0, 0, 0, 0.16))
    })

    readonly property var tile: ({
        light: {
            bgTop: "#d7d4cb", bgMid: "#4398e6", bgBot: "#1c5bbf",
            streak: Qt.rgba(0.68, 0.90, 1.0, 0.52), streak2: Qt.rgba(0.11, 0.34, 0.78, 0.55),
            menuBg: Qt.rgba(0.84, 0.91, 0.98, 0.78), menuBorder: Qt.rgba(1, 1, 1, 0.65),
            menuPill: "#54768c",
            window: "#f5f6f8", windowEdge: Qt.rgba(1, 1, 1, 0.85)
        },
        dark: {
            bgTop: "#362f8c", bgMid: "#223b9e", bgBot: "#0c1438",
            streak: Qt.rgba(0.45, 0.56, 1.0, 0.38), streak2: Qt.rgba(0.05, 0.08, 0.24, 0.62),
            menuBg: Qt.rgba(0.09, 0.12, 0.34, 0.78), menuBorder: Qt.rgba(0.55, 0.65, 1.0, 0.24),
            menuPill: "#4a667c",
            window: "#0e1218", windowEdge: Qt.rgba(1, 1, 1, 0.14)
        }
    })

    readonly property var device: ({
        bezel: "#0c0c0c",
        screenTop: "#56a6e6",
        screenBottom: "#2a78c6",
        baseTop: "#d9d9de",
        baseBottom: "#8e8e93",
        stand: "#b8b8bd",
        standBase: "#9a9aa0"
    })

    readonly property var glassPreview: ({
        skyTop: "#6db5ea",
        skyBot: "#d2eafc",
        inkLight: "#161618",
        inkDark: "#f2f2f5"
    })

    readonly property var colors: highContrast ? (dark ? {
        bg: "#000000", surface: "#000000", surfaceHigh: "#121212",
        text: "#ffffff",
        onAccent: root.readableOn(root.accent), danger: "#ff6961", warn: "#ffd60a", ok: "#30d158",
        knob: "#ffffff", selectedText: root.readableOn(root.accent),
        card: "#0a0a0a", cardBorder: Qt.rgba(1, 1, 1, 0.65),
        text2: Qt.rgba(1, 1, 1, 0.90), text3: Qt.rgba(1, 1, 1, 0.72),
        sep: Qt.rgba(1, 1, 1, 0.55),
        button: Qt.rgba(1, 1, 1, 0.22), buttonPressed: Qt.rgba(1, 1, 1, 0.40),
        buttonBorder: Qt.rgba(1, 1, 1, 0.80),
        track: Qt.rgba(1, 1, 1, 0.60), ctrl: Qt.rgba(1, 1, 1, 0.18),
        ctrlSel: "#5c5c61", switchOff: Qt.rgba(1, 1, 1, 0.35),
        hover: Qt.rgba(1, 1, 1, 0.12), field: Qt.rgba(1, 1, 1, 0.14),
        popupCircle: Qt.rgba(1, 1, 1, 0.22),
        search: Qt.rgba(1, 1, 1, 0.20), toolbarButton: Qt.rgba(1, 1, 1, 0.18),
        sheet: "#0a0a0a"
    } : {
        bg: "#ffffff", surface: "#ffffff", surfaceHigh: "#f2f2f2",
        text: "#000000",
        onAccent: root.readableOn(root.accent), danger: "#c00000", warn: "#8a5200", ok: "#006400",
        knob: "#ffffff", selectedText: root.readableOn(root.accent),
        card: "#ffffff", cardBorder: Qt.rgba(0, 0, 0, 0.75),
        text2: Qt.rgba(0, 0, 0, 0.90), text3: Qt.rgba(0, 0, 0, 0.72),
        sep: Qt.rgba(0, 0, 0, 0.55),
        button: "#ffffff", buttonPressed: "#d0d0d0",
        buttonBorder: Qt.rgba(0, 0, 0, 0.80),
        track: Qt.rgba(0, 0, 0, 0.45), ctrl: Qt.rgba(0, 0, 0, 0.10),
        ctrlSel: "#b3b3b3", switchOff: Qt.rgba(0, 0, 0, 0.35),
        hover: Qt.rgba(0, 0, 0, 0.10), field: Qt.rgba(0, 0, 0, 0.08),
        popupCircle: Qt.rgba(0, 0, 0, 0.16),
        search: Qt.rgba(0, 0, 0, 0.12), toolbarButton: Qt.rgba(0, 0, 0, 0.12),
        sheet: "#ffffff"
    }) : dark ? {
        bg: "#1b1b1b", surface: "#212121", surfaceHigh: "#262626",
        text: "#e5e1e7",
        onAccent: "#0b1020", danger: "#ff5f57", warn: "#febc2e", ok: "#28c840",
        knob: "#ffffff", selectedText: "#ffffff",
        card: "#212121", cardBorder: "transparent",
        text2: Qt.rgba(1, 1, 1, 0.56), text3: Qt.rgba(1, 1, 1, 0.32),
        sep: "#2a2a2a",
        button: Qt.rgba(1, 1, 1, 0.07), buttonPressed: Qt.rgba(1, 1, 1, 0.16),
        buttonBorder: Qt.rgba(1, 1, 1, 0.04),
        track: Qt.rgba(1, 1, 1, 0.08), ctrl: Qt.rgba(1, 1, 1, 0.10),
        ctrlSel: "#636366", switchOff: Qt.rgba(1, 1, 1, 0.08),
        hover: Qt.rgba(1, 1, 1, 0.06), field: Qt.rgba(1, 1, 1, 0.09),
        popupCircle: Qt.rgba(1, 1, 1, 0.06),
        search: Qt.rgba(1, 1, 1, 0.13), toolbarButton: Qt.rgba(1, 1, 1, 0.04),
        sheet: "#1c1c1c"
    } : {
        bg: "#ffffff", surface: "#ffffff", surfaceHigh: "#f8f8f8",
        text: "#1b1b1f",
        onAccent: "#ffffff", danger: "#ff5f57", warn: "#febc2e", ok: "#28c840",
        knob: "#ffffff", selectedText: "#ffffff",
        card: "#f5f5f5", cardBorder: "transparent",
        text2: Qt.rgba(0, 0, 0, 0.52), text3: Qt.rgba(0, 0, 0, 0.30),
        sep: "#e6e6e6",
        button: Qt.rgba(0, 0, 0, 0.05), buttonPressed: Qt.rgba(0, 0, 0, 0.12),
        buttonBorder: Qt.rgba(0, 0, 0, 0.06),
        track: Qt.rgba(0, 0, 0, 0.09), ctrl: "#f8f8f8",
        ctrlSel: "#ffffff", switchOff: Qt.rgba(0, 0, 0, 0.09),
        hover: Qt.rgba(0, 0, 0, 0.04), field: "#f8f8f8",
        popupCircle: Qt.rgba(0, 0, 0, 0.05),
        search: Qt.rgba(0, 0, 0, 0.06), toolbarButton: Qt.rgba(0, 0, 0, 0.03),
        sheet: "#ececec"
    }

    readonly property int fast: reduceMotion ? 0 : (motion && motion.fast !== undefined ? motion.fast : 120)
    readonly property int base: reduceMotion ? 0 : (motion && motion.base !== undefined ? motion.base : 180)
    readonly property int slow: reduceMotion ? 0 : (motion && motion.slow !== undefined ? motion.slow : 280)
    readonly property string easeOut: motion && motion.easeOut ? motion.easeOut : "OutCubic"
    readonly property string easeInOut: motion && motion.easeInOut ? motion.easeInOut : "InOutCubic"
    function fontForWeight(weight: var, family: var): string {
        return Fonts.forWeight(weight, family || fontFamily);
    }
}
