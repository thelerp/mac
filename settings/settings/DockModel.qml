import QtQuick

QtObject {
    property var target: null

    readonly property var settingsOpen: target && target.settingsWindow ? target.settingsWindow.visible : false

    readonly property var items: target ? target.items : []
    readonly property var monList: target ? target.monList : []
    readonly property var pinnedFolders: target ? target.pinnedFolders : []
    readonly property var tintChoices: target ? target.tintChoices : []

    readonly property var accent: target ? target.accent : undefined
    readonly property var appearanceMode: target ? target.appearanceMode : undefined
    readonly property var bounceOnLaunch: target ? target.bounceOnLaunch : undefined
    readonly property var cornerRadius: target ? target.cornerRadius : undefined
    readonly property var desktopIconSize: target ? target.desktopIconSize : undefined
    readonly property var desktopIcons: target ? target.desktopIcons : undefined
    readonly property var dockDark: target ? target.dockDark : undefined
    readonly property var dockEnabled: target ? target.dockEnabled : undefined
    readonly property var fontFamily: target ? target.fontFamily : undefined
    readonly property var glassOpacity: target ? target.glassOpacity : undefined
    readonly property var hideDelay: target ? target.hideDelay : undefined
    readonly property var hideMode: target ? target.hideMode : undefined
    readonly property var iconSize: target ? target.iconSize : undefined
    readonly property var iconTint: target ? target.iconTint : undefined
    readonly property var iconTintColor: target ? target.iconTintColor : undefined
    readonly property var iconTintStrength: target ? target.iconTintStrength : undefined
    readonly property var magnification: target ? target.magnification : undefined
    readonly property var magnificationEnabled: target ? target.magnificationEnabled : undefined
    readonly property var margin: target ? target.margin : undefined
    readonly property var monitor: target ? target.monitor : undefined
    readonly property var monitorPrimary: target ? target.monitorPrimary : undefined
    readonly property var showIndicators: target ? target.showIndicators : undefined
    readonly property var showLabels: target ? target.showLabels : undefined
    readonly property var showThumbs: target ? target.showThumbs : undefined
    readonly property var showTrash: target ? target.showTrash : undefined
    readonly property var spacing: target ? target.spacing : undefined
    readonly property var userName: target ? target.userName : undefined
    readonly property var wallpaperPath: target ? target.wallpaperPath : undefined
    readonly property var windowCapture: target ? target.windowCapture : undefined

    function closeSettings() {
        if (target && target.settingsWindow)
            target.settingsWindow.visible = false;
    }

    function iconSrc() {
        return target ? target.iconSrc.apply(target, arguments) : undefined;
    }

    function unpinFolder() {
        return target ? target.unpinFolder.apply(target, arguments) : undefined;
    }

    function pickFolderToPin() {
        return target ? target.pickFolderToPin.apply(target, arguments) : undefined;
    }

    function refreshMons() {
        return target ? target.refreshMons.apply(target, arguments) : undefined;
    }

    function resetPins() {
        return target ? target.resetPins.apply(target, arguments) : undefined;
    }

    function setAppearance() {
        return target ? target.setAppearance.apply(target, arguments) : undefined;
    }

    function setLook() {
        return target ? target.setLook.apply(target, arguments) : undefined;
    }

    function setPrimary() {
        return target ? target.setPrimary.apply(target, arguments) : undefined;
    }

    function togglePin() {
        return target ? target.togglePin.apply(target, arguments) : undefined;
    }
}
