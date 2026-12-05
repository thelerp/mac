import QtQuick
import UI
import LerpCore.I18n

Sheet {
    id: sheet

    required property var backend

    property string selectedCategory: "Dock"
    property bool anyRecording: false
    property bool addingCustom: false
    property string newShortcutTitle: ""
    property string newShortcutCommand: ""
    property string newShortcutChord: ""

    readonly property var shortcutCategories: [
        { id: "Dock",            wg: "dock",          accentIcon: false },
        { id: "Display",         wg: "sun",           accentIcon: true },
        { id: "Workspaces",      wg: "layers",        accentIcon: false },
        { id: "Windows",         wg: "overlap",       accentIcon: false },
        { id: "Keyboard",        wg: "keyboard",      accentIcon: false },
        { id: "Input Sources",   wg: "globe",         accentIcon: false },
        { id: "Screenshots",     wg: "camera",        accentIcon: false },
        { id: "Spotlight",       wg: "search",        accentIcon: false },
        { id: "Accessibility",   wg: "accessibility", accentIcon: true },
        { id: "App Shortcuts",   wg: "appstore",      accentIcon: true },
        { id: "Modifier Keys",   wg: "gear",          accentIcon: false }
    ]

    readonly property var filteredShortcuts: sheet.backend.filteredShortcutsFor(sheet.selectedCategory)
    readonly property bool isSpecialCategory: sheet.selectedCategory === "Input Sources"
        || sheet.selectedCategory === "Modifier Keys"

    function openEditor(initialCat) {
        sheet.backend.shortcutConflict = "";
        sheet.addingCustom = false;
        sheet.anyRecording = false;
        if (initialCat && initialCat !== "") sheet.selectedCategory = initialCat;
        sheet.backend.syncModifierIndices();
        sheet.backend.loadShortcuts();
        sheet.open();
    }

    function submitCustomShortcut() {
        if (!sheet.backend.addCustomShortcut(sheet.newShortcutTitle, sheet.newShortcutChord, sheet.newShortcutCommand))
            return;
        sheet.addingCustom = false;
        sheet.newShortcutTitle = "";
        sheet.newShortcutCommand = "";
        sheet.newShortcutChord = "";
        sheet.selectedCategory = "App Shortcuts";
    }

    title: I18n.tr("Keyboard Shortcuts")
    fullBleed: true
    sheetWidth: 680
    sheetHeight: 492
    dismissible: !sheet.anyRecording

    Row {
        width: parent.width
        height: parent.height
        spacing: 0

        Rectangle {
            id: catSidebar
            width: 192
            height: parent.height
            color: Theme.dark ? Qt.rgba(0, 0, 0, 0.16) : Qt.rgba(0, 0, 0, 0.03)
            topLeftRadius: 24
            bottomLeftRadius: 24
            topRightRadius: 0
            bottomRightRadius: 0

            Column {
                x: 10
                y: 12
                width: parent.width - 20
                spacing: 2

                Repeater {
                    model: sheet.shortcutCategories
                    delegate: NavRow {
                        required property var modelData
                        readonly property bool isSel: sheet.selectedCategory === modelData.id
                        width: parent.width
                        height: 29
                        textX: 32
                        label: I18n.tr(modelData.id)
                        badge: modelData.id === "App Shortcuts" && sheet.backend.categoryCount("App Shortcuts") > 0
                               ? String(sheet.backend.categoryCount("App Shortcuts")) : ""
                        selected: isSel
                        active: true
                        onClicked: {
                            sheet.selectedCategory = modelData.id;
                            sheet.addingCustom = false;
                            sheet.backend.shortcutConflict = "";
                        }
                        WGlyph {
                            width: 15
                            height: 15
                            kind: modelData.wg
                            color: isSel
                                ? Theme.colors.selectedText
                                : (modelData.accentIcon ? Theme.accent : Theme.colors.text2)
                        }
                    }
                }
            }
        }

        Rectangle {
            width: 1
            height: parent.height
            color: Theme.colors.sep
        }

        Item {
            width: Math.max(0, parent.width - catSidebar.width - 1)
            height: parent.height

            ScrollArea {
                id: shortcutScroll
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: shortcutFooter.top
                contentWidth: shortcutScroll.width
                contentHeight: rightCol.implicitHeight + 36

                Column {
                    id: rightCol
                    x: 18
                    y: 18
                    width: Math.max(0, shortcutScroll.width - 36)
                    spacing: 10

                    Card {
                        visible: !sheet.isSpecialCategory
                        width: parent.width

                        Item {
                            width: parent.width
                            height: helperLbl.implicitHeight + 20
                            Label {
                                id: helperLbl
                                x: 12
                                y: 10
                                width: parent.width - 24
                                text: I18n.tr("To change a shortcut, click the key combination, then type the new keys.")
                                secondary: true
                                font.pixelSize: Theme.type.footnote
                                wrapMode: Text.WordWrap
                                leftPadding: 0
                                topPadding: 0
                            }
                        }

                        Repeater {
                            model: sheet.filteredShortcuts
                            delegate: Item {
                                id: scRow
                                required property var modelData
                                width: parent.width
                                height: modelData.custom && modelData.command !== "" ? 42 : 31

                                Divider {
                                    x: 12
                                    width: parent.width - 24
                                }

                                Checkbox {
                                    x: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    checked: modelData.enabled !== false
                                    description: I18n.tr("Enable shortcut") + " " + (modelData.title || "")
                                    onToggled: v => sheet.backend.updateShortcut(modelData, modelData.chord, v)
                                }

                                Column {
                                    x: 34
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(0, rightControls.x - x - 10)
                                    spacing: 1
                                    Label {
                                        width: parent.width
                                        text: I18n.tr(modelData.title || modelData.action || "")
                                        color: modelData.enabled !== false ? Theme.colors.text : Theme.colors.text2
                                        font.pixelSize: Theme.type.body
                                        wrapMode: Text.NoWrap
                                        elide: Text.ElideRight
                                        leftPadding: 0
                                        topPadding: 0
                                    }
                                    Label {
                                        visible: modelData.custom && modelData.command !== ""
                                        width: parent.width
                                        text: modelData.command || ""
                                        secondary: true
                                        font.pixelSize: Theme.type.small
                                        wrapMode: Text.NoWrap
                                        elide: Text.ElideRight
                                        leftPadding: 0
                                        topPadding: 0
                                    }
                                }

                                Row {
                                    id: rightControls
                                    anchors.right: parent.right
                                    anchors.rightMargin: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4
                                    ShortcutRecorder {
                                        anchors.verticalCenter: parent.verticalCenter
                                        chord: modelData.chord || ""
                                        modified: modelData.modified === true
                                        enabled: modelData.enabled !== false
                                        minimal: true
                                        label: modelData.title || I18n.tr("Shortcut")
                                        onRecordingChangedByUser: active => sheet.anyRecording = active
                                        onChordRecorded: ch => sheet.backend.updateShortcut(modelData, ch, ch !== "")
                                    }
                                    Button {
                                        visible: !modelData.custom && modelData.modified === true
                                        anchors.verticalCenter: parent.verticalCenter
                                        size: "small"
                                        text: I18n.tr("Reset")
                                        onClicked: sheet.backend.updateShortcut(modelData, modelData.defaultChord, true)
                                    }
                                    Button {
                                        visible: modelData.custom === true
                                        anchors.verticalCenter: parent.verticalCenter
                                        size: "small"
                                        variant: "destructive"
                                        text: "\u2212"
                                        description: I18n.tr("Remove custom shortcut")
                                        onClicked: sheet.backend.removeCustomShortcut(modelData)
                                    }
                                }
                            }
                        }

                        Item {
                            visible: sheet.selectedCategory === "App Shortcuts" && sheet.filteredShortcuts.length === 0 && !sheet.addingCustom
                            width: parent.width
                            height: 36
                            Divider { x: 12; width: parent.width - 24 }
                            Label {
                                x: 12
                                anchors.verticalCenter: parent.verticalCenter
                                text: I18n.tr("All Applications — no custom shortcuts yet")
                                secondary: true
                                font.pixelSize: Theme.type.body
                                leftPadding: 0
                                topPadding: 0
                            }
                        }

                        Item {
                            visible: sheet.selectedCategory === "App Shortcuts"
                            width: parent.width
                            height: 32
                            Divider { width: parent.width }
                            Row {
                                x: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4
                                Button {
                                    size: "small"
                                    variant: "ghost"
                                    text: sheet.addingCustom ? I18n.tr("Cancel") : "+"
                                    description: I18n.tr("Add custom shortcut")
                                    onClicked: sheet.addingCustom = !sheet.addingCustom
                                }
                            }
                        }
                    }

                    Card {
                        visible: sheet.selectedCategory === "App Shortcuts" && sheet.addingCustom
                        width: parent.width
                        Field {
                            title: I18n.tr("Menu title")
                            TextField {
                                width: 220
                                placeholder: I18n.tr("e.g. Launch Editor")
                                text: sheet.newShortcutTitle
                                onTextChanged: sheet.newShortcutTitle = text
                            }
                        }
                        Field {
                            title: I18n.tr("Command")
                            TextField {
                                width: 220
                                placeholder: I18n.tr("e.g. kitty -e nvim")
                                text: sheet.newShortcutCommand
                                onTextChanged: sheet.newShortcutCommand = text
                            }
                        }
                        Field {
                            title: I18n.tr("Keyboard shortcut")
                            Row {
                                spacing: 8
                                ShortcutRecorder {
                                    anchors.verticalCenter: parent.verticalCenter
                                    chord: sheet.newShortcutChord
                                    minimal: false
                                    label: I18n.tr("New shortcut")
                                    onRecordingChangedByUser: active => sheet.anyRecording = active
                                    onChordRecorded: ch => sheet.newShortcutChord = ch
                                }
                                Button {
                                    anchors.verticalCenter: parent.verticalCenter
                                    variant: "primary"
                                    text: I18n.tr("Add")
                                    enabled: sheet.newShortcutTitle.trim() !== "" && sheet.newShortcutCommand.trim() !== ""
                                    onClicked: sheet.submitCustomShortcut()
                                }
                            }
                        }
                    }

                    Card {
                        visible: sheet.selectedCategory === "Input Sources"
                        width: parent.width
                        Item {
                            width: parent.width
                            height: 34
                            Label {
                                x: 12
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 24
                                text: I18n.tr("Choose the shortcut used to switch between active keyboard layouts.")
                                secondary: true
                                font.pixelSize: Theme.type.footnote
                                wrapMode: Text.WordWrap
                                leftPadding: 0
                                topPadding: 0
                            }
                        }
                        Field {
                            title: I18n.tr("Select next source in Input menu")
                            SPopUp {
                                model: sheet.backend.grpLabels
                                current: sheet.backend.editGrpIdx
                                onActivated: i => { sheet.backend.editGrpIdx = i; sheet.backend.applyModifiers(); }
                            }
                        }
                    }

                    ModifierKeysForm {
                        visible: sheet.selectedCategory === "Modifier Keys"
                        width: parent.width
                        backend: sheet.backend
                        helperText: I18n.tr("For each modifier key listed below, choose the action you want it to perform from the pop-up menu.")
                        capsTitle: I18n.tr("Caps Lock (\u21EA) key")
                        applyImmediately: true
                    }

                    Label {
                        visible: sheet.backend.shortcutConflict !== ""
                        width: parent.width
                        text: sheet.backend.shortcutConflict
                        color: Theme.colors.warn
                        font.pixelSize: Theme.type.footnote
                        wrapMode: Text.WordWrap
                        leftPadding: 2
                        topPadding: 0
                    }
                }
            }

            Item {
                id: shortcutFooter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 58

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Theme.colors.sep
                }
                Button {
                    visible: sheet.selectedCategory !== "App Shortcuts"
                    x: 18
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.tr("Restore Defaults")
                    onClicked: {
                        if (sheet.selectedCategory === "Modifier Keys" || sheet.selectedCategory === "Input Sources") {
                            sheet.backend.resetModifierDefaults();
                            sheet.backend.applyModifiers();
                        } else {
                            sheet.backend.restoreDefaultShortcuts();
                        }
                    }
                }
                Button {
                    anchors.right: parent.right
                    anchors.rightMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(implicitWidth, 64)
                    variant: "primary"
                    text: I18n.tr("Done")
                    onClicked: sheet.accept()
                }
            }
        }
    }
}
