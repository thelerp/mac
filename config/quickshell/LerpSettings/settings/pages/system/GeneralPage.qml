import QtQuick
import UI
import "../.."
import "../../PageHelpers.js" as Helpers
import LerpCore.I18n
import LerpSettingsBackend

PageBase {
    id: page
    title: I18n.tr("Language & Region")
    description: I18n.tr("Interface language, region formats and system preferences.")
    helpUrl: "https://wiki.archlinux.org/title/Locale"

    readonly property var languageCodes: ["auto", "en", "ru", "es"]
    readonly property var languageLabels: [I18n.tr("Automatic"), "English", "\u0420\u0443\u0441\u0441\u043a\u0438\u0439", "Espa\u00f1ol"]

    property string systemLocale: ""
    property string localeSource: ""
    property string previewDate: ""
    property string previewTime: ""

    readonly property bool use24h: page.ctx && page.ctx.bar ? page.ctx.bar.use24h !== false : true
    readonly property bool weekStartsMonday: page.ctx && page.ctx.bar ? page.ctx.bar.weekStartsMonday === true : false

    function updatePreview() {
        var d = new Date();
        page.previewDate = Helpers.formatLongDate(d);
        page.previewTime = Helpers.formatTime(d, page.use24h, false);
    }

    function applyLocale(info) {
        var st = info || ({});
        page.systemLocale = st.lang || "";
        page.localeSource = st.source === "locale1"
            ? I18n.tr("System locale (systemd-localed)")
            : I18n.tr("Read from /etc/locale.conf and environment");
    }

    function refreshLocale() {
        SystemdBridge.refreshLocale();
    }

    Component.onCompleted: {
        page.updatePreview();
        page.refreshLocale();
    }
    Component.onDestruction: SystemdBridge.cancelPending()
    onUse24hChanged: page.updatePreview()

    Connections {
        target: SystemdBridge
        function onLocaleReady(info) {
            page.applyLocale(info);
        }
        function onLocaleChanged() {
            page.refreshLocale();
        }
    }

    Section {
        title: I18n.tr("Preferred Languages")
        Field {
            title: I18n.tr("Language")
            subtitle: I18n.tr("Automatic follows the system language")
            SPopUp {
                model: page.languageLabels
                current: Math.max(0, page.languageCodes.indexOf(page.ctx && page.ctx.bar ? page.ctx.bar.language : "auto"))
                onPicked: i => { if (page.ctx) page.ctx.setSystem("language", page.languageCodes[i]); }
            }
        }
    }

    Card {
        Field {
            title: I18n.tr("Region")
            subtitle: page.localeSource
            Label {
                width: implicitWidth
                secondary: true
                text: page.systemLocale !== "" ? page.systemLocale : I18n.tr("Default")
                font.pixelSize: Theme.type.body
            }
        }
        Field {
            title: I18n.tr("First day of week")
            SPopUp {
                model: [I18n.tr("Sunday"), I18n.tr("Monday")]
                current: page.weekStartsMonday ? 1 : 0
                onActivated: i => { if (page.ctx) page.ctx.setBar("weekStartsMonday", i === 1); }
            }
        }
    }

    Section {
        title: I18n.tr("Region Format Preview")
        Field {
            title: I18n.tr("Date")
            Label {
                width: implicitWidth
                secondary: true
                text: page.previewDate
                font.pixelSize: Theme.type.body
            }
        }
        Field {
            title: I18n.tr("Time")
            Label {
                width: implicitWidth
                secondary: true
                text: page.previewTime
                font.pixelSize: Theme.type.body
            }
        }
        Field {
            title: I18n.tr("First day of week")
            Label {
                width: implicitWidth
                secondary: true
                text: page.weekStartsMonday ? I18n.tr("Monday") : I18n.tr("Sunday")
                font.pixelSize: Theme.type.body
            }
        }
    }
}
