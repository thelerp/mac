import QtQuick
import UI
import "../.."
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Keyboard")
    description: I18n.tr("Keyboard navigation and typing aids.")
    helpLabel: I18n.tr("Keyboard accessibility help")
    helpUrl: "https://wiki.archlinux.org/title/Accessibility"

    readonly property bool statusChecked: gs.checked
    readonly property bool gsettingsAvailable: gs.available
    property bool toolkitA11y: false
    property bool stickyKeys: false
    property bool stickyTwoKeyOff: false
    property bool stickyBeep: false
    property bool slowKeys: false
    property int slowDelay: 300
    property bool oskEnabled: false
    property string oskBin: ""
    property bool oskRunning: false

    function syncKeyboardEnable(sticky, slow) {
        gs.set("org.gnome.desktop.a11y.keyboard", "enable", (sticky || slow) ? "true" : "false");
    }

    function setOsk(on) {
        page.oskEnabled = on;
        gs.run(["osk", on ? "1" : "0"]);
    }

    GSettingsHelper {
        id: gs
        onStatusLoaded: kv => {
            if ("toolkit_a11y" in kv) page.toolkitA11y = kv.toolkit_a11y === "1";
            if ("sticky_keys" in kv) page.stickyKeys = kv.sticky_keys === "1";
            if ("sticky_two_key_off" in kv) page.stickyTwoKeyOff = kv.sticky_two_key_off === "1";
            if ("sticky_beep" in kv) page.stickyBeep = kv.sticky_beep === "1";
            if ("slow_keys" in kv) page.slowKeys = kv.slow_keys === "1";
            var d = parseInt(kv.slow_delay, 10);
            if (isFinite(d) && d >= 100 && d <= 1000) page.slowDelay = d;
            if ("screen_keyboard" in kv) page.oskEnabled = kv.screen_keyboard === "1";
            if ("osk_bin" in kv) page.oskBin = kv.osk_bin;
            if ("osk_running" in kv) page.oskRunning = kv.osk_running === "1";
            if (page.oskRunning) page.oskEnabled = true;
        }
    }

    Card {
        Field {
            title: I18n.tr("Keyboard navigation")
            subtitle: I18n.tr("Use keyboard shortcuts to navigate through controls in the desktop and supported apps.")
            Row {
                spacing: 10
                Toggle {
                    anchors.verticalCenter: parent.verticalCenter
                    label: I18n.tr("Keyboard navigation")
                    enabled: page.gsettingsAvailable
                    checked: page.toolkitA11y
                    onToggled: v => {
                        page.toolkitA11y = v;
                        gs.set("org.gnome.desktop.interface", "toolkit-accessibility", v ? "true" : "false");
                    }
                }
                InfoButton {
                    anchors.verticalCenter: parent.verticalCenter
                    label: I18n.tr("Keyboard navigation details")
                    onClicked: navSheet.open()
                }
            }
        }
        Item {
            width: parent.width
            height: navKeysLbl.implicitHeight + 12
            Label {
                id: navKeysLbl
                x: Theme.control.inset
                leftPadding: 0
                width: parent.width - 2 * Theme.control.inset
                lineHeight: 1.25
                text: I18n.tr("\u2022 Move forwards: Tab\n\u2022 Move backwards: Shift+Tab\n\u2022 Activate control: Space or Return\n\u2022 Move inside groups: Arrow keys\n\u2022 Dismiss pop-up: Escape")
            }
        }
        Field {
            title: I18n.tr("Keyboard shortcuts")
            subtitle: I18n.tr("Additional keyboard shortcuts can be set in Keyboard settings.")
            Button {
                text: I18n.tr("Keyboard Shortcuts\u2026")
                onClicked: if (page.ctx) page.ctx.push("keyboard")
            }
        }
    }

    Card {
        Field {
            title: I18n.tr("Sticky Keys")
            subtitle: page.gsettingsAvailable || !page.statusChecked
                      ? I18n.tr("Sticky Keys allows modifier keys to be set without having to hold the key down.")
                      : I18n.tr("Requires GSettings (org.gnome.desktop.a11y.keyboard).")
            Row {
                spacing: 10
                Toggle {
                    anchors.verticalCenter: parent.verticalCenter
                    label: I18n.tr("Sticky Keys")
                    enabled: page.gsettingsAvailable
                    checked: page.stickyKeys
                    onToggled: v => {
                        page.stickyKeys = v;
                        gs.set("org.gnome.desktop.a11y.keyboard", "stickykeys-enable", v ? "true" : "false");
                        page.syncKeyboardEnable(v, page.slowKeys);
                    }
                }
                InfoButton {
                    anchors.verticalCenter: parent.verticalCenter
                    label: I18n.tr("Sticky Keys options")
                    enabled: page.gsettingsAvailable
                    onClicked: stickySheet.open()
                }
            }
        }
        Field {
            title: I18n.tr("Slow Keys")
            subtitle: page.gsettingsAvailable || !page.statusChecked
                      ? I18n.tr("Slow Keys adjusts the amount of time between when a key is pressed and when it is activated.")
                      : I18n.tr("Requires GSettings (org.gnome.desktop.a11y.keyboard).")
            Row {
                spacing: 10
                Toggle {
                    anchors.verticalCenter: parent.verticalCenter
                    label: I18n.tr("Slow Keys")
                    enabled: page.gsettingsAvailable
                    checked: page.slowKeys
                    onToggled: v => {
                        page.slowKeys = v;
                        gs.set("org.gnome.desktop.a11y.keyboard", "slowkeys-enable", v ? "true" : "false");
                        page.syncKeyboardEnable(page.stickyKeys, v);
                    }
                }
                InfoButton {
                    anchors.verticalCenter: parent.verticalCenter
                    label: I18n.tr("Slow Keys options")
                    enabled: page.gsettingsAvailable
                    onClicked: slowSheet.open()
                }
            }
        }
    }

    Card {
        Field {
            title: I18n.tr("Accessibility Keyboard")
            subtitle: page.oskBin !== ""
                      ? I18n.tr("Type and interact without a hardware keyboard using ") + page.oskBin + "."
                      : I18n.tr("Lets you type without using a hardware keyboard. Install wvkbd, squeekboard or onboard.")
            Toggle {
                label: I18n.tr("Accessibility Keyboard")
                enabled: page.oskBin !== ""
                checked: page.oskEnabled && page.oskBin !== ""
                onToggled: v => page.setOsk(v)
            }
        }
        Divider {
            visible: page.statusChecked && page.oskBin === ""
            x: Theme.control.inset
            width: parent.width - 2 * Theme.control.inset
        }
        StatusRow {
            visible: page.statusChecked && page.oskBin === ""
            variant: "warning"
            title: I18n.tr("No on-screen keyboard installed")
            subtitle: I18n.tr("Install wvkbd, squeekboard or onboard to enable an on-screen keyboard.")
        }
    }

    Sheet {
        id: navSheet
        title: I18n.tr("Keyboard Navigation")
        primaryText: I18n.tr("Done")

        Card {
            Field {
                title: I18n.tr("Toolkit accessibility")
                subtitle: I18n.tr("Toggles org.gnome.desktop.interface toolkit-accessibility so GTK and AT-SPI apps expose focus and keyboard controls. Desktop UI controls always support Tab, Space, Return, Arrow keys and Escape.")
            }
        }
    }

    Sheet {
        id: stickySheet
        title: I18n.tr("Sticky Keys Options")
        primaryText: I18n.tr("Done")

        Card {
            Field {
                title: I18n.tr("Disable if two keys are pressed together")
                Toggle {
                    label: I18n.tr("Disable if two keys are pressed together")
                    enabled: page.gsettingsAvailable
                    checked: page.stickyTwoKeyOff
                    onToggled: v => {
                        page.stickyTwoKeyOff = v;
                        gs.set("org.gnome.desktop.a11y.keyboard", "stickykeys-two-key-off", v ? "true" : "false");
                    }
                }
            }
            Field {
                title: I18n.tr("Beep when a modifier key is set")
                Toggle {
                    label: I18n.tr("Beep when a modifier key is set")
                    enabled: page.gsettingsAvailable
                    checked: page.stickyBeep
                    onToggled: v => {
                        page.stickyBeep = v;
                        gs.set("org.gnome.desktop.a11y.keyboard", "stickykeys-modifier-beep", v ? "true" : "false");
                    }
                }
            }
        }
    }

    Sheet {
        id: slowSheet
        title: I18n.tr("Slow Keys Options")
        primaryText: I18n.tr("Done")

        Card {
            Field {
                title: I18n.tr("Acceptance delay")
                subtitle: page.slowDelay + " ms"
                Slider {
                    width: 200
                    label: I18n.tr("Acceptance delay")
                    enabled: page.gsettingsAvailable
                    from: 100
                    to: 1000
                    stepSize: 50
                    resetValue: 300
                    leftLabel: I18n.tr("Short")
                    rightLabel: I18n.tr("Long")
                    value: page.slowDelay
                    onMoved: v => {
                        var d = Math.round(v / 50) * 50;
                        page.slowDelay = d;
                        gs.set("org.gnome.desktop.a11y.keyboard", "slowkeys-delay", d);
                    }
                }
            }
        }
    }
}
