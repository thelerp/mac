import QtQuick
import UI
import "."
import "../.."
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Keyboard")
    description: I18n.tr("Key repeat, input sources, modifier keys and shortcuts.")
    helpLabel: I18n.tr("Keyboard Help")
    helpUrl: "https://wiki.hypr.land/Configuring/Variables/#input"
    footerRight: [
        Button {
            text: I18n.tr("Set Up Bluetooth Keyboard…")
            onClicked: if (page.ctx) page.ctx.push("bluetooth")
        }
    ]

    KeyboardBackend {
        id: kb
        ctx: page.ctx
    }

    Card {
        padding: 14

        Row {
            width: parent.width
            spacing: 24

            Column {
                width: Math.max(0, (parent.width - 24) / 2)
                spacing: 6

                Label {
                    text: I18n.tr("Key repeat rate")
                    secondary: false
                    leftPadding: 0
                    topPadding: 0
                    font.pixelSize: Theme.type.body
                }
                Slider {
                    width: parent.width
                    label: I18n.tr("Key repeat rate")
                    resetValue: 35
                    leftLabel: I18n.tr("Slow")
                    rightLabel: I18n.tr("Fast")
                    from: 10
                    to: 80
                    value: page.ctx && page.ctx.bar && page.ctx.bar.kbRepeatRate !== undefined ? page.ctx.bar.kbRepeatRate : 35
                    onMoved: v => { if (page.ctx) page.ctx.setInput("kbRepeatRate", Math.round(v)); }
                }
            }

            Column {
                width: Math.max(0, (parent.width - 24) / 2)
                spacing: 6

                Label {
                    text: I18n.tr("Delay until repeat")
                    secondary: false
                    leftPadding: 0
                    topPadding: 0
                    font.pixelSize: Theme.type.body
                }
                Slider {
                    width: parent.width
                    label: I18n.tr("Delay until repeat")
                    resetValue: 0.846
                    leftLabel: I18n.tr("Long")
                    rightLabel: I18n.tr("Short")
                    from: 0
                    to: 1
                    value: page.ctx && page.ctx.bar && page.ctx.bar.kbRepeatDelay !== undefined ? 1 - (page.ctx.bar.kbRepeatDelay - 150) / 650 : 0.6
                    onMoved: v => { if (page.ctx) page.ctx.setInput("kbRepeatDelay", Math.round(150 + (1 - v) * 650)); }
                }
            }
        }
    }

    Card {
        Field {
            visible: kb.kbdBacklightAvailable
            title: I18n.tr("Keyboard brightness")
            Slider {
                label: I18n.tr("Keyboard brightness")
                from: 0
                to: 100
                stepSize: 5
                value: kb.kbdBrightness
                onMoved: v => kb.setKbdBrightness(Math.round(v))
            }
        }

        Field {
            title: I18n.tr("Keyboard navigation")
            subtitle: I18n.tr("Use keyboard navigation to move focus between controls. Press the Tab key to move focus forwards and Shift Tab to move focus backwards.")
            Toggle {
                checked: kb.kbNav
                onToggled: v => kb.setKbNav(v)
            }
        }

        Field {
            title: ""
            Button {
                text: I18n.tr("Keyboard Shortcuts…")
                onClicked: shortcutsSheet.openEditor()
            }
        }
    }

    Section {
        title: I18n.tr("Text Input")

        Field {
            title: I18n.tr("Input Sources")
            Row {
                spacing: 10
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 180)
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                    text: kb.layoutSummaryFor(page.ctx && page.ctx.bar ? page.ctx.bar.keyboardLayout : "")
                    secondary: true
                    leftPadding: 0
                    topPadding: 0
                    font.pixelSize: Theme.type.body
                }
                Button {
                    text: I18n.tr("Edit…")
                    onClicked: inputSourcesSheet.openEditor()
                }
            }
        }

        Field {
            title: I18n.tr("Modifier Keys")
            subtitle: kb.modifierSummary
            Button {
                text: I18n.tr("Modifier Keys…")
                onClicked: modifiersSheet.openEditor()
            }
        }
    }

    Label {
        visible: kb.actionError !== ""
        text: kb.actionError
        color: Theme.colors.danger
        wrapMode: Text.WordWrap
    }

    KeyboardShortcutsSheet {
        id: shortcutsSheet
        backend: kb
    }

    InputSourcesSheet {
        id: inputSourcesSheet
        backend: kb
    }

    ModifierKeysSheet {
        id: modifiersSheet
        backend: kb
    }
}
