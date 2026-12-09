import QtQuick
import UI
import "../.."
import LerpCore
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Menu Bar")
    description: I18n.tr("Menu bar appearance, status items, tray arrangement, and capture utilities.")
    helpLabel: I18n.tr("Menu Bar Help")
    onHelpClicked: helpSheet.open()
    footerRight: [
        Button {
            variant: resetBarConfirm.armed ? "destructive" : "secondary"
            text: resetBarConfirm.armed ? I18n.tr("Confirm Reset") : I18n.tr("Reset Menu Bar…")
            onClicked: page.resetMenuBar()
        }
    ]

    readonly property var store: page.ctx ? page.ctx.settings : null
    readonly property string writeError: page.store ? String(page.store.writeError || "") : ""
    readonly property bool barOn: page.ctx && page.ctx.bar ? page.ctx.bar.barEnabled !== false : true
    readonly property bool hasBattery: BatteryService.present
    readonly property int placementCount: page.ctx && page.ctx.bar && page.ctx.bar.barPluginWidgets
        ? page.ctx.bar.barPluginWidgets.length : 0

    readonly property color tintBlue: Qt.rgba(0.24, 0.61, 1.0, 1.0)
    readonly property color tintGreen: Qt.rgba(0.30, 0.85, 0.39, 1.0)
    readonly property color tintPurple: Qt.rgba(0.49, 0.48, 1.0, 1.0)
    readonly property color tintRed: Qt.rgba(1.0, 0.37, 0.49, 1.0)
    readonly property color tintOrange: Qt.rgba(1.0, 0.62, 0.04, 1.0)
    readonly property color tintGrey: Qt.rgba(0.72, 0.72, 0.75, 1.0)

    readonly property var rightOrderList: {
        var src = page.ctx && page.ctx.bar ? page.ctx.bar.barRightOrder : null;
        if (!src || src.length === undefined) return [];
        var out = [];
        for (var i = 0; i < src.length; i++) out.push(String(src[i]));
        return out;
    }
    readonly property bool hasCustomTray: Boolean(page.ctx && page.ctx.bar
        && ((page.ctx.bar.barTrayOrder && page.ctx.bar.barTrayOrder.length > 0)
            || (page.ctx.bar.barTrayHidden && page.ctx.bar.barTrayHidden.length > 0)))
    readonly property var slotMeta: ({
        "tray": { label: I18n.tr("System tray"), wg: "apps", tint: page.tintGrey },
        "rightBeginPlugins": { label: I18n.tr("Tray widgets"), wg: "layers", tint: page.tintPurple },
        "bluetooth": { label: I18n.tr("Bluetooth"), wg: "bluetooth", tint: page.tintBlue },
        "volume": { label: I18n.tr("Sound"), wg: "speaker", tint: page.tintRed },
        "keyboard": { label: I18n.tr("Keyboard layout"), wg: "keyboard", tint: page.tintGrey },
        "ime": { label: I18n.tr("Input method"), wg: "globe", tint: page.tintGrey },
        "recording": { label: I18n.tr("Screen recording"), wg: "record", tint: page.tintRed },
        "battery": { label: I18n.tr("Battery"), wg: "battery", tint: page.tintGreen },
        "wifi": { label: I18n.tr("Wi-Fi"), wg: "wifi", tint: page.tintBlue },
        "search": { label: I18n.tr("Spotlight"), wg: "search", tint: page.tintBlue },
        "controlCenter": { label: I18n.tr("Control Centre"), wg: "cc", tint: page.tintGrey },
        "rightPlugins": { label: I18n.tr("Clock & right widgets"), wg: "calendar", tint: page.tintGrey },
        "privacy": { label: I18n.tr("Privacy indicators"), wg: "shield", tint: page.tintOrange }
    })

    IpcWaiter {
        id: placementWaiter
        process: page.ctx && page.ctx.sourceBar ? page.ctx.sourceBar.placementQuery : null
        hasData: page.placementCount > 0
    }

    ConfirmTimer { id: resetBarConfirm }
    ConfirmTimer { id: resetOrderConfirm }
    ConfirmTimer { id: resetTrayConfirm }

    function slotLabel(key) {
        var meta = page.slotMeta[key];
        return meta ? meta.label : key;
    }
    function slotGlyph(key) {
        var meta = page.slotMeta[key];
        return meta ? meta.wg : "apps";
    }
    function slotTint(key) {
        var meta = page.slotMeta[key];
        return meta ? meta.tint : page.tintGrey;
    }

    function readPlacements() {
        if (!page.ctx || !page.ctx.sourceBar) return;
        placementWaiter.start();
        page.ctx.sourceBar.refreshPlugins();
    }

    function moveRightSlot(key, delta) {
        if (!page.ctx || !page.ctx.bar) return;
        var list = [];
        for (var i = 0; i < page.rightOrderList.length; i++) list.push(page.rightOrderList[i]);
        var idx = list.indexOf(key);
        var target = idx + delta;
        if (idx < 0 || target < 0 || target >= list.length) return;
        var tmp = list[idx];
        list[idx] = list[target];
        list[target] = tmp;
        page.ctx.bar.setBarRightOrder(list);
    }

    function pluginZoneOf(sec) {
        if (!sec) return "right";
        if (sec === "left") return "left";
        if (sec === "rightBegin") return "rightBegin";
        if (sec.indexOf("center") === 0) return "center";
        return "right";
    }

    function pluginZoneIndex(zone) {
        if (zone === "left") return 0;
        if (zone === "center") return 1;
        if (zone === "rightBegin") return 2;
        return 3;
    }

    function pluginsInZone(zone) {
        var all = page.ctx && page.ctx.bar && page.ctx.bar.barPluginWidgets
            && page.ctx.bar.barPluginWidgets.length !== undefined
            ? page.ctx.bar.barPluginWidgets : [];
        var out = [];
        for (var i = 0; i < all.length; i++) {
            var w = all[i];
            if (!w || !w.id) continue;
            var wZone = page.pluginZoneOf(w.section);
            if (wZone === zone) {
                out.push({
                    id: String(w.id),
                    name: String(w.name || w.id),
                    zone: wZone,
                    section: String(w.section || zone),
                    index: w.index !== undefined ? Number(w.index) : 0
                });
            }
        }
        out.sort(function(a, b) {
            if (a.index !== b.index) return a.index - b.index;
            return a.id < b.id ? -1 : (a.id > b.id ? 1 : 0);
        });
        return out;
    }

    function movePluginInZone(id, zone, delta) {
        if (!page.ctx || !page.ctx.bar) return;
        var list = page.pluginsInZone(zone);
        var pos = -1;
        for (var i = 0; i < list.length; i++) {
            if (list[i].id === id) { pos = i; break; }
        }
        var target = pos + delta;
        if (pos < 0 || target < 0 || target >= list.length) return;
        var reordered = list.slice();
        var tmp = reordered[pos];
        reordered[pos] = reordered[target];
        reordered[target] = tmp;
        for (var j = 0; j < reordered.length; j++)
            page.ctx.bar.setBarPluginPlacement(reordered[j].id, reordered[j].zone, j);
    }

    function movePluginToZone(id, targetZone) {
        if (!page.ctx || !page.ctx.bar) return;
        var dest = page.pluginsInZone(targetZone);
        page.ctx.bar.setBarPluginPlacement(id, targetZone, dest.length);
    }

    function resetMenuBar() {
        if (!page.ctx || !page.ctx.bar || !resetBarConfirm.check()) return;
        page.ctx.setBar("barEnabled", true);
        page.ctx.setBar("barBackgroundMode", "transparent");
        page.ctx.setBar("barHeight", 28);
        page.ctx.bar.resetBarRightOrder();
        page.ctx.bar.resetBarTray();
    }

    Component.onCompleted: page.readPlacements()

    StatusRow {
        visible: page.writeError !== ""
        variant: "warning"
        title: page.writeError === "rejected"
            ? I18n.tr("The shell rejected that menu bar change")
            : I18n.tr("The shell did not respond to that change")
        subtitle: I18n.tr("Retry the control or check that the desktop shell is running.")
    }

    Card {
        Field {
            title: I18n.tr("Show menu bar")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "barEnabled"))
            Toggle {
                checked: page.barOn
                onToggled: v => { if (ctx.bar) ctx.setBar("barEnabled", v); }
            }
        }
        Field {
            enabled: page.barOn
            opacity: page.barOn ? 1.0 : 0.45
            title: I18n.tr("Menu bar size")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "barHeight"))
            Row {
                spacing: 10
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 38
                    horizontalAlignment: Text.AlignRight
                    text: Math.round(ctx.bar ? ctx.bar.barHeight : 28) + " px"
                    color: Theme.colors.text2
                    font.pixelSize: Theme.type.footnote
                    topPadding: 0; leftPadding: 0
                }
                Slider {
                    anchors.verticalCenter: parent.verticalCenter
                    from: 18
                    to: 48
                    stepSize: 1
                    value: ctx.bar ? ctx.bar.barHeight : 28
                    label: I18n.tr("Menu bar size")
                    leftLabel: I18n.tr("Compact")
                    rightLabel: I18n.tr("Large")
                    resetValue: 28
                    onMoved: v => { if (ctx.bar) ctx.setBar("barHeight", Math.round(v)); }
                }
            }
        }
        Field {
            enabled: page.barOn
            opacity: page.barOn ? 1.0 : 0.45
            title: I18n.tr("Menu bar background")
            subtitle: I18n.tr("Transparent adapts to your wallpaper; Solid matches the active appearance")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "barBackgroundMode"))
            SPopUp {
                label: I18n.tr("Menu bar background")
                model: [I18n.tr("Transparent"), I18n.tr("Solid")]
                current: ctx.bar && ctx.bar.barBackgroundMode === "solid" ? 1 : 0
                onActivated: i => ctx.setBar("barBackgroundMode", i === 1 ? "solid" : "transparent")
            }
        }
        Field {
            enabled: page.barOn
            opacity: page.barOn ? 1.0 : 0.45
            title: I18n.tr("Menu bar logo")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "barLogoMode"))
            SPopUp {
                label: I18n.tr("Menu bar logo")
                model: [I18n.tr("Arch"), I18n.tr("Lerp"), I18n.tr("Custom")]
                current: !ctx.bar || ctx.bar.barLogoMode === "arch" ? 0
                         : (ctx.bar.barLogoMode === "lerp" ? 1 : 2)
                onActivated: i => {
                    if (ctx.bar) ctx.setBar("barLogoMode", ["arch", "lerp", "custom"][i]);
                }
            }
        }
        Field {
            visible: Boolean(ctx.bar && ctx.bar.barLogoMode === "custom")
            enabled: page.barOn
            opacity: page.barOn ? 1.0 : 0.45
            title: I18n.tr("Custom logo image")
            subtitle: I18n.tr("PNG, SVG, or other image file")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "barCustomLogoPath"))
            Row {
                spacing: 6
                TextField {
                    id: barLogoPathInput
                    anchors.verticalCenter: parent.verticalCenter
                    width: 170
                    placeholder: "~/Pictures/logo.png"
                    text: ctx.bar ? ctx.bar.barCustomLogoPath : ""
                    onEditingFinished: { if (ctx.bar) ctx.setBar("barCustomLogoPath", text); }
                    Connections {
                        target: ctx.bar
                        function onBarCustomLogoPathChanged() {
                            if (ctx.bar && barLogoPathInput.text !== ctx.bar.barCustomLogoPath)
                                barLogoPathInput.text = ctx.bar.barCustomLogoPath;
                        }
                    }
                }
                Button {
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.tr("Choose…")
                    size: "small"
                    onClicked: if (page.ctx) page.ctx.pickFile(
                        I18n.tr("Menu bar logo"),
                        { zenity: "Images | *.png *.svg *.jpg *.jpeg *.webp", kdialog: "*.png *.svg *.jpg *.jpeg *.webp" },
                        function(path) {
                            if (path !== "" && page.ctx) page.ctx.setBar("barCustomLogoPath", path);
                        }, page)
                }
                Button {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Boolean(ctx.bar && ctx.bar.barCustomLogoPath !== "")
                    text: I18n.tr("Clear")
                    size: "small"
                    onClicked: { if (ctx.bar) ctx.setBar("barCustomLogoPath", ""); }
                }
            }
        }
    }

    StatusRow {
        visible: !page.barOn
        title: I18n.tr("Menu bar is turned off")
        subtitle: I18n.tr("Turn on Show menu bar above to adjust status icons, tray arrangement, and bar sizing.")
        Button {
            text: I18n.tr("Turn On")
            size: "small"
            onClicked: if (ctx.bar) ctx.setBar("barEnabled", true)
        }
    }

    Section {
        title: I18n.tr("Status Items")
        enabled: page.barOn
        opacity: page.barOn ? 1.0 : 0.45

        Field {
            title: I18n.tr("Clock")
            leading: Glyph { width: 22; height: 22; wg: "calendar"; c1: page.tintGrey; c2: page.tintGrey }
            Button {
                text: I18n.tr("Options…")
                size: "small"
                onClicked: clockSheet.open()
            }
        }
        Field {
            title: I18n.tr("Spotlight")
            leading: Glyph { width: 22; height: 22; wg: "search"; c1: page.tintBlue; c2: page.tintBlue }
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "showSearch"))
            Toggle {
                checked: ctx.bar ? ctx.bar.showSearch : true
                onToggled: v => { if (ctx.bar) ctx.setBar("showSearch", v); }
            }
        }
        Field {
            title: I18n.tr("Wi-Fi")
            leading: Glyph { width: 22; height: 22; wg: "wifi"; c1: page.tintBlue; c2: page.tintBlue }
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "barWidgets"))
            Toggle {
                checked: ctx.bar ? ctx.bar.barWidgetEnabled("wifi") : true
                onToggled: v => { if (ctx.bar) ctx.bar.setBarWidget("wifi", v); }
            }
        }
        Field {
            title: I18n.tr("Bluetooth")
            leading: Glyph { width: 22; height: 22; wg: "bluetooth"; c1: page.tintBlue; c2: page.tintBlue }
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "barWidgets"))
            Toggle {
                checked: ctx.bar ? ctx.bar.barWidgetEnabled("bluetooth") : true
                onToggled: v => { if (ctx.bar) ctx.bar.setBarWidget("bluetooth", v); }
            }
        }
        Field {
            title: I18n.tr("Sound")
            leading: Glyph { width: 22; height: 22; wg: "speaker"; c1: page.tintRed; c2: page.tintRed }
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "barWidgets"))
            Toggle {
                checked: ctx.bar ? ctx.bar.barWidgetEnabled("volume") : true
                onToggled: v => { if (ctx.bar) ctx.bar.setBarWidget("volume", v); }
            }
        }
        Field {
            title: I18n.tr("Battery")
            subtitle: page.hasBattery
                ? (ctx.bar && ctx.bar.showBatteryPercent ? I18n.tr("Showing percentage") : I18n.tr("Icon only"))
                : I18n.tr("No battery detected")
            leading: Glyph { width: 22; height: 22; wg: "battery"; c1: page.tintGreen; c2: page.tintGreen }
            Button {
                text: I18n.tr("Options…")
                size: "small"
                enabled: page.hasBattery
                onClicked: batterySheet.open()
            }
        }
        Field {
            title: I18n.tr("Control Centre")
            leading: Glyph { width: 22; height: 22; wg: "cc"; c1: page.tintGrey; c2: page.tintGrey }
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "barWidgets"))
            Row {
                spacing: 8
                Button {
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.tr("Modules…")
                    size: "small"
                    onClicked: if (page.ctx) page.ctx.push("controlcenter")
                }
                Toggle {
                    anchors.verticalCenter: parent.verticalCenter
                    checked: ctx.bar ? ctx.bar.barWidgetEnabled("controlCenter") : true
                    onToggled: v => { if (ctx.bar) ctx.bar.setBarWidget("controlCenter", v); }
                }
            }
        }
        Field {
            title: I18n.tr("System tray")
            subtitle: I18n.tr("Drag icons on the menu bar to reorder")
            leading: Glyph { width: 22; height: 22; wg: "apps"; c1: page.tintGrey; c2: page.tintGrey }
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "showTray"))
            Row {
                spacing: 8
                Button {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: page.hasCustomTray
                    variant: resetTrayConfirm.armed ? "destructive" : "secondary"
                    text: resetTrayConfirm.armed ? I18n.tr("Confirm Reset") : I18n.tr("Reset")
                    size: "small"
                    onClicked: {
                        if (!ctx.bar || !resetTrayConfirm.check()) return;
                        ctx.bar.resetBarTray();
                    }
                }
                Toggle {
                    anchors.verticalCenter: parent.verticalCenter
                    checked: ctx.bar ? ctx.bar.showTray : true
                    onToggled: v => { if (ctx.bar) ctx.setBar("showTray", v); }
                }
            }
        }
        Repeater {
            model: [
                { id: "keyboard", title: I18n.tr("Keyboard layout"), wg: "keyboard", tint: page.tintGrey },
                { id: "notifications", title: I18n.tr("Notifications"), wg: "bell", tint: page.tintRed },
                { id: "privacy", title: I18n.tr("Privacy indicators"), wg: "shield", tint: page.tintOrange }
            ]
            delegate: Field {
                required property var modelData
                title: modelData.title
                leading: Glyph { width: 22; height: 22; wg: modelData.wg; c1: modelData.tint; c2: modelData.tint }
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "barWidgets"))
                Toggle {
                    checked: ctx.bar ? ctx.bar.barWidgetEnabled(modelData.id) : true
                    onToggled: v => { if (ctx.bar) ctx.bar.setBarWidget(modelData.id, v); }
                }
            }
        }
    }

    Section {
        title: I18n.tr("Left Side")
        enabled: page.barOn
        opacity: page.barOn ? 1.0 : 0.45

        Repeater {
            model: [
                { id: "systemMenu", title: I18n.tr("System menu") },
                { id: "appMenus", title: I18n.tr("Application menu") },
                { id: "workspaces", title: I18n.tr("Workspace switcher") }
            ]
            delegate: Field {
                required property var modelData
                title: modelData.title
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "barWidgets"))
                Toggle {
                    checked: ctx.bar ? ctx.bar.barWidgetEnabled(modelData.id) : true
                    onToggled: v => { if (ctx.bar) ctx.bar.setBarWidget(modelData.id, v); }
                }
            }
        }
    }

    Card {
        enabled: page.barOn
        opacity: page.barOn ? 1.0 : 0.45

        Field {
            title: I18n.tr("Status icon order")
            chevron: true
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "barRightOrder"))
            onClicked: rightOrderSheet.open()
        }
        Field {
            visible: page.placementCount > 0 || placementWaiter.failed
            title: I18n.tr("Plugin bar widgets")
            chevron: true
            onClicked: {
                page.readPlacements();
                pluginOrderSheet.open();
            }
            Label {
                visible: page.placementCount > 0
                width: implicitWidth
                text: String(page.placementCount)
                color: Theme.colors.text2
                font.pixelSize: Theme.type.body
                topPadding: 0; leftPadding: 0
            }
        }
    }

    Section {
        title: I18n.tr("Desktop Utilities")

        Field {
            title: I18n.tr("Clipboard")
            subtitle: ctx.bar && ctx.bar.clipHistory === false
                ? I18n.tr("History paused")
                : (ctx.bar && ctx.bar.clipAutoPaste === false
                    ? I18n.tr("History on · copy only")
                    : I18n.tr("History on · paste after choosing"))
            Button {
                text: I18n.tr("Options…")
                size: "small"
                onClicked: clipboardSheet.open()
            }
        }
        Field {
            title: I18n.tr("Screenshots & Screen Recording")
            subtitle: (ctx.bar && ctx.bar.screenshotDir ? ctx.bar.screenshotDir : "~/Desktop")
                + " · "
                + (ctx.bar && ctx.bar.recordAudio ? I18n.tr("Audio on") : I18n.tr("Audio off"))
            Button {
                text: I18n.tr("Options…")
                size: "small"
                onClicked: captureSheet.open()
            }
        }
    }

    Sheet {
        id: rightOrderSheet
        title: I18n.tr("Status Icon Order")
        primaryText: I18n.tr("Done")
        leftText: resetOrderConfirm.armed ? I18n.tr("Confirm Reset") : I18n.tr("Reset Order")
        leftVariant: resetOrderConfirm.armed ? "destructive" : "secondary"
        sheetWidth: 500
        onLeftClicked: {
            if (!ctx.bar || !resetOrderConfirm.check()) return;
            ctx.bar.resetBarRightOrder();
        }

        Card {
            Repeater {
                model: page.rightOrderList
                delegate: Field {
                    required property string modelData
                    required property int index
                    title: page.slotLabel(modelData)
                    leading: Glyph {
                        width: 22
                        height: 22
                        wg: page.slotGlyph(modelData)
                        c1: page.slotTint(modelData)
                        c2: page.slotTint(modelData)
                    }
                    Row {
                        spacing: 6
                        Button {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "←"
                            size: "small"
                            enabled: index > 0
                            opacity: enabled ? 1.0 : 0.35
                            Accessible.name: I18n.tr("Move left: ") + page.slotLabel(modelData)
                            onClicked: page.moveRightSlot(modelData, -1)
                        }
                        Button {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "→"
                            size: "small"
                            enabled: index < page.rightOrderList.length - 1
                            opacity: enabled ? 1.0 : 0.35
                            Accessible.name: I18n.tr("Move right: ") + page.slotLabel(modelData)
                            onClicked: page.moveRightSlot(modelData, 1)
                        }
                    }
                }
            }
        }
    }

    Sheet {
        id: pluginOrderSheet
        title: I18n.tr("Plugin Bar Widgets")
        primaryText: I18n.tr("Done")
        sheetWidth: 520

        readonly property var zones: [
            { key: "left", label: I18n.tr("Left") },
            { key: "center", label: I18n.tr("Centre") },
            { key: "rightBegin", label: I18n.tr("Tray") },
            { key: "right", label: I18n.tr("Right") }
        ]

        StatusRow {
            visible: placementWaiter.pending && page.placementCount === 0
            busy: true
            title: I18n.tr("Reading plugin widgets…")
        }
        StatusRow {
            visible: placementWaiter.failed
            variant: "warning"
            title: I18n.tr("Could not read plugin widgets")
            Button { text: I18n.tr("Retry"); size: "small"; onClicked: page.readPlacements() }
        }

        Card {
            visible: !placementWaiter.failed && !placementWaiter.pending && page.placementCount === 0
            Field {
                title: I18n.tr("No plugin widgets enabled")
                Button {
                    text: I18n.tr("Plugins…")
                    size: "small"
                    onClicked: {
                        pluginOrderSheet.close();
                        if (page.ctx) page.ctx.push("plugins");
                    }
                }
            }
        }

        Repeater {
            model: pluginOrderSheet.zones
            delegate: Section {
                id: zoneSec
                required property var modelData
                readonly property var zoneWidgets: page.pluginsInZone(modelData.key)
                visible: zoneWidgets.length > 0
                title: modelData.label

                Repeater {
                    model: zoneSec.zoneWidgets
                    delegate: Field {
                        required property var modelData
                        required property int index
                        title: modelData.name
                        Row {
                            spacing: 6
                            SPopUp {
                                anchors.verticalCenter: parent.verticalCenter
                                label: I18n.tr("Bar zone for ") + modelData.name
                                model: [I18n.tr("Left"), I18n.tr("Centre"), I18n.tr("Tray"), I18n.tr("Right")]
                                current: page.pluginZoneIndex(modelData.zone)
                                onActivated: i => {
                                    var nextZone = ["left", "center", "rightBegin", "right"][i];
                                    if (nextZone && nextZone !== modelData.zone)
                                        page.movePluginToZone(modelData.id, nextZone);
                                }
                            }
                            Button {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: zoneSec.zoneWidgets.length > 1
                                text: "←"
                                size: "small"
                                enabled: index > 0
                                opacity: enabled ? 1.0 : 0.35
                                Accessible.name: I18n.tr("Move left: ") + modelData.name
                                onClicked: page.movePluginInZone(modelData.id, modelData.zone, -1)
                            }
                            Button {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: zoneSec.zoneWidgets.length > 1
                                text: "→"
                                size: "small"
                                enabled: index < zoneSec.zoneWidgets.length - 1
                                opacity: enabled ? 1.0 : 0.35
                                Accessible.name: I18n.tr("Move right: ") + modelData.name
                                onClicked: page.movePluginInZone(modelData.id, modelData.zone, 1)
                            }
                        }
                    }
                }
            }
        }
    }

    Sheet {
        id: clockSheet
        title: I18n.tr("Clock Options")
        primaryText: I18n.tr("Done")

        Card {
            Field {
                title: I18n.tr("Show clock in menu bar")
                subtitle: ctx.bar && ctx.bar.pluginsAvailable ? "" : I18n.tr("Requires the running desktop shell")
                Toggle {
                    enabled: Boolean(ctx.bar && ctx.bar.pluginsAvailable)
                    checked: ctx.bar ? ctx.bar.pluginEnabled("lerp.clock") : false
                    onToggled: v => { if (ctx.bar) ctx.bar.setPluginEnabled("lerp.clock", v); }
                }
            }
            Field {
                title: I18n.tr("24-hour clock")
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "use24h"))
                Toggle {
                    checked: ctx.bar ? ctx.bar.use24h : true
                    onToggled: v => { if (ctx.bar) ctx.setBar("use24h", v); }
                }
            }
            Field {
                title: I18n.tr("Show date")
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "showDate"))
                Toggle {
                    checked: ctx.bar ? ctx.bar.showDate : true
                    onToggled: v => { if (ctx.bar) ctx.setBar("showDate", v); }
                }
            }
            Field {
                title: I18n.tr("Show seconds")
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "showSeconds"))
                Toggle {
                    checked: ctx.bar ? ctx.bar.showSeconds : false
                    onToggled: v => { if (ctx.bar) ctx.setBar("showSeconds", v); }
                }
            }
            Field {
                title: I18n.tr("Week starts on Monday")
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "weekStartsMonday"))
                Toggle {
                    checked: ctx.bar ? ctx.bar.weekStartsMonday : false
                    onToggled: v => { if (ctx.bar) ctx.setBar("weekStartsMonday", v); }
                }
            }
        }
    }

    Sheet {
        id: batterySheet
        title: I18n.tr("Battery Options")
        primaryText: I18n.tr("Done")

        Card {
            Field {
                title: I18n.tr("Show percentage")
                subtitle: page.hasBattery
                    ? I18n.tr("Show the charge percentage beside the battery icon in the menu bar")
                    : I18n.tr("No battery was detected on this computer.")
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "showBatteryPercent"))
                Toggle {
                    enabled: page.hasBattery
                    checked: ctx.bar ? ctx.bar.showBatteryPercent : true
                    onToggled: v => { if (ctx.bar) ctx.setBar("showBatteryPercent", v); }
                }
            }
        }
    }

    Sheet {
        id: clipboardSheet
        title: I18n.tr("Clipboard")
        primaryText: I18n.tr("Done")

        Card {
            Field {
                title: I18n.tr("Keep clipboard history")
                subtitle: I18n.tr("Save copied items for Spotlight Clipboard")
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("spotlight", "clipHistory"))
                Toggle {
                    checked: ctx.bar ? ctx.bar.clipHistory : true
                    onToggled: v => { if (ctx.bar) ctx.setSpotlight("clipHistory", v); }
                }
            }
            Field {
                title: I18n.tr("Paste after choosing")
                subtitle: I18n.tr("Insert the selected item directly into the focused app (hold Shift+Return to copy only)")
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("spotlight", "clipAutoPaste"))
                Toggle {
                    checked: ctx.bar ? ctx.bar.clipAutoPaste : true
                    onToggled: v => { if (ctx.bar) ctx.setSpotlight("clipAutoPaste", v); }
                }
            }
        }
    }

    Sheet {
        id: captureSheet
        title: I18n.tr("Screenshots & Screen Recording")
        primaryText: I18n.tr("Done")
        sheetWidth: 540

        Section {
            title: I18n.tr("Screenshots")
            footer: I18n.tr("Press Print to select a region.")

            Field {
                title: I18n.tr("Save to a folder")
                subtitle: I18n.tr("Turn off to copy screenshots to the clipboard only")
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("system", "screenshotSave"))
                Toggle {
                    checked: ctx.bar ? ctx.bar.screenshotSave : true
                    onToggled: v => { if (ctx.bar) ctx.setSystem("screenshotSave", v); }
                }
            }
            Field {
                title: I18n.tr("Save location")
                subtitle: I18n.tr("Leave empty to save on the Desktop")
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("system", "screenshotDir"))
                Row {
                    spacing: 6
                    TextField {
                        id: shotDirInput
                        anchors.verticalCenter: parent.verticalCenter
                        width: 180
                        placeholder: "~/Pictures/Screenshots"
                        text: ctx.bar ? ctx.bar.screenshotDir : ""
                        onEditingFinished: { if (ctx.bar) ctx.setSystem("screenshotDir", text); }
                        Connections {
                            target: ctx.bar
                            function onScreenshotDirChanged() {
                                if (ctx.bar && shotDirInput.text !== ctx.bar.screenshotDir)
                                    shotDirInput.text = ctx.bar.screenshotDir;
                            }
                        }
                    }
                    Button {
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.tr("Choose…")
                        size: "small"
                        onClicked: if (page.ctx) page.ctx.pickFile(I18n.tr("Screenshot folder"), "directory", function(d) {
                            if (d !== "" && page.ctx) page.ctx.setSystem("screenshotDir", d);
                        }, page)
                    }
                }
            }
            Field {
                title: I18n.tr("Quick folders")
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("system", "screenshotDir"))
                SPopUp {
                    label: I18n.tr("Quick folders")
                    property var dirs: ["~/Pictures/Screenshots", "~/Pictures", "~/Desktop", "~/Downloads"]
                    model: [I18n.tr("Screenshots"), I18n.tr("Pictures"), I18n.tr("Desktop"), I18n.tr("Downloads")]
                    current: {
                        var d = ctx.bar ? ctx.bar.screenshotDir.replace(/\/+$/, "") : "";
                        return Math.max(0, dirs.indexOf(d === "" ? "~/Desktop" : d));
                    }
                    onActivated: i => { if (ctx.bar) ctx.setSystem("screenshotDir", dirs[i]); }
                }
            }
            Field {
                title: I18n.tr("Copy to clipboard")
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("system", "screenshotClipboard"))
                Toggle {
                    checked: ctx.bar ? ctx.bar.screenshotClipboard : true
                    onToggled: v => { if (ctx.bar) ctx.setSystem("screenshotClipboard", v); }
                }
            }
            Field {
                title: I18n.tr("Show a notification")
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("system", "screenshotNotify"))
                Toggle {
                    checked: ctx.bar ? ctx.bar.screenshotNotify : true
                    onToggled: v => { if (ctx.bar) ctx.setSystem("screenshotNotify", v); }
                }
            }
        }

        Section {
            title: I18n.tr("Screen Recording")

            Field {
                title: I18n.tr("Record audio")
                subtitle: I18n.tr("Include the default audio source in screen recordings")
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("system", "recordAudio"))
                Toggle {
                    checked: ctx.bar ? ctx.bar.recordAudio === true : false
                    onToggled: v => { if (ctx.bar) ctx.setSystem("recordAudio", v); }
                }
            }
            Field {
                title: I18n.tr("Save location")
                subtitle: I18n.tr("Leave empty to save in Videos")
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("system", "recordDir"))
                Row {
                    spacing: 6
                    TextField {
                        id: recDirInput
                        anchors.verticalCenter: parent.verticalCenter
                        width: 180
                        placeholder: "~/Videos"
                        text: ctx.bar ? (ctx.bar.recordDir || "") : ""
                        onEditingFinished: { if (ctx.bar) ctx.setSystem("recordDir", text); }
                        Connections {
                            target: ctx.bar
                            function onRecordDirChanged() {
                                if (ctx.bar && recDirInput.text !== (ctx.bar.recordDir || ""))
                                    recDirInput.text = ctx.bar.recordDir || "";
                            }
                        }
                    }
                    Button {
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.tr("Choose…")
                        size: "small"
                        onClicked: if (page.ctx) page.ctx.pickFile(I18n.tr("Recording folder"), "directory", function(d) {
                            if (d !== "" && page.ctx) page.ctx.setSystem("recordDir", d);
                        }, page)
                    }
                }
            }
            Field {
                title: I18n.tr("Record every display")
                subtitle: I18n.tr("Off records the focused display; On saves one file per display")
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("system", "recordAllOutputs"))
                Toggle {
                    checked: ctx.bar ? ctx.bar.recordAllOutputs === true : false
                    onToggled: v => { if (ctx.bar) ctx.setSystem("recordAllOutputs", v); }
                }
            }
        }
    }

    Sheet {
        id: helpSheet
        title: I18n.tr("Menu Bar Help")
        primaryText: I18n.tr("Done")

        Card {
            Field {
                title: I18n.tr("Drag tray icons directly")
                subtitle: I18n.tr("Left-click and slide any system tray icon on the top menu bar to change its order. Your layout is saved across reloads.")
            }
            Field {
                title: I18n.tr("Control Centre modules")
                subtitle: I18n.tr("Open Control Centre → Modules… to pick which tiles appear in the Control Centre panel.")
            }
            Field {
                title: I18n.tr("Command-line shortcuts")
                subtitle: I18n.tr("Use lerp bar order, lerp bar tray, and lerp capture from any terminal.")
            }
        }
    }
}
