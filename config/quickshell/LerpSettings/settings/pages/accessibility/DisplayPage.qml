import QtQuick
import UI
import Quickshell.Io
import "../.."
import "../../PageHelpers.js" as Helpers
import LerpCore
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Display")
    description: I18n.tr("Contrast, colours, transparency and pointer size.")
    helpLabel: I18n.tr("Display accessibility help")
    helpUrl: "https://wiki.archlinux.org/title/Accessibility"

    readonly property var settings: page.ctx ? page.ctx.settings : null
    readonly property string hyprHelper: Paths.asset("a11y-hypr.sh")

    property bool statusChecked: false
    property bool hyprAvailable: false
    readonly property bool gsettingsAvailable: gs.available
    property bool invertOn: false
    property string invertMode: "smart"
    property bool showBorders: false
    property bool diffWithoutColour: false
    property real textScale: 1.0
    property int cursorSize: 24

    readonly property bool highContrast: page.settings && page.settings.bar ? page.settings.bar.highContrast === true : false
    readonly property bool reduceTransparency: page.settings && page.settings.glass ? page.settings.glass.reduceTransparency === true : false
    readonly property int barHeight: page.ctx && page.ctx.bar && page.ctx.bar.barHeight !== undefined ? Math.round(page.ctx.bar.barHeight) : 28
    readonly property real uiScaleManual: page.ctx && page.ctx.bar && page.ctx.bar.uiScaleManual !== undefined ? page.ctx.bar.uiScaleManual : 1.0
    readonly property bool uiScaleAuto: page.ctx && page.ctx.bar ? page.ctx.bar.uiScaleAuto !== false : true

    function parseHypr(raw) {
        var kv = Helpers.parseKeyValues(raw);
        if ("hypr" in kv) page.hyprAvailable = kv.hypr === "1";
        if ("invert" in kv) page.invertOn = kv.invert === "1";
        if (kv.invert_mode === "smart" || kv.invert_mode === "classic") page.invertMode = kv.invert_mode;
        if ("show_borders" in kv) page.showBorders = kv.show_borders === "1";
        var sz = parseInt(kv.cursor_size, 10);
        if (isFinite(sz) && sz >= 16 && sz <= 96) page.cursorSize = sz;
        page.statusChecked = true;
    }

    function runHypr(args) {
        var key = Array.isArray(args) && args.length > 0 ? String(args[0]) : "";
        hyprAct.enqueue(["sh", page.hyprHelper].concat(args), key);
    }

    function setInvert(on, mode) {
        page.invertOn = on;
        page.invertMode = mode;
        page.runHypr(["shader-set", on ? mode : "off"]);
    }

    Component.onCompleted: hyprStatus.running = true

    GSettingsHelper {
        id: gs
        onStatusLoaded: kv => {
            if ("show_status_shapes" in kv) page.diffWithoutColour = kv.show_status_shapes === "1";
            var f = parseFloat(kv.text_scale);
            if (isFinite(f) && f >= 0.5 && f <= 2.5) page.textScale = Math.round(f * 100) / 100;
            var sz = parseInt(kv.cursor_size, 10);
            if (isFinite(sz) && sz >= 16 && sz <= 96) page.cursorSize = sz;
        }
    }

    Process {
        id: hyprStatus
        command: ["sh", page.hyprHelper, "status"]
        stdout: StdioCollector { onStreamFinished: page.parseHypr(text) }
        onExited: page.statusChecked = true
    }

    QueuedProcess { id: hyprAct }

    Card {
        Field {
            title: I18n.tr("Invert colours")
            subtitle: !page.hyprAvailable && page.statusChecked
                      ? I18n.tr("Requires a running Hyprland session (decoration:screen_shader).")
                      : ""
            Toggle {
                label: I18n.tr("Invert colours")
                enabled: page.hyprAvailable
                checked: page.invertOn
                onToggled: v => page.setInvert(v, page.invertMode)
            }
        }
        Field {
            title: I18n.tr("Invert colours mode")
            Row {
                spacing: 14
                Radio {
                    text: I18n.tr("Smart")
                    enabled: page.hyprAvailable && page.invertOn
                    checked: page.invertMode === "smart"
                    onClicked: page.setInvert(page.invertOn, "smart")
                }
                Radio {
                    text: I18n.tr("Classic")
                    enabled: page.hyprAvailable && page.invertOn
                    checked: page.invertMode === "classic"
                    onClicked: page.setInvert(page.invertOn, "classic")
                }
            }
        }
        Field {
            title: I18n.tr("Increase contrast")
            Toggle {
                label: I18n.tr("Increase contrast")
                checked: page.highContrast
                onToggled: v => {
                    if (page.ctx) page.ctx.setBar("highContrast", v);
                    gs.set("org.gnome.desktop.a11y.interface", "high-contrast", v ? "true" : "false");
                }
            }
        }
        Field {
            title: I18n.tr("Reduce transparency")
            Toggle {
                label: I18n.tr("Reduce transparency")
                checked: page.reduceTransparency
                onToggled: v => { if (page.settings) page.settings.set("glass", "reduceTransparency", v); }
            }
        }
        Field {
            title: I18n.tr("Show borders")
            subtitle: !page.hyprAvailable && page.statusChecked
                      ? I18n.tr("Requires a running Hyprland session.")
                      : ""
            Toggle {
                label: I18n.tr("Show borders")
                enabled: page.hyprAvailable
                checked: page.showBorders
                onToggled: v => {
                    page.showBorders = v;
                    page.runHypr(["borders-set", v ? "1" : "0"]);
                }
            }
        }
        Field {
            title: I18n.tr("Differentiate without colour")
            subtitle: !page.gsettingsAvailable && page.statusChecked
                      ? I18n.tr("Requires GSettings (org.gnome.desktop.a11y.interface).")
                      : ""
            Toggle {
                label: I18n.tr("Differentiate without colour")
                enabled: page.gsettingsAvailable
                checked: page.diffWithoutColour
                onToggled: v => {
                    page.diffWithoutColour = v;
                    gs.set("org.gnome.desktop.a11y.interface", "show-status-shapes", v ? "true" : "false");
                }
            }
        }
    }

    Section {
        title: I18n.tr("Text")
        Field {
            title: I18n.tr("Text size")
            subtitle: I18n.tr("Set your preferred reading size for the desktop and supported apps.")
            chevron: true
            onClicked: textSizeSheet.open()
            Label {
                width: implicitWidth
                text: Math.abs(page.textScale - 1.0) < 0.01 && Math.abs(page.uiScaleManual - 1.0) < 0.01
                      ? I18n.tr("Default")
                      : (Math.round(page.textScale * 100) + "%")
                font.pixelSize: Theme.type.body
            }
        }
        Field {
            title: I18n.tr("Menu bar size")
            subtitle: I18n.tr("Switch between the default (28 pt) and large (36 pt) menu bar height.")
            Row {
                spacing: 14
                Radio {
                    text: I18n.tr("Default")
                    checked: page.barHeight <= 30
                    onClicked: if (page.ctx) page.ctx.setBar("barHeight", 28)
                }
                Radio {
                    text: I18n.tr("Large")
                    checked: page.barHeight > 30
                    onClicked: if (page.ctx) page.ctx.setBar("barHeight", 36)
                }
            }
        }
    }

    Section {
        title: I18n.tr("Pointer")
        Field {
            title: I18n.tr("Pointer size")
            subtitle: !page.hyprAvailable && !page.gsettingsAvailable && page.statusChecked
                      ? I18n.tr("Requires an active compositor session or GSettings.")
                      : (page.cursorSize + " px")
            Slider {
                width: 210
                label: I18n.tr("Pointer size")
                enabled: page.hyprAvailable || page.gsettingsAvailable
                opacity: enabled ? 1 : 0.45
                from: 24
                to: 64
                stepSize: 4
                resetValue: 24
                leftLabel: I18n.tr("Normal")
                rightLabel: I18n.tr("Large")
                value: page.cursorSize
                onMoved: v => {
                    var sz = Math.round(v / 4) * 4;
                    page.cursorSize = sz;
                    page.runHypr(["cursor-size", String(sz)]);
                }
            }
        }
    }

    Sheet {
        id: textSizeSheet
        title: I18n.tr("Text Size")
        primaryText: I18n.tr("Done")

        Card {
            Field {
                title: I18n.tr("App text scale")
                subtitle: page.gsettingsAvailable
                          ? (Math.round(page.textScale * 100) + "% (GTK text-scaling-factor)")
                          : I18n.tr("Requires GSettings (org.gnome.desktop.interface).")
                opacity: page.gsettingsAvailable ? 1 : 0.45
                Slider {
                    width: 200
                    label: I18n.tr("App text scale")
                    enabled: page.gsettingsAvailable
                    from: 0.8
                    to: 1.75
                    stepSize: 0.05
                    resetValue: 1.0
                    leftLabel: I18n.tr("Smaller")
                    rightLabel: I18n.tr("Larger")
                    value: page.textScale
                    onMoved: v => {
                        var r = Math.round(v * 20) / 20;
                        page.textScale = r;
                        gs.set("org.gnome.desktop.interface", "text-scaling-factor", r.toFixed(2));
                    }
                }
            }
            Field {
                title: I18n.tr("Automatic UI scaling")
                subtitle: I18n.tr("Adapts shell scale on screens smaller than 1024\u00d7600.")
                Toggle {
                    label: I18n.tr("Automatic UI scaling")
                    checked: page.uiScaleAuto
                    onToggled: v => { if (page.ctx) page.ctx.setBar("uiScaleAuto", v); }
                }
            }
            Field {
                title: I18n.tr("UI scale")
                subtitle: Math.round(uiScaleSlider.value * 100) + "%"
                Slider {
                    id: uiScaleSlider
                    property real pend: 1.0
                    width: 200
                    label: I18n.tr("UI scale")
                    from: 0.5
                    to: 1.25
                    stepSize: 0.05
                    resetValue: 1.0
                    leftLabel: I18n.tr("Smaller")
                    rightLabel: I18n.tr("Larger")
                    value: pressed ? pend : page.uiScaleManual
                    onPressedChanged: if (pressed) pend = Math.max(from, Math.min(to, page.uiScaleManual))
                    onMoved: v => {
                        var r = Math.round(v * 100) / 100;
                        pend = r;
                        if (!pressed && page.ctx) page.ctx.setBar("uiScaleManual", r);
                    }
                    onReleased: { if (page.ctx) page.ctx.setBar("uiScaleManual", Math.round(pend * 100) / 100); }
                }
            }
        }
    }
}
