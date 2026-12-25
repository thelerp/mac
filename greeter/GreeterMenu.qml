pragma ComponentBehavior: Bound
import QtQuick
import Look.Surface

Item {
    id: menu

    required property var st
    required property var glassSrc
    required property Item glassFrame
    required property real u
    required property string fontFamily
    property string mode: "power"   // "power" | "session" | "keyboard" | "a11y"
    property bool preview: false

    signal closed()
    signal pickOtherUser()

    readonly property real ts: st.largeText ? 1.18 : 1.0
    readonly property bool dark: st.darkMode
    readonly property bool hc: st.highContrast
    readonly property color fg: hc ? (dark ? "#ffffff" : "#000000") : (dark ? "#ffffff" : "#14161c")
    readonly property color fgMuted: hc
        ? (dark ? Qt.rgba(1, 1, 1, 0.82) : Qt.rgba(0, 0, 0, 0.78))
        : (dark ? Qt.rgba(1, 1, 1, 0.56) : Qt.rgba(0.08, 0.09, 0.12, 0.58))
    readonly property color hoverBg: dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.08)
    readonly property color dividerColor: hc
        ? (dark ? Qt.rgba(1, 1, 1, 0.36) : Qt.rgba(0, 0, 0, 0.32))
        : (dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.12))
    readonly property color badgeBg: dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.08)

    width: Math.round((mode === "a11y" || mode === "keyboard" ? 248 : 224) * u * (st.largeText ? 1.12 : 1.0))
    height: col.implicitHeight + 16 * u

    component SectionHeader: Text {
        leftPadding: 10 * menu.u
        topPadding: 3 * menu.u
        bottomPadding: 3 * menu.u
        color: menu.fgMuted
        font.family: menu.fontFamily
        font.pixelSize: 11 * menu.u * menu.ts
        font.weight: Font.DemiBold
    }

    component Divider: Rectangle {
        width: col.width - 12 * menu.u
        height: 1
        anchors.horizontalCenter: parent.horizontalCenter
        color: menu.dividerColor
    }

    component MenuRow: Item {
        id: rowItem
        property string label: ""
        property string leadingIcon: ""
        property string badge: ""
        property bool checked: false
        property bool bold: false
        property bool armed: false
        signal activated()

        width: col.width
        height: Math.round(31 * menu.u * menu.ts)

        Rectangle {
            anchors.fill: parent
            radius: 8 * menu.u
            color: rowItem.armed
                ? Qt.rgba(1, 0.27, 0.23, menu.dark ? 0.44 : 0.24)
                : (rowMa.containsMouse ? menu.hoverBg : "transparent")
        }

        Row {
            anchors.fill: parent
            anchors.leftMargin: 10 * menu.u
            anchors.rightMargin: 10 * menu.u
            spacing: 8 * menu.u

            Glyph {
                visible: rowItem.leadingIcon !== ""
                kind: rowItem.leadingIcon
                color: rowItem.armed ? (menu.dark ? "#ffd6d2" : "#b31914") : menu.fg
                width: 14 * menu.u * menu.ts
                height: width
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                text: rowItem.label
                color: rowItem.armed ? (menu.dark ? "#ffd6d2" : "#b31914") : menu.fg
                font.family: menu.fontFamily
                font.pixelSize: 12.5 * menu.u * menu.ts
                font.weight: (rowItem.bold || rowItem.armed) ? Font.DemiBold : Font.Normal
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(40, parent.width
                    - (rowItem.leadingIcon !== "" ? (14 * menu.u * menu.ts + 8 * menu.u) : 0)
                    - (badgePill.visible ? (badgePill.width + 8 * menu.u) : 0)
                    - (rowItem.checked ? (14 * menu.u * menu.ts + 8 * menu.u) : 0))
                elide: Text.ElideRight
            }

            Rectangle {
                id: badgePill
                visible: rowItem.badge !== ""
                anchors.verticalCenter: parent.verticalCenter
                width: badgeTxt.implicitWidth + 10 * menu.u
                height: 17 * menu.u * menu.ts
                radius: height / 2
                color: menu.badgeBg

                Text {
                    id: badgeTxt
                    anchors.centerIn: parent
                    text: rowItem.badge
                    color: menu.fgMuted
                    font.family: menu.fontFamily
                    font.pixelSize: 10 * menu.u * menu.ts
                    font.weight: Font.Medium
                }
            }

            Glyph {
                visible: rowItem.checked
                kind: "check"
                color: menu.fg
                width: 13 * menu.u * menu.ts
                height: width
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        MouseArea {
            id: rowMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: rowItem.activated()
        }
    }

    component SwitchRow: Item {
        id: swItem
        property string label: ""
        property bool checked: false
        signal toggled()

        width: col.width
        height: Math.round(33 * menu.u * menu.ts)

        Rectangle {
            anchors.fill: parent
            radius: 8 * menu.u
            color: swMa.containsMouse ? menu.hoverBg : "transparent"
        }

        Text {
            anchors.left: parent.left
            anchors.leftMargin: 10 * menu.u
            anchors.right: track.left
            anchors.rightMargin: 10 * menu.u
            anchors.verticalCenter: parent.verticalCenter
            text: swItem.label
            color: menu.fg
            font.family: menu.fontFamily
            font.pixelSize: 12.5 * menu.u * menu.ts
            elide: Text.ElideRight
        }

        Rectangle {
            id: track
            anchors.right: parent.right
            anchors.rightMargin: 10 * menu.u
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(32 * menu.u * menu.ts)
            height: Math.round(18 * menu.u * menu.ts)
            radius: height / 2
            color: swItem.checked
                ? "#0a84ff"
                : (menu.dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.18))
            Behavior on color { ColorAnimation { duration: menu.st.reduceMotion ? 1 : 150 } }

            Rectangle {
                y: Math.round(2 * menu.u)
                x: swItem.checked ? (parent.width - width - Math.round(2 * menu.u)) : Math.round(2 * menu.u)
                width: parent.height - Math.round(4 * menu.u)
                height: width
                radius: width / 2
                color: "#ffffff"
                Behavior on x { NumberAnimation { duration: menu.st.reduceMotion ? 1 : 150; easing.type: Easing.OutCubic } }
            }
        }

        MouseArea {
            id: swMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: swItem.toggled()
        }
    }

    Glass {
        visible: !menu.hc
        anchors.fill: parent
        src: menu.glassSrc
        frame: menu.glassFrame
        cornerR: 16 * menu.u
        uiScale: menu.u
        tint: menu.dark ? 0.56 : 0.72
        rim: 0.5
        shadowAmt: 0.55
        dark: menu.dark
    }

    Rectangle {
        visible: menu.hc
        anchors.fill: parent
        radius: 16 * menu.u
        color: menu.dark ? "#0d0f14" : "#f7f8fa"
        border.width: 2
        border.color: menu.dark ? "#ffffff" : "#111318"
    }

    Column {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: 8 * menu.u
        spacing: 2 * menu.u

        MenuRow {
            visible: menu.mode === "power"
            leadingIcon: "user"
            label: menu.st.customUserMode && menu.st.users.length > 0
                ? menu.st.users[0].displayName
                : SurfaceI18n.tr("Other…")
            onActivated: menu.pickOtherUser()
        }

        Divider { visible: menu.mode === "power" && menu.st.config.allowPowerActions }

        Repeater {
            model: (menu.mode === "power" && menu.st.config.allowPowerActions) ? [
                { id: "suspend", icon: "sleep", label: "Sleep" },
                { id: "reboot", icon: "restart", label: "Restart" },
                { id: "poweroff", icon: "shutdown", label: "Shut Down" }
            ] : []
            delegate: MenuRow {
                required property var modelData
                leadingIcon: modelData.icon
                armed: menu.st.pendingPowerAction === modelData.id
                label: armed ? SurfaceI18n.tr("Confirm") + " " + SurfaceI18n.tr(modelData.label) : SurfaceI18n.tr(modelData.label)
                onActivated: menu.st.requestPower(modelData.id)
            }
        }

        SectionHeader {
            visible: menu.mode === "session"
            text: SurfaceI18n.tr("Session")
        }

        Repeater {
            model: menu.mode === "session" ? menu.st.sessions : []
            delegate: MenuRow {
                required property var modelData
                required property int index
                readonly property bool isActive: menu.st.sessionIndex === index
                label: modelData.name
                badge: modelData.sessionType === "x11" ? "X11" : "Wayland"
                checked: isActive
                bold: isActive
                onActivated: {
                    menu.st.selectSession(index);
                    menu.closed();
                }
            }
        }

        SectionHeader {
            visible: menu.mode === "keyboard"
            text: SurfaceI18n.tr("Keyboard Layout")
        }

        Repeater {
            model: menu.mode === "keyboard" ? menu.st.kbLayouts : []
            delegate: MenuRow {
                required property var modelData
                readonly property bool isActive: menu.st.kbLayoutCode === modelData.code
                label: modelData.label
                badge: modelData.shortCode
                checked: isActive
                bold: isActive
                onActivated: {
                    menu.st.selectKeyboardLayout(modelData.code, modelData.variant || "");
                    menu.closed();
                }
            }
        }

        Divider { visible: menu.mode === "keyboard" }

        SectionHeader {
            visible: menu.mode === "keyboard"
            text: SurfaceI18n.tr("More Layouts")
        }

        Flickable {
            visible: menu.mode === "keyboard"
            width: col.width
            height: Math.min(moreKbCol.implicitHeight, Math.round(210 * menu.u * menu.ts))
            contentWidth: width
            contentHeight: moreKbCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: moreKbCol
                width: parent.width
                spacing: 2 * menu.u

                Repeater {
                    model: menu.mode === "keyboard" ? menu.st.allKbLayouts.filter(function (x) { return !x.configured; }) : []
                    delegate: MenuRow {
                        required property var modelData
                        width: moreKbCol.width
                        label: modelData.label
                        badge: modelData.shortCode
                        checked: menu.st.kbLayoutCode === modelData.code
                        onActivated: {
                            menu.st.selectKeyboardLayout(modelData.code, modelData.variant || "");
                            menu.closed();
                        }
                    }
                }
            }
        }

        SectionHeader {
            visible: menu.mode === "a11y"
            text: SurfaceI18n.tr("Accessibility")
        }

        SwitchRow {
            visible: menu.mode === "a11y"
            label: SurfaceI18n.tr("High Contrast")
            checked: menu.st.highContrast
            onToggled: menu.st.toggleHighContrast()
        }

        SwitchRow {
            visible: menu.mode === "a11y"
            label: SurfaceI18n.tr("Large Text")
            checked: menu.st.largeText
            onToggled: menu.st.toggleLargeText()
        }

        SwitchRow {
            visible: menu.mode === "a11y"
            label: SurfaceI18n.tr("Reduce Motion")
            checked: menu.st.reduceMotion
            onToggled: menu.st.toggleReduceMotion()
        }

        SwitchRow {
            visible: menu.mode === "a11y"
            label: SurfaceI18n.tr("On-Screen Keyboard")
            checked: menu.st.oskOpen
            onToggled: menu.st.toggleOsk()
        }

        SwitchRow {
            visible: menu.mode === "a11y" && (menu.st.hasOrca || menu.preview)
            label: SurfaceI18n.tr("Screen Reader")
            checked: menu.st.screenReader
            onToggled: menu.st.toggleScreenReader()
        }

        Divider { visible: menu.mode === "a11y" }

        SectionHeader {
            visible: menu.mode === "a11y"
            text: SurfaceI18n.tr("Magnifier")
        }

        Row {
            visible: menu.mode === "a11y"
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 4 * menu.u
            topPadding: 2 * menu.u
            bottomPadding: 2 * menu.u

            Repeater {
                model: [
                    { label: SurfaceI18n.tr("Off"), val: 1.0 },
                    { label: "1.25×", val: 1.25 },
                    { label: "1.5×", val: 1.5 },
                    { label: "2×", val: 2.0 }
                ]
                delegate: Item {
                    id: magItem
                    required property var modelData
                    readonly property bool active: Math.abs(menu.st.zoomLevel - modelData.val) < 0.05
                    width: Math.round((col.width - 20 * menu.u) / 4)
                    height: Math.round(26 * menu.u * menu.ts)

                    Rectangle {
                        anchors.fill: parent
                        radius: 7 * menu.u
                        color: magItem.active
                            ? (magItem.modelData.val > 1.01 ? "#0a84ff" : (menu.dark ? Qt.rgba(1, 1, 1, 0.24) : Qt.rgba(0, 0, 0, 0.16)))
                            : (zmMa.containsMouse ? menu.hoverBg : menu.badgeBg)
                    }

                    Text {
                        anchors.centerIn: parent
                        text: magItem.modelData.label
                        color: (magItem.active && magItem.modelData.val > 1.01) ? "#ffffff" : menu.fg
                        font.family: menu.fontFamily
                        font.pixelSize: 11.5 * menu.u * menu.ts
                        font.weight: magItem.active ? Font.DemiBold : Font.Medium
                    }

                    MouseArea {
                        id: zmMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: menu.st.setZoomLevel(magItem.modelData.val)
                    }
                }
            }
        }
    }
}
