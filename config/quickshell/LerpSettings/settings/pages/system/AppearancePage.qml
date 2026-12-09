import QtQuick
import UI
import LerpSystem
import "../.."
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Appearance")
    description: I18n.tr("Theme, accent colour, glass material and fonts.")
    helpLabel: I18n.tr("Appearance Help")
    footerRight: [
        Button {
            text: I18n.tr("More in Accessibility Settings\u2026")
            onClicked: if (page.ctx) page.ctx.push("a11y-display")
        }
    ]

    readonly property var settings: page.ctx ? page.ctx.settings : null
    // Bind through store objects so QML tracks changes; C++ method calls do not notify.
    readonly property var glassData: settings ? settings.glass : ({})
    readonly property var appearanceData: settings && settings.appearance ? settings.appearance : ({})
    readonly property string iconStyle: appearanceData.iconStyle || "default"
    readonly property bool glassMaster: glassData.enabled !== false
    readonly property string glassMode: settings ? settings.glassMode() : "none"
    readonly property bool glassLiquid: glassMode === "liquid"
    readonly property bool glassBlurOn: glassData.blurEnabled !== false
    readonly property bool blurOn: glassMaster && glassBlurOn
    readonly property bool reduceTransparencyOn: glassData.reduceTransparency === true
    readonly property real glassTintValue: glassNum("opacity", 0.42)
    readonly property real glassBlurValue: glassNum("blur", 5)
    readonly property real glassLiquidValue: glassNum("liquid", 1.0)
    readonly property real glassRimValue: glassNum("rim", 0.45)
    readonly property real glassGrainValue: glassNum("grain", 0.015)

    // `dragBlend` keeps preview and slider live during drags before IPC round-trips.
    property real dragBlend: -1
    readonly property real glassSliderPos: dragBlend >= 0 ? dragBlend : Math.max(0, Math.min(1, glassTintValue / 0.78))
    readonly property var liveBlend: dragBlend >= 0 ? blendParams(dragBlend) : null
    readonly property real liveOpacity: liveBlend ? liveBlend.opacity : glassTintValue
    readonly property real liveBlur: liveBlend ? liveBlend.blur : glassBlurValue
    readonly property real liveLiquid: liveBlend ? liveBlend.liquid : glassLiquidValue
    readonly property real liveRim: liveBlend ? liveBlend.rim : glassRimValue
    onGlassDataChanged: dragBlend = -1
    readonly property color previewTint: Theme.dark ? Theme.colors.surfaceHigh : Theme.colors.surface

    function blendParams(k) {
        return {
            opacity: Math.round((k * 0.78) * 100) / 100,
            blur: Math.round(k * 6 + k * k * 14),
            liquid: Math.round((1.50 - k * 1.00) * 100) / 100,
            rim: Math.round((0.80 - k * 0.60) * 100) / 100
        };
    }
    function glassNum(key, fallback) {
        var v = glassData ? glassData[key] : undefined;
        return typeof v === "number" && isFinite(v) ? v : fallback;
    }
    function setGlass(key, value) { if (settings) settings.set("glass", key, value); }
    function applyGlassBlend(t) {
        var k = Math.max(0, Math.min(1, Number(t)));
        page.dragBlend = k;
        if (settings) settings.patch("glass", blendParams(k));
    }
    function setGlassStyle(style) {
        if (!settings) return;
        settings.patch("glass", { enabled: true, style: style, blurEnabled: true, reduceTransparency: false });
    }
    function setIconStyle(style) {
        if (settings) settings.set("appearance", "iconStyle", style);
    }

    readonly property var accentPalette: {
        var out = [];
        for (var i = 0; i < Theme.accentPalette.length; i++) {
            var p = Theme.accentPalette[i];
            out.push({ name: I18n.tr(p.name), c: p.c });
        }
        return out;
    }
    readonly property var accentSwatches: [
        { name: I18n.tr("Multicolor"), c: "multicolor", multicolor: true }
    ].concat(page.accentPalette)
    readonly property string accentMode: appearanceData.accentMode || "multicolor"
    readonly property string currentAccent: page.ctx ? String(page.ctx.dock.accent).toLowerCase() : String(Theme.accent).toLowerCase()
    readonly property string activeSwatch: page.accentMode === "multicolor" ? "multicolor" : page.currentAccent
    readonly property string highlightColor: appearanceData.highlightColor || "auto"
    readonly property int highlightIndex: {
        if (page.highlightColor === "auto") return 0;
        var lc = page.highlightColor.toLowerCase();
        for (var i = 0; i < page.accentPalette.length; i++) {
            if (page.accentPalette[i].c.toLowerCase() === lc) return i + 1;
        }
        return 0;
    }
    readonly property var highlightModel: {
        var out = [I18n.tr("Automatic")];
        for (var i = 0; i < page.accentPalette.length; i++) out.push(page.accentPalette[i].name);
        return out;
    }
    function selectAccentSwatch(c) {
        if (c === "multicolor") {
            if (settings) settings.set("appearance", "accentMode", "multicolor");
            if (page.ctx && page.accentPalette.length > 0) page.ctx.dock.setLook("accent", page.accentPalette[0].c);
            return;
        }
        if (settings) settings.set("appearance", "accentMode", "custom");
        if (page.ctx) page.ctx.dock.setLook("accent", c);
    }

    property bool scrollBarsAvailable: GSettingsBridge.available
        && GSettingsBridge.hasKey("org.gnome.desktop.interface", "overlay-scrolling")
    property bool overlayScrolling: true
    function refreshOverlayScrolling() {
        page.scrollBarsAvailable = GSettingsBridge.available
            && GSettingsBridge.hasKey("org.gnome.desktop.interface", "overlay-scrolling");
        if (!page.scrollBarsAvailable) return;
        page.overlayScrolling = GSettingsBridge.get("org.gnome.desktop.interface", "overlay-scrolling", true) === true;
    }
    function setOverlayScrolling(on) {
        page.overlayScrolling = on;
        if (!page.scrollBarsAvailable) return;
        GSettingsBridge.set("org.gnome.desktop.interface", "overlay-scrolling", on);
    }
    Component.onCompleted: {
        if (GSettingsBridge.available)
            GSettingsBridge.watchSchema("org.gnome.desktop.interface");
        page.refreshOverlayScrolling();
    }
    Connections {
        target: GSettingsBridge
        function onKeyChanged(schema, key, value) {
            if (schema === "org.gnome.desktop.interface" && key === "overlay-scrolling")
                page.overlayScrolling = value === true;
        }
    }

    Card {
        visible: !!page.ctx && page.ctx.pluginTheme !== ""
        Field {
            title: I18n.tr("Theme plugin active")
            subtitle: I18n.tr("A theme plugin overrides the UI accent, radius and motion. The choices below still set the base look used when no theme is selected (Settings → Plugins → Theme).")
        }
    }

    Card {
        Item {
            width: parent.width
            height: 88

            Label {
                x: Theme.control.inset
                y: 14
                width: 150
                text: I18n.tr("Appearance")
                color: Theme.colors.text
                font.pixelSize: Theme.type.body
                topPadding: 0; leftPadding: 0
            }

            Row {
                anchors.right: parent.right
                anchors.rightMargin: Theme.control.inset
                y: 12
                spacing: 12
                Repeater {
                    model: [
                        { id: "light", label: I18n.tr("Light"), dark: false, split: false },
                        { id: "dark",  label: I18n.tr("Dark"),  dark: true,  split: false },
                        { id: "auto",  label: I18n.tr("Auto"),  dark: false, split: true }
                    ]
                    delegate: ThemeTile {
                        required property var modelData
                        label: modelData.label
                        dark: modelData.dark
                        split: modelData.split
                        selected: page.ctx && page.ctx.dock.appearanceMode === modelData.id
                        onClicked: if (page.ctx) page.ctx.dock.setAppearance(modelData.id)
                    }
                }
            }
        }

        Item {
            width: parent.width
            height: glassCol.height + 24

            Divider {
                x: Theme.control.inset
                width: parent.width - 2 * Theme.control.inset
            }

            Column {
                id: glassCol
                x: Theme.control.inset
                y: 14
                width: parent.width - 2 * Theme.control.inset
                spacing: 12

                Item {
                    width: parent.width
                    height: lgPreview.height

                    Label {
                        y: 2
                        width: 150
                        text: I18n.tr("Liquid Glass")
                        color: Theme.colors.text
                        font.pixelSize: Theme.type.body
                        topPadding: 0; leftPadding: 0
                    }

                    LiquidGlassPreview {
                        id: lgPreview
                        anchors.right: parent.right
                        width: 256
                        height: 150
                        source: Qt.resolvedUrl("../../../assets/liquid-glass-preview.jpg")
                        tintValue: page.liveOpacity
                        blurValue: page.liveBlur
                        liquidValue: page.liveLiquid
                        rimValue: page.liveRim
                        grainValue: page.glassGrainValue
                        blurOn: page.blurOn
                        flatMode: !page.glassLiquid
                        tintColor: page.previewTint
                        searchLabel: I18n.tr("Search")
                    }
                }

                Item {
                    width: parent.width
                    height: 32

                    Button {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.tr("Customise Glass\u2026")
                        onClicked: glassSheet.open()
                    }

                    Item {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 256
                        height: 32
                        opacity: page.blurOn ? 1 : 0.45

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 2
                            spacing: 8

                            WGlyph {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16; height: 16
                                kind: "glassClear"
                                color: Theme.colors.text2
                            }
                            Item {
                                width: 208
                                height: 28
                                Slider {
                                    id: glassBlendSlider
                                    width: parent.width
                                    y: 0
                                    enabled: page.blurOn
                                    from: 0; to: 1; stepSize: 0.01
                                    label: I18n.tr("Liquid Glass appearance")
                                    value: page.glassSliderPos
                                    onMoved: v => page.applyGlassBlend(v)
                                }
                                Repeater {
                                    model: [0.06, 0.5, 0.94]
                                    delegate: Rectangle {
                                        required property real modelData
                                        x: Math.round(glassBlendSlider.width * modelData) - 1
                                        y: 23
                                        width: 2; height: 2; radius: 1
                                        color: Theme.colors.text3
                                    }
                                }
                            }
                            WGlyph {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16; height: 16
                                kind: "glassTinted"
                                color: Theme.colors.text2
                            }
                        }
                    }
                }
            }
        }
    }

    Section {
        title: I18n.tr("Theme")

        Item {
            width: parent.width
            height: 60

            Label {
                x: Theme.control.inset
                y: 12
                width: 120
                text: I18n.tr("Colour")
                color: Theme.colors.text
                font.pixelSize: Theme.type.body
                topPadding: 0; leftPadding: 0
            }

            ColorSwatches {
                anchors.right: parent.right
                anchors.rightMargin: Theme.control.inset
                y: 9
                colors: page.accentSwatches
                current: page.activeSwatch
                style: "ring"
                showSelectedName: true
                onPicked: c => page.selectAccentSwatch(c)
            }
        }

        Field {
            title: I18n.tr("Text highlight colour")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("appearance", "highlightColor"))
            Row {
                spacing: 6
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 14; height: 14; radius: 7
                    color: page.highlightIndex > 0 ? page.accentPalette[page.highlightIndex - 1].c : "transparent"
                    gradient: page.highlightIndex === 0 ? autoHighlightGrad : null
                    border.width: 1
                    border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.14)
                    Gradient {
                        id: autoHighlightGrad
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Theme.autoHighlight.start }
                        GradientStop { position: 1.0; color: Theme.autoHighlight.end }
                    }
                }
                SPopUp {
                    anchors.verticalCenter: parent.verticalCenter
                    model: page.highlightModel
                    current: page.highlightIndex
                    onPicked: i => {
                        if (!page.settings) return;
                        if (i <= 0) page.settings.set("appearance", "highlightColor", "auto");
                        else if (i - 1 < page.accentPalette.length)
                            page.settings.set("appearance", "highlightColor", page.accentPalette[i - 1].c);
                    }
                }
            }
        }
    }

    Card {
        Item {
            width: parent.width
            height: 92

            Label {
                x: Theme.control.inset
                y: 14
                width: 160
                text: I18n.tr("Icon & widget style")
                color: Theme.colors.text
                font.pixelSize: Theme.type.body
                topPadding: 0; leftPadding: 0
            }

            Row {
                anchors.right: parent.right
                anchors.rightMargin: Theme.control.inset
                y: 12
                spacing: 10
                Repeater {
                    model: [
                        { id: "default", label: I18n.tr("Default") },
                        { id: "dark",    label: I18n.tr("Dark") },
                        { id: "clear",   label: I18n.tr("Clear") },
                        { id: "tinted",  label: I18n.tr("Tinted") }
                    ]
                    delegate: IconStyleTile {
                        required property var modelData
                        tileStyle: modelData.id
                        label: modelData.label
                        tint: modelData.id === "tinted" ? Theme.accent : "transparent"
                        selected: page.iconStyle === modelData.id
                        onClicked: page.setIconStyle(modelData.id)
                    }
                }
            }
        }
        Field {
            title: I18n.tr("Window buttons")
            subtitle: I18n.tr("Glossy traffic lights or plain flat discs.")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("appearance", "trafficLights"))
            SPopUp {
                model: [I18n.tr("Liquid"), I18n.tr("Flat")]
                current: page.appearanceData.trafficLights === "flat" ? 1 : 0
                onPicked: i => { if (page.settings) page.settings.set("appearance", "trafficLights", i === 1 ? "flat" : "liquid"); }
            }
        }
        Field {
            title: I18n.tr("Font")
            subtitle: I18n.tr("Used for labels and menus")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "fontFamily"))
            SPopUp {
                id: fontPop
                model: ["Inter", "Open Runde", "Noto Sans", "System"]
                current: page.ctx && page.ctx.bar
                         ? Math.max(0, fontPop.model.indexOf(page.ctx.bar.fontFamily))
                         : 0
                onPicked: i => { if (page.ctx) page.ctx.setBar("fontFamily", fontPop.model[i]); }
            }
        }
    }

    Section {
        title: I18n.tr("Windows")

        Field {
            title: I18n.tr("High contrast")
            subtitle: I18n.tr("Near-black or near-white surfaces, stronger borders and text. Accent colours stay.")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "highContrast"))
            Toggle {
                checked: page.ctx && page.ctx.settings ? page.ctx.settings.bar.highContrast === true : false
                onToggled: v => { if (page.ctx) page.ctx.setBar("highContrast", v); }
            }
        }
        Field {
            title: I18n.tr("Reduce transparency")
            subtitle: I18n.tr("Replace Liquid Glass refraction with a flatter, easier-to-read frost surface.")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("glass", "reduceTransparency"))
            Toggle {
                checked: page.reduceTransparencyOn
                onToggled: v => { if (page.settings) page.settings.set("glass", "reduceTransparency", v); }
            }
        }
        Field {
            title: I18n.tr("Automatic contrast")
            subtitle: I18n.tr("Adapt menu bar, popovers and Spotlight text to the wallpaper behind them.")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("bar", "autoContrast"))
            Toggle {
                checked: page.ctx && page.ctx.settings && page.ctx.settings.bar ? page.ctx.settings.bar.autoContrast !== false : true
                onToggled: v => { if (page.ctx) page.ctx.setBar("autoContrast", v); }
            }
        }
    }

    Card {
        Item {
            width: parent.width
            height: scrollCol.height + 24

            Column {
                id: scrollCol
                x: Theme.control.inset
                y: 12
                width: parent.width - 2 * Theme.control.inset
                spacing: 8

                Label {
                    width: parent.width
                    text: I18n.tr("Show scroll bars")
                    color: Theme.colors.text
                    font.pixelSize: Theme.type.body
                    topPadding: 0; leftPadding: 0
                }
                Radio {
                    enabled: page.scrollBarsAvailable
                    text: I18n.tr("When scrolling")
                    checked: page.overlayScrolling
                    onClicked: page.setOverlayScrolling(true)
                }
                Radio {
                    enabled: page.scrollBarsAvailable
                    text: I18n.tr("Always")
                    checked: !page.overlayScrolling
                    onClicked: page.setOverlayScrolling(false)
                }
                Label {
                    visible: !page.scrollBarsAvailable
                    width: parent.width
                    text: I18n.tr("Requires gsettings (GTK desktop schemas) to change scroll-bar visibility.")
                    color: Theme.colors.text2
                    font.pixelSize: Theme.type.small
                    topPadding: 2; leftPadding: 0
                }
            }
        }
    }

    Sheet {
        id: glassSheet
        title: I18n.tr("Liquid Glass")
        primaryText: I18n.tr("Done")

        Card {
            Field {
                title: I18n.tr("Blur")
                subtitle: I18n.tr("Blur the desktop and windows behind the menu bar, Dock, widgets, menus, Spotlight, Control Centre and Settings.")
                locked: Boolean(page.ctx && page.ctx.isLocked && (page.ctx.isLocked("glass", "enabled") || page.ctx.isLocked("glass", "blurEnabled")))
                Toggle {
                    checked: page.blurOn
                    onToggled: v => {
                        page.setGlass("enabled", v);
                        page.setGlass("blurEnabled", v);
                        if (v && page.glassMode === "none") page.setGlass("style", "liquid");
                    }
                }
            }
            Field {
                title: I18n.tr("Blur type")
                subtitle: I18n.tr("Liquid Glass catches the light and refracts; Frost is a flat blur.")
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("glass", "style"))
                opacity: page.blurOn ? 1 : 0.45
                SPopUp {
                    enabled: page.blurOn
                    model: [I18n.tr("Liquid Glass"), I18n.tr("Frost")]
                    current: page.glassLiquid ? 0 : 1
                    onPicked: i => page.setGlassStyle(i === 0 ? "liquid" : "frost")
                }
            }
            Field {
                title: I18n.tr("Frost")
                subtitle: I18n.tr("How far the backdrop is blurred.")
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("glass", "blur"))
                opacity: page.blurOn ? 1 : 0.45
                Slider {
                    width: 200
                    enabled: page.blurOn
                    from: 0; to: 80; stepSize: 1
                    leftLabel: I18n.tr("Clear"); rightLabel: I18n.tr("Very blurry")
                    value: page.glassNum("blur", 5)
                    onMoved: v => page.setGlass("blur", Math.round(v))
                }
            }
            Field {
                title: I18n.tr("Tint")
                subtitle: I18n.tr("How much the glass is filled with black in dark mode, or white in light mode.")
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("glass", "opacity"))
                opacity: page.blurOn ? 1 : 0.45
                Slider {
                    width: 200
                    enabled: page.blurOn
                    from: 0; to: 1; stepSize: 0.01
                    leftLabel: I18n.tr("Clear"); rightLabel: I18n.tr("Tinted")
                    value: page.glassTintValue
                    onMoved: v => page.setGlass("opacity", Math.round(v * 100) / 100)
                }
            }
            Field {
                visible: page.glassLiquid
                title: I18n.tr("Refraction")
                subtitle: I18n.tr("How strongly the edges of Liquid Glass bend what is behind them.")
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("glass", "liquid"))
                opacity: page.blurOn ? 1 : 0.45
                Slider {
                    width: 200
                    enabled: page.blurOn
                    from: 0; to: 1.6; stepSize: 0.05
                    leftLabel: I18n.tr("Flat"); rightLabel: I18n.tr("Strong")
                    value: page.glassNum("liquid", 1.0)
                    onMoved: v => page.setGlass("liquid", Math.round(v * 100) / 100)
                }
            }
            Field {
                visible: page.glassLiquid
                title: I18n.tr("Edge highlight")
                subtitle: I18n.tr("The light that catches the rim of Liquid Glass.")
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("glass", "rim"))
                opacity: page.blurOn ? 1 : 0.45
                Slider {
                    width: 200
                    enabled: page.blurOn
                    from: 0; to: 1; stepSize: 0.01
                    leftLabel: I18n.tr("None"); rightLabel: I18n.tr("Bright")
                    value: page.glassNum("rim", 0.45)
                    onMoved: v => page.setGlass("rim", Math.round(v * 100) / 100)
                }
            }
            Field {
                title: I18n.tr("Window blur")
                subtitle: I18n.tr("Blur behind app windows such as Settings, file pickers and app menus.")
                locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("glass", "windowBlur"))
                Slider {
                    width: 200
                    from: 0; to: 80; stepSize: 1
                    leftLabel: I18n.tr("Clear"); rightLabel: I18n.tr("Very blurry")
                    value: page.glassNum("windowBlur", 40)
                    onMoved: v => page.setGlass("windowBlur", Math.round(v))
                }
            }
        }
    }
}
