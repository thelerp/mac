pragma ComponentBehavior: Bound
import QtQuick
import Look.Surface

Item {
    id: osk

    required property var st
    required property var glassSrc
    required property Item glassFrame
    required property real u
    required property string fontFamily

    signal typeChar(string ch)
    signal backspace()
    signal submit()
    signal closeRequested()

    property bool shifted: false
    property bool symbols: false

    readonly property bool dark: st.darkMode
    readonly property bool hc: st.highContrast
    readonly property real ts: st.largeText ? 1.16 : 1.0
    readonly property bool upper: shifted !== st.capsLock
    readonly property color fg: hc ? (dark ? "#ffffff" : "#000000") : (dark ? "#ffffff" : "#14161c")
    readonly property color keyBg: hc
        ? (dark ? "#1d2028" : "#ffffff")
        : (dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.72))
    readonly property color keyPressedBg: hc
        ? (dark ? "#383d4d" : "#d8dce6")
        : (dark ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(0, 0, 0, 0.14))
    readonly property color specialBg: hc
        ? (dark ? "#2a2e3a" : "#e3e6ee")
        : (dark ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(0, 0, 0, 0.08))

    readonly property real keyH: Math.round(36 * u * ts)
    readonly property real gap: Math.round(5 * u)
    readonly property real pad: Math.round(10 * u)

    width: Math.min(Math.round(560 * u * (st.largeText ? 1.08 : 1.0)), parent ? parent.width - 28 * u : 560)
    height: rowsCol.implicitHeight + pad * 2

    readonly property var row1: symbols
        ? ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]
        : ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"]
    readonly property var row2: symbols
        ? ["-", "/", ":", ";", "(", ")", "$", "&", "@", "\""]
        : ["a", "s", "d", "f", "g", "h", "j", "k", "l"]
    readonly property var row3: symbols
        ? [".", ",", "?", "!", "'", "_", "+", "="]
        : ["z", "x", "c", "v", "b", "n", "m"]

    component KeyBtn: Item {
        id: kb
        property string label: ""
        property string iconKind: ""
        property bool iconFlag: false
        property bool special: false
        property bool accent: false
        signal triggered()

        height: osk.keyH

        Rectangle {
            anchors.fill: parent
            radius: 8 * osk.u
            color: kb.accent
                ? (kma.pressed ? "#0066d6" : "#0a84ff")
                : (kma.pressed ? osk.keyPressedBg : (kb.special ? osk.specialBg : osk.keyBg))
            border.width: osk.hc ? 1.5 : 1
            border.color: osk.hc
                ? (osk.dark ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(0, 0, 0, 0.45))
                : (osk.dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.08))
        }

        Glyph {
            visible: kb.iconKind !== ""
            anchors.centerIn: parent
            kind: kb.iconKind
            flag: kb.iconFlag
            color: kb.accent ? "#ffffff" : osk.fg
            width: 15 * osk.u * osk.ts
            height: width
        }

        Text {
            visible: kb.iconKind === ""
            anchors.centerIn: parent
            text: kb.label
            color: kb.accent ? "#ffffff" : osk.fg
            font.family: osk.fontFamily
            font.pixelSize: 13.5 * osk.u * osk.ts
            font.weight: kb.special || kb.accent ? Font.DemiBold : Font.Medium
        }

        MouseArea {
            id: kma
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: kb.triggered()
        }
    }

    Glass {
        visible: !osk.hc
        anchors.fill: parent
        src: osk.glassSrc
        frame: osk.glassFrame
        cornerR: 18 * osk.u
        uiScale: osk.u
        tint: osk.dark ? 0.56 : 0.72
        rim: 0.45
        shadowAmt: 0.55
        dark: osk.dark
    }

    Rectangle {
        visible: osk.hc
        anchors.fill: parent
        radius: 18 * osk.u
        color: osk.dark ? "#0b0d12" : "#f2f4f8"
        border.width: 2
        border.color: osk.dark ? "#ffffff" : "#111318"
    }

    Column {
        id: rowsCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: osk.pad
        spacing: osk.gap

        Row {
            id: row1Item
            width: parent.width
            spacing: osk.gap
            readonly property real kw: (width - osk.gap * (osk.row1.length - 1)) / osk.row1.length
            Repeater {
                model: osk.row1
                delegate: KeyBtn {
                    required property string modelData
                    readonly property string outCh: (!osk.symbols && osk.upper) ? modelData.toUpperCase() : modelData
                    width: row1Item.kw
                    label: outCh
                    onTriggered: {
                        osk.typeChar(outCh);
                        if (osk.shifted) osk.shifted = false;
                    }
                }
            }
        }

        Row {
            id: row2Item
            anchors.horizontalCenter: parent.horizontalCenter
            width: osk.symbols ? parent.width : parent.width * 0.92
            spacing: osk.gap
            readonly property real kw: (width - osk.gap * (osk.row2.length - 1)) / osk.row2.length
            Repeater {
                model: osk.row2
                delegate: KeyBtn {
                    required property string modelData
                    readonly property string outCh: (!osk.symbols && osk.upper) ? modelData.toUpperCase() : modelData
                    width: row2Item.kw
                    label: outCh
                    onTriggered: {
                        osk.typeChar(outCh);
                        if (osk.shifted) osk.shifted = false;
                    }
                }
            }
        }

        Row {
            id: row3Item
            width: parent.width
            spacing: osk.gap
            readonly property real sideW: Math.round(52 * osk.u)
            readonly property real kw: (width - sideW * 2 - osk.gap * (osk.row3.length + 1)) / osk.row3.length

            KeyBtn {
                width: parent.sideW
                special: true
                iconKind: osk.symbols ? "" : "shift"
                iconFlag: osk.shifted
                label: osk.symbols ? "#+" : ""
                accent: !osk.symbols && osk.shifted
                onTriggered: if (!osk.symbols) osk.shifted = !osk.shifted
            }

            Repeater {
                model: osk.row3
                delegate: KeyBtn {
                    required property string modelData
                    readonly property string outCh: (!osk.symbols && osk.upper) ? modelData.toUpperCase() : modelData
                    width: row3Item.kw
                    label: outCh
                    onTriggered: {
                        osk.typeChar(outCh);
                        if (osk.shifted) osk.shifted = false;
                    }
                }
            }

            KeyBtn {
                width: parent.sideW
                special: true
                iconKind: "backspace"
                onTriggered: osk.backspace()
            }
        }

        Row {
            width: parent.width
            spacing: osk.gap
            readonly property real modeW: Math.round(64 * osk.u)
            readonly property real closeW: Math.round(40 * osk.u)
            readonly property real retW: Math.round(78 * osk.u)

            KeyBtn {
                width: parent.modeW
                special: true
                label: osk.symbols ? "ABC" : "123"
                onTriggered: { osk.symbols = !osk.symbols; osk.shifted = false; }
            }

            KeyBtn {
                width: parent.width - parent.modeW - parent.closeW - parent.retW - osk.gap * 3
                label: "Space"
                onTriggered: osk.typeChar(" ")
            }

            KeyBtn {
                width: parent.retW
                accent: true
                iconKind: "arrow"
                onTriggered: osk.submit()
            }

            KeyBtn {
                width: parent.closeW
                special: true
                iconKind: "close"
                onTriggered: osk.closeRequested()
            }
        }
    }
}
