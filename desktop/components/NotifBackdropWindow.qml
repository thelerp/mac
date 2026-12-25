pragma ComponentBehavior: Bound
// Feathered blur backdrop behind NotificationCenter on WlrLayer.Top (below BarWindow's Overlay).
// Uses hyprlerp's `blur_mask` layer rule when available; otherwise falls back to a QML blur pass.
import QtQuick
import QtQuick.Effects
import UI
import Quickshell
import Quickshell.Wayland
import Lerp.Core

PanelWindow {
    id: win
    required property var host
    required property var screenInfo
    required property var panel

    component FeatherMaskShape: Item {
        anchors.fill: parent
        clip: true
        visible: false
        layer.enabled: true
        Rectangle {
            x: Math.round(30 * win.ps)
            y: -Math.round(48 * win.ps)
            width: parent.width - x + Math.round(48 * win.ps)
            height: Math.max(1, parent.height - Math.round(32 * win.ps) - y)
            radius: Math.round(28 * win.ps)
            color: "#000000"
        }
    }

    readonly property int barH: host.barHFor(screenInfo)
    readonly property real ps: host.barPopupScaleFor(screenInfo)
    readonly property real featherL: 44 * ps
    readonly property real featherB: 48 * ps
    readonly property real notifW: 388 * ps
    readonly property real notifH: (panel ? panel.notifFullH : 220) * ps
    readonly property real backdropT: panel ? panel.notifBackdropT : 0
    readonly property bool barHovered: panel ? panel.barStripHovered : false
    readonly property bool blurAllowed: GlassPolicy.blurOn && !host.gaming
    readonly property bool active: blurAllowed && backdropT > 0.002
    readonly property int boxH: Math.max(1, Math.min(win.height, Math.ceil(win.notifH + win.featherB)))
    readonly property string wallPath: {
        var p = host.wallpaperFor(screenInfo.name);
        return p !== "" ? p : WallpaperService.wallpaperPath;
    }

    readonly property bool nativeBlurMask: {
        void GlassPolicy._detectGen;
        return GlassPolicy.nativeLiquidSupported && GlassPolicy.resolveBlurMask();
    }

    screen: screenInfo
    visible: nativeBlurMask ? active : true
    anchors { right: true; top: true; bottom: true }
    implicitWidth: Math.min(screenInfo.width, Math.ceil(notifW + featherL))
    color: "transparent"

    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0

    WlrLayershell.namespace: "lerp-notif-bg"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.margins.top: win.barH
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region { }

    // Native `blur_mask` path: paint only the feathered alpha mask; compositor blurs behind it.
    Item {
        id: nativeMaskWrap
        x: Math.round((1 - win.backdropT) * 72 * win.ps); y: 0
        width: win.width
        height: win.boxH
        visible: win.nativeBlurMask && win.active
        opacity: win.backdropT * 0.78

        FeatherMaskShape {
            id: nativeMaskShape
            layer.smooth: true
            layer.textureSize: Qt.size(Math.max(1, Math.ceil(width / 4)), Math.max(1, Math.ceil(height / 4)))
        }

        MultiEffect {
            anchors.fill: parent
            source: nativeMaskShape
            blurEnabled: true
            blurMax: 48
            blur: 1.0
            autoPaddingEnabled: false
            layer.enabled: true
            layer.smooth: true
            layer.textureSize: Qt.size(Math.max(1, Math.ceil(width / 4)), Math.max(1, Math.ceil(height / 4)))
        }
    }

    // Software backdrop fallback when native blur mask is unavailable.
    Loader {
        anchors.fill: parent
        active: !win.nativeBlurMask
        sourceComponent: Item {
            anchors.fill: parent

            Item {
                id: liveScene
                x: 0; y: 0
                width: win.screenInfo.width
                height: win.screenInfo.height
                opacity: 0
                enabled: false

                readonly property real regionLeft: Math.max(0, win.screenInfo.width - win.width)
                readonly property real regionTop: win.barH
                readonly property real regionBottom: win.barH + win.boxH

                Rectangle {
                    z: -3
                    anchors.fill: parent
                    color: "#000000"
                }

                Image {
                    z: -2
                    anchors.fill: parent
                    visible: status === Image.Ready
                    source: Paths.fileUrl(win.wallPath)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    sourceSize.width: Math.min(liveScene.width, 960)
                    smooth: true
                }

                LiveWall {
                    z: -2
                    anchors.fill: parent
                    video: win.host.glassVideo
                    live: win.active
                    paused: !win.active || win.host.gaming
                }

                property var deskLayout: {
                    var d = win.host.hub ? win.host.hub.desktop : null;
                    if (!d || !d.enabled || Quickshell.screens.length === 0) return ({});
                    var _items = d.items.length, _places = d.places;
                    return d.computeLayout(win.screenInfo.name, liveScene.width, liveScene.height);
                }
                Repeater {
                    model: (win.host.hub && win.host.hub.desktop && win.host.hub.desktop.enabled) ? win.host.hub.desktop.items : null
                    delegate: DesktopIcon {
                        required property var modelData
                        readonly property var place: liveScene.deskLayout[modelData.name] || null
                        visible: place !== null
                        z: -1
                        x: place ? place.x : 0
                        y: place ? place.y : 0
                        width: win.host.hub.desktop.cellW; height: win.host.hub.desktop.cellH
                        item: modelData
                        fam: win.host.fontFamily
                        iconSize: win.host.hub.desktop.iconSize
                        source: win.host.hub.desktop.iconSourceFor(modelData)
                    }
                }

                ListModel { id: wm }
                Repeater {
                    model: wm
                    delegate: Item {
                        id: gw
                        required property string addr
                        required property real wx
                        required property real wy
                        required property real ww
                        required property real wh
                        required property real wz
                        required property bool gone
                        x: wx; y: wy; width: ww; height: wh; z: wz
                        visible: !gone

                        readonly property bool closing: !!win.host.hub && win.host.hub.closingWins[String(addr).replace(/^0x/, "")] === true
                        readonly property bool onNotif: wx + ww > liveScene.regionLeft && wx < win.screenInfo.width
                                                        && wy + wh > liveScene.regionTop && wy < liveScene.regionBottom
                        readonly property var tl: {
                            if (!win.host.hub || gone || closing || !onNotif || !(win.active || win.barHovered)) return null;
                            var t = win.host.hub.tlTick;
                            return win.host.hub.tlFor(addr);
                        }

                        GlassCapture {
                            id: sv
                            anchors.fill: parent
                            placeholder: win.host.effDark ? "#1e1e20" : "#f2f2f7"
                            glassOn: win.active || win.barHovered
                            want: gw.tl
                            wantLive: win.active && !gw.gone && !gw.closing && gw.onNotif && !win.host.captureHeld
                            onHeldChanged: {
                                if (held !== null && !wantLive && !win.host.captureHeld) warmSnap.restart();
                            }
                            Timer {
                                id: warmSnap
                                interval: 40
                                onTriggered: if (!sv.wantLive && sv.held !== null) sv.snap()
                            }
                            Connections {
                                target: win
                                function onActiveChanged() { if (win.active && gw.onNotif) sv.heal(); }
                            }
                            Timer {
                                interval: 1500; repeat: true
                                running: sv.wantLive && win.active && gw.onNotif
                                onTriggered: sv.nudge()
                            }
                        }
                    }
                }

                function sync() {
                    var mon = null, i;
                    for (i = 0; i < win.host.monData.length; i++)
                        if (win.host.monData[i].name === win.screenInfo.name) mon = win.host.monData[i];
                    if (!mon) return;
                    var ws = [mon.activeWorkspace ? mon.activeWorkspace.id : -999];
                    if (mon.specialWorkspace && mon.specialWorkspace.id !== 0) ws.push(mon.specialWorkspace.id);
                    var want = {};
                    var cs = win.host.glassClients;
                    for (var c = 0; c < cs.length; c++) {
                        var cl = cs[c];
                        if (!cl.mapped || cl.hidden || cl.monitor !== mon.id || ws.indexOf(cl.workspace.id) < 0) continue;
                        var x = cl.at[0] - mon.x, y = cl.at[1] - mon.y, w = cl.size[0], h = cl.size[1];
                        if (x + w <= 0 || x >= liveScene.width || y + h <= 0 || y >= liveScene.height) continue;
                        var z = cl.floating ? 100 - Math.min(cl.focusHistoryID, 90) : 0;
                        want[cl.address] = { addr: cl.address, wx: x, wy: y, ww: w, wh: h, wz: z, gone: false };
                    }
                    for (var j = wm.count - 1; j >= 0; j--) {
                        var a = wm.get(j).addr;
                        if (want[a] === undefined) {
                            if (!wm.get(j).gone) { wm.setProperty(j, "gone", true); sweep.restart(); }
                        } else {
                            wm.set(j, want[a]);
                            delete want[a];
                        }
                    }
                    for (var k in want) wm.append(want[k]);
                }

                Timer {
                    id: sweep
                    interval: 600
                    onTriggered: { for (var q = wm.count - 1; q >= 0; q--) if (wm.get(q).gone) wm.remove(q); }
                }
                Connections {
                    target: win.host
                    function onGlassClientsChanged() { liveScene.sync(); }
                    function onMonDataChanged() { liveScene.sync(); }
                }
                Connections {
                    target: win
                    function onActiveChanged() { if (win.active) liveScene.sync(); }
                    function onBarHoveredChanged() { if (win.barHovered) liveScene.sync(); }
                }
                Component.onCompleted: sync()
            }

            Item {
                id: blurWrap
                x: Math.round((1 - win.backdropT) * 72 * win.ps); y: 0
                width: win.width
                height: win.boxH
                visible: win.active
                opacity: win.backdropT * 0.80

                ShaderEffectSource {
                    id: cropSrc
                    sourceItem: liveScene
                    sourceRect: Qt.rect(
                        Math.max(0, win.screenInfo.width - blurWrap.width),
                        win.barH,
                        blurWrap.width,
                        blurWrap.height
                    )
                    width: blurWrap.width
                    height: blurWrap.height
                    mipmap: true
                    hideSource: false
                    live: blurWrap.visible
                    visible: false
                }

                FeatherMaskShape { id: maskShape }

                MultiEffect {
                    id: featherMask
                    anchors.fill: parent
                    source: maskShape
                    blurEnabled: true
                    blurMax: 48
                    blur: 1.0
                    autoPaddingEnabled: false
                    visible: false
                    layer.enabled: true
                    layer.smooth: true
                }

                MultiEffect {
                    id: blurFx
                    anchors.fill: parent
                    source: cropSrc
                    blurEnabled: true
                    blurMax: 24
                    blur: 0.18
                    saturation: 0.06
                    brightness: win.host.effDark ? -0.01 : 0.01
                    autoPaddingEnabled: false
                    maskEnabled: true
                    maskSource: featherMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }
            }
        }
    }
}
