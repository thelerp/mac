import QtQuick

// Per-display Dock metrics: a screen overlay overrides the global Dock values;
// missing/undefined overlay keys fall back to the host. DockWindow keeps only
// the surface and geometry consumers.
QtObject {
    id: m
    required property var host
    // Settings.forScreen("dock", <screen>) result; may be an empty object.
    property var screenCfg: ({})

    readonly property var sd: screenCfg || ({})
    function pick(key, fallback) {
        return m.sd[key] !== undefined ? m.sd[key] : fallback;
    }

    readonly property int iconSize: m.pick("iconSize", host.iconSize)
    readonly property real magnification: m.pick("magnification", host.magnification)
    readonly property bool magnificationEnabled: m.pick("magnificationEnabled", host.magnificationEnabled)
    readonly property int spacing: m.pick("spacing", host.spacing)
    readonly property int margin: m.pick("margin", host.margin)
    readonly property int cornerRadius: m.pick("cornerRadius", host.cornerRadius)
    readonly property string hideMode: m.pick("hideMode", host.hideMode)
    readonly property int hideDelay: m.pick("hideDelay", host.hideDelay)
    readonly property bool showLabels: m.pick("showLabels", host.showLabels)
    readonly property bool showIndicators: m.pick("showIndicators", host.showIndicators)
    readonly property bool windowCapture: m.pick("windowCapture", host.windowCapture)
    readonly property bool bounceOnLaunch: m.pick("bounceOnLaunch", host.bounceOnLaunch)
    readonly property bool iconTint: m.pick("iconTint", host.iconTint)
    readonly property string iconTintColor: m.pick("iconTintColor", host.iconTintColor)
    readonly property real iconTintStrength: m.pick("iconTintStrength", host.iconTintStrength)

    readonly property real effMag: m.magnificationEnabled ? m.magnification : 1
    readonly property int bgHeight: m.iconSize + host.topPad + host.bottomPad
    readonly property real magRadius: (m.iconSize + m.spacing) * 2.6
    // Round up to a multiple of 4 so the layer surface maps onto exact physical pixels at 1.25x/1.5x/1.75x/2x scales.
    readonly property int windowHeight: Math.ceil((m.margin + m.bgHeight + m.iconSize * (m.effMag - 1) + 72 + (host.menuRoom || 0)) / 4) * 4
}
