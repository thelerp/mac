pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import UI
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Lerp.Core

PanelWindow {
    id: tearWin
    required property var host
    required property ShellScreen mon
    required property real dockWinHeight
    required property int iconSize
    required property real activeTop

    property bool tearing: false
    property var tearItem: null
    property string tearSrc: ""
    property real tearX: 0
    property real tearY: 0
    property real tearHomeX: 0
    property real tearHomeY: 0
    property real tearW: 900
    property real tearH: 600
    property string tearAddr: ""
    property bool following: false
    property bool oldVisible: false

    signal tearEnded()

    screen: tearWin.mon
    visible: tearing || tearLaunch.running || tearHome.running || ghostFade.running || oldOut.running
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "lerp-dock-drag"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    NumberAnimation {
        id: ghostFade
        target: tearGhost
        property: "opacity"
        to: 0
        duration: Theme.base
        easing.type: Easing.OutCubic
        onFinished: { if (!tearWin.tearing) tearWin.tearItem = null; }
    }

    SequentialAnimation {
        id: tearLaunch
        property var item: null
        ParallelAnimation {
            NumberAnimation { target: tearGhost; property: "zoom"; to: tearGhost.isWin ? 2.0 : 2.6; duration: 460; easing.type: Easing.OutQuint }
            NumberAnimation { target: tearGhost; property: "opacity"; to: 0; duration: 460; easing.type: Easing.OutCubic }
            NumberAnimation { target: tearGhost; property: "wob"; to: 0; duration: 200 }
        }
        ScriptAction { script: { if (tearLaunch.item) tearWin.host.activate(tearLaunch.item, false, tearWin.mon.name); tearWin.tearItem = null; } }
    }

    ParallelAnimation {
        id: tearHome
        NumberAnimation { target: tearWin; property: "tearX"; to: tearWin.tearHomeX; duration: 420; easing.type: Easing.OutQuint }
        NumberAnimation { target: tearWin; property: "tearY"; to: tearWin.tearHomeY; duration: 420; easing.type: Easing.OutQuint }
        NumberAnimation { target: tearGhost; property: "wob"; to: 0; duration: 200 }
        onFinished: { tearWin.tearItem = null; tearWin.tearAddr = ""; oldSv.captureSource = null; }
    }

    onTearXChanged: if (following) Qt.callLater(moveReal)
    onTearYChanged: {
        if (following) Qt.callLater(moveReal);
        else if (tearing && tearAddr && tearGhost.liftRaw >= 1) handoff();
    }

    function wsel(): string {
        var addr = String(tearAddr || "");
        if (AppHelpers.hasControlChars(addr)) return 'window = "address:"';
        return 'window = "address:' + AppHelpers.luaEscape(addr) + '"';
    }

    function realPos(): point {
        return Qt.point(
            Math.round(tearWin.mon.x + tearX - tearW / 2),
            Math.round(tearWin.mon.y + tearGhost.offY + tearY - tearH * 0.035)
        );
    }

    function moveReal(): void {
        if (!following || !tearAddr) return;
        var p = realPos();
        Hyprland.dispatch('hl.dsp.window.move({ x = ' + p.x + ', y = ' + p.y + ', "exact", ' + wsel() + ' })');
    }

    function handoff(): void {
        if (following || !tearAddr) return;
        following = true;
        var monObj = Hyprland.monitorFor(tearWin.mon);
        var ws = (monObj && monObj.activeWorkspace) ? String(monObj.activeWorkspace.name) : "";
        var p = realPos(), sel = wsel();
        if (ws && !AppHelpers.hasControlChars(ws))
            Hyprland.dispatch('hl.dsp.window.move({ workspace = "' + AppHelpers.luaEscape(ws) + '", follow = false, ' + sel + ' })');
        Hyprland.dispatch('hl.dsp.window.fullscreen_state({ internal = 0, client = 0, ' + sel + ' })');
        Hyprland.dispatch('hl.dsp.window.float({ action = "enable", ' + sel + ' })');
        Hyprland.dispatch('hl.dsp.window.set_prop({ prop = "no_anim", value = "1", ' + sel + ' })');
        Hyprland.dispatch('hl.dsp.window.resize({ x = ' + Math.round(tearW) + ', y = ' + Math.round(tearH) + ', "exact", ' + sel + ' })');
        Hyprland.dispatch('hl.dsp.window.move({ x = ' + p.x + ', y = ' + p.y + ', "exact", ' + sel + ' })');
        if (tearItem && tearItem.tl) tearItem.tl.activate();
        if (oldVisible) { oldSnap.scale = 1; oldSnap.opacity = 1; oldSnap.shown = true; oldOut.restart(); }
        ghostFade.restart();
    }

    function finishFollow(): void {
        following = false;
        tearing = false;
        if (tearAddr) Hyprland.dispatch('hl.dsp.window.set_prop({ prop = "no_anim", value = "0", ' + wsel() + ' })');
        tearAddr = "";
        if (!ghostFade.running) tearItem = null;
    }

    function beginTear(item: var, src: string, homeX: real, homeY: real, startX: real, startY: real): void {
        tearX = startX; tearY = startY;
        tearItem = item; tearSrc = src; tearHomeX = homeX; tearHomeY = homeY;
        tearGhost.opacity = 1; tearGhost.zoom = 1;
        following = false; ghostFade.stop();
        tearAddr = "";
        if (item.kind === "win") {
            var h = tearWin.host.hyprFor(item.tl), o = h ? h.lastIpcObject : null;
            tearAddr = h ? ("0x" + h.address.replace(/^0x/, "")) : "";
            var sw = tearWin.mon.width, sh = tearWin.mon.height;
            var w = (o && o.size) ? o.size[0] : (gsv.implicitWidth || 900);
            var hh = (o && o.size) ? o.size[1] : (gsv.implicitHeight || 600);
            var k = Math.min(1, (sw * 0.78) / w, (sh * 0.78) / hh);
            tearW = Math.round(w * k); tearH = Math.round(hh * k);
            var mon0 = Hyprland.monitorFor(tearWin.mon);
            oldSnap.shown = false; oldOut.stop();
            oldVisible = !!(o && o.at && o.workspace && mon0 && mon0.activeWorkspace && o.workspace.id === mon0.activeWorkspace.id);
            if (oldVisible) {
                oldSnap.x = o.at[0] - tearWin.mon.x; oldSnap.y = o.at[1] - tearWin.mon.y;
                oldSnap.width = o.size[0]; oldSnap.height = o.size[1];
                oldSv.captureSource = item.tl;
            }
        }
        tearing = true;
    }

    function updatePosition(x: real, y: real): void {
        tearX = x;
        tearY = y;
    }

    function abortTear(): void {
        if (!tearing) return;
        if (following) {
            finishFollow();
            tearEnded();
            return;
        }
        tearing = false;
        tearAddr = "";
        if (!oldOut.running) oldSv.captureSource = null;
        tearEnded();
        tearHome.restart();
    }

    Component.onDestruction: if (following && tearAddr) finishFollow()

    function endTear(): void {
        if (!tearing) return;
        if (tearAddr && (following || tearY < activeTop - 30)) {
            if (!following) handoff();
            finishFollow();
            tearEnded();
            return;
        }
        tearing = false;
        // Drop unused still capture so no screencopy context lingers until the next tear.
        if (!oldOut.running) oldSv.captureSource = null;
        tearEnded();
        if (tearY < activeTop - 30) {
            tearLaunch.item = tearItem;
            tearLaunch.restart();
        } else {
            tearHome.restart();
        }
    }

    // Still copy of the torn window at its old spot, faded out on handoff.
    Item {
        id: oldSnap
        property bool shown: false
        visible: shown && opacity > 0.01
        opacity: 0
        transformOrigin: Item.Center
        RectangularShadow { anchors.fill: parent; radius: 10; blur: 30; offset.y: 8; color: Qt.rgba(0, 0, 0, 0.30); cached: false }
        Rectangle { anchors.fill: parent; radius: 10; color: Qt.rgba(0.09, 0.08, 0.09, 0.88) }
        ScreencopyView {
            id: oldSv
            anchors.fill: parent
            live: false
            layer.enabled: true
            layer.effect: MultiEffect { maskEnabled: true; maskSource: oldMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
        }
        Item { id: oldMask; anchors.fill: parent; visible: false; layer.enabled: true; Rectangle { anchors.fill: parent; radius: 10; color: "black" } }
        ParallelAnimation {
            id: oldOut
            NumberAnimation { target: oldSnap; property: "opacity"; from: 1; to: 0; duration: 340; easing.type: Easing.OutCubic }
            NumberAnimation { target: oldSnap; property: "scale"; from: 1; to: 0.94; duration: 420; easing.type: Easing.OutQuint }
            onFinished: { oldSnap.shown = false; oldSv.captureSource = null; }
        }
    }

    Item {
        id: tearGhost
        property real zoom: 1
        property real wob: 0
        readonly property bool isWin: tearWin.tearItem !== null && tearWin.tearItem.kind === "win"
        readonly property real liftRaw: isWin ? Math.max(0, Math.min(1, (tearWin.activeTop - tearWin.tearY) / 240)) : 0
        property real lift: 1 - Math.pow(1 - liftRaw, 3)
        Behavior on lift { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
        readonly property real thumbW: 170
        readonly property real liftW: thumbW + (tearWin.tearW - thumbW) * lift
        readonly property real grabFy: 0.5 + (0.035 - 0.5) * lift
        readonly property real offY: tearWin.height - tearWin.dockWinHeight
        visible: opacity > 0.01
        width: isWin ? liftW : tearWin.iconSize * 1.12
        height: isWin ? liftW * tearWin.tearH / tearWin.tearW : width
        x: tearWin.tearX - width / 2
        y: offY + tearWin.tearY - height * (isWin ? grabFy : 0.5)
        scale: zoom
        rotation: isWin ? 0 : wob
        Image {
            visible: !tearGhost.isWin
            anchors.fill: parent
            source: tearWin.tearSrc
            sourceSize: Qt.size(256, 256)
            smooth: true; mipmap: true
        }
        RectangularShadow {
            visible: tearGhost.isWin
            anchors.fill: parent; radius: 10
            offset.y: 6 + 14 * tearGhost.lift; blur: 18 + 32 * tearGhost.lift; spread: 0
            color: Qt.rgba(0, 0, 0, 0.30 + 0.15 * tearGhost.lift)
            cached: false
        }
        // Dark backing so translucent terminals remain readable while dragged outside compositor blur.
        Rectangle {
            visible: tearGhost.isWin
            anchors.fill: parent; radius: 10
            color: Qt.rgba(0.09, 0.08, 0.09, 0.88)
        }
        SafeCapture {
            id: gsv
            visible: tearGhost.isWin
            anchors.fill: parent
            want: (tearGhost.isWin && tearWin.visible && tearWin.tearItem && tearWin.tearItem.tl) ? tearWin.tearItem.tl : null
            wantLive: tearGhost.isWin && tearWin.visible && tearGhost.visible
            targetFps: 30
            layer.enabled: true
            layer.effect: MultiEffect { maskEnabled: true; maskSource: gsvMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
        }
        Item { id: gsvMask; anchors.fill: parent; visible: false; layer.enabled: true; Rectangle { anchors.fill: parent; radius: 10; color: "black" } }
        Rectangle {
            visible: tearGhost.isWin
            anchors.fill: parent; radius: 10; color: "transparent"
            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.25)
        }
        SequentialAnimation on wob {
            running: tearWin.tearing
            loops: Animation.Infinite
            NumberAnimation { to: 2.5; duration: 90; easing.type: Easing.InOutSine }
            NumberAnimation { to: -2.5; duration: 180; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0; duration: 90; easing.type: Easing.InOutSine }
        }
    }
}
