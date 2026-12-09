import QtQuick
import UI
import "../.."
import "../../PageHelpers.js" as Helpers
import LerpCore
import LerpCore.I18n
import LerpSettingsBackend

PageBase {
    id: page
    title: I18n.tr("Battery")
    description: I18n.tr("Charge level, battery health, power modes and Game Mode.")
    helpUrl: "https://wiki.archlinux.org/title/Power_management"
    footerRight: [
        Button {
            visible: page.hasBattery
            text: I18n.tr("Options\u2026")
            onClicked: optionsSheet.open()
        }
    ]

    readonly property bool upowerBattery: BatteryService.present
    property bool scriptPresent: false
    readonly property bool hasBattery: page.upowerBattery || page.scriptPresent

    property int scriptPct: 0
    readonly property real pct: page.upowerBattery ? BatteryService.percent : page.scriptPct
    property string scriptStatus: ""
    property bool acOnline: false
    readonly property bool charging: (page.upowerBattery && BatteryService.charging)
                                     || page.scriptStatus === "Charging"
                                     || page.scriptStatus === "Full"
    property int healthPct: -1
    property string cycles: ""
    property string technology: ""
    property int chargeLimit: -1
    property int chargeLimitDraft: 100
    property string chargeLimitPath: ""
    property bool chargeThresholdSupported: false
    property bool chargeThresholdEnabled: false
    property bool chargeThresholdDraft: false
    property int chargeEndThreshold: -1
    property string chargeLimitError: ""

    // 0 = Last 24 Hours, 1 = Last 10 Days
    property int historyMode: 0
    property var historySamples: []
    property var chart24Values: []
    property var chart24Highlights: []
    property var chart24Guides: [0, 6, 12, 18, 24, 30, 36, 42]
    property var chart24XLabels: []
    property var screen24Values: []
    property var screen24Guides: [0, 3, 6, 9, 12, 15, 18, 21]
    property var screen24XLabels: []
    property var screen24SubLabels: []

    property var chart10Values: []
    property var chart10XLabels: []
    property var chart10SubLabels: []
    property var screen10Values: []
    readonly property var chart10Guides: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]

    property string lastChargedTitle: ""
    property string lastChargedSub: ""

    property string profile: ""
    property string profileError: ""
    property string setError: ""
    property string _pendingProfile: ""
    property bool profileChecked: false
    readonly property bool profileAvailable: page.profile !== ""
    // Low Power Mode policy: 0 Never, 1 Always, 2 Only on Battery, 3 Only on Power Adapter
    property int lowPowerMode: 0

    readonly property string healthCondition: page.healthPct > 0 && page.healthPct < 80
                                              ? I18n.tr("Service Recommended")
                                              : I18n.tr("Normal")

    function setProfile(p) {
        if (!page.profileAvailable || p === page.profile) return;
        page.profileError = "";
        page.setError = "";
        page._pendingProfile = p;
        PowerBridge.setPowerProfile(p);
    }

    function applyLowPowerMode(idx) {
        page.lowPowerMode = idx;
        if (!page.profileAvailable) return;
        if (idx === 0) page.setProfile("balanced");
        else if (idx === 1) page.setProfile("power-saver");
        else if (idx === 2) page.setProfile(page.acOnline || page.charging ? "balanced" : "power-saver");
        else if (idx === 3) page.setProfile(page.acOnline || page.charging ? "power-saver" : "balanced");
    }

    function formatHourLabel(hour) {
        var h = ((hour % 24) + 24) % 24;
        if (h === 0) return "12 am";
        if (h === 12) return "12 pm";
        return String(h > 12 ? h - 12 : h);
    }

    function formatChargeTime(epochSec) {
        var use24h = page.ctx && page.ctx.bar ? page.ctx.bar.use24h !== false : false;
        return Helpers.formatRelativeTime(epochSec, use24h, I18n.tr("Today"), I18n.tr("Yesterday"));
    }

    function buildCharts(samples) {
        var nowSec = Math.floor(Date.now() / 1000);
        var nowDate = new Date(nowSec * 1000);
        var end24 = Math.floor(new Date(nowDate.getFullYear(), nowDate.getMonth(), nowDate.getDate(),
                                        nowDate.getHours() + 1, 0, 0, 0).getTime() / 1000);
        var start24 = end24 - 86400;

        var vals24 = [], chg24 = [];
        for (var s = 0; s < 48; s++) { vals24.push(NaN); chg24.push(false); }
        // Derive active minutes from consecutive samples <= 15 min apart.
        var scr24 = [];
        for (var h = 0; h < 24; h++) scr24.push(0);

        var lastFullPct = -1, lastFullTs = 0;
        var prevTs = 0;
        for (var i = 0; i < samples.length; i++) {
            var sp = samples[i];
            if (sp.state === 1 || sp.state === 4) {
                if (sp.ts >= lastFullTs) { lastFullTs = sp.ts; lastFullPct = Math.round(sp.pct); }
            }
            if (sp.ts >= start24 && sp.ts < end24) {
                var slot = Math.min(47, Math.max(0, Math.floor((sp.ts - start24) / 1800)));
                vals24[slot] = sp.pct;
                if (sp.state === 1 || sp.state === 4) chg24[slot] = true;
                if (prevTs >= start24 && sp.ts - prevTs > 0 && sp.ts - prevTs <= 900) {
                    var hSlot = Math.min(23, Math.max(0, Math.floor((sp.ts - start24) / 3600)));
                    scr24[hSlot] = Math.min(60, scr24[hSlot] + (sp.ts - prevTs) / 60);
                }
            }
            prevTs = sp.ts;
        }

        var hls = [];
        var inSpan = false, fromSlot = 0;
        for (var k = 0; k < 48; k++) {
            if (chg24[k] && !inSpan) { inSpan = true; fromSlot = k; }
            else if (!chg24[k] && inSpan) { hls.push({ from: fromSlot, to: k }); inSpan = false; }
        }
        if (inSpan) hls.push({ from: fromSlot, to: 48 });

        var x24 = [], sx24 = [], sub24 = [];
        var startDate = new Date(start24 * 1000);
        for (var g = 0; g < 8; g++) {
            var hr = (startDate.getHours() + g * 3) % 24;
            var lbl = page.formatHourLabel(hr);
            x24.push({ at: g * 6, text: lbl });
            sx24.push({ at: g * 3, text: lbl });
        }
        sub24.push({ at: 0, text: Helpers.formatShortDate(startDate) });

        page.chart24Values = vals24;
        page.chart24Highlights = hls;
        page.chart24XLabels = x24;
        page.screen24Values = scr24;
        page.screen24XLabels = sx24;
        page.screen24SubLabels = sub24;

        var todayMid = new Date(nowDate.getFullYear(), nowDate.getMonth(), nowDate.getDate()).getTime() / 1000;
        var start10 = todayMid - 9 * 86400;
        var energy10 = [], active10 = [], x10 = [], sub10 = [];
        var dayChars = ["S", "M", "T", "W", "T", "F", "S"];
        for (var d = 0; d < 10; d++) {
            energy10.push(0);
            active10.push(0);
            var dd = new Date((start10 + d * 86400) * 1000);
            x10.push({ at: d, text: dayChars[dd.getDay()] });
            if (d === 0 || dd.getDay() === 1) sub10.push({ at: d, text: Helpers.formatShortDate(dd) });
        }
        var pTs = 0, pPct = -1;
        for (var j = 0; j < samples.length; j++) {
            var s10 = samples[j];
            if (s10.ts >= start10 && s10.ts < todayMid + 86400) {
                var dayIdx = Math.min(9, Math.max(0, Math.floor((s10.ts - start10) / 86400)));
                if (pPct >= 0 && s10.pct < pPct && s10.ts - pTs <= 3600) {
                    energy10[dayIdx] = Math.min(150, energy10[dayIdx] + (pPct - s10.pct));
                }
                if (pTs >= start10 && s10.ts - pTs > 0 && s10.ts - pTs <= 900) {
                    active10[dayIdx] = Math.min(12, active10[dayIdx] + (s10.ts - pTs) / 3600);
                }
            }
            pTs = s10.ts;
            pPct = s10.pct;
        }
        page.chart10Values = energy10;
        page.chart10XLabels = x10;
        page.chart10SubLabels = sub10;
        page.screen10Values = active10;

        if (lastFullTs > 0) {
            page.lastChargedTitle = I18n.tr("Last charged to ") + lastFullPct + "%";
            page.lastChargedSub = page.formatChargeTime(lastFullTs);
        } else {
            page.lastChargedTitle = I18n.tr("Battery Level: ") + page.pct + "%";
            page.lastChargedSub = page.charging
                ? I18n.tr("Charging")
                : (page.upowerBattery && BatteryService.timeToEmpty > 0
                   ? Math.floor(BatteryService.timeToEmpty / 3600) + " h "
                     + Math.round(BatteryService.timeToEmpty % 3600 / 60) + I18n.tr(" min remaining")
                   : I18n.tr("On battery"));
        }
    }

    function applyBatteryInfo(data) {
        var info = data || ({});
        page.scriptPresent = info.present === true;
        page.acOnline = info.ac === true;
        page.scriptPct = Number(info.percent) || 0;
        page.scriptStatus = String(info.status || "");
        page.technology = String(info.technology || "");
        page.cycles = String(info.cycles || "");
        page.healthPct = info.health !== undefined ? Number(info.health) : -1;
        page.chargeThresholdSupported = info.chargeThresholdSupported === true;
        page.chargeThresholdEnabled = info.chargeThresholdEnabled === true;
        var endThr = info.chargeEndThreshold !== undefined ? Number(info.chargeEndThreshold) : -1;
        page.chargeEndThreshold = (isFinite(endThr) && endThr >= 0) ? endThr : -1;
        var lim = info.limit !== undefined ? Number(info.limit) : -1;
        if (isFinite(lim) && lim >= 0) {
            page.chargeLimit = lim;
            page.chargeLimitDraft = Math.max(80, Math.min(100, lim));
        } else {
            page.chargeLimit = -1;
        }
        page.chargeLimitPath = String(info.limitPath || "");
        var rawHistory = info.history || [];
        var samples = [];
        for (var i = 0; i < rawHistory.length; i++) {
            var h = rawHistory[i];
            if (!h) continue;
            var ts = Number(h.ts), p = Number(h.pct), st = Number(h.state);
            if (isFinite(ts) && isFinite(p)) samples.push({ ts: ts, pct: p, state: st });
        }
        page.historySamples = samples;
        page.buildCharts(samples);
    }

    function loadBatteryInfo() {
        PowerBridge.refreshBattery();
    }

    function applyPowerProfile(info) {
        var st = info || ({});
        var p = String(st.activeProfile || "").trim();
        var known = ["power-saver", "balanced", "performance"].indexOf(p) >= 0;
        page.profile = (st.available === true && known) ? p : "";
        page.profileChecked = true;
        if (page.profile === "power-saver" && page.lowPowerMode === 0) page.lowPowerMode = 1;
        if (page.profile === "") {
            var err = String(st.error || "").trim();
            if (page.setError !== "")
                page.profileError = page.setError;
            else if (err === "The power profile could not be read.")
                page.profileError = I18n.tr("The power profile could not be read.");
            else if (err === "" || err === "Power profiles are not available on this system.")
                page.profileError = I18n.tr("Power profiles are not available on this system.");
            else
                page.profileError = err;
        } else {
            page.profileError = page.setError;
        }
    }

    function refreshPowerProfile() {
        PowerBridge.refreshPowerProfile();
    }

    Component.onCompleted: {
        PowerBridge.subscribe();
        page.refreshPowerProfile();
        page.loadBatteryInfo();
    }
    Component.onDestruction: PowerBridge.cancelPending()

    Connections {
        target: PowerBridge
        function onBatteryReady(info) {
            page.applyBatteryInfo(info);
        }
        function onBatteryChanged() {
            page.loadBatteryInfo();
        }
        function onPowerProfileReady(info) {
            page.applyPowerProfile(info);
        }
        function onPowerProfileChanged() {
            page.refreshPowerProfile();
        }
        function onOperationFinished(op, ok, error) {
            if (op === "setPowerProfile") {
                if (ok) {
                    if (page._pendingProfile !== "") page.profile = page._pendingProfile;
                    page._pendingProfile = "";
                    page.profileError = "";
                    page.setError = "";
                    return;
                }
                page._pendingProfile = "";
                var detail = String(error || "").trim();
                page.setError = detail !== "" ? detail : I18n.tr("The power profile could not be changed.");
                page.profileError = page.setError;
                page.refreshPowerProfile();
                return;
            }
            if (op === "setChargeThreshold") {
                if (ok) {
                    page.chargeLimitError = "";
                    page.loadBatteryInfo();
                } else {
                    var errDetail = String(error || "").trim();
                    page.chargeLimitError = errDetail !== "" ? errDetail : I18n.tr("Charge limit could not be updated.");
                }
            }
        }
    }

    Card {
        visible: page.hasBattery
        Field {
            title: I18n.tr("Low Power Mode")
            subtitle: page.profileError !== "" ? page.profileError
                      : (!page.profileChecked ? I18n.tr("Reading power profile\u2026") : "")
            enabled: page.profileAvailable
            SPopUp {
                model: [
                    I18n.tr("Never"),
                    I18n.tr("Always"),
                    I18n.tr("Only on Battery"),
                    I18n.tr("Only on Power Adapter")
                ]
                current: page.lowPowerMode
                onActivated: i => page.applyLowPowerMode(i)
            }
        }
    }

    Card {
        visible: page.hasBattery
        Field {
            title: I18n.tr("Battery Health")
            Row {
                spacing: 8
                Label {
                    width: implicitWidth
                    secondary: true
                    text: page.healthCondition
                    font.pixelSize: Theme.type.body
                    anchors.verticalCenter: parent.verticalCenter
                }
                InfoButton {
                    label: I18n.tr("Battery Health details")
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: healthSheet.open()
                }
            }
        }
        Field {
            title: I18n.tr("Charging")
            subtitle: page.chargeLimitError
            Row {
                spacing: 8
                Label {
                    visible: page.chargeLimit > 0 && page.chargeLimit < 100
                    width: implicitWidth
                    secondary: true
                    text: I18n.tr("Limit ") + page.chargeLimit + "%"
                    font.pixelSize: Theme.type.body
                    anchors.verticalCenter: parent.verticalCenter
                }
                InfoButton {
                    label: I18n.tr("Charging options")
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: {
                        page.chargeLimitDraft = page.chargeLimit >= 80 && page.chargeLimit <= 100 ? page.chargeLimit : 100;
                        page.chargeThresholdDraft = page.chargeThresholdEnabled;
                        chargingSheet.open();
                    }
                }
            }
        }
    }

    Card {
        visible: page.hasBattery
        padding: 12
        spacing: 10

        Segmented {
            anchors.horizontalCenter: parent.horizontalCenter
            segWidth: Math.max(120, Math.floor((parent.width - 4) / 2))
            model: [I18n.tr("Last 24 Hours"), I18n.tr("Last 10 Days")]
            current: page.historyMode
            onPicked: i => page.historyMode = i
        }

        Column {
            width: parent.width
            spacing: 2
            Label {
                secondary: false
                leftPadding: 0
                font.pixelSize: Theme.type.body
                text: page.lastChargedTitle
            }
            Label {
                leftPadding: 0
                text: page.lastChargedSub
            }
        }

        Divider { width: parent.width }

        Label {
            header: true
            leftPadding: 0
            text: page.historyMode === 0 ? I18n.tr("Battery Level") : I18n.tr("Energy Usage")
        }

        BarChart {
            width: parent.width
            label: page.historyMode === 0 ? I18n.tr("Battery Level") : I18n.tr("Energy Usage")
            values: page.historyMode === 0 ? page.chart24Values : page.chart10Values
            maxValue: page.historyMode === 0 ? 100 : 150
            axisLabels: page.historyMode === 0 ? ["100%", "50%", "0%"] : ["150%", "100%", "50%", "0%"]
            gridLines: page.historyMode === 0 ? 5 : 4
            guides: page.historyMode === 0 ? page.chart24Guides : page.chart10Guides
            xLabels: page.historyMode === 0 ? page.chart24XLabels : page.chart10XLabels
            subLabels: page.historyMode === 0 ? [] : page.chart10SubLabels
            highlights: page.historyMode === 0 ? page.chart24Highlights : []
            barColor: Theme.colors.ok
            barFill: page.historyMode === 0 ? 0.62 : 0.52
        }

        Label {
            header: true
            leftPadding: 0
            text: I18n.tr("Screen On Usage")
        }

        BarChart {
            width: parent.width
            label: I18n.tr("Screen On Usage")
            values: page.historyMode === 0 ? page.screen24Values : page.screen10Values
            maxValue: page.historyMode === 0 ? 60 : 12
            axisLabels: page.historyMode === 0 ? ["60m", "30m", "0m"] : ["12h", "9h", "6h", "3h", "0m"]
            gridLines: 5
            guides: page.historyMode === 0 ? page.screen24Guides : page.chart10Guides
            xLabels: page.historyMode === 0 ? page.screen24XLabels : page.chart10XLabels
            subLabels: page.historyMode === 0 ? page.screen24SubLabels : page.chart10SubLabels
            highlights: []
            barColor: Theme.accent
            barFill: page.historyMode === 0 ? 0.62 : 0.52
        }

        Label {
            visible: page.historySamples.length === 0
            leftPadding: 0
            text: I18n.tr("No UPower charge history recorded yet.")
        }
    }

    Card {
        visible: !page.hasBattery
        Field {
            title: I18n.tr("Energy Mode")
            subtitle: page.profileAvailable
                      ? (page.profileError !== "" ? page.profileError : I18n.tr("Power profile used by the system"))
                      : (!page.profileChecked ? I18n.tr("Reading the power profile\u2026")
                      : (page.profileError !== "" ? page.profileError
                                                  : I18n.tr("Power profiles are not available on this system.")))
            enabled: page.profileAvailable
            Segmented {
                model: [I18n.tr("Low Power"), I18n.tr("Automatic"), I18n.tr("High Power")]
                segWidth: 84
                current: ["power-saver", "balanced", "performance"].indexOf(page.profile)
                onPicked: i => page.setProfile(["power-saver", "balanced", "performance"][i])
            }
        }
        Field {
            title: I18n.tr("Prevent automatic sleeping when the display is off")
            subtitle: I18n.tr("Keeps the system awake while the display turns off.")
            Toggle {
                checked: page.ctx && page.ctx.bar ? page.ctx.bar.keepAwake === true : false
                onToggled: v => { if (page.ctx) page.ctx.setPower("keepAwake", v); }
            }
        }
    }

    Section {
        title: I18n.tr("Game Mode")
        Field {
            title: I18n.tr("Game Mode")
            subtitle: I18n.tr("Turns off blur, shadows, animations and Liquid Glass, pauses an animated wallpaper and uses the performance power profile. Everything comes back when it turns off.")
            Toggle {
                checked: page.ctx && page.ctx.bar ? page.ctx.bar.gamingMode === true : false
                onToggled: v => { if (page.ctx) page.ctx.setSystem("gamingMode", v); }
            }
        }
        Field {
            title: I18n.tr("Turn on automatically for fullscreen games")
            subtitle: I18n.tr("Steam, Sober (Roblox), Minecraft, Lutris, Heroic and Windows games")
            Toggle {
                checked: page.ctx && page.ctx.bar ? page.ctx.bar.gamingAuto !== false : true
                onToggled: v => { if (page.ctx) page.ctx.setSystem("gamingAuto", v); }
            }
        }
    }

    Sheet {
        id: healthSheet
        primaryText: I18n.tr("Done")
        leftText: I18n.tr("Learn More\u2026")
        onLeftClicked: Qt.openUrlExternally("https://upower.freedesktop.org/")

        Card {
            Field {
                title: I18n.tr("Battery Condition")
                subtitle: I18n.tr("Rechargeable batteries are consumable components that become less effective as they age.")
                Label {
                    width: implicitWidth
                    secondary: true
                    text: page.healthCondition
                    font.pixelSize: Theme.type.body
                }
            }
            Field {
                title: I18n.tr("Maximum Capacity")
                subtitle: I18n.tr("This is a measure of battery capacity relative to when it was new. Lower capacity may result in fewer hours of usage between charges.")
                Label {
                    width: implicitWidth
                    secondary: true
                    text: page.healthPct > 0 ? page.healthPct + "%" : "\u2014"
                    font.pixelSize: Theme.type.body
                }
            }
            Field {
                visible: page.cycles !== ""
                title: I18n.tr("Cycle Count")
                subtitle: page.technology !== "" ? page.technology : ""
                Label {
                    width: implicitWidth
                    secondary: true
                    text: page.cycles
                    font.pixelSize: Theme.type.body
                }
            }
        }
    }

    Sheet {
        id: chargingSheet
        primaryText: I18n.tr("Done")
        leftText: I18n.tr("Learn More\u2026")
        onLeftClicked: Qt.openUrlExternally("https://wiki.archlinux.org/title/Laptop#Battery_charge_thresholds")
        onAccepted: {
            if (page.chargeLimitPath !== "") {
                var limitVal = Math.round(Number(page.chargeLimitDraft));
                var currentLimit = page.chargeLimit >= 0 ? page.chargeLimit : 100;
                if (isFinite(limitVal) && limitVal >= 50 && limitVal <= 100
                        && limitVal !== currentLimit) {
                    page.chargeLimitError = "";
                    PowerBridge.setChargeThreshold(limitVal);
                }
            } else if (page.chargeThresholdSupported) {
                if (page.chargeThresholdDraft !== page.chargeThresholdEnabled) {
                    var target = page.chargeThresholdDraft
                        ? (page.chargeEndThreshold > 0 ? page.chargeEndThreshold : 80)
                        : 100;
                    page.chargeLimitError = "";
                    PowerBridge.setChargeThreshold(target);
                }
            }
        }

        Card {
            Field {
                visible: page.chargeLimitPath !== ""
                title: I18n.tr("Charge Limit")
                subtitle: page.chargeLimitError !== ""
                          ? page.chargeLimitError
                          : I18n.tr("Your computer will charge to ") + page.chargeLimitDraft + I18n.tr("% limit.")
                Slider {
                    width: 200
                    from: 80; to: 100; stepSize: 5
                    value: page.chargeLimitDraft
                    leftLabel: "80%"
                    rightLabel: "100%"
                    onMoved: v => { page.chargeLimitDraft = Math.round(v / 5) * 5; }
                }
            }
            Field {
                visible: page.chargeLimitPath === "" && page.chargeThresholdSupported
                title: I18n.tr("Limit charging to ") + (page.chargeEndThreshold > 0 ? page.chargeEndThreshold : 80) + "%"
                subtitle: page.chargeLimitError !== ""
                          ? page.chargeLimitError
                          : I18n.tr("Reduces battery wear by capping maximum charge via UPower.")
                Toggle {
                    label: I18n.tr("Limit charging to ") + (page.chargeEndThreshold > 0 ? page.chargeEndThreshold : 80) + "%"
                    checked: page.chargeThresholdDraft
                    onToggled: v => { page.chargeThresholdDraft = v; }
                }
            }
            Field {
                visible: page.chargeLimitPath === "" && !page.chargeThresholdSupported
                title: I18n.tr("Charge Limit")
                subtitle: I18n.tr("Hardware charge thresholds are not exposed by this battery's firmware.")
            }
        }
    }

    Sheet {
        id: optionsSheet
        primaryText: I18n.tr("Done")

        Card {
            Field {
                title: I18n.tr("Energy Mode")
                subtitle: page.profileAvailable
                          ? I18n.tr("Choose the active power profile directly.")
                          : I18n.tr("Power profiles are not available on this system.")
                enabled: page.profileAvailable
                SPopUp {
                    model: [I18n.tr("Low Power"), I18n.tr("Automatic"), I18n.tr("High Power")]
                    current: Math.max(0, ["power-saver", "balanced", "performance"].indexOf(page.profile))
                    onActivated: i => page.setProfile(["power-saver", "balanced", "performance"][i])
                }
            }
            Field {
                title: I18n.tr("Prevent automatic sleeping on power adapter when the display is off")
                Toggle {
                    checked: page.ctx && page.ctx.bar ? page.ctx.bar.keepAwake === true : false
                    onToggled: v => { if (page.ctx) page.ctx.setPower("keepAwake", v); }
                }
            }
            Field {
                title: I18n.tr("Show battery percentage in Menu Bar")
                Toggle {
                    checked: page.ctx && page.ctx.bar ? page.ctx.bar.showBatteryPercent !== false : true
                    onToggled: v => { if (page.ctx) page.ctx.setBar("showBatteryPercent", v); }
                }
            }
        }
    }
}
