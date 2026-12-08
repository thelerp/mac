import QtQuick
import UI
import "../.."
import "../../DisplayHelpers.js" as DisplayHelpers
import LerpCore
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Displays")
    description: I18n.tr("Resolution, refresh rate, scaling and Night Shift.")
    helpLabel: I18n.tr("Displays Help")
    footerRight: [
        Button {
            text: I18n.tr("Advanced\u2026")
            onClicked: advancedSheet.open()
        },
        Button {
            text: I18n.tr("Night Shift\u2026")
            onClicked: nightShiftSheet.open()
        }
    ]

    readonly property var dock: ctx ? ctx.dock : null
    readonly property var mons: dock ? dock.monList : []
    readonly property var bar: ctx ? ctx.bar : null
    // Read the facade snapshot directly to tell "not loaded" from "no outputs".
    readonly property var displayState: ctx && ctx.sourceDock ? ctx.sourceDock.displayState : null
    readonly property bool displaysLoaded: !!(page.displayState && page.displayState.monList !== undefined)
    readonly property string displayQueryError: ctx && ctx.sourceDock ? (ctx.sourceDock.displayError || "") : ""
    readonly property bool displaysReading: displayWaiter.pending && !page.displaysLoaded && page.displayQueryError === ""

    readonly property string primaryName: dock ? (dock.monitorPrimary || dock.monitor || "") : ""
    readonly property var activeMonitor: {
        var list = page.mons;
        if (!list || list.length === 0) return null;
        if (page.primaryName !== "") {
            for (var i = 0; i < list.length; i++)
                if (list[i].name === page.primaryName) return list[i];
        }
        return list[0];
    }
    readonly property bool activeBuiltIn: !page.activeMonitor || DisplayHelpers.isBuiltIn(page.activeMonitor.name)
    readonly property string activeDisplayName: DisplayHelpers.displayName(page.activeMonitor, I18n.tr("Built-in Display"))
    readonly property url wallpaperUrl: {
        var p = DisplayHelpers.wallpaperPath(page.bar, page.dock);
        return p !== "" ? Paths.fileUrl(p) : "";
    }

    readonly property var activeModes: DisplayHelpers.parseModes(page.activeMonitor)
    readonly property string activeResKey: page.activeMonitor
        ? (page.activeMonitor.width + "x" + page.activeMonitor.height) : ""
    readonly property var activeResolutions: DisplayHelpers.resolutionsFor(page.activeModes, page.activeMonitor)
    readonly property var activeRates: DisplayHelpers.ratesFor(page.activeModes, page.activeResKey, page.activeMonitor)
    property real draftScale: 0
    property string draftScaleOut: ""
    readonly property real activePendingScale: (page.dock && page.activeMonitor
        && page.dock.pendingOut === page.activeMonitor.name && Number(page.dock.pendingScale) > 0)
        ? Number(page.dock.pendingScale) : 0
    readonly property real shownScale: {
        if (page.activePendingScale > 0) return page.activePendingScale;
        if (page.activeMonitor && page.draftScale > 0 && page.draftScaleOut === page.activeMonitor.name)
            return page.draftScale;
        return 0;
    }
    readonly property var activeScales: DisplayHelpers.scalesFor(page.activeMonitor, page.shownScale)

    Timer {
        id: draftScaleTimer
        interval: 1500
        onTriggered: { page.draftScale = 0; page.draftScaleOut = ""; }
    }

    Connections {
        target: page.dock
        function onPendingOutChanged() {
            if (!page.dock || page.dock.pendingOut === "") {
                draftScaleTimer.stop();
                page.draftScale = 0;
                page.draftScaleOut = "";
            }
        }
    }

    function applyScale(scale) {
        if (!page.dock || !page.activeMonitor) return;
        page.draftScale = scale;
        page.draftScaleOut = page.activeMonitor.name;
        draftScaleTimer.restart();
        page.dock.setScale(page.activeMonitor.name, scale);
    }

    function applyRes(entry) {
        if (!page.dock || !page.activeMonitor || !entry || entry.custom) return;
        var h = DisplayHelpers.bestHz(page.activeModes, entry.key, page.activeMonitor.refreshRate || entry.hz);
        page.dock.tryMode(page.activeMonitor.name, entry.key + "@" + Number(h).toFixed(2));
    }
    function applyRate(hz) {
        if (!page.dock || !page.activeMonitor) return;
        var h = DisplayHelpers.bestHz(page.activeModes, page.activeResKey, hz);
        page.dock.tryMode(page.activeMonitor.name, page.activeResKey + "@" + Number(h).toFixed(2));
    }

    component NightTempSlider: Slider {
        id: tempSlider
        width: 200
        resetValue: 0.571
        leftLabel: I18n.tr("Less Warm")
        rightLabel: I18n.tr("More Warm")
        // Hold a local draft while dragging so debounced store writes don't jump the knob.
        property real draft: 0.5
        property bool holding: false
        value: (tempSlider.pressed || tempSlider.holding) ? tempSlider.draft
               : (page.bar ? 1 - (page.bar.nightTemp - 2500) / 3500 : 0.5)
        onMoved: v => {
            tempSlider.draft = v;
            tempSlider.holding = true;
            if (page.ctx) page.ctx.setSystem("nightTemp", Math.round(2500 + (1 - v) * 3500));
        }
        onReleased: tempRelease.restart()
        Timer { id: tempRelease; interval: 900; onTriggered: tempSlider.holding = false }
    }

    IpcWaiter {
        id: displayWaiter
        interval: 4000
        hasData: page.displaysLoaded
    }

    Timer {
        interval: 7000
        repeat: true
        running: page.ctx && page.ctx.dock.settingsOpen
        onTriggered: page.refresh()
    }

    function refresh(retry) {
        if (!page.displaysLoaded && (retry || !displayWaiter.failed))
            displayWaiter.start();
        if (page.dock) page.dock.refreshMons();
    }

    Component.onCompleted: page.refresh()

    DisplayRevertBanner {
        visible: !!(page.dock && page.dock.pendingOut !== "")
        dock: page.dock
        onVisibleChanged: if (visible) page.scrollToTop()
    }

    DisplayHero {
        builtIn: page.activeBuiltIn
        wallpaperUrl: page.wallpaperUrl
        title: page.activeDisplayName
        monitor: page.activeMonitor
        maxTextWidth: page.contentWidth - 20
    }

    Divider { width: parent.width }

    StatusRow {
        visible: page.displaysReading
        width: parent.width
        busy: true
        title: I18n.tr("Reading displays…")
        subtitle: I18n.tr("Waiting for the shell's display snapshot.")
    }

    StatusRow {
        visible: displayWaiter.failed && page.displayQueryError === ""
        width: parent.width
        variant: "warning"
        title: I18n.tr("Could not read displays")
        subtitle: I18n.tr("The shell's live display query did not answer. Check that the desktop shell is running, then Refresh.")
        Button { text: I18n.tr("Refresh"); onClicked: page.refresh(true) }
    }

    StatusRow {
        visible: page.displayQueryError !== ""
        width: parent.width
        variant: "warning"
        title: I18n.tr("Could not refresh displays")
        subtitle: page.displayQueryError + " " + I18n.tr("Showing the last known list.")
        Button { text: I18n.tr("Refresh"); onClicked: page.refresh(true) }
    }

    Card {
        visible: page.activeMonitor !== null

        Field {
            title: I18n.tr("Resolution")
            SPopUp {
                model: page.activeResolutions.map(function (r) {
                    return r.w + " × " + r.h
                        + (r.isDefault ? I18n.tr(" (Default)") : "")
                        + (r.custom ? I18n.tr(" (Current)") : "");
                })
                current: {
                    for (var i = 0; i < page.activeResolutions.length; i++)
                        if (page.activeResolutions[i].key === page.activeResKey) return i;
                    return 0;
                }
                onPicked: i => {
                    if (i >= 0 && i < page.activeResolutions.length)
                        page.applyRes(page.activeResolutions[i]);
                }
            }
        }
        Field {
            title: I18n.tr("Refresh rate")
            SPopUp {
                model: page.activeRates.map(function (h) { return h + " Hz"; })
                current: {
                    if (!page.activeMonitor) return 0;
                    var i = page.activeRates.indexOf(Math.round(page.activeMonitor.refreshRate));
                    return i < 0 ? 0 : i;
                }
                onPicked: i => { if (i >= 0 && i < page.activeRates.length) page.applyRate(page.activeRates[i]); }
            }
        }
        Field {
            title: I18n.tr("Scale")
            SPopUp {
                model: page.activeScales.map(DisplayHelpers.scaleLabel)
                current: DisplayHelpers.scaleIndexFor(page.activeScales, page.activeMonitor, page.shownScale)
                onPicked: i => {
                    if (i >= 0 && i < page.activeScales.length)
                        page.applyScale(page.activeScales[i]);
                }
            }
        }
    }

    Card {
        Field {
            highlight: page.routeProps.focus === "displays.brightness"
            title: I18n.tr("Brightness")
            subtitle: page.bar && page.bar.brightnessAvailable ? "" : I18n.tr("No controllable display brightness backend was found")
            Row {
                spacing: 8
                opacity: page.bar && page.bar.brightnessAvailable ? 1 : 0.45

                WGlyph {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 13; height: 13
                    kind: "sun"
                    color: Theme.colors.text2
                }
                Slider {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 180
                    enabled: page.bar && page.bar.brightnessAvailable
                    value: page.bar && page.bar.brightness !== undefined ? Number(page.bar.brightness) : 0.5
                    onMoved: v => { if (page.bar) page.bar.setBrightness(v); }
                }
                WGlyph {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 17; height: 17
                    kind: "sun"
                    color: Theme.colors.text2
                }
            }
        }
        Field {
            highlight: page.routeProps.focus === "displays.night"
            title: I18n.tr("Night Shift")
            subtitle: I18n.tr("Automatically shift display colours to the warmer end of the spectrum.")
            Toggle {
                checked: page.bar ? page.bar.nightOn === true : false
                onToggled: v => { if (page.ctx) page.ctx.setSystem("nightOn", v); }
            }
        }
        Field {
            highlight: page.routeProps.focus === "displays.temperature"
            title: I18n.tr("Colour Temperature")
            subtitle: page.bar && page.bar.nightTemp !== undefined ? (Math.round(page.bar.nightTemp) + " K") : "4000 K"
            visible: !!(page.bar && page.bar.nightOn === true)
            NightTempSlider {}
        }
    }

    Card {
        visible: page.mons.length > 1
        Field {
            highlight: page.routeProps.focus === "displays.primary"
            title: I18n.tr("Main Display")
            subtitle: I18n.tr("The Dock, lock-screen controls and new widgets appear here.")
            SPopUp {
                model: page.mons.map(function (m) { return m.name; })
                current: {
                    var p = page.primaryName;
                    for (var i = 0; i < page.mons.length; i++)
                        if (page.mons[i].name === p) return i;
                    return 0;
                }
                onPicked: i => { if (page.dock && page.mons[i]) page.dock.setPrimary(page.mons[i].name); }
            }
        }
    }

    Section {
        title: I18n.tr("Connected Displays")
        visible: page.mons.length > 0 || (page.displaysLoaded && page.mons.length === 0)

        Repeater {
            model: page.mons
            delegate: Field {
                required property var modelData
                readonly property bool isMain: page.dock && modelData.name === (page.dock.monitorPrimary || page.dock.monitor)
                readonly property bool isBuiltIn: DisplayHelpers.isBuiltIn(modelData.name)
                highlight: page.routeProps.focus === "displays.monitors"
                chevron: true
                leading: Glyph {
                    wg: isBuiltIn ? "laptop" : "monitor"
                    width: 24; height: 24
                }
                title: DisplayHelpers.displayName(modelData, modelData.name)
                subtitle: modelData.name + " · " + modelData.width + " × " + modelData.height
                          + " @ " + Math.round(modelData.refreshRate) + I18n.tr(" Hz · Scale ") + DisplayHelpers.scaleLabel(modelData.scale)
                          + (modelData.disabled ? I18n.tr(" · Disabled") : "")
                onClicked: if (page.ctx) page.ctx.push("display-monitor", { name: modelData.name })

                Tag {
                    visible: page.mons.length > 1 && isMain
                    text: I18n.tr("Main")
                    variant: "accent"
                }
            }
        }

        Field {
            visible: page.displaysLoaded && page.mons.length === 0
            title: I18n.tr("No displays found")
            subtitle: I18n.tr("The shell reported no outputs. Refresh to try again.")
            Button { text: I18n.tr("Refresh"); onClicked: page.refresh(true) }
        }
    }

    Sheet {
        id: nightShiftSheet
        title: I18n.tr("Night Shift")
        primaryText: I18n.tr("Done")

        Card {
            Field {
                title: I18n.tr("Turn On Night Shift")
                subtitle: I18n.tr("Uses hyprsunset to warm the display colour temperature.")
                Toggle {
                    checked: page.bar ? page.bar.nightOn === true : false
                    onToggled: v => { if (page.ctx) page.ctx.setSystem("nightOn", v); }
                }
            }
            Field {
                title: I18n.tr("Colour Temperature")
                subtitle: page.bar && page.bar.nightTemp !== undefined ? (Math.round(page.bar.nightTemp) + " K") : "4000 K"
                NightTempSlider {}
            }
        }
    }

    Sheet {
        id: advancedSheet
        title: I18n.tr("Advanced")
        primaryText: I18n.tr("Done")

        Card {
            Field {
                title: I18n.tr("Active output")
                subtitle: page.activeMonitor
                          ? (page.activeMonitor.name + " · " + I18n.tr(DisplayHelpers.rotationName(page.activeMonitor.transform))
                             + " · " + page.activeMonitor.x + ", " + page.activeMonitor.y)
                          : I18n.tr("No active display snapshot")
                Button {
                    text: I18n.tr("Refresh")
                    onClicked: page.refresh(true)
                }
            }
            Field {
                visible: page.activeMonitor !== null
                chevron: true
                title: I18n.tr("Per-display Dock & geometry")
                subtitle: I18n.tr("Configure output position, rotation details and Dock overrides for this display.")
                onClicked: {
                    advancedSheet.close();
                    if (page.ctx && page.activeMonitor)
                        page.ctx.push("display-monitor", { name: page.activeMonitor.name });
                }
            }
        }
    }
}
