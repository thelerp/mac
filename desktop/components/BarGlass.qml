import QtQuick
import Quickshell
import Quickshell.Io
import Lerp.Core

Scope {
    id: s
    required property var host
    property string glassState: "idle" // idle -> building -> ready | failed
    readonly property bool glassBlurActive: {
        void Settings.generation;
        return GlassPolicy.mode === "frost" && !s.host.gaming;
    }
    readonly property string glassShaderSrc: Paths.fromFileUrl(Qt.resolvedUrl("../liquidglass.frag"))
    readonly property string glassShaderOut: Paths.config("lerp/liquidglass.frag.qsb")
    readonly property url glassShaderUrl: Paths.fileUrl(glassShaderOut)

    readonly property int glassMaxAttempts: 3
    property int glassAttempts: 0

    onGlassStateChanged: console.log("[bar-glass] state:", glassState)
    function startGlass() {
        if (GlassPolicy.mode === "none") return;
        if (glassState === "ready" || glassState === "building") return;
        if (glassAttempts >= glassMaxAttempts) return;
        glassAttempts++;
        glassState = "building";
        qsbProc.running = true;
        if (host.hub) host.hub.refreshWallpaper();
    }
    Connections {
        target: GlassPolicy
        function onModeChanged() { s.glassAttempts = 0; if (s.glassState === "failed") s.startGlass(); }
    }
    Timer { id: glassRetry; interval: 5000; onTriggered: s.startGlass() }
    Process {
        id: qsbProc
        command: ["sh", "-c",
            "mkdir -p \"$(dirname \"$2\")\"; "
            + "if command -v flock >/dev/null 2>&1; then exec 9>\"$2.lock\"; flock 9; fi; "
            + "if [ -f \"$2\" ] && [ \"$2\" -nt \"$1\" ]; then exit 0; fi; "
            + "for q in qsb qsb6 qsb-qt6 /usr/lib/qt6/bin/qsb /usr/lib64/qt6/bin/qsb /usr/lib/qt/bin/qsb; do "
            + "  if command -v \"$q\" >/dev/null 2>&1; then \"$q\" --qt6 -o \"$2\" \"$1\" && exit 0; fi; "
            + "done; "
            + "[ -f \"$1.qsb\" ] && cp \"$1.qsb\" \"$2\" && exit 0; "
            + "[ -f \"${XDG_CONFIG_HOME:-$HOME/.config}/lerp/liquidglass.frag.qsb\" ] && cp \"${XDG_CONFIG_HOME:-$HOME/.config}/lerp/liquidglass.frag.qsb\" \"$2\" && exit 0; "
            + "exit 1",
            "sh", s.glassShaderSrc, s.glassShaderOut]
        stderr: StdioCollector { onStreamFinished: if (text.trim() !== "") console.log("[bar-glass] qsb:", text.trim()) }
        onExited: (code, status) => {
            if (code === 0) { s.glassAttempts = 0; s.glassState = "ready"; return; }
            s.glassState = "failed";
            if (s.glassAttempts < s.glassMaxAttempts) glassRetry.restart();
        }
    }

    readonly property var wallpaperMap: host.hub ? host.hub.wallpaperMap : ({})
    function wallpaperFor(screenName) {
        var p = host.wallpaperPath !== "" ? host.wallpaperPath
              : (wallpaperMap["wallpaper.monitors." + screenName] || wallpaperMap["wallpaper.last"]
                 || wallpaperMap["wallpaper.default"] || "");
        if (p.indexOf("~/") === 0) p = Quickshell.env("HOME") + p.substring(1);
        return p;
    }
    property color wallpaperAccent: "#8A9AB5"
    property string wallpaperAccentFor: ""
    readonly property color menuBorderColor: {
        var c = wallpaperAccent;
        var h = c.hslHue < 0 ? 0 : c.hslHue, sat = c.hslSaturation, l = c.hslLightness;
        var s2 = sat < 0.06 ? sat : Math.max(0.28, Math.min(0.75, sat));
        var l2 = host.panelDarkMode ? Math.max(0.66, Math.min(0.86, l * 0.5 + 0.50))
                                    : Math.max(0.30, Math.min(0.52, l * 0.5 + 0.05));
        return Qt.hsla(h, s2, l2, 1);
    }
    property string screenName: ""
    readonly property string dominantWallpaperPath: {
        var screens = Quickshell.screens;
        var primary = host && typeof host.primaryScreen === "function" ? host.primaryScreen() : DisplayService.primaryScreen();
        var target = s.screenName
            || (host && host.modelData && host.modelData.name ? host.modelData.name : "")
            || (host && host.screenName ? host.screenName : "")
            || (primary && primary.name ? primary.name : "")
            || (screens && screens.length ? screens[0].name : "");
        var p = s.wallpaperFor(target);
        return p !== "" ? p : WallpaperService.wallpaperPath;
    }

    property url accentSource: ""
    property string accentPendingPath: ""
    function restartAccentSample() { accentTimer.restart(); }
    function sampleWallpaperColor() { restartAccentSample(); }
    Timer {
        id: accentTimer
        interval: 80
        onTriggered: {
            var p = Paths.fromFileUrl(s.dominantWallpaperPath);
            if (p === "") return;
            s.accentPendingPath = p;
            s.accentSource = "";
            Qt.callLater(function () { s.accentSource = Paths.fileUrl(p); });
        }
    }
    ColorQuantizer {
        id: accentQuantizer
        source: s.accentSource
        depth: 0
        rescaleSize: 64
        onColorsChanged: {
            if (colors.length === 0) return;
            s.wallpaperAccent = colors[0];
            s.wallpaperAccentFor = s.accentPendingPath;
        }
    }
    Connections {
        target: s.host
        function onWallpaperPathChanged() { s.restartAccentSample(); }
        function onWallpaperMapChanged() { s.restartAccentSample(); }
        function onDominantWallpaperPathChanged() { s.restartAccentSample(); }
    }
    Connections {
        target: WallpaperService
        function onWallpaperApplied() { s.restartAccentSample(); }
    }
    Component.onCompleted: accentTimer.start()
}
