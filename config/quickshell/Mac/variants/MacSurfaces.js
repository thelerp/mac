.pragma library
// Relative surface paths for the Mac presentation pack.

var mac = {
    "bar": "Bar.qml",
    "dock": "Dock.qml",
    "desktop": "Desktop.qml",
    "spotlight": "components/SpotlightWindow.qml",
    "notifications": "components/NotificationCenter.qml",
    "notificationToasts": "components/NotificationToasts.qml",
    "osd": "components/OsdWindow.qml",
    "settingsChrome": "../LerpSettings/settings/SettingsWindow.qml"
};

function resolve(rootUrl) {
    var base = String(rootUrl || "").replace(/\/+$/, "");
    var out = {};
    for (var key in mac) out[key] = base + "/" + mac[key];
    return out;
}
