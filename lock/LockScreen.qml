// Per-monitor lock surface. The primary monitor shows the full layout (clock, Now Playing,
// avatar and password); secondary monitors show the wallpaper and clock and forward typing.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import Look.Surface
import "LockLayout.js" as LockLayout

Item {
    id: ls
    required property var st            // shared lock state (shell.qml)
    property var appearance: null       // LockAppearance: shared variant id + Mac token pack
    property bool isPrimary: true
    property bool shown: false          // entrance animation done / running
    readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")
    readonly property real u: LockLayout.uiScale(width, height, st.uiScaleAuto, st.uiScaleManual)
    readonly property real clockTopY: LockLayout.clockTopY(height, u)
    readonly property real loginBottomMargin: LockLayout.loginBottomMargin(height, u)
    readonly property real mediaGapTop: LockLayout.mediaGapTop(height, u)
    readonly property real mediaGapBottom: LockLayout.mediaGapBottom(height, u)
    readonly property real artGap: LockLayout.artGap(height, u)
    // UI font: the active variant pack's family (Mac: Open Runde, bundled in LerpSurfaceKit/fonts/)
    readonly property string fam: ls.appearance && ls.appearance.fontFamily ? ls.appearance.fontFamily : "Open Runde"
    readonly property var lockChrome: ls.appearance ? ls.appearance.chrome : ({})
    readonly property bool leaving: st.unlocking

    component RepelAnim: NumberAnimation { duration: 650; easing.type: Easing.OutQuint }
    component RepelTranslate: Translate {
        required property real offset
        y: offset
        Behavior on y { enabled: !media.dragging; RepelAnim {} }
    }
    component RepelScale: Scale {
        required property real press
        property real xAmt: 0.06
        property real yAmt: 0.14
        xScale: 1 + xAmt * ls.squishK(press)
        yScale: 1 - yAmt * ls.squishK(press)
        Behavior on xScale { enabled: !media.dragging; RepelAnim {} }
        Behavior on yScale { enabled: !media.dragging; RepelAnim {} }
    }

    function readJson(file, fallback) {
        try { return file.loaded ? JSON.parse(file.text()) : fallback; }
        catch (e) { return fallback; }
    }

    focus: true
    Accessible.role: Accessible.Dialog
    Accessible.name: SurfaceI18n.tr("Lock Screen")

    // entrance: start once the wallpaper is decoded (or after a short timeout), so it never fades in from black
    Timer { id: showTimer; interval: 450; running: true; onTriggered: ls.shown = true }
    Connections {
        target: sceneBackdrop
        function onImageStatusChanged() { if (sceneBackdrop.imageStatus === Image.Ready || sceneBackdrop.imageStatus === Image.Error) ls.shown = true; }
    }

    // whole screen fades in over the (xray) desktop and back out on unlock
    opacity: shown && !leaving ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: ls.leaving ? 420 : 650; easing.type: Easing.OutQuint } }

    SceneBackdrop {
        id: sceneBackdrop
        anchors.fill: parent
        wallpaper: ls.st.wallpaper
        wallpaperVideo: ls.st.wallpaperVideo
        baseColor: "#0b0b10"
        showFallbackGradient: false
        shown: ls.shown
        leaving: ls.leaving
        initialScale: 1.09
        leavingScale: 1.06
        scaleDuration: ls.leaving ? 520 : 650
        engageBlur: ls.st.engaged ? 0.55 : 0.0
        engageOpacity: ls.st.engaged ? 1 : 0
        topVignetteAlpha: 0.22
        bottomVignetteAlpha: 0.30

        // Blurred, slightly darkened album backdrop in expanded artwork mode (part of scene so glass refracts it).
        Item {
            id: artBg
            anchors.fill: parent
            opacity: ls.st.showMedia && ls.st.artBg ? ls.clamp01(ls.artT) : 0
            visible: opacity > 0.003
            Rectangle { anchors.fill: parent; color: "#0c0c10" }

            // old and new album, each blurred; the new one fades in over the old one during a hand-over
            Repeater {
                model: 2
                delegate: MultiEffect {
                    required property int index
                    readonly property Image img: index === 0 ? ls.coverOld : ls.coverNew
                    anchors.fill: parent
                    scale: 1.25
                    source: img
                    autoPaddingEnabled: false
                    blurEnabled: true; blurMax: 64; blur: 1.0
                    saturation: 0.25
                    brightness: -0.16
                    opacity: index === 1 ? ls.bgProg : (ls.bgProg < 1 ? 1 : 0)
                    visible: img.status === Image.Ready && opacity > 0.003
                    z: index
                }
            }
        }
    }

    // Status row (top right)
    Row {
        visible: ls.isPrimary
        anchors.top: parent.top; anchors.right: parent.right
        anchors.topMargin: 14 * ls.u; anchors.rightMargin: 22 * ls.u
        spacing: 12 * ls.u
        opacity: ls.shown && !ls.leaving ? 0.95 : 0
        Behavior on opacity { NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }

        StatusNetGlyph {
            anchors.verticalCenter: parent.verticalCenter
            ethernet: ls.st.ethernet
            wifiLevel: ls.st.wifiLevel
            size: 18 * ls.u
            color: "white"
        }

        StatusBattery {
            readonly property var dev: UPower.displayDevice
            visible: dev && dev.isPresent
            anchors.verticalCenter: parent.verticalCenter
            percentage: dev ? Math.round(dev.percentage <= 1.0 ? dev.percentage * 100 : dev.percentage) : 0
            charging: dev && (dev.state === UPowerDeviceState.Charging || dev.state === UPowerDeviceState.FullyCharged)
            showPercentage: true
            u: ls.u
            fontFamily: ls.fam
            borderAlpha: 0.55
            iconWidth: 27 * ls.u
            iconHeight: 13 * ls.u
        }
    }

    // Notifications and live clock activity (top right, under status).
    // Notification bodies stay redacted while locked; clicking one focuses and pulses the password pill.
    FileView {
        id: notifFile
        path: (Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")) + "/lerp/lock-notifs.json"
        watchChanges: true; printErrors: false
        onFileChanged: reload()
    }
    readonly property var lockNotifs: ls.readJson(notifFile, [])
    // the cards live in a keyed ListModel updated in place: clearing one doesn't rebuild (and re-fade) the others
    ListModel { id: lnModel }
    onLockNotifsChanged: {
        var want = lockNotifs.slice(0, 4), i, j, k;
        for (i = lnModel.count - 1; i >= 0; i--) {
            var keep = false;
            for (j = 0; j < want.length; j++) if (want[j].id === lnModel.get(i).nid) keep = true;
            if (!keep) lnModel.remove(i);
        }
        for (i = 0; i < want.length; i++) {
            var at = -1;
            for (k = 0; k < lnModel.count; k++) if (lnModel.get(k).nid === want[i].id) { at = k; break; }
            var row = { nid: want[i].id, app: want[i].app || "", icon: want[i].icon || "", time: want[i].time || 0 };
            if (at < 0) lnModel.insert(i, row);
            else if (at !== i) lnModel.move(at, i, 1);
        }
    }
    // Clock app state: a running timer / stopwatch, or an alarm ringing
    FileView {
        id: clockFile
        path: ls.configHome + "/lerp/clock.json"
        watchChanges: true; printErrors: false
        onFileChanged: reload()
    }
    readonly property var clockSt: ls.readJson(clockFile, null)
    property real nowMs: Date.now()
    Timer { interval: 250; repeat: true; running: ls.liveKind !== ""; onTriggered: ls.nowMs = Date.now() }
    readonly property string liveKind: !clockSt ? "" : (clockSt.ringing ? "ring" : ((clockSt.timer && clockSt.timer.state && clockSt.timer.state !== "idle") ? "timer"
                                       : ((clockSt.sw && (clockSt.sw.running || clockSt.sw.acc > 0)) ? "sw" : "")))
    function pad2(n) { return (n < 10 ? "0" : "") + n; }
    function fmtDur(ms) { var s = Math.ceil(ms / 1000), h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60); return (h > 0 ? h + ":" + pad2(m) : pad2(m)) + ":" + pad2(s % 60); }
    function notifAge(t) {
        var d = Math.floor((nowMs2 - t) / 60000);
        if (d < 1) return SurfaceI18n.tr("now");
        if (d < 60) return d + SurfaceI18n.tr("m ago");
        var dt = new Date(t);
        return ls.st.use24h ? pad2(dt.getHours()) + ":" + pad2(dt.getMinutes()) : Qt.formatTime(dt, "h:mm AP");
    }
    property real nowMs2: Date.now()
    Timer { interval: 30000; repeat: true; running: ls.lockNotifs.length > 0; onTriggered: ls.nowMs2 = Date.now() }
    function askPassword() { ls.forceActiveFocus(); ls.st.poke(); pwBox.pulse(); }

    Column {
        id: rightCol
        visible: ls.isPrimary
        anchors.right: parent.right; anchors.rightMargin: 18 * ls.u
        readonly property bool collidesClock: LockLayout.rightColCollidesClock(ls.width, clock.width, width, ls.u)
        readonly property bool collidesMediaTop: collidesClock && ls.hasMedia && ls.st.mediaSlot === "top"
            && (media.x + media.width + 12 * ls.u) > (ls.width - width - 18 * ls.u)
        y: collidesMediaTop
            ? (media.slotTop + media.height + 14 * ls.u)
            : (collidesClock ? (ls.clockTopY + clock.height + 16 * ls.u) : 48 * ls.u)
        width: LockLayout.rightColWidth(ls.width, ls.u)
        spacing: 8 * ls.u
        // cards below a cleared one glide up into its place
        move: Transition { NumberAnimation { properties: "y"; duration: 420; easing.type: Easing.OutQuint } }
        opacity: ls.shown && !ls.leaving ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }

        // live activity
        Item {
            id: liveCard
            width: parent.width
            readonly property bool on: ls.liveKind !== ""
            height: on ? (ls.liveKind === "ring" && ls.st.allowControls ? 110 : 76) * ls.u : 0
            opacity: on ? 1 : 0
            visible: opacity > 0.01
            Behavior on height { NumberAnimation { duration: 420; easing.type: Easing.OutQuint } }
            Behavior on opacity { NumberAnimation { duration: 320 } }
            clip: true
            Glass { anchors.fill: parent; src: sceneBackdrop.glassTexture; frame: ls; cornerR: 22 * ls.u; uiScale: ls.u; tint: 0.42; shadowAmt: 0.35 }
            readonly property var tm: ls.clockSt ? ls.clockSt.timer : null
            readonly property real remain: !tm ? 0 : (tm.state === "running" ? Math.max(0, tm.endAt - ls.nowMs) : tm.left)
            readonly property real swMs: (ls.clockSt && ls.clockSt.sw) ? ls.clockSt.sw.acc + (ls.clockSt.sw.running ? ls.nowMs - ls.clockSt.sw.startAt : 0) : 0
            // timer ring / stopwatch glyph
            Canvas {
                id: liveRing
                x: 16 * ls.u; y: 14 * ls.u
                width: 48 * ls.u; height: width
                property real f: ls.liveKind === "timer" && liveCard.tm && liveCard.tm.total > 0 ? liveCard.remain / liveCard.tm.total : 1
                onFChanged: requestPaint()
                onPaint: {
                    var c = getContext("2d"); c.reset();
                    var lw = 4.5 * ls.u, r = width / 2 - lw / 2;
                    c.lineWidth = lw; c.lineCap = "round";
                    c.strokeStyle = Qt.rgba(1, 1, 1, 0.22); c.beginPath(); c.arc(width / 2, height / 2, r, 0, Math.PI * 2); c.stroke();
                    c.strokeStyle = "#FF9F0A"; c.beginPath(); c.arc(width / 2, height / 2, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.max(0.0001, f)); c.stroke();
                }
                ClockGlyph { anchors.centerIn: parent; visible: ls.liveKind === "sw" || ls.liveKind === "ring"; kind: ls.liveKind === "sw" ? "stopwatch" : "alarm"; color: "white"; width: 22 * ls.u; height: width }
            }
            Column {
                x: 78 * ls.u; y: 14 * ls.u
                width: parent.width - x - 16 * ls.u
                Text {
                    text: ls.liveKind === "timer" && liveCard.tm ? (liveCard.tm.label || SurfaceI18n.tr("Timer")) + (liveCard.tm.state === "paused" ? SurfaceI18n.tr(" · Paused") : "")
                        : (ls.liveKind === "sw" ? SurfaceI18n.tr("Stopwatch") : (ls.liveKind === "ring" && ls.clockSt.ringing ? (ls.clockSt.ringing.kind === "timer" ? SurfaceI18n.tr("Timer") : SurfaceI18n.tr("Alarm")) : ""))
                    color: "#FF9F0A"; font.family: ls.fam; font.pixelSize: 13 * ls.u; font.weight: Font.DemiBold
                }
                Text {
                    text: ls.liveKind === "timer" && liveCard.tm ? ls.fmtDur(liveCard.remain)
                        : (ls.liveKind === "sw" ? ls.fmtDur(liveCard.swMs)
                        : (ls.liveKind === "ring" && ls.clockSt.ringing ? (ls.clockSt.ringing.kind === "timer" ? SurfaceI18n.tr("Done") : ls.clockSt.ringing.time) : ""))
                    color: "white"; font.family: ls.fam; font.pixelSize: 30 * ls.u; font.weight: Font.Medium
                    font.features: { "tnum": 1 }
                }
            }
            // ringing: Stop / Snooze only when lockAllowControls is explicitly enabled
            Row {
                visible: ls.liveKind === "ring" && ls.st.allowControls
                x: 16 * ls.u; anchors.bottom: parent.bottom; anchors.bottomMargin: 12 * ls.u
                spacing: 8 * ls.u
                Repeater {
                    model: ls.liveKind === "ring" && ls.st.allowControls ? (ls.clockSt.ringing.kind === "timer" ? ["Stop"] : ["Snooze", "Stop"]) : []
                    delegate: Rectangle {
                        id: ringBtnRect
                        required property string modelData
                        width: (liveCard.width - 40 * ls.u) / (ls.clockSt.ringing.kind === "timer" ? 1 : 2); height: 30 * ls.u; radius: height / 2
                        color: modelData === "Stop" ? "#FF9F0A" : Qt.rgba(1, 1, 1, ringBtn.pressed ? 0.32 : 0.2)
                        Text { anchors.centerIn: parent; text: SurfaceI18n.tr(ringBtnRect.modelData); color: ringBtnRect.modelData === "Stop" ? "black" : "white"; font.family: ls.fam; font.pixelSize: 13 * ls.u; font.weight: Font.DemiBold }
                        MouseArea {
                            id: ringBtn
                            anchors.fill: parent
                            onClicked: {
                                if (!ls.st.allowControls) { ls.askPassword(); return; }
                                Quickshell.execDetached(["qs", "-c", "Lerp", "ipc", "call", "clock", ringBtnRect.modelData === "Stop" ? "stop" : "snooze"]);
                            }
                        }
                    }
                }
            }
        }

        // notifications (newest first; past four they stack)
        Repeater {
            model: lnModel
            delegate: Item {
                id: nc
                required property int nid
                required property string app
                required property string icon
                required property real time
                width: rightCol.width
                // a swiped card folds its slot away so the ones below glide up
                height: (gone ? 0 : 62 * ls.u)
                Behavior on height { NumberAnimation { duration: 380; easing.type: Easing.OutQuint } }
                property real appear: 0
                Component.onCompleted: appearAnim.start()
                NumberAnimation { id: appearAnim; target: nc; property: "appear"; from: 0; to: 1; duration: 560; easing.type: Easing.OutQuint }
                // swipe sideways to clear: the card follows the pointer and fades with distance; past a third of its
                // width (or flicked) it flies off and Lerp dismisses it, otherwise it springs back
                property real dragX: 0
                property bool gone: false
                readonly property real far: Math.min(1, Math.abs(dragX) / (width * 0.75))
                opacity: appear * (1 - far)
                transform: Translate { x: (1 - nc.appear) * 40 * ls.u + nc.dragX }
                NumberAnimation { id: snapBack; target: nc; property: "dragX"; to: 0; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                SequentialAnimation {
                    id: flyOff
                    property real to: 0
                    NumberAnimation { target: nc; property: "dragX"; to: flyOff.to; duration: 260; easing.type: Easing.OutCubic }
                    ScriptAction {
                        script: {
                            if (!ls.st.allowControls) return;
                            nc.gone = true;
                            Quickshell.execDetached(["qs", "-c", "Lerp", "ipc", "call", "notifications", "dismiss", String(nc.nid)]);
                        }
                    }
                }

                Glass { anchors.fill: parent; src: sceneBackdrop.glassTexture; frame: ls; cornerR: 20 * ls.u; uiScale: ls.u; tint: 0.40; shadowAmt: 0.3 }
                Rectangle { anchors.fill: parent; radius: 20 * ls.u; color: "white"; opacity: ncMa.pressed ? 0.12 : (ncMa.containsMouse ? 0.06 : 0); Behavior on opacity { NumberAnimation { duration: 140 } } }
                Image {
                    x: 14 * ls.u; anchors.verticalCenter: parent.verticalCenter
                    width: 34 * ls.u; height: width
                    // apps without an icon (Lerp's own, notify-send…) get the system notifications icon
                    source: nc.icon && status !== Image.Error ? nc.icon : "image://icon/preferences-system-notifications"
                    sourceSize: Qt.size(96, 96)
                    smooth: true; mipmap: true
                }
                Column {
                    x: 60 * ls.u; anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - 70 * ls.u
                    Text { width: parent.width; elide: Text.ElideRight; text: nc.app; color: "white"; font.family: ls.fam; font.pixelSize: 14 * ls.u; font.weight: Font.DemiBold }
                    Text { text: SurfaceI18n.tr("Notification"); color: Qt.rgba(1, 1, 1, 0.72); font.family: ls.fam; font.pixelSize: 13 * ls.u }
                }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: 14 * ls.u; y: 13 * ls.u
                    text: ls.notifAge(nc.time); color: Qt.rgba(1, 1, 1, 0.6); font.family: ls.fam; font.pixelSize: 12 * ls.u
                }
                // one MouseArea for tap AND swipe: it keeps the pointer for the whole drag (preventStealing), and the card
                // is only cleared when the button is actually released — an interrupted drag springs back
                MouseArea {
                    id: ncMa
                    anchors.fill: parent
                    hoverEnabled: true
                    preventStealing: true
                    cursorShape: dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                    // screen coordinates: the card itself moves under the pointer
                    property real pressSX: 0
                    property real startDX: 0
                    property real lastSX: 0
                    property real lastT: 0
                    property real vx: 0
                    property bool dragging: false
                    function sx(mouse) { return ncMa.mapToItem(ls, mouse.x, mouse.y).x; }
                    onPressed: mouse => { snapBack.stop(); pressSX = sx(mouse); lastSX = pressSX; startDX = nc.dragX; lastT = Date.now(); vx = 0; dragging = false; }
                    onPositionChanged: mouse => {
                        if (!pressed || !ls.st.allowControls) return;
                        var x = sx(mouse);
                        if (!dragging && Math.abs(x - pressSX) > 6 * ls.u) { dragging = true; ls.st.poke(); }
                        if (!dragging) return;
                        nc.dragX = startDX + (x - pressSX);
                        var t = Date.now(), dt = Math.max(1, t - lastT);
                        vx = 0.7 * vx + 0.3 * ((x - lastSX) / dt * 1000);
                        lastSX = x; lastT = t;
                    }
                    onReleased: {
                        if (!dragging) return;
                        dragging = false;
                        if (Math.abs(nc.dragX) > nc.width / 3 || Math.abs(vx) > 900 * ls.u) {
                            var dir = (Math.abs(vx) > 900 * ls.u ? vx : nc.dragX) > 0 ? 1 : -1;
                            flyOff.to = dir * (nc.width + 60 * ls.u); flyOff.restart();
                        } else snapBack.restart();
                    }
                    onCanceled: { dragging = false; snapBack.restart(); }
                    onClicked: if (Math.abs(nc.dragX) < 2) ls.askPassword()
                }
            }
        }
        // "+N more": the rest, stacked under the last card
        Item {
            visible: ls.lockNotifs.length > 4
            width: parent.width; height: 26 * ls.u
            Text {
                anchors.horizontalCenter: parent.horizontalCenter; anchors.verticalCenter: parent.verticalCenter
                text: SurfaceI18n.moreNotifications(ls.lockNotifs.length - 4)
                color: Qt.rgba(1, 1, 1, 0.75); font.family: ls.fam; font.pixelSize: 12 * ls.u; font.weight: Font.Medium
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ls.askPassword() }
        }
    }

    // Clock
    GlassClock {
        id: clock
        anchors.horizontalCenter: parent.horizontalCenter
        y: ls.shown && !ls.leaving ? ls.clockTopY : Math.round(ls.clockTopY * 0.48)
        // repel: the bubble pressing up into the clock pushes it up and squashes it against the top
        transform: [
            RepelTranslate { offset: -ls.pressTop * 0.45 },
            RepelScale { origin.x: clock.width / 2; origin.y: 0; press: ls.pressTop }
        ]
        opacity: ls.shown && !ls.leaving ? 1 : 0
        Behavior on y { NumberAnimation { duration: ls.leaving ? 420 : 650; easing.type: Easing.OutQuint } }
        Behavior on opacity { NumberAnimation { duration: ls.leaving ? 300 : 650; easing.type: Easing.OutQuint } }

        dateText: SurfaceI18n.locale().toString(ls.st.now, ls.ckShortDate ? SurfaceI18n.tr("ddd MMM d") : SurfaceI18n.tr("dddd, MMMM d"))
        timeText: ls.st.use24h ? Qt.formatTime(ls.st.now, SurfaceI18n.tr("H:mm")) : ((ls.st.now.getHours() % 12) || 12) + Qt.formatTime(ls.st.now, ":mm")
        dateFontFamily: ls.ckFont === "serif" && ls.ckFontOk ? "Noto Serif Display" : ls.fam
        timeFontFamily: ls.ckFamily
        datePixelSize: (ls.ckShortDate ? 23 : 25) * ls.u
        clockPx: ls.clockPx
        timeWeight: ls.clockWght
        timeLetterSpacing: (ls.ckWeight < 330 ? 0 : -1.5) * ls.u
        timeTopMargin: -14 * ls.u
        u: ls.u
        glassSrc: sceneBackdrop.glassTexture
        frame: ls
        glassMode: ls.ckGlass
        glassIntensity: ls.ckIntensity
        tint: ls.ckTint
        lightX: ls.lightX
        lightY: ls.lightY
        heightBlurFactor: ls.ckWeight < 330 ? 0.02 : 0.04
        morphDuration: 560
        dateShadowOpacity: 0.25
        glassShadowOpacity: 0.22
        shadowOffsetY: 8 * ls.u
    }

    // Cover hand-over: two picture slots; a new cover loads into the back slot and burns over to it (burn.frag).
    readonly property string coverUrl: ls.st.showMedia && media.pl && media.pl.trackArtUrl ? media.pl.trackArtUrl : ""
    property int coverIdx: 0
    property real coverProg: 1
    property real coverSeed: 0
    property bool coverPending: false
    onCoverUrlChanged: {
        if (coverUrl === "" || !ls.isPrimary) return;
        var cur = coverIdx === 0 ? coverA : coverB;
        if (cur.source.toString() === coverUrl) return;
        if (cur.source.toString() === "") { cur.source = coverUrl; return; }     // first cover: just show it
        (coverIdx === 0 ? coverB : coverA).source = coverUrl;
        coverPending = true;
        coverWait.restart();
        coverTry();
    }
    function coverTry() {
        if (!coverPending) return;
        var t = coverIdx === 0 ? coverB : coverA;
        if (t.status === Image.Loading && coverWait.running) return;
        coverPending = false;
        coverWait.stop();
        coverIdx = 1 - coverIdx;
        coverSeed = Math.random();
        coverAnim.restart();
        bgAnim.restart();
    }
    Timer { id: coverWait; interval: 1500; onTriggered: ls.coverTry() }
    NumberAnimation { id: coverAnim; target: ls; property: "coverProg"; from: 0; to: 1; duration: 1100; easing.type: Easing.InOutCubic }
    // the blurred album background: its own, quicker hand-over (0.65 s ease-out)
    property real bgProg: 1
    NumberAnimation { id: bgAnim; target: ls; property: "bgProg"; from: 0; to: 1; duration: 650; easing.type: Easing.OutCubic }
    Image { id: coverA; visible: false; width: 600; height: 600; fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true; sourceSize: Qt.size(600, 600); onStatusChanged: ls.coverTry() }
    Image { id: coverB; visible: false; width: 600; height: 600; fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true; sourceSize: Qt.size(600, 600); onStatusChanged: ls.coverTry() }
    readonly property Image coverNew: coverIdx === 0 ? coverA : coverB
    readonly property Image coverOld: coverIdx === 0 ? coverB : coverA

    // Now Playing
    readonly property var player: {
        var ps = Mpris.players.values, best = null;
        for (var i = 0; i < ps.length; i++) {
            if (ps[i].isPlaying) return ps[i];
            if (!best && ps[i].trackTitle) best = ps[i];
        }
        return best;
    }
    readonly property bool hasMedia: ls.st.showMedia && player !== null && player !== undefined && (player.trackTitle || "") !== ""
    // Expanded artwork mode (tap the cover to expand it above the bubble); npMode: "" | "art"
    readonly property bool artMode: ls.st.npMode === "art" && hasMedia && isPrimary && !leaving
    // 0 -> 1 spring; the cover, the bubble and the clock follow it, so they move as one
    property real artT: artMode ? 1 : 0
    Behavior on artT { NumberAnimation { id: artAnim; duration: 650; easing.type: Easing.OutQuint } }
    readonly property bool npAnimating: artAnim.running
    function clamp01(v) { return Math.max(0, Math.min(1, v)); }
    // how much the clock gives way (follows the cover ease-out)
    readonly property real squash: artT
    // clock style (Settings -> Lock Screen -> Clock)
    //   font: rounded (default; Nunito, falls back to the pack font) | serif (Noto Serif Display) | inter (pack font)
    //   material: solid (vibrancy) | glass (Liquid Glass)
    readonly property var ckCfg: ls.st.clockCfg || ({})
    // presentation defaults come from the active variant pack (Mac today);
    // explicit Settings values still win over the pack.
    readonly property string ckPackFont: ["rounded", "serif", "inter"].indexOf(ls.lockChrome.lockClockFont) >= 0 ? ls.lockChrome.lockClockFont : "rounded"
    readonly property string ckFont: ["rounded", "serif", "inter"].indexOf(ckCfg.f) >= 0 ? ckCfg.f : ckPackFont
    readonly property bool ckFontOk: {
        var want = ckFont === "serif" ? "Noto Serif Display" : (ckFont === "inter" ? ls.fam : "Nunito");
        return Qt.fontFamilies().indexOf(want) >= 0;
    }
    readonly property string ckFamily: !ckFontOk ? ls.fam
        : (ckFont === "serif" ? "Noto Serif Display" : (ckFont === "inter" ? ls.fam : "Nunito"))
    readonly property int ckWeight: (typeof ckCfg.w === "number" && ckCfg.w >= 100 && ckCfg.w <= 1000) ? ckCfg.w : 680
    // material: "solid" (vibrancy) | "glass" (Liquid Glass)
    readonly property bool ckGlass: ckCfg.m ? ckCfg.m !== "solid" : ls.lockChrome.lockClockMaterial !== "solid"
    readonly property real ckIntensity: typeof ckCfg.i === "number" ? ls.clamp01(ckCfg.i)
                                       : (ckCfg.m === "liquid" ? 0.12 : (ckCfg.m === "solid" ? 0.8 : 0.6))
    readonly property color ckTint: (typeof ckCfg.c === "string" && ckCfg.c !== "") ? ckCfg.c : (ls.lockChrome.lockClockTint || "#FFFFFF")
    // glass specular light follows the pointer and rests at the top-left
    property real lightX: -0.6
    property real lightY: -0.8
    Behavior on lightX { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
    Behavior on lightY { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
    HoverHandler {
        id: lightHover
        enabled: ls.ckGlass && ls.isPrimary
        property double lastLightMs: 0
        onPointChanged: {
            if (!hovered) return;
            var now = Date.now();
            if (now - lastLightMs < 80) return;
            lastLightMs = now;
            var c = clock.mapToItem(ls, clock.width / 2, clock.height / 2);
            var dx = c.x - point.position.x, dy = c.y - point.position.y;
            var l = Math.sqrt(dx * dx + dy * dy) || 1;
            // never straight from below: the glass reads best lit from above
            ls.lightX = -dx / l; ls.lightY = Math.min(-0.25, -dy / l);
        }
    }
    readonly property bool ckShortDate: ckCfg.d === "short"
    // size per font (shrinks together when the enlarged cover needs room)
    readonly property real ckBase: (ckFont === "serif" ? 168 : (ckFont === "rounded" ? 176 : 172))
                                   * (ckWeight < 330 ? 1.12 : 1.0)
    readonly property real ckBasePx: LockLayout.clockBasePx(ls.width, ls.height, ls.u, ls.ckBase)
    readonly property real clockPx: ckBasePx * (1 - 0.46 * squash)
    readonly property real clockWght: Math.max(100, Math.min(1000, ckWeight - 80 * squash * (ckWeight / 680)))
    // vertical room above the bubble for the enlarged cover
    readonly property real panelRoom: Math.max(0, artT) * (media.bigArt + ls.artGap)
    // how far the dragged bubble is pressed past its top / bottom spot (px), 0 when not dragging
    readonly property real pressTop: media.dragging ? Math.max(0, media.slotTop - (media.base + media.dragOff)) : 0
    readonly property real pressBottom: media.dragging ? Math.max(0, (media.base + media.dragOff) - media.slotBottom) : 0
    function squishK(px) { return Math.min(1, px / (70 * u)); }

    Item {
        id: media
        visible: ls.isPrimary && opacity > 0.002
        readonly property bool expanded: ls.artMode
        readonly property real bigArt: LockLayout.bigArtSize(
            ls.height, ls.u, width, ls.clockTopY, clock.dateImplicitHeight,
            ls.ckBasePx * 0.54, login.height, ls.loginBottomMargin, 138 * ls.u)
        width: LockLayout.mediaWidth(ls.width, ls.u)
        height: (150 * ls.u) + ((138 * ls.u) - (150 * ls.u)) * ls.artT
        x: (ls.width - width) / 2
        readonly property bool on: ls.shown && !ls.leaving && ls.hasMedia
        onOnChanged: if (!on) ls.st.npMode = ""
        // two fixed spots: under the clock, or just above the password field. Drag the card between them.
        // with the cover floating, the top spot leaves room for it between the clock and the bubble
        // computed from where the clock and the login column END UP, not where they are mid-animation
        readonly property real rawSlotTop: ls.clockTopY + clock.height + ls.mediaGapTop + ls.panelRoom
        readonly property real rawSlotBottom: ls.height - login.height - ls.loginBottomMargin - height - ls.mediaGapBottom
        readonly property real slotTop: rawSlotTop <= rawSlotBottom ? rawSlotTop : (rawSlotTop + rawSlotBottom) / 2
        readonly property real slotBottom: rawSlotTop <= rawSlotBottom ? rawSlotBottom : (rawSlotTop + rawSlotBottom) / 2
        readonly property real base: ls.st.mediaSlot === "bottom" ? slotBottom : slotTop
        property real dragOff: 0
        property bool settling: false
        readonly property bool dragging: mediaDrag.active
        y: base + dragOff
        // y only animates for real moves (cover expanding, slot changes), never while the lock appears
        property bool settled: false
        Timer { running: ls.shown; interval: 900; onTriggered: media.settled = true }
        opacity: on ? 1 : 0
        scale: !on ? 0.94 : (dragging ? 1.04 : 1)
        // the bubble squashes too where it presses into the clock / the login
        transform: RepelScale {
            origin.x: media.width / 2; origin.y: ls.pressTop > 0 ? 0 : media.height
            press: Math.max(ls.pressTop, ls.pressBottom)
            xAmt: 0.05; yAmt: 0.10
        }
        z: dragging ? 10 : 0
        Behavior on y { enabled: media.settled && !media.dragging && !media.settling && !ls.npAnimating; NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }

        DragHandler {
            id: mediaDrag
            target: null
            xAxis.enabled: false
            cursorShape: Qt.ClosedHandCursor
            onTranslationChanged: {
                if (!active) return;
                // follow the pointer, with rubber-banding past the two spots
                var lo = media.slotTop - media.base, hi = media.slotBottom - media.base, t = translation.y;
                if (t < lo) t = lo - Math.sqrt((lo - t) * ls.u) * 7;
                else if (t > hi) t = hi + Math.sqrt((t - hi) * ls.u) * 7;
                media.dragOff = t;
            }
            onActiveChanged: {
                ls.st.poke();
                if (active) { settleAnim.stop(); return; }
                // snap to the nearer spot and remember it
                var cur = media.base + media.dragOff;
                var slot = Math.abs(cur - media.slotBottom) < Math.abs(cur - media.slotTop) ? "bottom" : "top";
                media.settling = true;
                var newBase = slot === "bottom" ? media.slotBottom : media.slotTop;
                media.dragOff = cur - newBase;
                ls.st.setMediaSlot(slot);
                settleAnim.restart();
            }
        }
        NumberAnimation {
            id: settleAnim
            target: media; property: "dragOff"; to: 0
            duration: 650; easing.type: Easing.OutQuint
            onFinished: media.settling = false
        }
        Behavior on opacity { NumberAnimation { duration: 500; easing.type: Easing.OutQuint } }
        Behavior on scale { NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }

        // keep the latest track info while fading out, so the card doesn't go blank mid-animation
        property var pl: null
        Connections { target: ls; function onPlayerChanged() { if (ls.player) media.pl = ls.player; } }
        Component.onCompleted: pl = ls.player

        Glass {
            anchors.fill: parent
            src: sceneBackdrop.glassTexture; frame: ls
            cornerR: 28 * ls.u; uiScale: ls.u; tint: 0.48; shadowAmt: 0.55
        }
        HoverHandler { id: mediaHover }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 6 * ls.u
            width: 34 * ls.u; height: 4 * ls.u; radius: height / 2
            color: "white"
            opacity: media.dragging ? 0.7 : (mediaHover.hovered ? 0.35 : 0)
            Behavior on opacity { NumberAnimation { duration: 220 } }
        }

        // cover art
        Item {
            id: art
            // the cover leaves the glass bubble: it is drawn on the screen itself, above the bubble
            parent: ls
            z: media.z + 1
            visible: media.visible
            opacity: media.opacity
            readonly property real r: (11 * ls.u) + ((28 * ls.u) - (11 * ls.u)) * ls.artT
            readonly property real bigArtX: media.x + (media.width - media.bigArt) / 2
            x: (media.x + 16 * ls.u) + (bigArtX - (media.x + 16 * ls.u)) * ls.artT
            y: (media.y + 16 * ls.u) + ((media.y - media.bigArt - ls.artGap) - (media.y + 16 * ls.u)) * ls.artT
            width: (58 * ls.u) + ((media.bigArt) - (58 * ls.u)) * ls.artT
            height: width
            RectangularShadow {
                anchors.fill: parent
                radius: art.r
                blur: 40 * ls.u; spread: 0
                offset.y: 14 * ls.u
                color: Qt.rgba(0, 0, 0, 0.55)
                opacity: ls.clamp01(ls.artT)
            }
            Rectangle { anchors.fill: parent; radius: art.r; color: Qt.rgba(1, 1, 1, 0.12) }
            TapHandler {
                // cover tap: bubble ↔ big cover
                onTapped: {
                    ls.st.npMode = ls.st.npMode === "art" ? "" : "art";
                    ls.st.poke();
                }
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            Glyph {
                visible: ls.coverNew.status !== Image.Ready
                anchors.centerIn: parent; width: 24 * ls.u; height: 24 * ls.u
                kind: "note"; color: Qt.rgba(1, 1, 1, 0.6)
            }
            ShaderEffectSource { id: covOldSrc; sourceItem: ls.coverOld; visible: false; smooth: true; mipmap: true }
            ShaderEffectSource { id: covNewSrc; sourceItem: ls.coverNew; visible: false; smooth: true; mipmap: true }
            ShaderEffect {
                id: artImg
                anchors.fill: parent
                visible: ls.coverUrl !== ""
                opacity: ls.coverNew.status === Image.Ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }
                fragmentShader: Qt.resolvedUrl("burn.frag.qsb")
                property variant oldTex: covOldSrc
                property variant newTex: covNewSrc
                property real progress: ls.coverProg
                property vector2d itemSize: Qt.vector2d(width, height)
                property real radius: art.r
                property real seed: ls.coverSeed
            }
            Rectangle {
                anchors.fill: parent; radius: art.r; color: "transparent"
                border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.14)
            }
        }

        Column {
            id: txtCol
            x: (87 * ls.u) + ((18 * ls.u) - (87 * ls.u)) * ls.artT
            y: (16 * ls.u + (58 * ls.u - height) / 2) + ((16 * ls.u) - (16 * ls.u + (58 * ls.u - height) / 2)) * ls.artT
            width: media.width - x - 18 * ls.u
            spacing: 2 * ls.u
            MorphText {
                width: parent.width; elide: Text.ElideRight
                text: media.pl ? (media.pl.trackTitle || "") : ""
                horizontalAlignment: media.expanded ? Text.AlignHCenter : Text.AlignLeft
                color: "white"; font.family: ls.fam; font.pixelSize: 15 * ls.u; font.weight: Font.DemiBold; animateWidth: false
            }
            MorphText {
                width: parent.width; elide: Text.ElideRight
                text: media.pl ? (media.pl.trackArtist || media.pl.identity || "") : ""
                horizontalAlignment: media.expanded ? Text.AlignHCenter : Text.AlignLeft
                color: Qt.rgba(1, 1, 1, 0.66); font.family: ls.fam; font.pixelSize: 13 * ls.u; animateWidth: false
            }
        }

        // scrubber
        Item {
            id: scrub
            x: 18 * ls.u; width: parent.width - 36 * ls.u
            y: (88 * ls.u) + ((txtCol.y + txtCol.height + 10 * ls.u) - (88 * ls.u)) * ls.artT
            height: 16 * ls.u
            readonly property real len: media.pl && media.pl.lengthSupported ? media.pl.length : 0
            property real pos: 0
            readonly property real frac: len > 0 ? ls.clamp01(pos / len) : 0
            function fmt(s) { s = Math.max(0, Math.floor(s)); var m = Math.floor(s / 60), r = s % 60; return m + ":" + (r < 10 ? "0" : "") + r; }
            Timer {
                interval: 500; repeat: true; triggeredOnStart: true
                running: media.visible && media.pl !== null
                onTriggered: {
                    if (!media.pl) return;
                    if (media.pl.positionSupported) {
                        media.pl.positionChanged(); scrub.pos = media.pl.position;
                    }
                }
            }
            Text {
                id: tL
                anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                text: scrub.fmt(scrub.pos)
                color: Qt.rgba(1, 1, 1, 0.6); font.family: ls.fam; font.pixelSize: 11 * ls.u; font.features: { "tnum": 1 }
            }
            Text {
                id: tR
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                text: scrub.len > 0 ? "-" + scrub.fmt(scrub.len - scrub.pos) : "--:--"
                color: Qt.rgba(1, 1, 1, 0.6); font.family: ls.fam; font.pixelSize: 11 * ls.u; font.features: { "tnum": 1 }
            }
            Item {
                id: bar
                anchors.left: tL.right; anchors.right: tR.left
                anchors.leftMargin: 10 * ls.u; anchors.rightMargin: 10 * ls.u
                anchors.verticalCenter: parent.verticalCenter
                height: (barMa.containsMouse || barMa.pressed ? 8 : 5) * ls.u
                Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                Rectangle { anchors.fill: parent; radius: height / 2; color: Qt.rgba(1, 1, 1, 0.22) }
                Rectangle {
                    height: parent.height; radius: height / 2
                    width: Math.max(height, parent.width * scrub.frac)
                    color: Qt.rgba(1, 1, 1, 0.88)
                    Behavior on width { NumberAnimation { duration: 480; easing.type: Easing.Linear } }
                }
                MouseArea {
                    id: barMa
                    anchors.fill: parent; anchors.margins: -8 * ls.u
                    hoverEnabled: ls.st.allowControls
                    enabled: ls.st.allowControls && media.pl !== null && media.pl.canSeek && scrub.len > 0
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: mouse => {
                        if (!ls.st.allowControls) return;
                        var f = ls.clamp01((mouse.x - 8 * ls.u) / bar.width);
                        media.pl.position = f * scrub.len;
                        scrub.pos = f * scrub.len;
                    }
                }
            }
        }

        // transport controls
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: scrub.y + scrub.height + 6 * ls.u
            spacing: 26 * ls.u
            Repeater {
                model: ["prev", "play", "next"]
                delegate: Item {
                    id: tb
                    required property string modelData
                    readonly property bool big: modelData === "play"
                    width: (big ? 38 : 32) * ls.u; height: 34 * ls.u
                    readonly property bool can: ls.st.allowControls && media.pl !== null && (modelData === "prev" ? media.pl.canGoPrevious
                                                : modelData === "next" ? media.pl.canGoNext : media.pl.canTogglePlaying)
                    opacity: can ? 1 : 0.35
                    Accessible.role: Accessible.Button
                    Accessible.name: tb.modelData === "prev" ? SurfaceI18n.tr("Previous track")
                        : (tb.modelData === "next" ? SurfaceI18n.tr("Next track")
                        : (media.pl && media.pl.isPlaying ? SurfaceI18n.tr("Pause") : SurfaceI18n.tr("Play")))
                    // glass halo on hover
                    Rectangle {
                        anchors.centerIn: parent
                        width: 40 * ls.u; height: width; radius: width / 2
                        color: Qt.rgba(1, 1, 1, tma.pressed ? 0.20 : 0.12)
                        opacity: tma.containsMouse ? 1 : 0
                        scale: tma.containsMouse ? 1 : 0.6
                        Behavior on opacity { NumberAnimation { duration: 180 } }
                        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }
                    }
                    MorphGlyph {
                        anchors.centerIn: parent
                        width: (tb.big ? 26 : 22) * ls.u; height: width
                        kind: tb.modelData === "play" ? (media.pl && media.pl.isPlaying ? "pause" : "play") : tb.modelData
                        color: "white"
                        scale: tma.pressed ? 0.84 : 1
                        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }
                    }
                    MouseArea {
                        id: tma
                        anchors.fill: parent; anchors.margins: -4 * ls.u
                        hoverEnabled: ls.st.allowControls
                        enabled: tb.can
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!ls.st.allowControls) return;
                            if (tb.modelData === "prev") media.pl.previous();
                            else if (tb.modelData === "next") media.pl.next();
                            else media.pl.togglePlaying();
                        }
                    }
                }
            }
        }
    }

    // User + password (bottom)
    Column {
        id: login
        visible: ls.isPrimary
        // repel: the bubble pressing down into the avatar / password pushes them down and squashes them
        transform: [
            RepelTranslate { offset: ls.pressBottom * 0.45 },
            RepelScale { origin.x: login.width / 2; origin.y: login.height; press: ls.pressBottom }
        ]
        anchors.horizontalCenter: parent.horizontalCenter
        y: ls.height - height - (ls.shown && !ls.leaving ? ls.loginBottomMargin : Math.round(ls.loginBottomMargin * 0.4))
        opacity: ls.shown && !ls.leaving ? 1 : 0
        spacing: 10 * ls.u
        Behavior on y { NumberAnimation { duration: ls.leaving ? 380 : 650; easing.type: Easing.OutQuint } }
        Behavior on opacity { NumberAnimation { duration: ls.leaving ? 260 : 650; easing.type: Easing.OutQuint } }

        // avatar
        UserAvatar {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 70 * ls.u
            height: width
            scale: ls.st.engaged ? 1.0 : 0.94
            Behavior on scale { NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
            avatarPath: ls.st.avatar
            initials: (ls.st.userName || "?").charAt(0).toUpperCase()
            fontFamily: ls.fam
            initialsPixelSize: 30 * ls.u
            borderColor: Qt.rgba(1, 1, 1, 0.22)
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: ls.st.userName
            color: "white"; font.family: ls.fam; font.pixelSize: 15 * ls.u; font.weight: Font.DemiBold
            layer.enabled: true
            layer.effect: MultiEffect { shadowEnabled: true; shadowBlur: 0.5; shadowOpacity: 0.3; shadowVerticalOffset: 1 }
        }

        // password pill
        PasswordPill {
            id: pwBox
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min((ls.st.pass.length > 0 || ls.st.engaged ? 236 : 210) * ls.u, Math.max(160 * ls.u, ls.width - 32 * ls.u))
            height: 36 * ls.u
            Behavior on width { NumberAnimation { duration: 450; easing.type: Easing.OutQuint } }

            text: ls.st.pass
            placeholder: ls.st.pamPrompt !== "" ? ls.st.pamPrompt : SurfaceI18n.tr("Enter Password")
            revealText: ls.st.pamResponseVisible
            busy: ls.st.busy
            capsLock: ls.st.capsLock
            enterHeld: ls.enterHeld
            u: ls.u
            fontFamily: ls.fam
            placeholderPixelSize: 14 * ls.u
            glassSrc: sceneBackdrop.glassTexture
            glassFrame: ls
            squishX: 1.045
            squishY: 0.86
            glowBoost: 1.6
            onFieldPressed: { ls.forceActiveFocus(); ls.st.poke(); }
            onSubmitted: ls.st.submit()
            Accessible.role: Accessible.EditableText
            Accessible.passwordEdit: !ls.st.pamResponseVisible
            Accessible.name: placeholder
            Accessible.description: ls.st.message !== "" ? ls.st.message : SurfaceI18n.tr("Enter your password to unlock")

            Connections {
                target: ls.st
                function onFailsChanged() { if (ls.st.fails > 0) pwBox.shake(); }
            }
        }

        // hint / error line (blur-morphs between "Enter your password…" and "Incorrect password")
        MorphText {
            horizontalAlignment: Text.AlignHCenter
            anchors.horizontalCenter: parent.horizontalCenter
            text: ls.st.message !== "" ? ls.st.message
                : (ls.st.pamPrompt !== "" ? ls.st.pamPrompt : SurfaceI18n.tr("Enter your password to unlock"))
            color: ls.st.message !== "" ? Qt.rgba(1, 0.78, 0.76, 0.95) : Qt.rgba(1, 1, 1, 0.55)
            font.family: ls.fam; font.pixelSize: 12 * ls.u
            opacity: ls.st.engaged || ls.st.message !== "" || ls.st.pamPrompt !== "" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 300 } }
            Accessible.role: ls.st.message !== "" ? Accessible.AlertMessage : Accessible.StaticText
            Accessible.name: text
        }
    }

    // Input: every monitor accepts keyboard input into shared state.
    Timer { id: capsSoon; interval: 60; onTriggered: ls.st.checkCaps() }
    property bool enterHeld: false
    Keys.onReleased: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { if (!event.isAutoRepeat) ls.enterHeld = false; } }
    Keys.onPressed: event => {
        ls.st.poke();
        if (event.key === Qt.Key_CapsLock) capsSoon.restart();
        if (ls.st.busy || ls.st.unlocking) { event.accepted = true; return; }
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            ls.enterHeld = true;
            if (event.isAutoRepeat) { event.accepted = true; return; }   // holding Enter keeps the squish, submits once
            ls.st.submit();
        } else if (event.key === Qt.Key_Escape) {
            if (ls.st.pass !== "") ls.st.pass = "";
            else if (ls.st.awaitingResponse) ls.st.cancelPam();
        } else if (event.key === Qt.Key_Backspace) {
            if (event.modifiers & Qt.ControlModifier) ls.st.pass = "";
            else ls.st.pass = ls.st.pass.slice(0, -1);
        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_U) {
            ls.st.pass = "";
        } else if (event.text !== "" && event.text.charCodeAt(0) >= 32 && !(event.modifiers & Qt.ControlModifier)) {
            ls.st.pass += event.text;
            ls.st.message = "";
        }
        event.accepted = true;
    }

    MouseArea {
        anchors.fill: parent
        z: -1
        hoverEnabled: true
        property point last: Qt.point(-1, -1)
        onPositionChanged: mouse => {
            // ignore the synthetic move a new surface gets on map
            if (last.x >= 0 && (Math.abs(mouse.x - last.x) > 2 || Math.abs(mouse.y - last.y) > 2)) ls.st.poke();
            last = Qt.point(mouse.x, mouse.y);
        }
        onClicked: { ls.forceActiveFocus(); ls.st.poke(); }
    }
}
