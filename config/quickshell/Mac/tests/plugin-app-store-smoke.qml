import QtQuick

Item {
    id: host
    visible: false
    property var store: null
    function check(value, message) { if (!value) throw new Error(message); }
    Timer {
        id: next
        interval: 5
        onTriggered: {
            check(store.writer.command.join(" ") === "qs -c Lerp ipc call plugins set -- example.plugin count 3",
                  "latest queued setting was not sent");
            console.log("plugin-app-store: ok");
            Qt.quit();
        }
    }
    Component.onCompleted: {
        var component = Qt.createComponent("../app/PluginSettings.qml");
        check(component.status === Component.Ready, component.errorString());
        store = component.createObject(host, { pluginId: "example.plugin", configHome: "/tmp", defaults: { count: 0 } });
        check(store !== null, "plugin Settings store did not instantiate");
        store.set("count", 1);
        check(store.get("count") === 1 && store.writer.running, "first setting was not queued");
        store.set("count", 2);
        store.set("count", 3);
        check(store.queue.length === 1 && store.get("count") === 3, "pending changes were not coalesced");
        store.writer.running = false;
        next.start();
    }
}
