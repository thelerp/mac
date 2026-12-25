pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import UI
import Lerp.Core

Scope {
    id: p

    required property var host
    property string screenName: ""

    readonly property bool hc: host.highContrast === true
    readonly property bool textDark: host && host.barTextDarkFor ? host.barTextDarkFor(screenName) : host.barTextDark

    component BasePalette: QtObject {
        required property bool dark
        property string fam: p.host.fontFamily
        property real fgT: dark ? 1 : 0
        property real surfT: dark ? 1 : 0
        property real hoverT: surfT
        property color darkCardBorder: Qt.rgba(1, 1, 1, 0.12)

        readonly property color accent: p.host.accent
        function lerp(l, d, t) {
            return Qt.rgba(l.r + (d.r - l.r) * t, l.g + (d.g - l.g) * t, l.b + (d.b - l.b) * t, l.a + (d.a - l.a) * t);
        }

        readonly property color fg: p.hc ? (dark ? Qt.rgba(1, 1, 1, 1) : Qt.rgba(0, 0, 0, 1)) : lerp(Qt.color("#1D1D1F"), Qt.color("#FFFFFF"), fgT)
        readonly property color fg2: p.hc ? (dark ? Qt.rgba(1, 1, 1, 0.92) : Qt.rgba(0, 0, 0, 0.92)) : lerp(Qt.rgba(0, 0, 0, 0.55), Qt.rgba(1, 1, 1, 0.62), fgT)
        readonly property color fg3: p.hc ? (dark ? Qt.rgba(1, 1, 1, 0.72) : Qt.rgba(0, 0, 0, 0.72)) : lerp(Qt.rgba(0, 0, 0, 0.32), Qt.rgba(1, 1, 1, 0.34), fgT)
        readonly property color tile: p.hc ? (dark ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.10)) : lerp(Qt.rgba(1, 1, 1, 0.42), Qt.rgba(1, 1, 1, 0.10), surfT)
        readonly property color tileBorder: p.hc ? (dark ? Qt.rgba(1, 1, 1, 0.65) : Qt.rgba(0, 0, 0, 0.75)) : lerp(Qt.rgba(1, 1, 1, 0.70), Qt.rgba(1, 1, 1, 0.16), surfT)
        readonly property color btnOff: p.hc ? (dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.16)) : lerp(Qt.rgba(0, 0, 0, 0.10), Qt.rgba(1, 1, 1, 0.20), surfT)
        readonly property color btnHover: p.hc ? (dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.16)) : lerp(Qt.rgba(0, 0, 0, 0.16), Qt.rgba(1, 1, 1, 0.30), surfT)
        readonly property color hover: p.hc ? (dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.16)) : lerp(Qt.rgba(0, 0, 0, 0.09), Qt.rgba(1, 1, 1, 0.14), hoverT)
        readonly property color sep: p.hc ? (dark ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(0, 0, 0, 0.55)) : lerp(Qt.rgba(0, 0, 0, 0.12), Qt.rgba(1, 1, 1, 0.12), surfT)
        readonly property color track: p.hc ? (dark ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(0, 0, 0, 0.55)) : lerp(Qt.rgba(0, 0, 0, 0.12), Qt.rgba(1, 1, 1, 0.20), surfT)
        readonly property color content: p.hc ? (dark ? "#000000" : "#ffffff") : (dark ? "#1b1b1b" : "#F5F5F7")
        readonly property color card: p.hc ? (dark ? "#000000" : "#ffffff") : (dark ? "#212121" : "#FFFFFF")
        readonly property color cardBorder: p.hc ? (dark ? Qt.rgba(1, 1, 1, 0.65) : Qt.rgba(0, 0, 0, 0.75)) : lerp(Qt.rgba(0, 0, 0, 0.08), darkCardBorder, surfT)
        readonly property color switchOff: p.hc ? (dark ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(0, 0, 0, 0.55)) : lerp(Qt.rgba(0, 0, 0, 0.16), Qt.rgba(1, 1, 1, 0.22), surfT)
    }

    readonly property QtObject bar: BasePalette {
        dark: !p.textDark
        property real btk: dark ? 1 : 0
        Behavior on btk { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
        fgT: btk
        hoverT: btk
        darkCardBorder: "transparent"
        readonly property color workspaceTrack: dark ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.12)
        readonly property color workspaceInactive: dark ? Qt.rgba(1, 1, 1, 0.58) : Qt.rgba(0, 0, 0, 0.45)
        readonly property color workspaceActive: fg
    }

    readonly property QtObject panel: BasePalette {
        dark: p.host.panelDarkMode
        fgT: p.host.ptk
        darkCardBorder: "transparent"
    }

    readonly property QtObject pop: BasePalette {
        dark: p.host.effDark
        fgT: p.host.ptk
        surfT: p.host.dk
    }

    readonly property QtObject cc: BasePalette {
        dark: GlassPolicy.nativeLiquid ? true : p.host.effDark
        fam: p.host.boldFontFamily
        fgT: GlassPolicy.nativeLiquid ? 1 : p.host.ptk
        surfT: GlassPolicy.nativeLiquid ? 1 : p.host.dk
        darkCardBorder: Qt.rgba(0.165, 0.165, 0.165, 1)
    }
}
