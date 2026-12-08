//@ pragma DropExpensiveFonts
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import Quickshell.Hyprland
import LerpSurfaceKit
import "LockSettings.js" as LockSettings
import "LockState.js" as LockState

// One-shot session locker, started as `qs -c LerpLock`. It requests the
// session lock at startup and quits after a successful unlock.
ShellRoot {
    id: shell

    readonly property bool debug: Quickshell.env("LERP_LOCK_DEBUG") === "1"
    readonly property bool compositorAuth: Quickshell.env("LERP_LOCK_COMPOSITOR_AUTH") === "1"
    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || homeDir + "/.config"
    readonly property string dataHome: Quickshell.env("XDG_DATA_HOME") || homeDir + "/.local/share"
    readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || (homeDir !== "" ? homeDir + "/.local/state" : "")

    readonly property var debugOnlyNames: ["PREVIEW", "DAEMON", "PREVIEW_KB", "TEST_MORPH", "CLOCK", "NP", "ART"]

    function debugEnv(name) {
        return debug ? (Quickshell.env("LERP_LOCK_" + name) || "") : "";
    }

    function logIgnoredEnv() {
        if (debug) return;
        for (var i = 0; i < debugOnlyNames.length; i++) {
            var n = debugOnlyNames[i];
            if (Quickshell.env("LERP_LOCK_" + n)) console.log("[lock] ignoring LERP_LOCK_" + n + ": LERP_LOCK_DEBUG is not 1");
        }
    }

    readonly property bool wantPreview: debugEnv("PREVIEW") === "1"
    readonly property bool wantDaemon: debugEnv("DAEMON") === "1"
    readonly property bool previewKb: debugEnv("PREVIEW_KB") === "1"
    readonly property bool testMorph: debugEnv("TEST_MORPH") === "1"
    readonly property string clockText: debugEnv("CLOCK")
    readonly property bool clockOverride: clockText !== ""
    readonly property string npText: debugEnv("NP")
    readonly property string artText: debugEnv("ART")

    property bool booted: false
    property bool ipcEnabled: false
    property bool preview: false
    property bool daemon: false
    property string runtimeDir: ""
    property string primary: ""
    property bool requested: false
    property double requestedAt: 0
    property bool everSecured: false
    property bool probeDone: false
    property bool lockSoundDone: false
    property var sentinelWritten: null
    property var nativeCaps: null
    property var nativeNet: null

    readonly property string runtimeFuncs: [
        'uid=$(id -u)',
        'dir_ok() {',
        '    case $1 in /*) ;; *) return 1 ;; esac',
        '    [ -d "$1" ] && [ ! -L "$1" ] || return 1',
        '    info=$(stat -c "%u %a" "$1" 2>/dev/null) || return 1',
        '    [ "${info% *}" = "$uid" ] || return 1',
        '    case ${2:-private}:${info#* } in private:*00) return 0 ;; state:*[2367]) return 1 ;; state:*) return 0 ;; esac',
        '    return 1',
        '}'
    ].join("\n")

    // Args: $1 XDG_RUNTIME_DIR, $2 user runtime base, $3 state home. Prints dir and sentinel flag.
    readonly property string bootScript: runtimeFuncs + "\n" + [
        'pick_dir() {',
        '    if dir_ok "$1"; then dir=$1; return 0; fi',
        '    if dir_ok "$2/$uid"; then dir=$2/$uid; return 0; fi',
        '    [ -n "$3" ] || return 0',
        '    [ -d "$3" ] || mkdir -p "$3" 2>/dev/null',
        '    dir_ok "$3" state || return 0',
        '    [ -d "$3/lerp" ] || mkdir "$3/lerp" 2>/dev/null',
        '    dir_ok "$3/lerp" state || return 0',
        '    [ -d "$3/lerp/run" ] || mkdir -m 700 "$3/lerp/run" 2>/dev/null',
        '    dir_ok "$3/lerp/run" && dir=$3/lerp/run',
        '}',
        'dir=; exists=0; pick_dir "$1" "$2" "$3"',
        '[ -n "$dir" ] && { [ -e "$dir/lerp-lock/locked" ] || [ -L "$dir/lerp-lock/locked" ]; } && exists=1',
        'printf "%s\\n%s\\n" "$dir" "$exists"'
    ].join("\n")

    // Args: $1 runtime dir, $2 on|off. Creates or removes the 0600 sentinel safely.
    readonly property string sentinelScript: runtimeFuncs + "\n" + [
        'dir=$1; want=$2; sub=$dir/lerp-lock; file=$sub/locked',
        'remove_owned() {',
        '    if [ -L "$1" ] || [ -f "$1" ]; then',
        '        [ "$(stat -c "%u" "$1" 2>/dev/null)" = "$uid" ] && rm -f "$1"',
        '    else [ ! -e "$1" ]; fi',
        '}',
        '[ -n "$dir" ] && dir_ok "$dir" || exit 1',
        'if [ "$want" = on ]; then',
        '    [ -e "$sub" ] || [ -L "$sub" ] || mkdir -m 700 "$sub" || exit 1',
        '    dir_ok "$sub" && remove_owned "$file" || exit 1',
        '    (umask 077; set -C; : >"$file") || exit 1',
        'elif [ -e "$sub" ] || [ -L "$sub" ]; then',
        '    dir_ok "$sub" && remove_owned "$file" || exit 1',
        'fi'
    ].join("\n")

    readonly property string wallpaperScript: [
        'cfg=$1',
        'wall=$(jq -r ".bar.wallpaperPath // empty" "$cfg/lerp/config.json" 2>/dev/null)',
        '[ -n "$wall" ] && [ -f "$wall" ] || wall=$(awww query 2>/dev/null | sed -n "s/.*image: //p" | head -n 1)',
        'video=',
        'if [ -f "$cfg/lerp/wallpaper-video" ] && [ -f "$wall" ]; then',
        '    video=$(head -n 1 "$cfg/lerp/wallpaper-video-play" 2>/dev/null)',
        '    [ -n "$video" ] || video=$(head -n 1 "$cfg/lerp/wallpaper-video" 2>/dev/null)',
        'fi',
        'printf "%s\\n%s\\n" "$wall" "$video"'
    ].join("\n")

    // Prints the 14 lines expected by LockSettings.parseSettings, in order.
    readonly property string settingsScript: [
        'cfg=$1; rt=$2; conf=$cfg/lerp/config.json',
        'name=$(getent passwd "$USER" 2>/dev/null | cut -d: -f5 | cut -d, -f1)',
        'printf "%s\\n" "${name:-$USER}"',
        'avatar=',
        'for f in "$HOME/.face" "$HOME/.face.icon" "/var/lib/AccountsService/icons/$USER"; do [ -f "$f" ] && { avatar=$f; break; }; done',
        'printf "%s\\n" "$avatar"',
        'if [ "${3:-0}" = 1 ]; then',
        '    printf "%s\\n%s\\n" "-1" "-"',
        'else',
        '    wifi=-1',
        '    if [ "$(nmcli radio wifi 2>/dev/null)" = enabled ]; then',
        '        wifi=$(nmcli -t -f ACTIVE,SIGNAL dev wifi 2>/dev/null | sed -n "s/^yes://p" | head -n 1)',
        '        [ -n "$wifi" ] || wifi=0',
        '    fi',
        '    printf "%s\\n" "$wifi"',
        '    nmcli -t -f TYPE,STATE device 2>/dev/null | grep -qx "ethernet:connected" && printf "%s\\n" eth || printf "%s\\n" -',
        'fi',
        'case $(jq -r .mediaSlot "$cfg/lerp/lock/settings.json" 2>/dev/null) in bottom) printf "%s\\n" bottom ;; *) printf "%s\\n" top ;; esac',
        'conf_out=$(jq -r \'[',
        '    (if .system.uiSounds == false then "false" else "true" end),',
        '    (if .power.lockArtBackground == false then "false" else "true" end),',
        '    (if .bar.use24h == null then "true" else (.bar.use24h | tostring) end),',
        '    (if (.system.language // "") == "" then "auto" else (.system.language | tostring) end),',
        '    ({f: .power.lockClockFont,',
        '      w: .power.lockClockWeight,',
        '      m: .power.lockClockMaterial,',
        '      d: .power.lockClockDate,',
        '      i: .power.lockClockIntensity,',
        '      c: .power.lockClockTint}',
        '     | with_entries(select(.value != null)) | tojson),',
        '    (if (.appearance.variant // "") == "" then "mac" else (.appearance.variant | tostring) end),',
        '    (if .bar.uiScaleAuto == false then "false" else "true" end),',
        '    (if (.bar.uiScaleManual | type) == "number" then (.bar.uiScaleManual | tostring) else "1" end)',
        '] | join("\\n")\' "$conf" 2>/dev/null) || conf_out=',
        '[ -n "$conf_out" ] || conf_out=$(printf "true\\ntrue\\ntrue\\nauto\\n{}\\nmac\\ntrue\\n1")',
        'ui_snd=$(printf "%s\\n" "$conf_out" | sed -n "1p")',
        'if [ "$ui_snd" != false ] && { [ -z "$rt" ] || [ ! -e "$rt/lerp-gaming.state" ]; }; then printf "%s\\n" snd; else printf "%s\\n" -; fi',
        'printf "%s\\n" "$conf_out" | sed -n "2,6p"',
        'tok=$(jq -c . "$cfg/quickshell/Mac/variants/mac/tokens.json" 2>/dev/null); [ -n "$tok" ] && printf "%s\\n" "$tok" || printf "%s\\n" "{}"',
        'printf "%s\\n" "$conf_out" | sed -n "7,8p"'
    ].join("\n")

    readonly property string capsScript: 'hyprctl devices -j 2>/dev/null | jq -r "[.keyboards[] | select(.main == true)][0].capsLock"'

    // Arguments: $1 the lock settings directory, $2 the media slot.
    readonly property string mediaSlotScript: 'mkdir -p "$1" && printf "{\\n  \\"mediaSlot\\": \\"%s\\"\\n}\\n" "$2" >"$1/settings.json"'

    readonly property string npMode: npText !== "" ? npText : (artText === "1" ? "art" : "")

    QtObject {
        id: lockState

        property date now: new Date()
        property string wallpaper: ""
        property string wallpaperVideo: ""
        property string userName: Quickshell.env("USER") || ""
        property string avatar: ""
        property int wifiLevel: -1
        property bool ethernet: false
        property string pass: ""
        property bool busy: false
        property int fails: 0
        property string message: ""
        property bool engaged: false
        property bool unlocking: false
        property string mediaSlot: "top"
        property bool capsLock: false
        property bool use24h: true
        property var clockCfg: LockSettings.jsonObject(shell.clockText)
        property bool artBg: true
        property bool sounds: false
        property string npMode: shell.npMode
        property bool uiScaleAuto: true
        property real uiScaleManual: 1.0

        function poke() {
            engaged = true;
            engageTimer.restart();
        }

        function failure(msg) {
            pass = "";
            message = msg;
            fails += 1;
            messageTimer.restart();
        }

        function submit() {
            if (busy || unlocking || pass === "") return;
            busy = true;
            message = "";
            if (pam.start() === false) {
                busy = false;
                failure("Couldn't start authentication");
            }
        }

        function checkCaps() {
            if (shell.nativeCaps) {
                capsLock = shell.nativeCaps.active;
                return;
            }
            if (!capsProc.running) capsProc.running = true;
        }

        function setMediaSlot(value) {
            if (value === mediaSlot || (value !== "top" && value !== "bottom")) return;
            mediaSlot = value;
            Quickshell.execDetached(["sh", "-c", shell.mediaSlotScript, "lerp-lock-media-slot", shell.configHome + "/lerp/lock", value]);
        }

        function sound(name) {
            if (!sounds) return;
            Quickshell.execDetached(["pw-play", "--volume=0.7", shell.dataHome + "/sounds/lerp/" + name + ".wav"]);
        }
    }

    function isPrimaryScreen(screen) {
        return primary === "" || !screen || screen.name === primary;
    }

    function pickPrimary() {
        var m = Hyprland.focusedMonitor;
        if (primary === "" && m && m.name) primary = m.name;
    }

    function stateName() {
        return LockState.stateName(requested, Date.now() - requestedAt, sessionLock.secure, everSecured);
    }

    function requestLock() {
        if (requested) return;
        requested = true;
        requestedAt = Date.now();
        syncSentinel();
    }

    function expireRequest() {
        if (sessionLock.secure || everSecured) return;
        console.log("[lock] session lock not granted: ready for retry");
        requested = false;
        syncSentinel();
    }

    function syncSentinel() {
        if (!booted || preview || runtimeDir === "") return;
        var owed = LockState.sentinelOwed(requested, Date.now() - requestedAt, sessionLock.secure, everSecured);
        if (owed === sentinelWritten) return;
        sentinelWritten = owed;
        Quickshell.execDetached(["sh", "-c", sentinelScript, "lerp-lock-sentinel", runtimeDir, owed ? "on" : "off"]);
    }

    function playLockSound() {
        if (lockSoundDone || preview || !probeDone || !sessionLock.secure) return;
        lockSoundDone = true;
        lockState.sound("lock");
    }

    function beginUnlock() {
        lockState.unlocking = true;
        lockState.sound("unlock");
        unlockTimer.restart();
    }

    function finishUnlock() {
        if (preview) {
            Qt.quit();
            return;
        }
        requested = false;
        syncSentinel();
        quitTimer.restart();
    }

    function finishBoot(text) {
        var lines = text.split("\n");
        runtimeDir = lines[0] || "";
        var lockOwed = (lines[1] || "").trim() === "1";
        if (runtimeDir === "") console.log("[lock] no safe runtime dir: crash recovery disabled");
        if (lockOwed && wantPreview) console.log("[lock] preview refused: a lock is already owed");
        preview = !compositorAuth && wantPreview && !lockOwed;
        daemon = !compositorAuth && wantDaemon && !lockOwed && !preview;
        ipcEnabled = !preview;
        booted = true;
        lockState.checkCaps();
        wallpaperProc.running = true;
        settingsProc.running = true;
        if (!daemon && !preview) requestLock();
    }

    // Optional QML bridges: standalone/recovery launches still lock when a module is absent.
    function createOptionalBridge(qmlSource, name) {
        try {
            var bridge = Qt.createQmlObject(qmlSource, shell, name);
            if (bridge && bridge.available) return bridge;
            if (bridge) bridge.destroy();
        } catch (e) {}
        return null;
    }

    function syncNativeNet() {
        if (!nativeNet) return;
        lockState.wifiLevel = LockSettings.wifiLevel(String(nativeNet.wifiSignal));
        lockState.ethernet = nativeNet.ethernet === true;
    }

    function initNativeBridges() {
        nativeCaps = createOptionalBridge(
            'import QtQml; import LerpSystem; QtObject { readonly property bool available: CapsLock.available; readonly property bool active: CapsLock.active }',
            "capsLockBridge");
        if (nativeCaps) lockState.capsLock = nativeCaps.active;

        nativeNet = createOptionalBridge([
            'import QtQml',
            'import Quickshell.Networking',
            'QtObject {',
            '    readonly property bool available: Networking.backend === NetworkBackendType.NetworkManager',
            '    readonly property var devices: Networking.devices && Networking.devices.values ? Networking.devices.values : []',
            '    readonly property bool ethernet: devices.some(function(d) { return d && d.type === DeviceType.Wired && d.connected === true; })',
            '    readonly property int wifiSignal: {',
            '        if (Networking.wifiEnabled !== true) return -1;',
            '        for (var i = 0; i < devices.length; i++) {',
            '            var d = devices[i];',
            '            if (!d || d.type !== DeviceType.Wifi || !d.networks || !d.networks.values) continue;',
            '            var nets = d.networks.values;',
            '            for (var j = 0; j < nets.length; j++) {',
            '                if (nets[j] && nets[j].connected === true) {',
            '                    var raw = Number(nets[j].signalStrength);',
            '                    return isFinite(raw) ? Math.max(0, Math.round(raw * 100)) : 0;',
            '                }',
            '            }',
            '        }',
            '        return 0;',
            '    }',
            '}'
        ].join("\n"), "netBridge");
        syncNativeNet();
    }

    Component.onCompleted: {
        if ("watchFiles" in Quickshell) Quickshell.watchFiles = false;
        logIgnoredEnv();
        initNativeBridges();
        pickPrimary();
        bootProc.running = true;
    }

    Process {
        id: bootProc
        command: ["sh", "-c", shell.bootScript, "lerp-lock-boot", Quickshell.env("XDG_RUNTIME_DIR") || "", "/run/user", shell.stateHome]
        stdout: StdioCollector {
            onStreamFinished: shell.finishBoot(this.text)
        }
    }

    Process {
        id: wallpaperProc
        command: ["sh", "-c", shell.wallpaperScript, "lerp-lock-wallpaper", shell.configHome]
        stdout: StdioCollector {
            onStreamFinished: {
                var text = this.text;
                var w = LockSettings.parseWallpaper(text);
                lockState.wallpaper = w.wallpaper;
                lockState.wallpaperVideo = w.video;
            }
        }
    }

    Process {
        id: settingsProc
        command: ["sh", "-c", shell.settingsScript, "lerp-lock-settings", shell.configHome, shell.runtimeDir, shell.nativeNet ? "1" : "0"]
        stdout: StdioCollector {
            onStreamFinished: {
                var text = this.text;
                var s = LockSettings.parseSettings(text);
                if (s.userName !== "") lockState.userName = s.userName;
                lockState.avatar = s.avatar;
                if (!shell.nativeNet) {
                    lockState.wifiLevel = s.wifiLevel;
                    lockState.ethernet = s.ethernet;
                }
                lockState.mediaSlot = s.mediaSlot;
                lockState.sounds = s.sounds;
                lockState.artBg = s.artBg;
                lockState.use24h = s.use24h;
                Qt.uiLanguage = s.uiLanguage;
                if (!shell.clockOverride) lockState.clockCfg = s.clockCfg;
                lockState.uiScaleAuto = s.uiScaleAuto;
                lockState.uiScaleManual = s.uiScaleManual;
                appearance.requestedId = s.variant;
                appearance.tokens = s.tokens;
                shell.probeDone = true;
                shell.playLockSound();
            }
        }
    }

    Process {
        id: capsProc
        command: ["sh", "-c", shell.capsScript, "lerp-lock-caps"]
        stdout: StdioCollector {
            onStreamFinished: lockState.capsLock = this.text.trim() === "true"
        }
    }

    Timer {
        id: clockTimer
        interval: 60000 - (Date.now() % 60000)
        running: true
        onTriggered: {
            lockState.now = new Date();
            interval = 60000 - (Date.now() % 60000);
            restart();
        }
    }

    Connections {
        target: shell.nativeNet
        function onWifiSignalChanged() { shell.syncNativeNet(); }
        function onEthernetChanged() { shell.syncNativeNet(); }
    }

    Connections {
        target: shell.nativeCaps
        function onActiveChanged() { lockState.capsLock = shell.nativeCaps.active; }
    }

    Timer {
        id: capsTimer
        interval: 700
        repeat: true
        running: shell.booted && !shell.nativeCaps
        onTriggered: lockState.checkCaps()
    }

    Timer {
        id: morphTimer
        interval: 1500
        repeat: true
        running: shell.preview && shell.testMorph
        onTriggered: lockState.use24h = !lockState.use24h
    }

    Timer {
        id: primaryTimer
        interval: 400
        running: shell.primary === ""
        onTriggered: if (shell.primary === "" && Quickshell.screens.length > 0) shell.primary = Quickshell.screens[0].name
    }

    Timer {
        id: graceTimer
        interval: LockState.graceMs
        running: shell.requested && !sessionLock.secure && !shell.everSecured
        onTriggered: shell.expireRequest()
    }

    Timer { id: unlockTimer; interval: 430; onTriggered: shell.finishUnlock() }
    Timer { id: quitTimer; interval: 150; onTriggered: Qt.quit() }
    Timer { id: messageTimer; interval: 3500; onTriggered: lockState.message = "" }

    Timer {
        id: engageTimer
        interval: 9000
        onTriggered: if (lockState.pass === "" && !lockState.busy) lockState.engaged = false
    }

    Connections {
        target: Hyprland
        function onFocusedMonitorChanged() { shell.pickPrimary(); }
    }

    LockAppearance { id: appearance }

    SurfaceFonts {}

    // Probe available PAM service/directory so locking works on distros without
    // /etc/pam.d/hyprlock or with usr-merged /usr/lib/pam.d (e.g. openSUSE, Fedora).
    property string pamConfig: "login"
    property string pamDirectory: "/etc/pam.d"
    Process {
        id: pamProbe
        running: true
        command: [
            "sh", "-c",
            "for s in lerp-lock hyprlock login system-auth common-auth; do " +
            "for d in /etc/pam.d /usr/lib/pam.d; do " +
            "if [ -r \"$d/$s\" ]; then printf '%s\\t%s\\n' \"$d\" \"$s\"; exit 0; fi; " +
            "done; done"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var line = text.trim();
                var tab = line.indexOf("\t");
                if (tab > 0) {
                    shell.pamDirectory = line.substring(0, tab);
                    shell.pamConfig = line.substring(tab + 1);
                }
            }
        }
    }

    PamContext {
        id: pam
        config: shell.pamConfig
        configDirectory: shell.pamDirectory
        onPamMessage: if (pam.responseRequired) pam.respond(lockState.pass)
        onCompleted: result => {
            lockState.busy = false;
            if (result === PamResult.Success) {
                shell.beginUnlock();
            } else {
                lockState.failure(result === PamResult.MaxTries
                    ? "Too many attempts, try again shortly"
                    : "Incorrect password");
            }
        }
        onError: {
            lockState.busy = false;
            lockState.failure("Authentication error");
        }
    }

    IpcHandler {
        target: "lockscreen"
        enabled: shell.ipcEnabled

        function state(): string {
            return shell.stateName();
        }

        function lock() {
            if (shell.stateName() === "ready") shell.requestLock();
        }
    }

    WlSessionLock {
        id: sessionLock
        locked: shell.requested && !shell.preview
        onSecureChanged: {
            if (secure && shell.requested) {
                shell.everSecured = true;
                shell.playLockSound();
            } else if (!secure && shell.everSecured && shell.requested && !lockState.unlocking) {
                console.log("[lock] lost the session lock: quitting");
                quitTimer.restart();
            }
            shell.syncSentinel();
        }

        WlSessionLockSurface {
            id: lockSurface
            color: "transparent"

            LockScreen {
                anchors.fill: parent
                st: lockState
                appearance: appearance
                isPrimary: shell.isPrimaryScreen(lockSurface.screen)
            }
        }
    }

    Repeater {
        model: shell.preview ? Quickshell.screens : []

        delegate: PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "lerp-lock-preview"
            WlrLayershell.keyboardFocus: shell.previewKb && shell.isPrimaryScreen(win.screen) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            LockScreen {
                anchors.fill: parent
                st: lockState
                appearance: appearance
                isPrimary: shell.isPrimaryScreen(win.screen)
            }
        }
    }
}
