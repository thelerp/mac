import QtQuick

QtObject {
    property var target: null

    readonly property var fontFamily: target ? target.fontFamily : undefined
    readonly property var language: target ? target.language : undefined
    readonly property var terminal: target ? target.terminal : undefined
    readonly property var uiScaleAuto: target ? target.uiScaleAuto : undefined
    readonly property var uiScaleManual: target ? target.uiScaleManual : undefined
    readonly property var uiSounds: target ? target.uiSounds : undefined
    readonly property bool brightnessAvailable: target ? target.brightnessAvailable === true : false
    readonly property var brightness: target ? target.brightness : undefined
    readonly property var nightOn: target ? target.nightOn : undefined
    readonly property var nightTemp: target ? target.nightTemp : undefined
    readonly property var keepAwake: target ? target.keepAwake : undefined
    readonly property var centerNewWindows: target ? target.centerNewWindows : undefined
    readonly property var windowPlacementSupported: target ? target.windowPlacementSupported : false
    readonly property var gamingMode: target ? target.gamingMode : undefined
    readonly property var gamingAuto: target ? target.gamingAuto : undefined
    readonly property var clipHistory: target ? target.clipHistory : undefined
    readonly property var clipAutoPaste: target ? target.clipAutoPaste : undefined

    readonly property var barEnabled: target ? target.barEnabled : undefined
    readonly property var barHeight: target ? target.barHeight : undefined
    readonly property var barBackgroundMode: target ? target.barBackgroundMode : "transparent"
    readonly property var barLogoMode: target ? target.barLogoMode : undefined
    readonly property var barCustomLogoPath: target ? target.barCustomLogoPath : undefined
    readonly property var showBatteryPercent: target ? target.showBatteryPercent : undefined
    readonly property var showDate: target ? target.showDate : undefined
    readonly property var showSearch: target ? target.showSearch : undefined
    readonly property var showSeconds: target ? target.showSeconds : undefined
    readonly property var showTray: target ? target.showTray : undefined
    readonly property var use24h: target ? target.use24h : undefined
    readonly property var weekStartsMonday: target ? target.weekStartsMonday : undefined
    readonly property var pluginsAvailable: target ? target.pluginsAvailable : false
    readonly property var barPluginWidgets: target ? target.barPluginWidgets : []
    readonly property var ccCatalog: target ? target.ccCatalog : []
    readonly property var ccControls: target ? target.ccControls : []

    readonly property var sink: target ? target.sink : null
    readonly property var volume: target ? target.volume : undefined
    readonly property var muted: target ? target.muted : undefined
    readonly property var audioOutputs: target ? target.audioOutputs : []
    readonly property var audioInputs: target ? target.audioInputs : []
    readonly property var micSource: target ? target.micSource : null
    readonly property var micVolume: target ? target.micVolume : 0
    readonly property var micMuted: target ? target.micMuted : true
    readonly property var appAudioKeys: target ? target.appAudioKeys : []

    readonly property var btOn: target ? target.btOn : false
    readonly property var btScanning: target ? target.btScanning : false
    readonly property var btDevices: target ? target.btDevices : []
    readonly property var btBusy: target ? target.btBusy : ""
    readonly property var btBusyAction: target ? target.btBusyAction : ""
    readonly property var btError: target ? target.btError : ""

    readonly property var wifiOn: target ? target.wifiOn : false
    readonly property var wifiScanning: target ? target.wifiScanning : false
    readonly property var wifiSsid: target ? target.wifiSsid : ""
    readonly property var wifiNets: target ? target.wifiNets : []

    readonly property var spotlightEnabled: target ? target.spotlightEnabled : true
    readonly property var spotlightApps: target ? target.spotlightApps : true
    readonly property var spotlightFiles: target ? target.spotlightFiles : true
    readonly property var spotlightCalc: target ? target.spotlightCalc : true
    readonly property var spotlightActions: target ? target.spotlightActions : true
    readonly property var spotlightWindows: target ? target.spotlightWindows : true
    readonly property var spotlightWeb: target ? target.spotlightWeb : true

    readonly property var keyboardLayout: target ? target.keyboardLayout : ""
    readonly property var kbRepeatDelay: target ? target.kbRepeatDelay : undefined
    readonly property var kbRepeatRate: target ? target.kbRepeatRate : undefined
    readonly property var mouseNatural: target ? target.mouseNatural : undefined
    readonly property var mouseSens: target ? target.mouseSens : undefined
    readonly property var tpTap: target ? target.tpTap : undefined
    readonly property var tpNatural: target ? target.tpNatural : undefined
    readonly property var tpScroll: target ? target.tpScroll : undefined
    readonly property var tpDwt: target ? target.tpDwt : undefined
    readonly property var tpClickfinger: target ? target.tpClickfinger : undefined
    readonly property var tpTapAndDrag: target ? target.tpTapAndDrag : undefined
    readonly property var tpDragLock: target ? target.tpDragLock : undefined
    readonly property var tpThreeFingerDrag: target ? target.tpThreeFingerDrag : undefined
    readonly property var tpDisableOnMouse: target ? target.tpDisableOnMouse : undefined
    readonly property var tpSwipeDistance: target ? target.tpSwipeDistance : undefined
    readonly property var tpSwipeInvert: target ? target.tpSwipeInvert : undefined
    readonly property var tpThreeFingerTap: target ? target.tpThreeFingerTap : undefined
    readonly property var tpGestureSpaces: target ? target.tpGestureSpaces : undefined
    readonly property var tpGestureMissionControl: target ? target.tpGestureMissionControl : undefined
    readonly property var tpGestureAppExpose: target ? target.tpGestureAppExpose : undefined
    readonly property var tpGestureSwitcher: target ? target.tpGestureSwitcher : undefined
    readonly property var tpGestureVolume: target ? target.tpGestureVolume : undefined
    readonly property var tpGestureAppsGrid: target ? target.tpGestureAppsGrid : undefined
    readonly property var tpGestureShowDesktop: target ? target.tpGestureShowDesktop : undefined
    readonly property var tpGestureNotifications: target ? target.tpGestureNotifications : undefined

    readonly property var lockClockDate: target ? target.lockClockDate : undefined
    readonly property var lockClockFont: target ? target.lockClockFont : undefined
    readonly property var lockClockMaterial: target ? target.lockClockMaterial : undefined
    readonly property var lockClockStyle: target ? target.lockClockStyle : undefined
    readonly property var lockClockTint: target ? target.lockClockTint : undefined
    readonly property var lockClockWeight: target ? target.lockClockWeight : undefined

    readonly property var screenshotClipboard: target ? target.screenshotClipboard : undefined
    readonly property var screenshotDir: target ? target.screenshotDir : undefined
    readonly property var screenshotNotify: target ? target.screenshotNotify : undefined
    readonly property var screenshotSave: target ? target.screenshotSave : undefined
    readonly property var recordAudio: target ? target.recordAudio : false
    readonly property var recordAllOutputs: target ? target.recordAllOutputs === true : false
    readonly property var recordDir: target ? target.recordDir : ""

    readonly property var wallpaperAppearance: target ? target.wallpaperAppearance : undefined
    readonly property var wallpaperPath: target ? target.wallpaperPath : undefined
    readonly property var wallpaperVideo: target ? target.wallpaperVideo : undefined
    readonly property var wpDirEff: target ? target.wpDirEff : undefined
    readonly property var wpHasPair: target ? target.wpHasPair : undefined
    readonly property var wpFiles: target ? target.wpFiles : []

    function appByKey() {
        return target ? target.appByKey.apply(target, arguments) : null;
    }

    function setAppVolume() {
        return target ? target.setAppVolume.apply(target, arguments) : undefined;
    }

    function setMicVolume() {
        return target ? target.setMicVolume.apply(target, arguments) : undefined;
    }

    function toggleMicMute() {
        return target ? target.toggleMicMute.apply(target, arguments) : undefined;
    }

    function setVolume() {
        return target ? target.setVolume.apply(target, arguments) : undefined;
    }

    function toggleMute() {
        return target ? target.toggleMute.apply(target, arguments) : undefined;
    }

    function setBrightness() {
        return target ? target.setBrightness.apply(target, arguments) : undefined;
    }

    function barWidgetEnabled() {
        return target ? target.barWidgetEnabled.apply(target, arguments) : undefined;
    }

    function setBarWidget() {
        return target ? target.setBarWidget.apply(target, arguments) : undefined;
    }

    readonly property var barRightOrder: target && target.barRightOrder ? target.barRightOrder : []

    function setBarRightOrder() {
        return target && typeof target.setBarRightOrder === "function" ? target.setBarRightOrder.apply(target, arguments) : undefined;
    }

    function resetBarRightOrder() {
        return target && typeof target.resetBarRightOrder === "function" ? target.resetBarRightOrder.apply(target, arguments) : undefined;
    }

    readonly property var barTrayOrder: target && target.barTrayOrder ? target.barTrayOrder : []
    readonly property var barTrayHidden: target && target.barTrayHidden ? target.barTrayHidden : []

    function resetBarTray() {
        return target && typeof target.resetBarTray === "function" ? target.resetBarTray.apply(target, arguments) : undefined;
    }

    function pluginEnabled() {
        return target ? target.pluginEnabled.apply(target, arguments) : undefined;
    }

    function setPluginEnabled() {
        return target ? target.setPluginEnabled.apply(target, arguments) : undefined;
    }

    function barPluginPlacement() {
        return target ? target.barPluginPlacement.apply(target, arguments) : null;
    }

    function setBarPluginPlacement() {
        return target ? target.setBarPluginPlacement.apply(target, arguments) : undefined;
    }

    function connectBt() {
        return target ? target.connectBt.apply(target, arguments) : undefined;
    }

    function forgetBt() {
        return target ? target.forgetBt.apply(target, arguments) : undefined;
    }

    function refreshBt() {
        return target ? target.refreshBt.apply(target, arguments) : undefined;
    }

    function scanBt() {
        return target ? target.scanBt.apply(target, arguments) : undefined;
    }

    function stopBtScan() {
        return target ? target.stopBtScan.apply(target, arguments) : undefined;
    }

    function toggleBt() {
        return target ? target.toggleBt.apply(target, arguments) : undefined;
    }

    function connectWifi() {
        return target ? target.connectWifi.apply(target, arguments) : undefined;
    }

    function scanWifi() {
        return target ? target.scanWifi.apply(target, arguments) : undefined;
    }

    function stopWifiScan() {
        return target ? target.stopWifiScan.apply(target, arguments) : undefined;
    }

    function toggleWifi() {
        return target ? target.toggleWifi.apply(target, arguments) : undefined;
    }

    function wifiJoin() {
        return target ? target.wifiJoin.apply(target, arguments) : undefined;
    }

    readonly property var notifDnd: target ? target.notifDnd : undefined

    function notifClearAnimated() {
        return target ? target.notifClearAnimated.apply(target, arguments) : undefined;
    }

    function wpApply() {
        return target ? target.wpApply.apply(target, arguments) : undefined;
    }

    function wpApplyPair() {
        return target ? target.wpApplyPair.apply(target, arguments) : undefined;
    }

    function wpSetAppearance() {
        return target ? target.wpSetAppearance.apply(target, arguments) : undefined;
    }

    function wpRefresh() {
        return target ? target.wpRefresh.apply(target, arguments) : undefined;
    }

    function wpToggleFav() {
        return target ? target.wpToggleFav.apply(target, arguments) : undefined;
    }
}
