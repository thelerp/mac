// State machine: rebuilds after 0.5 s (two 250 ms watchdog misses), gives up after maxTries (3) rebuilds until heal()/new window/20 s wake.
import QtQuick
import Quickshell.Wayland
import "CaptureGate.js" as Gate

ScreencopyView {
    id: root

    property var want: null
    property bool wantLive: false
    property real targetFps: 0
    property int graceMs: 250
    property var held: null
    property bool dead: false
    property bool reviving: false
    readonly property bool armed: want !== null && held !== null && !dead && !reviving && hasContent === true
    property bool hold: false
    property int tries: 0
    readonly property int maxTries: 3
    property int missTicks: 0
    property bool pulse: false
    property bool priming: false

    property bool _hadContent: false
    property bool ended: false
    property double _lastRebuild: 0
    property double _heldAt: 0

    captureSource: held
    live: (wantLive || pulse || priming) && !reviving && !dead && want !== null && held !== null

    function snap() {
        if (!armed)
            return;
        pulse = true;
        pulse = false;
    }

    function recover(fast) {
        if (want === null || held === null || reviving || dead || hold)
            return;
        if (++tries > maxTries) {
            dead = true;
            wakeT.restart();
            return;
        }
        Gate.noteFail();
        reviving = true;
        _lastRebuild = Date.now();
        detachT.interval = (fast && ended) ? 60 : 150;
        detachT.restart();
    }

    function kick() {
        if (!held || !want || reviving || dead || hasContent)
            return;
        const now = Date.now();
        if (now - _lastRebuild < 350)
            return;
        if (!ended && now - _heldAt < 500)
            return;
        recover(true);
    }

    function heal() {
        if (held === null)
            return;
        dead = false; tries = 0; missTicks = 0;
        if (!hasContent && !reviving)
            missTicks = 2;
    }

    function attach() {
        if (want === null)
            return;
        const delay = Gate.slotDelay();
        if (delay <= 0) {
            slotT.stop();
            _commitAttach();
        } else {
            slotT.interval = delay;
            slotT.restart();
        }
    }

    function _commitAttach() {
        if (want === null)
            return;
        held = want;
    }

    function _syncContent() {
        if (hasContent === true) {
            _hadContent = true;
            ended = false;
            missTicks = 0;
            tries = 0;
            dead = false;
            if (priming) {
                primeT.stop();
                priming = false;
            }
            wakeT.stop();
            return;
        }
        if (_hadContent && want !== null && held !== null && !reviving) {
            _hadContent = false;
            ended = true;
            Gate.noteFail();
            recover(true);
        }
    }

    onTargetFpsChanged: {
        if ("maxFps" in root)
            root.maxFps = root.targetFps;
    }

    Component.onCompleted: {
        if ("maxFps" in root && root.targetFps > 0)
            root.maxFps = root.targetFps;
        if (want !== null && held === null && !slotT.running)
            attach();
    }

    onWantChanged: {
        if (want === null) {
            slotT.stop();
            detachT.stop();
            reattachT.stop();
            reviving = false;
            releaseT.restart();
            return;
        }
        releaseT.stop();
        if (want !== held) {
            detachT.stop();
            reattachT.stop();
            reviving = false;
            dead = false;
            tries = 0;
            missTicks = 0;
            _hadContent = false;
            ended = false;
            wakeT.stop();
            attach();
        }
    }

    onHeldChanged: {
        _hadContent = false;
        ended = false;
        missTicks = 0;
        _heldAt = held !== null ? Date.now() : 0;
        if (held !== null && !wantLive) {
            priming = true;
            primeT.restart();
        } else {
            primeT.stop();
            priming = false;
        }
    }

    onWantLiveChanged: {
        if (wantLive) {
            primeT.stop();
            priming = false;
        }
    }

    onHasContentChanged: _syncContent()
    onImplicitWidthChanged: _syncContent()
    onWidthChanged: if (dead && !hasContent && width > 0 && height > 0) heal()
    onHeightChanged: if (dead && !hasContent && width > 0 && height > 0) heal()

    Timer {
        id: primeT
        interval: 180
        onTriggered: root.priming = false
    }

    Timer {
        id: slotT
        onTriggered: root._commitAttach()
    }

    Timer {
        id: releaseT
        interval: root.graceMs
        onTriggered: {
            if (root.want === null) {
                root.held = null;
                root.dead = false;
                root.tries = 0;
                root.missTicks = 0;
                root._hadContent = false;
                root.ended = false;
                wakeT.stop();
            }
        }
    }

    Timer {
        id: detachT
        onTriggered: {
            root.held = null;
            if (root.want === null) {
                root.reviving = false;
                return;
            }
            reattachT.interval = Math.min(2000, 150 * Math.pow(2, Math.max(0, root.tries - 1)));
            reattachT.restart();
        }
    }

    Timer {
        id: reattachT
        onTriggered: {
            root.reviving = false;
            root.attach();
        }
    }

    Timer {
        id: wakeT
        interval: 20000
        onTriggered: {
            if (!root.dead || root.want === null)
                return;
            root.dead = false;
            root.tries = root.maxTries - 1;
            root.recover();
        }
    }

    Timer {
        id: watchdogT
        interval: 250; repeat: true
        running: root.want !== null && root.held !== null && !root.dead && !root.reviving && !root.hold && root.hasContent === false
        onTriggered: {
            root.missTicks += 1;
            if (root.missTicks >= 2) {
                root.missTicks = 0;
                root.recover();
            }
        }
    }
}
