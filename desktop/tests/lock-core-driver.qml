import QtQuick
import Quickshell
import Quickshell.Wayland
import "testlib/Registry.js" as Reg
import "testlib/Fixture.js" as F

// Runs one scenario (chosen by the fixture) against the real shell.qml.
// Each check prints "LOCKTEST FAIL" on failure; a summary line is printed
// when the event loop ends, whether the shell or the driver quits.
Item {
    id: driver

    property var steps: []
    property int nextStep: 0
    property double startMs: 0
    property int passes: 0
    property int failures: 0
    property var shellRoot: null

    function check(name, cond, detail) {
        if (cond) {
            passes++;
        } else {
            failures++;
            console.log("LOCKTEST FAIL " + name + (detail ? ": " + detail : ""));
        }
    }

    function at(ms, fn) {
        steps.push({ at: ms, fn: fn });
    }

    // Reaching the end proves the shell did not quit early.
    function endDriverQuits(ms) {
        at(ms, function () {
            console.log("LOCKTEST reached end");
            Qt.quit();
        });
    }

    // The shell must quit by itself before ms; reaching ms is a failure.
    function expectShellQuit(ms) {
        at(ms, function () {
            check("shell quits on its own", false, "still running at " + ms + " ms");
            Qt.quit();
        });
    }

    function ipcState() {
        return Reg.ipc.state();
    }

    function st() {
        return Reg.screens[0].st;
    }

    function detachedWith(program, arg) {
        return Reg.calls.filter(function (c) {
            return c.kind === "detached" && c.argv[0] === program && (arg === undefined || c.argv.some(function (a) {
                return a.indexOf(arg) >= 0;
            }));
        }).length;
    }

    function sentinelCalls() {
        return Reg.calls.filter(function (c) {
            return (c.kind === "detached" || c.kind === "process") && c.argv[3] === "lerp-lock-sentinel";
        });
    }

    function lastSentinelWant() {
        var list = sentinelCalls();
        return list.length ? list[list.length - 1].argv[5] : "";
    }

    function pamStarts() {
        return Reg.calls.filter(function (c) {
            return c.kind === "pam" && c.argv[0] === "start";
        }).length;
    }

    function previewWindows() {
        return Reg.windows;
    }

    // Only LockScreens inside a preview PanelWindow; the stub also instantiates the lock surface.
    function previewLocks() {
        return Reg.screens.filter(function (ls) {
            return ls.parent !== null && ls.parent.wlrNamespace !== undefined;
        });
    }

    function windowFor(name) {
        for (var i = 0; i < Reg.windows.length; i++) {
            if (Reg.windows[i].screen && Reg.windows[i].screen.name === name) return Reg.windows[i];
        }
        return null;
    }

    readonly property var scenarios: ({
        "boot-only": function () {
            driver.endDriverQuits(150);
        },

        "lock-unlock": function () {
            driver.at(100, function () {
                driver.check("boot requests the session lock", Reg.session.locked === true);
                driver.check("hot reload is off", Quickshell.watchFiles === false);
                driver.check("state is busy while waiting", driver.ipcState() === "busy", driver.ipcState());
                driver.check("sentinel created at request", driver.sentinelCalls().length === 1);
            });
            driver.at(300, function () { Reg.session.secure = true; });
            driver.at(500, function () {
                var s = driver.st();
                driver.check("granted state is busy", driver.ipcState() === "busy", driver.ipcState());
                driver.check("one LockScreen on the real lock", Reg.screens.length === 1);
                driver.check("probe user name", s.userName === "Test User", s.userName);
                driver.check("probe media slot", s.mediaSlot === "bottom", s.mediaSlot);
                driver.check("probe 24 h flag", s.use24h === false);
                driver.check("probe sounds", s.sounds === true);
                driver.check("probe wifi level", s.wifiLevel === 3, String(s.wifiLevel));
                driver.check("probe ethernet", s.ethernet === true);
                driver.check("probe wallpaper", s.wallpaper === "/w.png" && s.wallpaperVideo === "/w.mp4");
                driver.check("probe clock preset", s.clockCfg.f === "rounded");
                driver.check("probe variant reaches the appearance", Reg.screens[0].appearance.requestedId === "lerp");
                driver.check("probe tokens reach the appearance", Reg.screens[0].appearance.tokens.fontFamily === "Open Runde");
                driver.check("probe language", Qt.uiLanguage === "de", Qt.uiLanguage);
                driver.check("lock sound after grant and probe", driver.detachedWith("pw-play", "lock.wav") === 1);
                driver.check("primary lock surface", Reg.screens[0].isPrimary === true);
            });
            driver.at(600, function () {
                driver.st().pass = "secret";
                driver.st().submit();
            });
            driver.at(700, function () {
                var s = driver.st();
                driver.check("correct password sends the typed text to PAM", Reg.pam.responses.length === 1 && Reg.pam.responses[0] === "secret");
                driver.check("unlocking after success", s.unlocking === true);
                driver.check("busy false after success", s.busy === false);
                driver.check("unlock sound", driver.detachedWith("pw-play", "unlock.wav") === 1);
                driver.check("typed password is cleared on success", s.pass === "");
            });
            driver.at(1120, function () {
                driver.check("sentinel removed after the exit animation", driver.lastSentinelWant() === "off");
                driver.check("session lock released", Reg.session.locked === false);
                driver.check("state stopping after unlock", driver.ipcState() === "stopping", driver.ipcState());
            });
            driver.expectShellQuit(4000);
        },

        "pam-failed": function () {
            driver.at(300, function () { Reg.session.secure = true; });
            driver.at(400, function () {
                driver.st().pass = "wrong";
                driver.st().submit();
            });
            driver.at(650, function () {
                var s = driver.st();
                driver.check("wrong password message", s.message === "Incorrect password", s.message);
                driver.check("wrong password counts a failure", s.fails === 1, String(s.fails));
                driver.check("typed password cleared on failure", s.pass === "");
                driver.check("busy false after failure", s.busy === false);
                driver.check("still locked after failure", Reg.session.locked === true && s.unlocking === false);
                driver.check("state busy after failure", driver.ipcState() === "busy");
            });
            driver.at(4150, function () {
                driver.check("failure message clears after 3.5 s", driver.st().message === "");
            });
            driver.endDriverQuits(4200);
        },

        "pam-maxtries": function () {
            driver.at(300, function () { Reg.session.secure = true; });
            driver.at(400, function () {
                driver.st().pass = "wrong";
                driver.st().submit();
            });
            driver.at(650, function () {
                driver.check("max tries message", driver.st().message === "Too many attempts, try again shortly", driver.st().message);
                driver.check("max tries counts a failure", driver.st().fails === 1);
            });
            driver.endDriverQuits(700);
        },

        "pam-error": function () {
            driver.at(300, function () { Reg.session.secure = true; });
            driver.at(400, function () {
                driver.st().pass = "secret";
                driver.st().submit();
            });
            driver.at(650, function () {
                var s = driver.st();
                driver.check("PAM error message", s.message === "Authentication error", s.message);
                driver.check("PAM error leaves busy false", s.busy === false);
                driver.check("PAM error counts a failure", s.fails === 1);
                driver.check("PAM error does not unlock", s.unlocking === false);
            });
            driver.endDriverQuits(700);
        },

        "pam-start-fails": function () {
            driver.at(300, function () { Reg.session.secure = true; });
            driver.at(350, function () {
                driver.st().pass = "secret";
                driver.st().submit();
            });
            driver.at(450, function () {
                var s = driver.st();
                driver.check("start failure message", s.message === "Couldn't start authentication", s.message);
                driver.check("start failure leaves busy false", s.busy === false);
                driver.check("start failure counts a failure", s.fails === 1);
            });
            driver.endDriverQuits(500);
        },

        "empty-password": function () {
            driver.at(300, function () { Reg.session.secure = true; });
            driver.at(350, function () {
                driver.st().pass = "";
                driver.st().submit();
                driver.st().poke();
            });
            driver.at(450, function () {
                var s = driver.st();
                driver.check("empty submit starts PAM auth", driver.pamStarts() === 1);
                driver.check("empty submit does not auto-send blank password to prompt", Reg.pam.responses.length === 0);
                driver.check("empty submit unlocks input for PAM prompt", s.busy === false && s.awaitingResponse === true);
                driver.check("PAM prompt message is exposed", s.pamPrompt === "Password:", s.pamPrompt);
                driver.check("no failure counted while awaiting prompt", s.fails === 0 && s.message === "");
                driver.check("poke sets engaged", s.engaged === true);
                s.submit();
            });
            driver.at(550, function () {
                var s = driver.st();
                driver.check("second Enter sends empty response without restarting PAM", driver.pamStarts() === 1 && Reg.pam.responses.length === 1 && Reg.pam.responses[0] === "");
                driver.check("nullok empty response unlocks", s.unlocking === true);
            });
            driver.endDriverQuits(600);
        },

        "empty-submit-passwordless": function () {
            driver.at(300, function () { Reg.session.secure = true; });
            driver.at(350, function () {
                driver.st().pass = "";
                driver.st().submit();
            });
            driver.at(450, function () {
                var s = driver.st();
                driver.check("passwordless empty submit starts PAM once", driver.pamStarts() === 1);
                driver.check("passwordless auth sent no prompt response", Reg.pam.responses.length === 0);
                driver.check("passwordless auth unlocks", s.unlocking === true && s.busy === false);
            });
            driver.endDriverQuits(500);
        },

        "pam-2fa": function () {
            driver.at(300, function () { Reg.session.secure = true; });
            driver.at(350, function () {
                driver.st().pass = "secret";
                driver.st().submit();
            });
            driver.at(430, function () {
                var s = driver.st();
                driver.check("2fa starts PAM once", driver.pamStarts() === 1);
                driver.check("2fa forwarded initial password only once", Reg.pam.responses.length === 1 && Reg.pam.responses[0] === "secret");
                driver.check("2fa unlocks input for OTP prompt", s.busy === false && s.awaitingResponse === true);
                driver.check("2fa exposes OTP prompt", s.pamPrompt === "Verification code:", s.pamPrompt);
                driver.check("2fa respects responseVisible", s.pamResponseVisible === true);
                driver.check("2fa cleared pass before second prompt", s.pass === "");
                s.pass = "654321";
                s.submit();
            });
            driver.at(520, function () {
                var s = driver.st();
                driver.check("2fa respond did not restart PAM", driver.pamStarts() === 1);
                driver.check("2fa sent both responses in order", Reg.pam.responses.length === 2 && Reg.pam.responses[0] === "secret" && Reg.pam.responses[1] === "654321");
                driver.check("2fa resets prompt state on unlock", s.awaitingResponse === false && s.pamPrompt === "" && s.pamResponseVisible === false);
                driver.check("2fa unlocks on success", s.unlocking === true && s.busy === false);
            });
            driver.endDriverQuits(600);
        },

        "pam-2fa-failed": function () {
            driver.at(300, function () { Reg.session.secure = true; });
            driver.at(350, function () {
                driver.st().pass = "secret";
                driver.st().submit();
            });
            driver.at(430, function () {
                var s = driver.st();
                driver.check("2fa-failed awaits second prompt", s.awaitingResponse === true && s.busy === false);
                s.pass = "000000";
                s.submit();
            });
            driver.at(520, function () {
                var s = driver.st();
                driver.check("2fa-failed counts failure", s.fails === 1 && s.message === "Incorrect password", s.message);
                driver.check("2fa-failed clears interactive state", s.busy === false && s.awaitingResponse === false && s.pamPrompt === "" && s.pamResponseVisible === false);
                driver.check("2fa-failed stays locked", Reg.session.locked === true && s.unlocking === false);
            });
            driver.endDriverQuits(580);
        },

        "denied-grace": function () {
            driver.at(100, function () {
                driver.check("request waits as busy", driver.ipcState() === "busy", driver.ipcState());
                driver.check("sentinel created at request", driver.sentinelCalls().length === 1);
            });
            driver.at(2900, function () {
                driver.check("busy at 2.9 s", driver.ipcState() === "busy", driver.ipcState());
            });
            driver.at(3100, function () {
                driver.check("ready at 3.1 s", driver.ipcState() === "ready", driver.ipcState());
                driver.check("session lock request dropped", Reg.session.locked === false);
                driver.check("sentinel removed at expiry", driver.lastSentinelWant() === "off");
            });
            driver.at(3400, function () {
                Reg.session.secure = true;
            });
            driver.at(3500, function () {
                driver.check("stale grant leaves state ready", driver.ipcState() === "ready", driver.ipcState());
                Reg.session.secure = false;
            });
            driver.at(3600, function () {
                driver.check("expired request plays no lock sound", driver.detachedWith("pw-play", "lock.wav") === 0);
                driver.check("expiry does not quit by itself", Reg.session.locked === false);
            });
            driver.at(10000, function () {
                Reg.ipc.lock();
            });
            driver.at(10100, function () {
                driver.check("lock while ready is a new request", driver.ipcState() === "busy", driver.ipcState());
                driver.check("retry recreates the sentinel", driver.sentinelCalls().length === 3 && driver.lastSentinelWant() === "on");
            });
            driver.at(12900, function () {
                driver.check("retry is busy until 3 s", driver.ipcState() === "busy", driver.ipcState());
            });
            driver.at(13100, function () {
                driver.check("retry is ready again after 3 s", driver.ipcState() === "ready", driver.ipcState());
                driver.check("second expiry removes the sentinel", driver.lastSentinelWant() === "off");
            });
            driver.endDriverQuits(13200);
        },

        "secure-early": function () {
            driver.at(100, function () {
                driver.check("busy before grant", driver.ipcState() === "busy");
            });
            driver.at(1000, function () { Reg.session.secure = true; });
            driver.at(1500, function () {
                driver.check("busy after grant at 1 s", driver.ipcState() === "busy", driver.ipcState());
            });
            driver.at(2000, function () {
                Reg.ipc.lock();
                driver.check("lock while busy does nothing", driver.sentinelCalls().length === 1);
                driver.check("lock while busy keeps the lock", Reg.session.locked === true);
            });
            driver.at(3500, function () {
                driver.check("busy for the whole time", driver.ipcState() === "busy", driver.ipcState());
            });
            driver.endDriverQuits(3600);
        },

        "lost-lock": function () {
            driver.at(200, function () { Reg.session.secure = true; });
            driver.at(400, function () { Reg.session.secure = false; });
            driver.at(420, function () {
                driver.check("state stopping after loss", driver.ipcState() === "stopping", driver.ipcState());
                driver.check("loss keeps the sentinel", driver.lastSentinelWant() === "on");
            });
            driver.expectShellQuit(3000);
        },

        "regrant": function () {
            driver.at(3100, function () {
                driver.check("ready after 3 s without a grant", driver.ipcState() === "ready", driver.ipcState());
                driver.check("sentinel removed at expiry", driver.lastSentinelWant() === "off");
            });
            driver.at(3200, function () {
                Reg.ipc.lock();
            });
            driver.at(3250, function () {
                driver.check("re-arm is busy", driver.ipcState() === "busy", driver.ipcState());
                driver.check("re-arm recreates the sentinel", driver.lastSentinelWant() === "on");
            });
            driver.at(3300, function () { Reg.session.secure = true; });
            driver.at(3350, function () {
                driver.check("late grant while armed is busy", driver.ipcState() === "busy", driver.ipcState());
            });
            driver.endDriverQuits(3400);
        },

        "daemon-debug": function () {
            driver.at(100, function () {
                driver.check("daemon starts ready", driver.ipcState() === "ready", driver.ipcState());
                driver.check("daemon holds no session lock", Reg.session.locked === false);
                driver.check("daemon writes no sentinel", driver.sentinelCalls().length === 0);
                driver.check("daemon answers IPC", Reg.ipc.enabled === true);
            });
            driver.at(200, function () { Reg.ipc.lock(); });
            driver.at(300, function () {
                driver.check("lock IPC requests the session lock", Reg.session.locked === true);
                driver.check("lock IPC is busy", driver.ipcState() === "busy", driver.ipcState());
                driver.check("lock IPC writes the sentinel", driver.sentinelCalls().length === 1);
            });
            driver.at(400, function () { Reg.ipc.lock(); });
            driver.at(450, function () {
                driver.check("second lock IPC is a no-op", driver.sentinelCalls().length === 1);
            });
            driver.endDriverQuits(500);
        },

        "daemon-alone": function () {
            driver.at(100, function () {
                driver.check("daemon without debug locks at once", Reg.session.locked === true);
                driver.check("daemon without debug is busy", driver.ipcState() === "busy", driver.ipcState());
            });
            driver.endDriverQuits(300);
        },

        "preview-debug": function () {
            driver.at(300, function () {
                driver.check("one preview window per screen", Reg.windows.length === 2, String(Reg.windows.length));
                var dp2 = driver.windowFor("DP-2");
                var dp1 = driver.windowFor("DP-1");
                driver.check("preview namespace", dp2 && dp2.wlrNamespace === "lerp-lock-preview");
                driver.check("primary preview has exclusive keyboard", dp2 && dp2.wlrKeyboardFocus === WlrKeyboardFocus.Exclusive);
                driver.check("other preview has no keyboard focus", dp1 && dp1.wlrKeyboardFocus === WlrKeyboardFocus.None);
                driver.check("preview layer is overlay", dp2 && dp2.wlrLayer === WlrLayer.Overlay);
                driver.check("preview never requests the session lock", Reg.session.locked === false);
                driver.check("preview IPC is disabled", Reg.ipc.enabled === false);
                driver.check("preview writes no sentinel", driver.sentinelCalls().length === 0);
                var locks = driver.previewLocks();
                driver.check("preview LockScreens", locks.length === 2, String(locks.length));
                driver.check("preview passes appearance", locks.length === 2 && locks[0].appearance !== null && locks[1].appearance !== null);
                driver.check("primary follows focus (DP-2)", locks.length === 2 && locks[1].isPrimary === true && locks[0].isPrimary === false);
                driver.check("CLOCK override applies in debug", driver.st().clockCfg.f === "serif", JSON.stringify(driver.st().clockCfg));
                driver.check("NP wins over ART", driver.st().npMode === "lyrics", driver.st().npMode);
            });
            driver.at(1700, function () {
                driver.check("TEST_MORPH flips 12/24 h", driver.st().use24h === true);
            });
            driver.at(1800, function () {
                driver.st().pass = "secret";
                driver.st().submit();
            });
            driver.at(2000, function () {
                driver.check("preview unlocks after PAM success", driver.st().unlocking === true);
                driver.check("preview never touches the sentinel", driver.sentinelCalls().length === 0);
            });
            driver.expectShellQuit(4000);
        },

        "preview-refused": function () {
            driver.at(300, function () {
                driver.check("refused preview has no windows", Reg.windows.length === 0);
                driver.check("refused preview is a real lock", Reg.session.locked === true);
                driver.check("refused preview keeps the sentinel", driver.lastSentinelWant() === "on");
                driver.check("refused preview keeps IPC", Reg.ipc.enabled === true);
            });
            driver.endDriverQuits(400);
        },

        "env-ignored": function () {
            driver.at(300, function () {
                driver.check("ignored preview is a real lock", Reg.session.locked === true);
                driver.check("ignored preview has no windows", Reg.windows.length === 0);
                driver.check("ignored DAEMON is not a daemon", driver.ipcState() === "busy", driver.ipcState());
                driver.check("ignored CLOCK keeps the probe preset", driver.st().clockCfg.f === "rounded", JSON.stringify(driver.st().clockCfg));
                driver.check("ignored ART leaves npMode empty", driver.st().npMode === "", driver.st().npMode);
            });
            driver.endDriverQuits(400);
        },

        "no-runtime-dir": function () {
            driver.at(300, function () {
                driver.check("lock proceeds without a runtime dir", Reg.session.locked === true);
                driver.check("state is busy without a runtime dir", driver.ipcState() === "busy", driver.ipcState());
                driver.check("no sentinel without a runtime dir", driver.sentinelCalls().length === 0);
            });
            driver.endDriverQuits(400);
        },

        "media-caps": function () {
            driver.at(300, function () {
                driver.check("caps lock reported", driver.st().capsLock === true);
                driver.st().setMediaSlot("top");
                driver.st().setMediaSlot("top");
                driver.st().setMediaSlot("left");
            });
            driver.at(350, function () {
                driver.check("media slot is written once", driver.detachedWith("sh", "lerp-lock-media-slot") === 1);
                driver.check("media slot value", driver.st().mediaSlot === "top");
            });
            driver.endDriverQuits(400);
        },

        "primary-focus": function () {
            driver.at(100, function () {
                driver.check("primary unset until focus is known", Reg.screens[0].isPrimary === true);
            });
            driver.at(200, function () {
                Reg.hyprland.focusedMonitor = { name: "DP-2" };
            });
            driver.at(300, function () {
                driver.check("focus change moves the primary", Reg.screens[0].isPrimary === false);
            });
            driver.endDriverQuits(400);
        },

        "primary-unplug": function () {
            driver.at(150, function () {
                driver.check("initial primary is DP-2", driver.shellRoot.primary === "DP-2", driver.shellRoot.primary);
                driver.check("DP-1 is secondary while DP-2 is present", Reg.screens[0].isPrimary === false);
            });
            driver.at(200, function () {
                Quickshell.screens = [{ name: "DP-1" }];
            });
            driver.at(250, function () {
                driver.check("unplug re-elects surviving screen", driver.shellRoot.primary === "DP-1", driver.shellRoot.primary);
                driver.check("DP-1 becomes primary after DP-2 unplug", Reg.screens[0].isPrimary === true);
            });
            driver.endDriverQuits(350);
        },

        "pam-timeout": function () {
            driver.at(150, function () {
                driver.shellRoot.pamTimeoutMs = 80;
                Reg.session.secure = true;
            });
            driver.at(200, function () {
                driver.st().pass = "secret";
                driver.st().submit();
            });
            driver.at(380, function () {
                var s = driver.st();
                var aborted = Reg.calls.some(function (c) { return c.kind === "pam" && c.argv[0] === "abort"; });
                driver.check("PAM timeout aborts stuck context", aborted);
                driver.check("PAM timeout clears busy", s.busy === false);
                driver.check("PAM timeout clears password", s.pass === "");
                driver.check("PAM timeout shows message", s.message === "Authentication timed out — try again", s.message);
            });
            driver.endDriverQuits(450);
        }
    })

    Component.onCompleted: {
        var name = F.fixture.scenario;
        if (scenarios[name] === undefined) {
            console.log("LOCKTEST FAIL unknown scenario " + name);
            Qt.quit();
            return;
        }
        scenarios[name]();
        steps.sort(function (a, b) { return a.at - b.at; });
        startMs = Date.now();
        var comp = Qt.createComponent("shell.qml");
        if (comp.status !== Component.Ready) {
            console.log("LOCKTEST FAIL load shell.qml: " + comp.errorString());
            Qt.quit();
            return;
        }
        shellRoot = comp.createObject(driver);
        if (shellRoot === null) {
            console.log("LOCKTEST FAIL create shell.qml: " + comp.errorString());
            Qt.quit();
        }
    }

    Timer {
        id: runner
        interval: 10
        repeat: true
        running: true
        onTriggered: {
            var now = Date.now() - driver.startMs;
            while (driver.nextStep < driver.steps.length && driver.steps[driver.nextStep].at <= now) {
                var step = driver.steps[driver.nextStep];
                driver.nextStep++;
                step.fn();
            }
        }
    }

    Connections {
        target: Qt.application
        function onAboutToQuit() {
            console.log("LOCKTEST summary pass=" + driver.passes + " fail=" + driver.failures);
            console.log("LOCKTEST done");
        }
    }
}
