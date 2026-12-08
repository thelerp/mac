import QtQuick
import LerpSystem

QtObject {
    id: gs

    property bool checked: false
    property bool available: false
    property var values: ({})

    signal statusLoaded(var kv)

    readonly property var watchedSchemas: [
        "org.gnome.desktop.interface",
        "org.gnome.desktop.a11y.interface",
        "org.gnome.desktop.a11y.applications",
        "org.gnome.desktop.a11y.keyboard",
        "org.gnome.desktop.peripherals.mouse",
        "org.gnome.desktop.peripherals.touchpad",
        "org.gnome.desktop.wm.preferences"
    ]

    function refresh() {
        var kv = GSettingsBridge.a11yStatus();
        gs.available = GSettingsBridge.available || kv.gsettings === "1";
        gs.values = kv;
        gs.checked = true;
        gs.statusLoaded(kv);
    }

    function set(schema, key, value) {
        if (!gs.available) return;
        GSettingsBridge.set(schema, key, value);
        gs.refresh();
    }

    function run(args) {
        if (!Array.isArray(args) || args.length === 0) return;
        if (args[0] === "osk") {
            GSettingsBridge.setOskEnabled(String(args[1]) === "1" || args[1] === true);
            oskRefreshTimer.restart();
        } else if (args[0] === "set" && args.length >= 4) {
            gs.set(String(args[1]), String(args[2]), args[3]);
        } else if (args[0] === "status") {
            gs.refresh();
        }
    }

    property Timer oskRefreshTimer: Timer {
        interval: 250
        repeat: false
        running: false
        onTriggered: gs.refresh()
    }

    property Connections bridgeConn: Connections {
        target: GSettingsBridge
        function onKeyChanged(schema) {
            if (gs.watchedSchemas.indexOf(schema) >= 0)
                gs.refresh();
        }
    }

    Component.onCompleted: {
        if (GSettingsBridge.available) {
            for (var i = 0; i < gs.watchedSchemas.length; i++)
                GSettingsBridge.watchSchema(gs.watchedSchemas[i]);
        }
        gs.refresh();
    }
}
