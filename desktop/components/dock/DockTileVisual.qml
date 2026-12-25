import QtQuick
import QtQuick.Effects
import UI

Item {
    id: vis
    anchors.fill: parent

    required property var host
    required property var mon
    property real monScale: (mon && mon.devicePixelRatio > 0) ? mon.devicePixelRatio : 1.0
    required property var cellData
    required property bool isSep
    required property bool pressed
    required property bool windowVisible
    required property bool tucked
    required property int iconSize
    required property real effMag
    required property real magnification
    required property real scaleFactor
    required property real appear
    required property real strength
    required property bool showIndicators
    required property bool windowCapture
    required property bool bounceOnLaunch
    required property bool iconTint
    required property string iconTintColor
    required property real iconTintStrength
    required property real surfaceX
    required property real surfaceY

    readonly property Item iconImg: img
    readonly property real iconHeight: img.height
    readonly property real lift: img.lift

    // App cells always show their plain icon; only window cells show a live preview
    // (with the app's icon as a badge), grouped next to the Trash.
    readonly property var thumbWin: (!isSep && cellData.kind === "win") ? cellData.tl : null
    // The capture only restarts when the window itself changes — refreshed Dock data hands the cell
    // the same window again, and re-binding it used to blank the live preview for ~2 s.
    property var heldTl: null
    readonly property string winAddr: { if (!thumbWin) return ""; var h = host.hyprFor(thumbWin); return h ? String(h.address).replace(/^0x/, "") : ""; }
    readonly property bool closingWin: winAddr !== "" && host.hub && host.hub.closingWins[winAddr] === true
    onThumbWinChanged: if (thumbWin !== heldTl) heldTl = thumbWin
    readonly property bool useThumb: thumbWin !== null
    readonly property bool thumbReady: useThumb && thumbLoader.item !== null && thumbLoader.item.thumbReady

    Component.onCompleted: heldTl = thumbWin

    Rectangle {
        visible: vis.isSep
        width: 1
        height: vis.iconSize * 0.85
        anchors.centerIn: parent
        color: vis.host.dockDark ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(0, 0, 0, 0.22)
    }

    readonly property bool isAppTile: !vis.isSep && !!vis.cellData && vis.cellData.kind === "app" && vis.cellData.special !== "trash"
    readonly property bool useTintShader: vis.isAppTile && !vis.iconTint && Theme.iconStyle === "tinted" && String(Theme.iconTintShaderUrl) !== ""
    readonly property bool useBadgeTintShader: !vis.isSep && !!vis.cellData && vis.cellData.kind === "win" && !vis.iconTint

    TintedIconImage {
        id: img
        // Drawn directly unless the explicit tint/press MultiEffect is active.
        visible: !vis.isSep && !vis.thumbReady && !(vis.iconTint || (vis.pressed && !vis.useTintShader))
        property real lift: 0
        readonly property real mscale: vis.monScale
        // Rasterize at the magnified physical size so hover magnification stays sharp.
        readonly property int restPhysPx: Math.max(2, Math.round(vis.iconSize * 0.99 * mscale / 2) * 2)
        readonly property real restLogicalPx: restPhysPx / mscale
        readonly property real maxMag: Math.max(1, vis.effMag)
        readonly property int magLogicalPx: Math.ceil(vis.iconSize * maxMag)
        readonly property int magPhysPx: Math.max(restPhysPx, Math.round(restPhysPx * maxMag / 2) * 2)
        readonly property bool atRest: vis.strength <= 0.01 && Math.abs(vis.appear - 1) <= 0.001 && lift <= 0.01
        width: atRest ? restLogicalPx : Math.max(1, restLogicalPx * vis.scaleFactor * vis.appear)
        height: width
        // Snap surface-relative (x, y) to exact physical pixel boundaries at rest to avoid 0.5 px bilinear smear on fractional scales.
        x: atRest
           ? Math.round((vis.surfaceX + (vis.width - width) / 2) * mscale) / mscale - vis.surfaceX
           : (vis.width - width) / 2
        y: atRest
           ? Math.round((vis.surfaceY + vis.height - height) * mscale) / mscale - vis.surfaceY
           : (vis.height - height - lift)
        source: vis.isSep ? "" : vis.host.cellIconSrc(vis.cellData, magLogicalPx)
        // image://icon/ multiplies sourceSize by integer Screen.devicePixelRatio; divide it back out so the texture matches magPhysPx 1:1.
        readonly property real providerScale: String(source).indexOf("image://icon/") === 0
                                              ? Math.max(1, Math.round(vis.mon && vis.mon.devicePixelRatio ? vis.mon.devicePixelRatio : 1))
                                              : 1
        readonly property int texPx: Math.max(1, Math.round(magPhysPx / providerScale))
        sourceSize: Qt.size(texPx, texPx)
        fixedTextureSize: Qt.size(texPx, texPx)
        mipmap: magPhysPx > restPhysPx * 1.85
        tintEnabled: vis.isAppTile && !vis.iconTint
        tintPressed: vis.pressed ? 1.0 : 0.0
    }

    Loader {
        anchors.fill: img
        active: !vis.isSep && !vis.thumbReady && (vis.iconTint || (vis.pressed && !vis.useTintShader))
        sourceComponent: Component {
            MultiEffect {
                anchors.fill: parent
                source: img
                shadowEnabled: false
                saturation: vis.iconTint ? -0.75 * vis.iconTintStrength : 0.0
                colorization: vis.iconTint ? 1.0 * vis.iconTintStrength : 0.0
                brightness: (vis.pressed ? -0.3 : 0.0) + (vis.iconTint ? 0.14 * vis.iconTintStrength : 0.0)
                contrast: vis.iconTint ? 0.04 * vis.iconTintStrength : 0.0
                colorizationColor: vis.iconTintColor
            }
        }
    }

    Loader {
        id: thumbLoader
        anchors.fill: img
        active: vis.useThumb
        sourceComponent: Component {
            Item {
                id: th
                anchors.fill: parent
                readonly property bool thumbReady: sv.hasContent === undefined || sv.hasContent === true
                // Keep 1% opacity while loading so the renderer does not pause capture.
                opacity: thumbReady ? 1 : 0.01

                Rectangle {
                    x: sv.x
                    y: sv.y + 3
                    width: sv.width
                    height: sv.height
                    radius: 5
                    color: Qt.rgba(0, 0, 0, 0.32)
                }
                SafeCapture {
                    id: sv
                    anchors.centerIn: parent
                    want: (vis.host.hub && (!vis.host.hub.windowCapture || !vis.windowCapture))
                          ? null : ((!vis.tucked && vis.windowVisible) ? vis.heldTl : null)
                    graceMs: 400
                    wantLive: false
                    targetFps: 10
                    readonly property real ar: (implicitWidth > 0 && implicitHeight > 0)
                                               ? implicitWidth / implicitHeight : 4 / 3
                    width: vis.useThumb ? Math.min(th.width, th.height * ar) : 0
                    height: vis.useThumb ? width / ar : 0
                }
                Rectangle {
                    anchors.fill: sv
                    radius: 3
                    color: vis.pressed ? Qt.rgba(0, 0, 0, 0.3) : "transparent"
                    border.width: 1
                    border.color: vis.host.dockDark ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(0, 0, 0, 0.28)
                }
            }
        }
    }

    Loader {
        active: vis.thumbReady
        width: vis.thumbReady ? img.width * 0.46 : 0
        height: width
        x: vis.thumbReady ? (img.x + img.width - width + 3) : 0
        y: vis.thumbReady ? (img.y + img.height - height + 3) : 0
        sourceComponent: Component {
            TintedIconImage {
                anchors.fill: parent
                source: img.source
                sourceSize: Qt.size(Math.ceil(vis.iconSize * vis.magnification * 0.6),
                                    Math.ceil(vis.iconSize * vis.magnification * 0.6))
                mipmap: true
                tintEnabled: vis.useBadgeTintShader
            }
        }
    }

    Rectangle {
        visible: !vis.isSep && !!vis.cellData.running && vis.showIndicators
        width: 4; height: 4; radius: 2
        color: vis.host.dockDark ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(0, 0, 0, 0.6)
        anchors.horizontalCenter: parent.horizontalCenter
        y: vis.height + 3
    }

    readonly property bool wantBounce: !vis.isSep && vis.bounceOnLaunch && vis.host.launching[vis.cellData.key] !== undefined
    property bool bounceShown: false
    function bounceStep() {
        if (vis.tucked) return;
        if (vis.wantBounce) { vis.bounceShown = true; if (!bounceAnim.running && !settleAnim.running) bounceAnim.start(); }
        else if (vis.bounceShown && !bounceAnim.running && !settleAnim.running) { vis.bounceShown = false; settleAnim.start(); }
    }
    onWantBounceChanged: bounceStep()
    onTuckedChanged: {
        if (tucked) {
            bounceAnim.stop(); settleAnim.stop(); img.lift = 0; bounceShown = false;
        } else bounceStep();
    }

    SequentialAnimation {
        id: bounceAnim
        NumberAnimation { target: img; property: "lift"; to: vis.iconSize * 0.42
                          duration: 280; easing.type: Easing.OutCubic }
        NumberAnimation { target: img; property: "lift"; to: 0
                          duration: 280; easing.type: Easing.InCubic }
        onFinished: vis.bounceStep()
    }
    SequentialAnimation {
        id: settleAnim
        NumberAnimation { target: img; property: "lift"; to: vis.iconSize * 0.16
                          duration: 170; easing.type: Easing.OutQuad }
        NumberAnimation { target: img; property: "lift"; to: 0
                          duration: 170; easing.type: Easing.InQuad }
        NumberAnimation { target: img; property: "lift"; to: vis.iconSize * 0.06
                          duration: 120; easing.type: Easing.OutQuad }
        NumberAnimation { target: img; property: "lift"; to: 0
                          duration: 120; easing.type: Easing.InQuad }
        onFinished: vis.bounceStep()
    }
}
