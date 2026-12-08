import QtQuick
import LerpB5Probe 1.0

// Recording store facade. Only the members SettingsContext.qml consumes are
// implemented; every mutation is logged with its exact argument order.
QtObject {
    property string configHome: "/tmp/lerp-settings-nav-config"
    property int generation: 1
    property var plugins: ({ theme: "theme.selected" })
    property var widgets: ({ widgets: ["w1", "w2"], widgetScale: 2 })
    property var barDefaults: ({ clock: true, showSeconds: false })
    property var inputDefaults: ({ kbRepeatRate: 35 })
    property var powerDefaults: ({ keepAwake: false })
    property var notificationsDefaults: ({ notifDnd: false })
    property var spotlightDefaults: ({ spotlightEnabled: true })
    property var systemDefaults: ({ language: "auto", terminal: "kitty" })
    property var dockDefaults: ({ iconSize: 48, magnification: true })
    property var titlebarDefaults: ({ hidden: false, forced: false })
    property bool setResult: true
    property bool resetResult: true
    property bool patchResult: true

    function defaultsBar() {
        return barDefaults;
    }
    function defaultsInput() {
        return inputDefaults;
    }
    function defaultsPower() {
        return powerDefaults;
    }
    function defaultsNotifications() {
        return notificationsDefaults;
    }
    function defaultsSpotlight() {
        return spotlightDefaults;
    }
    function defaultsSystem() {
        return systemDefaults;
    }
    function setState(key, value) {
        Probe.call("setState", [key, value]);
        return setResult;
    }
    function defaultsDock() {
        return dockDefaults;
    }
    function defaultsTitlebars() {
        return titlebarDefaults;
    }
    function set(section, key, value) {
        Probe.call("set", [section, key, value]);
        return setResult;
    }
    function setForScreen(section, screen, key, value) {
        Probe.call("setForScreen", [section, screen, key, value]);
        return setResult;
    }
    function reset(section) {
        Probe.call("reset", [section]);
        return resetResult;
    }
    function patch(section, values) {
        Probe.call("patch", [section, values]);
        return patchResult;
    }
    function reload() {
        Probe.call("reload", []);
    }
}
