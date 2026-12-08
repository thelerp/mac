pragma Singleton
// Recording fake for the Quickshell singleton in the DockFacade live smoke.
//
// This is not the read-only page stub: it records execDetached() calls and
// answers the app's `live displays` query with a canned snapshot, so the test
// can prove delegation and JSON parsing without a shell process or hyprctl.
import QtQuick

QtObject {
    id: root

    // Canned reply for `qs -c Lerp ipc call live displays`.
    property var displaysReply: ({ monList: [], monitorPrimary: "", pendingOut: "", revertLeft: 0 })
    // Shape read by DockFacade.refreshPins(): an array of pin rows.
    property var pinsReply: []
    // Shape read by WidgetFacade.applySnapshot(): items plus the state fields
    // the standalone Settings app exposes (WidgetFacade.qml:14-23).
    property var widgetsReply: ({
        items: [],
        editing: false,
        screenNames: [],
        primaryScreen: "",
        widgetScale: 1,
        pickError: "",
        tempUnit: "C",
        locMode: "auto",
        cityName: "",
        typeNames: {},
        sizeNames: {}
    })
    // Primary screen drives DockFacade.autoUiScale; per-screen callers use autoUiScaleFor(screen).
    property var screens: [
        { name: "DP-1", width: 2560, height: 1440 },
        { name: "HDMI-A-1", width: 1920, height: 1080 },
        { name: "eDP-1", width: 1280, height: 720 }
    ]
    // Every execDetached() argument array, in call order.
    property var calls: []

    function env(name) { return ""; }
    function iconPath(name) { return "icon:" + name; }
    function execDetached(program) { root.calls = root.calls.concat([program]); }
    function reset() { root.calls = []; }
}
