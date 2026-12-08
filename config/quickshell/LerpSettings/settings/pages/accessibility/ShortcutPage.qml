pragma ComponentBehavior: Bound

import QtQuick
import UI
import Quickshell.Io
import "../.."
import "../../PageHelpers.js" as Helpers
import LerpCore
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Shortcut")
    description: I18n.tr("Quickly turn accessibility features on or off.")
    helpLabel: I18n.tr("Accessibility Shortcut help")
    helpUrl: "https://wiki.archlinux.org/title/Accessibility"

    readonly property string shortcutHelper: Paths.asset("a11y-shortcut.sh")

    readonly property var features: [
        { id: "screen-reader",       label: I18n.tr("Screen Reader") },
        { id: "zoom",                label: I18n.tr("Zoom") },
        { id: "invert",              label: I18n.tr("Invert Display Colour") },
        { id: "sticky-keys",         label: I18n.tr("Sticky Keys") },
        { id: "slow-keys",           label: I18n.tr("Slow Keys") },
        { id: "mouse-keys",          label: I18n.tr("Mouse Keys") },
        { id: "high-contrast",       label: I18n.tr("Increase Contrast") },
        { id: "reduce-transparency", label: I18n.tr("Reduce Transparency") },
        { id: "show-borders",        label: I18n.tr("Show Borders") },
        { id: "reduce-motion",       label: I18n.tr("Reduce Motion") },
        { id: "mono-audio",          label: I18n.tr("Mono Audio") }
    ]

    property var enabledItems: [
        "screen-reader", "zoom", "invert", "sticky-keys", "slow-keys",
        "mouse-keys", "high-contrast", "reduce-transparency",
        "show-borders", "reduce-motion", "mono-audio"
    ]
    property bool speakMenu: false

    function toggleItem(id, on) {
        var next = page.enabledItems.filter(x => x !== id);
        if (on) next.push(id);
        page.enabledItems = next;
        saveProc.enqueue(["sh", page.shortcutHelper, "set-items", next.join(",")], "set-items");
    }

    function setSpeak(on) {
        page.speakMenu = on;
        saveProc.enqueue(["sh", page.shortcutHelper, "set-speak", on ? "1" : "0"], "set-speak");
    }

    function parseStatus(raw) {
        var kv = Helpers.parseKeyValues(raw);
        if ("items" in kv)
            page.enabledItems = kv.items === "" ? [] : kv.items.split(",").filter(s => s.length > 0);
        if ("speak" in kv)
            page.speakMenu = kv.speak === "1";
    }

    Component.onCompleted: statusProc.running = true

    Process {
        id: statusProc
        command: ["sh", page.shortcutHelper, "status"]
        stdout: StdioCollector { onStreamFinished: page.parseStatus(text) }
    }

    QueuedProcess { id: saveProc }

    Card {
        Item {
            width: parent.width
            height: introLbl.implicitHeight + 22
            Label {
                id: introLbl
                x: Theme.control.inset
                y: 12
                leftPadding: 0
                width: parent.width - 2 * Theme.control.inset
                text: I18n.tr("Accessibility features can be switched on and off using Alt+Super+F5 or the lerp-a11y helper. Select which features to toggle on and off:")
            }
        }
        Repeater {
            model: page.features
            delegate: Item {
                id: rowItem
                required property var modelData
                required property int index
                width: parent ? parent.width : 0
                height: 36

                Divider {
                    visible: rowItem.index > 0
                    x: Theme.control.inset
                    width: parent.width - 2 * Theme.control.inset
                }
                Checkbox {
                    x: Theme.control.inset
                    anchors.verticalCenter: parent.verticalCenter
                    text: rowItem.modelData.label
                    checked: page.enabledItems.indexOf(rowItem.modelData.id) >= 0
                    onToggled: v => page.toggleItem(rowItem.modelData.id, v)
                }
            }
        }
    }

    Card {
        Field {
            title: I18n.tr("Speech")
            subtitle: I18n.tr("Speak items in the accessibility shortcut menu when navigated.")
            Toggle {
                label: I18n.tr("Speech")
                checked: page.speakMenu
                onToggled: v => page.setSpeak(v)
            }
        }
    }
}
