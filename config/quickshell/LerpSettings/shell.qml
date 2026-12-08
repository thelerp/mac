//@ pragma AppId org.lerp.Settings
//@ pragma DropExpensiveFonts
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import UI
import LerpFiles
import LerpSystem
import "settings" as SettingsUI
import LerpCore.I18n
import LerpCore.Paths

ShellRoot {
    id: root

    // Require LERP_SETTINGS_READ_ONLY=1 from the launcher; otherwise cover the window.
    readonly property bool storeGuarded: Quickshell.env("LERP_SETTINGS_READ_ONLY") === "1"
    readonly property url glassShaderUrl: Qt.resolvedUrl("liquidglass.frag.qsb")
    readonly property real glassBlur: SettingsFacade.glass.blur === undefined ? 5 : SettingsFacade.glass.blur
    readonly property real glassBlurPx: Math.min(100, Math.max(0, 1.4 * glassBlur))
    property bool compositorBlurOn: true
    property int _blurProbeId: 0

    function probeCompositorBlur() {
        var sock = Hyprland.requestSocketPath;
        if (!sock) return;
        if (_blurProbeId > 0) HyprlandRequest.cancel(_blurProbeId);
        _blurProbeId = HyprlandRequest.requestAsync(sock, "getoption decoration:blur:enabled");
    }

    function applyLanguage() {
        var lang = SettingsFacade.system ? SettingsFacade.system.language : "auto";
        Qt.uiLanguage = (!lang || lang === "auto") ? "" : String(lang);
    }

    FontLoader { source: "assets/fonts/OpenRunde-Regular.otf" }
    FontLoader { source: "assets/fonts/OpenRunde-Semibold.otf" }

    Binding { target: Theme; property: "dark"; value: SettingsFacade.bar.darkMode !== false; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "accent"; value: SettingsFacade.bar.accent || "#0a84ff"; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "fontFamily"; value: SettingsFacade.bar.fontFamily || "Inter"; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "reduceMotion"; value: SettingsFacade.bar.reduceMotion === true; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "reduceTransparency"; value: SettingsFacade.glass.reduceTransparency === true; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "space"; value: SettingsFacade.tokens.space || ({ xs: 4, sm: 8, md: 12, lg: 16, xl: 24, xxl: 32 }); restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "radius"; value: SettingsFacade.tokens.radius || ({ sm: 8, md: 12, lg: 18, xl: 22, pill: 999 }); restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "motion"; value: SettingsFacade.tokens.motion || ({ fast: 120, base: 180, slow: 280, easeOut: "OutCubic", easeInOut: "InOutCubic" }); restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "type"; value: SettingsFacade.tokens.type || ({ caption: 10, small: 11, body: 13, title: 15, large: 18 }); restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "trafficLights"; value: SettingsFacade.appearance && SettingsFacade.appearance.trafficLights === "flat" ? "flat" : "liquid"; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "iconStyle"; value: SettingsFacade.appearance && SettingsFacade.appearance.iconStyle ? SettingsFacade.appearance.iconStyle : "default"; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "highContrast"; value: SettingsFacade.bar.highContrast === true; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "glassEnabled"; value: SettingsFacade.glassMode() !== "none"; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "glassStyle"; value: SettingsFacade.glassMode(); restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "glassBlur"; value: SettingsFacade.glassBlurOn() && root.compositorBlurOn; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "glassBlurPx"; value: root.glassBlurPx; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "glassBlurAmount"; value: (SettingsFacade.glassBlurOn() && root.compositorBlurOn) ? Math.min(1, root.glassBlurPx / 64) : 0; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "glassShaderUrl"; value: root.glassShaderUrl; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "glassLiquid"; value: SettingsFacade.glass.liquid !== undefined ? SettingsFacade.glass.liquid : 1.0; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "glassRim"; value: SettingsFacade.glass.rim !== undefined ? SettingsFacade.glass.rim : 0.45; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "glassGrain"; value: SettingsFacade.glass.grain !== undefined ? SettingsFacade.glass.grain : 0.015; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "glassTint"; value: SettingsFacade.glass.opacity !== undefined ? SettingsFacade.glass.opacity : 0.42; restoreMode: Binding.RestoreNone }

    BarFacade {
        id: barFacade
        store: SettingsFacade
        settingsWindow: prefsWindow
        eagerBackends: false
    }

    DockFacade {
        id: dockFacade
        store: SettingsFacade
        bar: barFacade
        settingsWindow: prefsWindow
        eagerRefresh: false
    }

    readonly property string windowStatePath: Paths.state("lerp/settings-window.json")

    FileView {
        id: windowStateFile
        path: root.windowStatePath
        printErrors: false
        onLoaded: {
            try {
                var s = JSON.parse(text());
                var w = Number(s.width), h = Number(s.height);
                if (isFinite(w) && isFinite(h) && w >= 400 && h >= 300) {
                    prefsWindow.userWidth = Math.round(w);
                    prefsWindow.userHeight = Math.round(h);
                    prefsWindow.applyScaledSize();
                }
            } catch (e) {}
        }
    }

    SettingsUI.SettingsWindow {
        id: prefsWindow
        dock: dockFacade
        store: SettingsFacade
        compositorBlurOn: root.compositorBlurOn
        visible: true

        onVisibleChanged: if (visible) root.probeCompositorBlur()
        onActiveChanged: if (active) root.probeCompositorBlur()

        onUserSizeChanged: (w, h) => {
            var payload = JSON.stringify({ width: w, height: h });
            AtomicFile.write(root.windowStatePath, payload + "\n");
        }

        Component.onCompleted: {
            root.applyLanguage();
            if (!root.storeGuarded)
                console.error("[settings] started without LERP_SETTINGS_READ_ONLY=1; settings are blocked");
            var pane = Quickshell.env("LERP_SETTINGS_PANE") || "general";
            openRoute(pane);
            if (routeId === "") openRoute("general");
        }

        Rectangle {
            anchors.fill: parent
            z: 5000
            visible: !root.storeGuarded
            color: Qt.rgba(0, 0, 0, 0.72)

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                hoverEnabled: true
            }
            Column {
                anchors.centerIn: parent
                width: Math.min(parent.width - 80, 460)
                spacing: 10
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    color: "white"
                    font.pixelSize: Theme.type.large
                    text: I18n.tr("Settings is read-only")
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    color: "white"
                    font.pixelSize: Theme.type.body
                    text: I18n.tr("This window was started without its read-only store guard. Start Settings with lerp-settings to change anything.")
                }
                Button {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: I18n.tr("Quit")
                    onClicked: Qt.quit()
                }
            }
        }
    }

    Timer {
        id: blurProbeDelay
        interval: 250
        onTriggered: root.probeCompositorBlur()
    }

    Connections {
        target: HyprlandRequest
        function onFinished(requestId, reply, ok) {
            if (requestId !== root._blurProbeId) return;
            root._blurProbeId = 0;
            if (!ok) return;
            var s = String(reply || "");
            if (s.indexOf("bool: false") >= 0 || s.indexOf("int: 0") >= 0)
                root.compositorBlurOn = false;
            else if (s.indexOf("bool: true") >= 0 || s.indexOf("int: 1") >= 0)
                root.compositorBlurOn = true;
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            var n = event.name;
            if (n === "configreloaded") root.probeCompositorBlur();
            else if (n === "fullscreen") blurProbeDelay.restart();
        }
    }

    Connections {
        target: SettingsFacade
        function onGenerationChanged() {
            root.applyLanguage();
            root.probeCompositorBlur();
        }
    }

    // Inert unless tools/capture.sh sets LERP_SETTINGS_CAPTURE.
    Loader {
        active: Quickshell.env("LERP_SETTINGS_CAPTURE") !== null && Quickshell.env("LERP_SETTINGS_CAPTURE") !== ""
        sourceComponent: SettingsUI.CaptureRunner { window: prefsWindow }
    }

    IpcHandler {
        target: "settingsapp"
        function open(): void {
            prefsWindow.visible = true;
            prefsWindow.requestActivate();
        }
        function close(): void { prefsWindow.visible = false; }
        function toggle(): void { if (prefsWindow.visible) close(); else open(); }
        function pane(id: string): void { prefsWindow.openRoute(id); open(); }
    }

    Component.onCompleted: {
        if ("watchFiles" in Quickshell && Quickshell.env("LERP_DEV_WATCH") !== "1")
            Quickshell.watchFiles = false;
        root.probeCompositorBlur();
    }

    // Exit after 60s hidden to free RAM while keeping quick re-opens instant via IPC.
    Timer {
        interval: 60000
        running: !prefsWindow.visible && !Quickshell.env("LERP_SETTINGS_CAPTURE")
        onTriggered: Qt.quit()
    }
}
