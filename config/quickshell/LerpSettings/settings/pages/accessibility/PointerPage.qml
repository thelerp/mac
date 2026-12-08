import QtQuick
import UI
import "../.."
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Pointer Control")
    description: I18n.tr("Pointer and double-click behaviour.")
    helpLabel: I18n.tr("Pointer Control help")
    helpUrl: "https://wiki.archlinux.org/title/Accessibility"

    readonly property bool statusChecked: gs.checked
    readonly property bool gsettingsAvailable: gs.available
    property int doubleClickMs: 400
    property bool ignoreTrackpad: false
    property bool mouseKeys: false
    property int mouseInitDelay: 300
    property int mouseMaxSpeed: 10

    readonly property bool tpDwt: page.ctx && page.ctx.bar ? page.ctx.bar.tpDwt === true : true
    readonly property bool tpDisableOnMouse: page.ctx && page.ctx.bar ? page.ctx.bar.tpDisableOnMouse === true : false
    // Slider runs Slow (0 -> 1000 ms) to Fast (800 -> 200 ms).
    readonly property real doubleClickSliderVal: Math.max(0, Math.min(800, 1000 - page.doubleClickMs))

    GSettingsHelper {
        id: gs
        onStatusLoaded: kv => {
            var d = parseInt(kv.double_click, 10);
            if (isFinite(d) && d >= 200 && d <= 1000) page.doubleClickMs = d;
            if ("tp_send_events" in kv) page.ignoreTrackpad = kv.tp_send_events === "disabled-on-external-mouse";
            if ("mouse_keys" in kv) page.mouseKeys = kv.mouse_keys === "1";
            var idel = parseInt(kv.mouse_init_delay, 10);
            if (isFinite(idel) && idel >= 100 && idel <= 1000) page.mouseInitDelay = idel;
            var spd = parseInt(kv.mouse_max_speed, 10);
            if (isFinite(spd) && spd >= 5 && spd <= 100) page.mouseMaxSpeed = spd;
        }
    }

    Section {
        title: I18n.tr("Mouse & Trackpad")

        Field {
            title: I18n.tr("Double-click speed")
            subtitle: page.gsettingsAvailable
                      ? (page.doubleClickMs + " ms")
                      : (page.statusChecked ? I18n.tr("Requires GSettings.") : "")
            Slider {
                width: 210
                label: I18n.tr("Double-click speed")
                enabled: page.gsettingsAvailable
                opacity: enabled ? 1 : 0.45
                from: 0
                to: 800
                stepSize: 25
                resetValue: 600
                leftLabel: I18n.tr("Slow")
                rightLabel: I18n.tr("Fast")
                value: page.doubleClickSliderVal
                onMoved: v => {
                    var ms = Math.max(200, Math.min(1000, Math.round((1000 - v) / 25) * 25));
                    page.doubleClickMs = ms;
                    gs.set("org.gnome.desktop.peripherals.mouse", "double-click", ms);
                }
            }
        }
        Field {
            title: I18n.tr("Ignore built-in trackpad when mouse is present")
            subtitle: I18n.tr("Automatically disables the laptop touchpad while an external mouse is connected.")
            Toggle {
                label: I18n.tr("Ignore built-in trackpad when mouse is present")
                checked: page.tpDisableOnMouse
                onToggled: v => {
                    if (page.ctx) page.ctx.setInput("tpDisableOnMouse", v);
                    if (page.gsettingsAvailable)
                        gs.set("org.gnome.desktop.peripherals.touchpad", "send-events", v ? "'disabled-on-external-mouse'" : "'enabled'");
                }
            }
        }
        Field {
            title: I18n.tr("Disable trackpad while typing")
            subtitle: I18n.tr("Prevents accidental pointer movement while typing.")
            Toggle {
                label: I18n.tr("Disable trackpad while typing")
                checked: page.tpDwt
                onToggled: v => { if (page.ctx) page.ctx.setInput("tpDwt", v); }
            }
        }
    }

    Item {
        width: parent.width
        height: 24
        Row {
            anchors.right: parent.right
            spacing: 8
            Button {
                text: I18n.tr("Trackpad Options\u2026")
                onClicked: if (page.ctx) page.ctx.push("trackpad")
            }
            Button {
                text: I18n.tr("Mouse Options\u2026")
                onClicked: if (page.ctx) page.ctx.push("mouse")
            }
        }
    }

    Section {
        title: I18n.tr("Alternative Control Methods")

        Field {
            title: I18n.tr("Mouse Keys")
            subtitle: page.gsettingsAvailable || !page.statusChecked
                      ? I18n.tr("Allows the pointer to be controlled using the keyboard keys or number pad.")
                      : I18n.tr("Requires GSettings (org.gnome.desktop.a11y.keyboard).")
            Row {
                spacing: 10
                Toggle {
                    anchors.verticalCenter: parent.verticalCenter
                    label: I18n.tr("Mouse Keys")
                    enabled: page.gsettingsAvailable
                    checked: page.mouseKeys
                    onToggled: v => {
                        page.mouseKeys = v;
                        gs.set("org.gnome.desktop.a11y.keyboard", "mousekeys-enable", v ? "true" : "false");
                    }
                }
                InfoButton {
                    anchors.verticalCenter: parent.verticalCenter
                    label: I18n.tr("Mouse Keys options")
                    enabled: page.gsettingsAvailable
                    onClicked: mouseKeysSheet.open()
                }
            }
        }
    }

    Sheet {
        id: mouseKeysSheet
        title: I18n.tr("Mouse Keys Options")
        primaryText: I18n.tr("Done")

        Card {
            Field {
                title: I18n.tr("Initial delay")
                subtitle: page.mouseInitDelay + " ms"
                Slider {
                    width: 200
                    label: I18n.tr("Initial delay")
                    enabled: page.gsettingsAvailable
                    from: 100
                    to: 1000
                    stepSize: 50
                    resetValue: 300
                    leftLabel: I18n.tr("Short")
                    rightLabel: I18n.tr("Long")
                    value: page.mouseInitDelay
                    onMoved: v => {
                        var d = Math.round(v / 50) * 50;
                        page.mouseInitDelay = d;
                        gs.set("org.gnome.desktop.a11y.keyboard", "mousekeys-init-delay", d);
                    }
                }
            }
            Field {
                title: I18n.tr("Maximum speed")
                subtitle: String(page.mouseMaxSpeed)
                Slider {
                    width: 200
                    label: I18n.tr("Maximum speed")
                    enabled: page.gsettingsAvailable
                    from: 5
                    to: 100
                    stepSize: 5
                    resetValue: 10
                    leftLabel: I18n.tr("Slow")
                    rightLabel: I18n.tr("Fast")
                    value: page.mouseMaxSpeed
                    onMoved: v => {
                        var s = Math.round(v / 5) * 5;
                        page.mouseMaxSpeed = s;
                        gs.set("org.gnome.desktop.a11y.keyboard", "mousekeys-max-speed", s);
                    }
                }
            }
        }
    }
}
