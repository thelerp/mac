//@ pragma DropExpensiveFonts
import QtQuick
import Quickshell
import UI
import "components"
import LerpCore

ShellRoot {
    FontLoader { id: uiFontLoader; source: Qt.resolvedUrl("assets/fonts/OpenRunde-Regular.otf") }
    FontLoader { id: uiBoldFontLoader; source: Qt.resolvedUrl("assets/fonts/OpenRunde-Semibold.otf") }

    // Theme tokens come from Settings unless an active theme plugin overrides them.
    Binding { target: Theme; property: "dark"; value: Settings.bar.darkMode !== false; when: !pluginTheme.themeActive; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "accent"; value: Settings.bar.accent || "#0a84ff"; when: !pluginTheme.themeActive; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "fontFamily"; value: Settings.bar.fontFamily || "Inter"; when: !pluginTheme.themeActive; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "reduceMotion"; value: Settings.bar.reduceMotion === true; when: !pluginTheme.themeActive; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "reduceTransparency"; value: Settings.glass.reduceTransparency === true; when: !pluginTheme.themeActive; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "highContrast"; value: Settings.bar.highContrast === true; when: !pluginTheme.themeActive; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "space"; value: Settings.tokens.space || (Settings.defaultTokens() || ({})).space; when: !pluginTheme.themeActive; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "radius"; value: Settings.tokens.radius || (Settings.defaultTokens() || ({})).radius; when: !pluginTheme.themeActive; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "motion"; value: Settings.tokens.motion || (Settings.defaultTokens() || ({})).motion; when: !pluginTheme.themeActive; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "type"; value: Settings.tokens.type || (Settings.defaultTokens() || ({})).type; when: !pluginTheme.themeActive; restoreMode: Binding.RestoreNone }
    Binding { target: GlassPolicy; property: "gaming"; value: GamingService.gaming }
    Binding { target: Theme; property: "glassEnabled"; value: GlassPolicy.enabled }
    Binding { target: Theme; property: "glassStyle"; value: GlassPolicy.mode }
    Binding { target: Theme; property: "trafficLights"; value: Settings.appearance && Settings.appearance.trafficLights === "flat" ? "flat" : "liquid" }
    Binding { target: Theme; property: "iconStyle"; value: Settings.appearance && Settings.appearance.iconStyle ? String(Settings.appearance.iconStyle) : "default"; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "iconTintShaderUrl"; value: Qt.resolvedUrl("icontint.frag.qsb"); restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "glassBlur"; value: GlassPolicy.blurOn }
    Binding { target: Theme; property: "glassBlurPx"; value: GlassPolicy.glassBlurPx }
    Binding { target: Theme; property: "glassBlurAmount"; value: GlassPolicy.glassBlurAmount }
    Binding { target: Theme; property: "glassShaderUrl"; value: GlassPolicy.shaderUrl }
    Binding { target: Theme; property: "glassLiquid"; value: GlassPolicy.liquid }
    Binding { target: Theme; property: "glassRim"; value: GlassPolicy.rim }
    Binding { target: Theme; property: "glassGrain"; value: GlassPolicy.grain }
    Binding { target: Theme; property: "glassTint"; value: GlassPolicy.opacity }
    Binding { target: Theme; property: "glassCompositorRim"; value: GlassPolicy.nativeLiquid }
    Binding { target: Theme; property: "glassBorder"; value: shellDock.bar && shellDock.bar.menuBorderColor ? shellDock.bar.menuBorderColor : "#8A9AB5" }

    ShellState {
        id: sharedHub
        bar: shellBar
        dock: shellDock
        desktop: desktopIcons
        windowCapture: shellDock.windowCapture
        boldFontFamily: uiBoldFontLoader.status === FontLoader.Ready ? uiBoldFontLoader.name : "Open Runde Semibold"
    }

    Binding { target: WallpaperService; property: "monData"; value: sharedHub.monData }
    Binding { target: WallpaperService; property: "glassClients"; value: sharedHub.glassClients }

    function openSettingsApp(pane) {
        if (!shellDock.settingsEnabled) return;
        var id = (pane === undefined || pane === "") ? "general" : String(pane);
        Quickshell.execDetached([Paths.bin("lerp-settings"), "--pane", id]);
    }
    function toggleSettingsApp() {
        if (!shellDock.settingsEnabled) return;
        Quickshell.execDetached([Paths.bin("lerp-settings"), "--toggle"]);
    }

    Connections {
        target: Surfaces
        function onAboutRequested() { openSettingsApp("about"); }
        function onSettingsRequested(pane) { openSettingsApp(pane); }
        function onSettingsToggleRequested() { toggleSettingsApp(); }
        function onFilesRequested(path) { DesktopToolsService.openPath(path); }
    }

    GlobalShortcuts {
        id: globalShortcuts
        onSpotlightRequested: shellBar.search()
        onSpotlightPanelRequested: function(mode) { shellBar.spotOpen(mode); }
        onAppsGridCloseRequested: shellBar.spotCloseApps()
        onNotificationsToggleRequested: shellBar.notifPopToggle()
    }

    Instantiator {
        model: Plugins.panels
        delegate: Component {
            PluginPanel { descriptor: modelData }
        }
    }

    Instantiator {
        model: Plugins.overlays
        delegate: Component {
            PluginOverlay { descriptor: modelData }
        }
    }

    Instantiator {
        model: Plugins.menus
        delegate: Component {
            PluginMenu { descriptor: modelData }
        }
    }

    PluginCommands { id: pluginCommands }
    PluginSearchProviders { id: pluginSearchProviders }
    PluginControlTiles { id: pluginControlTiles }
    PluginService { id: pluginServices }
    PluginIpc { id: pluginIpc }
    PluginTheme { id: pluginTheme; themeTarget: Theme }
    Idle { id: idle }

    TitleBars { id: titleBars }
    Bar { id: shellBar; hub: sharedHub }
    Dock { id: shellDock; hub: sharedHub; bar: shellBar }
    SettingsIpc { id: settingsIpc; dock: shellDock }
    LiveStateIpc { id: liveStateIpc }
    Desktop { id: desktopIcons; hub: sharedHub }
    PolkitApp { id: polkitAgent; hub: sharedHub }
    GlobalShortcutsDialog { id: globalShortcutsDialog }
    ScreenShareDialog { id: screenShareDialog }
    DeferredLoader {
        wantOpen: ForceQuitService.open
        ForceQuitDialog {}
    }
    AppChooserDialog { id: appChooserDialog }
    DeferredLoader {
        wantOpen: StorageService.open
        VolumeUnlockDialog {}
    }

    Binding { target: Variant; property: "variantsBaseUrl"; value: String(Qt.resolvedUrl("variants")).replace(/\/+$/, "") }

    Component.onCompleted: {
        if ("watchFiles" in Quickshell && Quickshell.env("LERP_DEV_WATCH") !== "1")
            Quickshell.watchFiles = false;
        void AppearanceService.darkMode;
        void BrightnessService.brightness;
        void GamingService.gaming;
        void HyprConfigService.windowPlacementSupported;
        void WorkspaceService.wsIds;
        void SwitcherService.swOpen;
        void OverviewService.open;
        console.log("[theme] tokens ready:", Theme.dark ? "dark" : "light", Theme.base + "ms", "accent", Theme.accent)
        Plugins.commandHost = pluginCommands;
        Plugins.searchHost = pluginSearchProviders;
        Plugins.controlTileHost = pluginControlTiles;
    }

    PluginControlIpc {
        commandHost: pluginCommands
        serviceHost: pluginServices
        searchHost: pluginSearchProviders
        controlTileHost: pluginControlTiles
        themeHost: pluginTheme
    }
    SurfaceIpc {
        bar: shellBar
        dock: shellDock
    }
}
