import QtQuick
import UI
import LerpCore
import ".."

Item {
    id: modeHeader

    required property var host
    required property var panel
    required property var barPal
    required property string activeChipLabel
    required property string appsCat
    required property string appsHoverName
    required property string actionsTab
    required property string clipFilter
    required property bool appsMenuOpen
    required property var clipFilteredItems
    required property var actionsFilteredItems

    signal chipCleared()
    signal menuToggled()

    readonly property string inputText: modeInput.text
    readonly property string modeGlyph: ({ apps: "appstore", actions: "layers", clip: "clipboard", emoji: "smile" })[panel.spMode] || "search"
    readonly property string modePlaceholder: ({
        apps: I18n.tr("Applications"), actions: I18n.tr("Actions"), clip: I18n.tr("Clipboard"), emoji: I18n.tr("Emoji")
    })[panel.spMode] || I18n.tr("Spotlight Search")
    readonly property bool hasMenuBtn: panel.spMode === "apps" || panel.spMode === "clip"

    function clearInput() { modeInput.text = ""; }
    function focusInput() { modeInput.forceActiveFocus(); }

    height: 54

    BarGlyph {
        x: 20
        anchors.verticalCenter: parent.verticalCenter
        width: 20; height: 20
        kind: modeHeader.modeGlyph
        color: barPal.fg2
    }

    Rectangle {
        id: modeChip
        visible: modeHeader.activeChipLabel !== ""
        x: 50
        anchors.verticalCenter: parent.verticalCenter
        width: visible ? (modeChipText.implicitWidth + 20) : 0
        height: 28
        radius: 8
        color: host.panelDarkMode ? Qt.rgba(1, 1, 1, chipMa.containsMouse ? 0.22 : 0.14) : Qt.rgba(0, 0, 0, chipMa.containsMouse ? 0.14 : 0.08)
        Behavior on color { ColorAnimation { duration: host.reduceMotion ? 0 : Theme.fast } }
        Text {
            id: modeChipText
            anchors.centerIn: parent
            text: modeHeader.activeChipLabel
            color: barPal.fg
            font.family: host.fontForWeight(Font.Medium, barPal.fam); font.pixelSize: 15; font.weight: Font.Medium
        }
        MouseArea {
            id: chipMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                modeHeader.chipCleared();
                modeInput.forceActiveFocus();
            }
        }
    }

    Rectangle {
        visible: panel.spMode === "apps" && modeHeader.appsCat !== "" && modeInput.text === "" && modeHeader.appsHoverName !== ""
        x: modeChip.x + modeChip.width + 8
        anchors.verticalCenter: parent.verticalCenter
        width: visible ? Math.min(modeGhostText.implicitWidth + 18, 220) : 0
        height: 28
        radius: 8
        color: host.panelDarkMode ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.06)
        Text {
            id: modeGhostText
            anchors.centerIn: parent
            width: parent.width - 16
            elide: Text.ElideRight
            text: "\u2014 " + modeHeader.appsHoverName
            color: barPal.fg2
            font.family: host.fontForWeight(Font.Normal, barPal.fam); font.pixelSize: 15
        }
    }

    Text {
        x: modeInput.x + 2
        anchors.verticalCenter: parent.verticalCenter
        visible: modeInput.text === "" && modeHeader.activeChipLabel === ""
        text: modeHeader.modePlaceholder
        color: barPal.fg3
        font.family: host.fontForWeight(Font.Normal, barPal.fam); font.pixelSize: 21
    }

    TextInput {
        id: modeInput
        x: modeChip.visible ? (modeChip.x + modeChip.width + 10) : 50
        width: Math.max(40, parent.width - x - (modeHeader.hasMenuBtn ? 54 : 24) - (modeClear.visible ? 28 : 0))
        anchors.verticalCenter: parent.verticalCenter
        clip: true
        color: barPal.fg
        selectionColor: host.accent
        selectedTextColor: "white"
        font.family: host.fontForWeight(Font.Normal, barPal.fam); font.pixelSize: 21
        onTextChanged: if (panel.spFull) panel.spSetQuery(text)
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Backspace && text === "" && modeHeader.activeChipLabel !== "") {
                modeHeader.chipCleared();
                event.accepted = true;
                return;
            }
            if (panel.spMode === "clip" && modeHeader.clipFilter !== "all" && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                const list = modeHeader.clipFilteredItems;
                if (list.length > 0) {
                    const it = list[Math.max(0, Math.min(panel.spSel, list.length - 1))];
                    panel.pop = "";
                    if (event.modifiers & Qt.ShiftModifier) host.clipPick(it, false);
                    else if (it && it.run) it.run();
                }
                event.accepted = true;
                return;
            }
            if (panel.spMode === "actions" && modeHeader.actionsTab !== "all" && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                const alist = modeHeader.actionsFilteredItems;
                if (alist.length > 0) {
                    const ai = alist[Math.max(0, Math.min(panel.spSel, alist.length - 1))];
                    if (ai) {
                        if (ai.confirm === true && panel.armed !== ai.title) panel.armed = ai.title;
                        else { panel.pop = ""; if (ai.run) ai.run(); }
                    }
                }
                event.accepted = true;
                return;
            }
            panel.spKey(event);
        }
    }

    ClearButton {
        id: modeClear
        anchors.right: parent.right
        anchors.rightMargin: modeHeader.hasMenuBtn ? 50 : 18
        anchors.verticalCenter: parent.verticalCenter
        shown: modeInput.text !== ""
        darkMode: host.panelDarkMode
        reduceMotion: host.reduceMotion
        fgColor: barPal.fg2
        onTriggered: { modeInput.text = ""; modeInput.forceActiveFocus(); }
    }

    Item {
        visible: modeHeader.hasMenuBtn
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        width: 28; height: 28
        Rectangle {
            anchors.fill: parent; radius: 14
            readonly property bool menuOpen: (panel.spMode === "apps" && modeHeader.appsMenuOpen) || (panel.spMode === "clip" && panel.clipMenu)
            color: host.panelDarkMode
                ? Qt.rgba(1, 1, 1, menuOpen ? 0.18 : (dotsMa.containsMouse ? 0.12 : 0))
                : Qt.rgba(0, 0, 0, menuOpen ? 0.12 : (dotsMa.containsMouse ? 0.08 : 0))
            Behavior on color { ColorAnimation { duration: host.reduceMotion ? 0 : Theme.fast } }
        }
        BarGlyph { anchors.centerIn: parent; width: 18; height: 18; kind: "dots"; color: barPal.fg2 }
        MouseArea {
            id: dotsMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: modeHeader.menuToggled()
        }
    }

    Rectangle {
        x: 0; y: parent.height - 1
        width: parent.width; height: 1
        color: barPal.sep
    }
}
