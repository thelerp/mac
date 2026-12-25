import QtQuick
import Lerp.Core

QtObject {
    id: root

    required property var host
    required property string screenName

    readonly property var cfg: {
        void Settings.generation;
        var o = Settings.forScreen("bar", root.screenName);
        return (o && typeof o === "object") ? o : ({});
    }

    function pick(key, fallback) {
        var v = root.cfg[key];
        return (v === undefined || v === null) ? fallback : v;
    }

    readonly property string barLogoMode: String(pick("barLogoMode", host.barLogoMode))
    readonly property bool showTray: pick("showTray", host.showTray) === true
    readonly property bool showSearch: pick("showSearch", host.showSearch) === true
    readonly property bool showBatteryPercent: pick("showBatteryPercent", host.showBatteryPercent) === true
    readonly property string barCustomLogoUrl: host.resolvedBarLogoUrl(pick("barCustomLogoPath", host.barCustomLogoPath))

    function widgetEnabled(id) {
        var list = root.cfg.barWidgets;
        if (Array.isArray(list)) return list.indexOf(id) >= 0;
        return host.barWidgetEnabled(id);
    }
}
