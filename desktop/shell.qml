//@ pragma DropExpensiveFonts
import QtQuick
import Quickshell
import UI
import "components"
import Lerp.Core
import Look.Surface

ShellRoot {
    id: root
    SurfaceFonts { id: surfaceFonts }

    // Theme tokens come from Settings unless an active theme plugin overrides them.
    Binding { target: Theme; property: "dark"; value: Settings.barTyped.darkMode; when: !pluginTheme.themeActive; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "accent"; value: Settings.barTyped.accent || "#FF402C"; when: !pluginTheme.themeActive; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "fontFamily"; value: Settings.barTyped.fontFamily || "Inter"; when: !pluginTheme.themeActive; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "reduceMotion"; value: Settings.barTyped.reduceMotion; when: !pluginTheme.themeActive; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "reduceTransparency"; value: Settings.glassTyped.reduceTransparency; when: !pluginTheme.themeActive; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "highContrast"; value: Settings.barTyped.highContrast; when: !pluginTheme.themeActive; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "space"; value: Settings.tokensTyped.space; when: !pluginTheme.themeActive; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "radius"; value: Settings.tokensTyped.radius; when: !pluginTheme.themeActive; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "motion"; value: Settings.tokensTyped.motion; when: !pluginTheme.themeActive; restoreMode: Binding.RestoreNone }
    Binding { target: Theme; property: "type"; value: Settings.tokensTyped.type; when: !pluginTheme.themeActive; restoreMode: Binding.RestoreNone }
    Binding { target: GlassPolicy; property: "gaming"; value: GamingService.gaming }
    Binding { target: Theme; property: "glassEnabled"; value: GlassPolicy.enabled }
    Binding { target: Theme; property: "glassStyle"; value: GlassPolicy.mode }
    Binding { target: Theme; property: "trafficLights"; value: Settings.appearanceTyped.trafficLights === "flat" ? "flat" : "liquid" }
    Binding { target: Theme; property: "iconStyle"; value: Settings.appearanceTyped.iconStyle || "default"; restoreMode: Binding.RestoreNone }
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
    Binding { target: Theme; property: "glassBorder"; value: shellDock.bar ? shellDock.bar.menuBorderColor : "#8A9AB5" }

    ShellState {
        id: sharedHub
        bar: shellBar
        dock: shellDock
        desktop: desktopIcons
        windowCapture: shellDock.windowCapture
        boldFontFamily: surfaceFonts.uiBoldFontLoader.status === FontLoader.Ready ? surfaceFonts.uiBoldFontLoader.name : "Open Runde Semibold"
    }

    Binding { target: WallpaperService; property: "monData"; value: sharedHub.monData }
    Binding { target: WallpaperService; property: "glassClients"; value: sharedHub.glassClients }

    function openSettingsApp(pane: var): void {
        if (!shellDock.settingsEnabled) return;
        var id = (pane === undefined || pane === "") ? "general" : String(pane);
        Quickshell.execDetached([Paths.bin("lerp-settings"), "--pane", id]);
    }
    function toggleSettingsApp(): void {
        if (!shellDock.settingsEnabled) return;
        Quickshell.execDetached([Paths.bin("lerp-settings"), "--toggle"]);
    }

    Connections {
        target: Surfaces
        function onAboutRequested(): void { root.openSettingsApp("about"); }
        function onSettingsRequested(pane: string): void { root.openSettingsApp(pane); }
        function onSettingsToggleRequested(): void { root.toggleSettingsApp(); }
        function onFilesRequested(path: string): void { DesktopToolsService.openPath(path); }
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
            PluginPanel {
                required property var modelData
                descriptor: modelData
            }
        }
    }

    Instantiator {
        model: Plugins.overlays
        delegate: Component {
            PluginOverlay {
                required property var modelData
                descriptor: modelData
            }
        }
    }

    Instantiator {
        model: Plugins.menus
        delegate: Component {
            PluginMenu {
                required property var modelData
                descriptor: modelData
            }
        }
    }

    PluginCommands { id: pluginCommands }
    PluginSearchProviders { id: pluginSearchProviders }
    PluginControlTiles { id: pluginControlTiles }
    PluginService { id: pluginServices }
    PluginIpc { id: pluginIpc }
    PluginTheme { id: pluginTheme; themeTarget: Theme }
    Idle { id: idle }

    Bar { id: shellBar; hub: sharedHub }
    Dock { id: shellDock; hub: sharedHub; bar: shellBar }
    SettingsIpc { id: settingsIpc; dock: shellDock }
    LiveStateIpc { id: liveStateIpc }
    Desktop { id: desktopIcons; hub: sharedHub }
    PolkitApp { id: polkitAgent; hub: sharedHub }
    GlobalShortcutsDialog { id: globalShortcutsDialog }
    ScreenShareDialog { id: screenShareDialog }
    SystemDialog { id: systemDialog }
    DeferredLoader {
        wantOpen: ForceQuitService.open
        source: Qt.resolvedUrl("components/ForceQuitDialog.qml").toString()
    }
    AppChooserDialog { id: appChooserDialog }
    DeferredLoader {
        wantOpen: StorageService.open
        source: Qt.resolvedUrl("components/VolumeUnlockDialog.qml").toString()
    }
    LogoutCurtain { id: logoutCurtain }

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
