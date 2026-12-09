import QtQuick
import UI
import "../.."
import "../../PageHelpers.js" as Helpers
import LerpCore.I18n
import LerpSettingsBackend

PageBase {
    id: page
    title: I18n.tr("Date & Time")
    description: I18n.tr("Time zone, network time and clock format.")
    helpUrl: "https://wiki.archlinux.org/title/System_time"

    property bool systemdOk: false
    property bool busy: false
    property bool ntpEnabled: false
    property bool ntpSynced: false
    property bool canNtp: false
    property string timezone: ""
    property var timezones: []
    property string tzSearch: ""
    property string selectedTz: ""
    property string ntpError: ""
    property string tzError: ""
    property string formattedNow: ""

    readonly property bool use24h: page.ctx && page.ctx.bar ? page.ctx.bar.use24h !== false : true
    readonly property bool showSeconds: page.ctx && page.ctx.bar ? page.ctx.bar.showSeconds === true : false

    readonly property var filteredZones: {
        var q = page.tzSearch.trim().toLowerCase();
        var out = [];
        for (var i = 0; i < page.timezones.length; i++) {
            var z = page.timezones[i];
            if (q === "" || z.toLowerCase().indexOf(q) >= 0) {
                out.push(z);
                if (out.length >= 60) break;
            }
        }
        return out;
    }

    function updateClock() {
        page.formattedNow = Helpers.formatDateTime(new Date(), page.use24h, page.showSeconds);
    }

    function applyTimedate(info) {
        var st = info || ({});
        page.systemdOk = st.available === true;
        page.timezone = st.timezone || "";
        page.ntpEnabled = st.ntp === true;
        page.ntpSynced = st.ntpSynchronized === true;
        page.canNtp = st.canNtp === true;
    }

    function refreshTimedate() {
        SystemdBridge.refreshTimedate();
    }

    function setNtp(on) {
        if (!page.systemdOk || !page.canNtp || page.busy) return;
        page.ntpError = "";
        page.busy = true;
        SystemdBridge.setNtp(on);
    }

    function applyTimezone(tz) {
        if (!page.systemdOk || page.busy || tz === "" || tz === page.timezone) return;
        page.tzError = "";
        page.busy = true;
        SystemdBridge.setTimezone(tz);
    }

    Component.onCompleted: {
        page.updateClock();
        page.refreshTimedate();
        SystemdBridge.refreshTimezones();
    }
    Component.onDestruction: SystemdBridge.cancelPending()

    onUse24hChanged: page.updateClock()
    onShowSecondsChanged: page.updateClock()

    Timer {
        interval: 1000
        repeat: true
        running: true
        onTriggered: page.updateClock()
    }

    Connections {
        target: SystemdBridge
        function onTimedateReady(info) {
            page.applyTimedate(info);
        }
        function onTimezonesReady(timezones) {
            page.timezones = (timezones && typeof timezones.length === "number") ? timezones : [];
        }
        function onTimedateChanged() {
            page.refreshTimedate();
            page.updateClock();
        }
        function onOperationFinished(op, ok, error) {
            if (op !== "setNtp" && op !== "setTimezone") return;
            page.busy = false;
            if (ok) {
                if (op === "setNtp") page.ntpError = "";
                else page.tzError = "";
                page.refreshTimedate();
                page.updateClock();
            } else {
                if (op === "setNtp") {
                    page.ntpError = (error && error !== "")
                        ? error
                        : I18n.tr("Could not change network time synchronisation.");
                } else {
                    page.tzError = (error && error !== "")
                        ? error
                        : I18n.tr("Could not change the time zone.");
                }
                page.refreshTimedate();
            }
        }
    }

    Card {
        Field {
            title: I18n.tr("Set time and date automatically")
            subtitle: page.ntpError !== "" ? page.ntpError
                      : (!page.systemdOk ? I18n.tr("systemd-timedated is unavailable in this session.")
                      : (!page.canNtp ? I18n.tr("No NTP service is installed on this system.")
                      : (page.ntpSynced ? I18n.tr("Synchronised via NTP") : I18n.tr("Use network time servers (systemd-timesyncd)"))))
            enabled: page.systemdOk && page.canNtp && !page.busy
            Toggle {
                checked: page.ntpEnabled
                onToggled: v => page.setNtp(v)
            }
        }
        Field {
            title: I18n.tr("Date and time")
            Label {
                width: implicitWidth
                secondary: true
                text: page.formattedNow
                font.pixelSize: Theme.type.body
            }
        }
    }

    Card {
        Field {
            title: I18n.tr("Time zone")
            subtitle: page.tzError !== "" ? page.tzError
                      : (!page.systemdOk && page.timezone !== "" ? I18n.tr("Read from /etc/localtime") : "")
            Row {
                spacing: 8
                Label {
                    width: implicitWidth
                    secondary: true
                    text: page.timezone !== "" ? page.timezone : I18n.tr("Unknown")
                    font.pixelSize: Theme.type.body
                    anchors.verticalCenter: parent.verticalCenter
                }
                Button {
                    enabled: page.systemdOk && !page.busy && page.timezones.length > 0
                    text: I18n.tr("Change\u2026")
                    onClicked: {
                        page.tzSearch = "";
                        page.selectedTz = page.timezone;
                        tzSheet.open();
                    }
                }
            }
        }
    }

    Card {
        Field {
            title: I18n.tr("24-hour time")
            Toggle {
                checked: page.use24h
                onToggled: v => { if (page.ctx) page.ctx.setBar("use24h", v); }
            }
        }
        Field {
            title: I18n.tr("Show seconds")
            subtitle: I18n.tr("Display seconds in the menu bar clock")
            Toggle {
                checked: page.showSeconds
                onToggled: v => { if (page.ctx) page.ctx.setBar("showSeconds", v); }
            }
        }
        Field {
            title: I18n.tr("Show date")
            subtitle: I18n.tr("Display the date beside the clock in the menu bar")
            Toggle {
                checked: page.ctx && page.ctx.bar ? page.ctx.bar.showDate !== false : true
                onToggled: v => { if (page.ctx) page.ctx.setBar("showDate", v); }
            }
        }
    }

    Sheet {
        id: tzSheet
        title: I18n.tr("Time Zone")
        primaryText: I18n.tr("Set")
        secondaryText: I18n.tr("Cancel")
        primaryEnabled: page.selectedTz !== "" && page.selectedTz !== page.timezone
        onAccepted: page.applyTimezone(page.selectedTz)

        SearchField {
            width: parent.width
            placeholder: I18n.tr("Search cities or regions")
            text: page.tzSearch
            onTextChanged: page.tzSearch = text
        }

        Card {
            Repeater {
                model: page.filteredZones
                delegate: Field {
                    required property string modelData
                    title: modelData
                    clickable: true
                    highlight: modelData === page.selectedTz
                    onClicked: page.selectedTz = modelData
                    Label {
                        visible: modelData === page.selectedTz
                        width: implicitWidth
                        secondary: false
                        text: "\u2713"
                        font.pixelSize: Theme.type.body
                    }
                }
            }
            StatusRow {
                visible: page.filteredZones.length === 0
                title: I18n.tr("No matching time zones")
            }
        }
    }
}
