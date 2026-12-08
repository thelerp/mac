import QtQuick
import UI
import Quickshell.Io
import "../.."
import "../../PageHelpers.js" as Helpers
import LerpCore.I18n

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

    Component.onCompleted: {
        page.updatePreview();
        localeProc.running = true;
    }
    onUse24hChanged: page.updatePreview()

    Process {
        id: localeProc
        command: ["sh", "-c",
            "if out=$(localectl status 2>/dev/null); then "
            + "  l=$(printf '%s\\n' \"$out\" | sed -n 's/.*LANG=\\([^ ]*\\).*/\\1/p' | head -n1); "
            + "  printf 'src=localectl\\nlang=%s\\n' \"$l\"; "
            + "else "
            + "  l=$(sed -n 's/^LANG=\\(.*\\)/\\1/p' /etc/locale.conf 2>/dev/null | tr -d '\"' | head -n1); "
            + "  [ -n \"$l\" ] || l=\"${LANG:-C}\"; "
            + "  printf 'src=env\\nlang=%s\\n' \"$l\"; "
            + "fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                var kv = Helpers.parseKeyValues(text);
                if ("lang" in kv) page.systemLocale = kv.lang;
                if ("src" in kv) {
                    page.localeSource = kv.src === "localectl"
                        ? I18n.tr("System locale (localectl)")
                        : I18n.tr("Read from /etc/locale.conf and environment");
                }
            }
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
