import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.UPower
import LerpSurfaceKit
import "I18n.js" as I18n

Item {
    id: gs

    required property var st
    property bool isPrimary: true
    property bool preview: false
    property string clockOverride: ""
    signal requestPrimary()
    signal requestPreviewQuit()

    property bool shown: false
    property bool enterHeld: false
    property string openMenu: ""      // "" | "kb" | "a11y" | "power" | "session"
    property bool showPassword: false
    property string activeField: st.customUserMode ? "username" : "password"

    readonly property real u: {
        var w = width > 0 ? width : 1920;
        var h = height > 0 ? height : 1080;
        return Math.max(0.7, Math.min(1.0, Math.min(w / 1024, h / 600)));
    }
    readonly property real ts: st.largeText ? 1.20 : 1.0
    readonly property real clockTopY: Math.round(Math.max(42 * u, Math.min(124 * u, (height > 0 ? height : 1080) * 0.075)))
    readonly property real baseLoginBottom: Math.round(Math.max(24 * u, Math.min(64 * u, (height > 0 ? height : 1080) * 0.05)))
    readonly property real loginBottomMargin: st.oskOpen ? (baseLoginBottom + oskPanel.height + 16 * u) : baseLoginBottom
    readonly property string fam: "Open Runde"
    readonly property bool leaving: st.leaving
    readonly property bool animOn: !st.reduceMotion
    readonly property int animBase: animOn ? 560 : 1
    readonly property int animFast: animOn ? 220 : 1
    readonly property int leaveDur: animOn ? 220 : 1

    onLeavingChanged: {
        if (leaving) {
            openMenu = "";
            if (st && st.oskOpen) st.oskOpen = false;
        }
    }

    readonly property bool dark: st.darkMode
    readonly property bool hc: st.highContrast
    readonly property bool seamless: st && st.seamlessHandover === true
    readonly property color pillInk: hc ? (dark ? "#ffffff" : "#000000") : (dark ? "#ffffff" : "#14161c")
    readonly property color pillMuted: hc
        ? (dark ? Qt.rgba(1, 1, 1, 0.80) : Qt.rgba(0, 0, 0, 0.76))
        : (dark ? Qt.rgba(1, 1, 1, 0.62) : Qt.rgba(0.08, 0.09, 0.12, 0.56))
    readonly property color capsTint: dark ? "#ffd60a" : "#b25000"

    readonly property var ck: st.clockCfg || ({})
    readonly property real clockPx: Math.max(56 * u, Math.min((ck.size ? ck.size : 138) * u, (height > 0 ? height : 1080) * 0.175, (width > 0 ? width : 1920) * 0.26))
    readonly property bool ckGlass: ck.material !== "solid" && !st.highContrast
    readonly property real ckIntensity: ck.intensity !== undefined ? ck.intensity : 0.72
    readonly property bool ckShortDate: ck.shortDate !== false

    readonly property string shortKb: st.kbShortCode || ""
    readonly property bool revealPassword: st.echoInput || showPassword

    function toggleMenu(name) {
        openMenu = (openMenu === name) ? "" : name;
        if (openMenu !== "power") st.pendingPowerAction = "";
    }

    function submitAuth() {
        showPassword = false;
        st.submit();
    }

    function typeIntoActive(ch) {
        if (st.busy || leaving) return;
        st.poke();
        if (st.customUserMode && activeField === "username")
            st.setCustomUsername(st.customUsername + ch);
        else
            st.input += ch;
    }

    function backspaceActive(clearAll) {
        if (st.busy || leaving) return;
        st.poke();
        if (st.customUserMode && activeField === "username")
            st.setCustomUsername(clearAll ? "" : st.customUsername.slice(0, -1));
        else
            st.input = clearAll ? "" : st.input.slice(0, -1);
    }

    focus: isPrimary

    Connections {
        target: gs.st
        function onCustomUserModeChanged() {
            gs.activeField = gs.st.customUserMode ? "username" : "password";
            gs.showPassword = false;
        }
        function onActiveUsernameChanged() {
            gs.showPassword = false;
        }
        function onInputChanged() {
            if (gs.st.input.length === 0) gs.showPassword = false;
        }
        function onFailureCountChanged() {
            gs.showPassword = false;
            if (gs.st.failureCount > 0 && gs.animOn) shakeAnim.restart();
        }
    }

    Timer {
        id: showTimer
        interval: 350
        running: true
        onTriggered: gs.shown = true
    }

    Connections {
        target: backdrop
        function onImageStatusChanged() {
            if (backdrop.imageStatus === Image.Ready || backdrop.imageStatus === Image.Error) gs.shown = true;
        }
    }

    opacity: shown && (!leaving || seamless) ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: gs.leaving ? gs.leaveDur : gs.animBase; easing.type: Easing.OutQuint } }

    SceneBackdrop {
        id: backdrop
        anchors.fill: parent
        wallpaper: gs.st.wallpaper
        wallpaperVideo: gs.st.wallpaperVideo
        reduceMotion: gs.st.reduceMotion
        dark: gs.dark
        shown: gs.shown
        leaving: gs.leaving
        initialScale: 1.06
        leavingScale: gs.seamless ? 1.0 : 1.05
        scaleDuration: gs.leaving ? gs.leaveDur : gs.animBase
        topVignetteAlpha: gs.leaving && gs.seamless ? 0.0 : (gs.hc ? 0.52 : (gs.dark ? 0.24 : 0.14))
        bottomVignetteAlpha: gs.leaving && gs.seamless ? 0.0 : (gs.hc ? 0.60 : (gs.dark ? 0.30 : 0.18))
        topVignetteStop: 0.24
        bottomVignetteStop: 0.78
    }

    Item {
        visible: gs.isPrimary && gs.preview
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.leftMargin: 18 * gs.u
        anchors.topMargin: 12 * gs.u
        width: prevLbl.implicitWidth + 18 * gs.u
        height: 24 * gs.u * gs.ts
        z: 10

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: Qt.rgba(0, 0, 0, prevMa.containsMouse ? 0.55 : 0.35)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.24)
        }
        Text {
            id: prevLbl
            anchors.centerIn: parent
            text: "Preview · Esc / Ctrl+Q"
            color: Qt.rgba(1, 1, 1, 0.92)
            font.family: gs.fam
            font.pixelSize: 11.5 * gs.u * gs.ts
            font.weight: Font.Medium
        }
        MouseArea {
            id: prevMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: gs.requestPreviewQuit()
        }
    }

    Text {
        visible: gs.isPrimary && !gs.preview && gs.st.config.showHostname && gs.st.hostname !== ""
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.leftMargin: 20 * gs.u
        anchors.topMargin: 14 * gs.u
        text: gs.st.hostname
        color: Qt.rgba(1, 1, 1, 0.86)
        font.family: gs.fam
        font.pixelSize: 12.5 * gs.u * gs.ts
        font.weight: Font.Medium
        opacity: gs.shown && !gs.leaving ? 0.92 : 0
        z: 10
        Behavior on opacity { NumberAnimation { duration: gs.leaving ? gs.leaveDur : gs.animBase; easing.type: Easing.OutCubic } }
        layer.enabled: true
        layer.effect: MultiEffect { shadowEnabled: true; shadowBlur: 0.5; shadowOpacity: 0.35; shadowVerticalOffset: 1 }
    }

    Row {
        id: topStatus
        visible: gs.isPrimary
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 11 * gs.u
        anchors.rightMargin: 18 * gs.u
        spacing: 8 * gs.u
        opacity: gs.shown && !gs.leaving ? 0.96 : 0
        z: 10
        Behavior on opacity { NumberAnimation { duration: gs.leaving ? gs.leaveDur : gs.animBase; easing.type: Easing.OutCubic } }

        Item {
            id: kbBtn
            visible: gs.shortKb !== ""
            width: kbRow.implicitWidth + 14 * gs.u
            height: 26 * gs.u * gs.ts
            anchors.verticalCenter: parent.verticalCenter

            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: gs.openMenu === "kb"
                    ? Qt.rgba(1, 1, 1, 0.24)
                    : (kbMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent")
            }

            Row {
                id: kbRow
                anchors.centerIn: parent
                spacing: 5 * gs.u

                Text {
                    text: gs.shortKb
                    color: "white"
                    font.family: gs.fam
                    font.pixelSize: 12.5 * gs.u * gs.ts
                    font.weight: Font.Medium
                    anchors.verticalCenter: parent.verticalCenter
                }
                Glyph {
                    kind: "keyboard"
                    width: 15 * gs.u * gs.ts
                    height: width
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            MouseArea {
                id: kbMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: gs.toggleMenu("kb")
            }
        }

        Item {
            id: themeBtn
            width: 26 * gs.u * gs.ts
            height: width
            anchors.verticalCenter: parent.verticalCenter

            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: themeMa.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : "transparent"
            }

            Glyph {
                anchors.centerIn: parent
                kind: gs.dark ? "sun" : "moon"
                width: 15.5 * gs.u * gs.ts
                height: width
                opacity: themeMa.containsMouse ? 1.0 : 0.90
            }

            MouseArea {
                id: themeMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    gs.st.toggleDarkMode();
                    gs.st.poke();
                }
            }
        }

        Item {
            id: a11yBtn
            width: 26 * gs.u * gs.ts
            height: width
            anchors.verticalCenter: parent.verticalCenter

            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: gs.openMenu === "a11y"
                    ? Qt.rgba(1, 1, 1, 0.24)
                    : (gs.st.anyA11yActive
                        ? Qt.rgba(0.04, 0.52, 1.0, 0.65)
                        : (a11yMa.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : "transparent"))
            }

            Glyph {
                anchors.centerIn: parent
                kind: "accessibility"
                width: 16 * gs.u * gs.ts
                height: width
                opacity: a11yMa.containsMouse || gs.openMenu === "a11y" || gs.st.anyA11yActive ? 1.0 : 0.90
            }

            MouseArea {
                id: a11yMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: gs.toggleMenu("a11y")
            }
        }

        StatusBattery {
            readonly property var dev: UPower.displayDevice
            readonly property bool hasBat: dev && dev.isLaptopBattery
            visible: hasBat
            anchors.verticalCenter: parent.verticalCenter
            percentage: hasBat ? Math.round(dev.percentage <= 1.0 ? dev.percentage * 100 : dev.percentage) : 0
            charging: hasBat && (dev.state === UPowerDeviceState.Charging || dev.state === UPowerDeviceState.FullyCharged)
            showPercentage: false
            u: gs.u
            fontFamily: gs.fam
            borderAlpha: 0.72
            iconWidth: 26 * gs.u
            iconHeight: 12 * gs.u
        }

        StatusNetGlyph {
            anchors.verticalCenter: parent.verticalCenter
            ethernet: gs.st.ethernet
            wifiLevel: gs.st.wifiLevel
            size: 16 * gs.u
            color: "white"
        }

        Item {
            id: pwrBtn
            width: 26 * gs.u * gs.ts
            height: width
            anchors.verticalCenter: parent.verticalCenter

            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: gs.openMenu === "power"
                    ? Qt.rgba(1, 1, 1, 0.24)
                    : (pwrBtnMa.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : "transparent")
            }

            Glyph {
                anchors.centerIn: parent
                kind: "shutdown"
                width: 15.5 * gs.u * gs.ts
                height: width
                opacity: pwrBtnMa.containsMouse || gs.openMenu === "power" ? 1.0 : 0.90
            }

            MouseArea {
                id: pwrBtnMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: gs.toggleMenu("power")
            }
        }
    }

    GreeterMenu {
        visible: gs.isPrimary && (gs.openMenu === "power" || gs.openMenu === "kb" || gs.openMenu === "a11y")
        mode: gs.openMenu === "kb" ? "keyboard" : (gs.openMenu === "a11y" ? "a11y" : "power")
        preview: gs.preview
        anchors.top: topStatus.bottom
        anchors.topMargin: 8 * gs.u
        anchors.right: parent.right
        anchors.rightMargin: 16 * gs.u
        z: 30
        st: gs.st
        glassSrc: backdrop.glassTexture
        glassFrame: gs
        u: gs.u
        fontFamily: gs.fam
        onClosed: gs.openMenu = ""
        onPickOtherUser: {
            gs.openMenu = "";
            if (gs.st.customUserMode && gs.st.users.length > 0) {
                gs.st.selectUserByIndex(0);
                gs.activeField = "password";
            } else {
                gs.st.enterCustomUserMode();
                gs.activeField = "username";
            }
            gs.forceActiveFocus();
        }
    }

    GlassClock {
        id: clockBlock
        anchors.horizontalCenter: parent.horizontalCenter
        y: gs.shown && !gs.leaving ? gs.clockTopY : (gs.leaving ? Math.round(gs.clockTopY - 24 * gs.u) : Math.round(gs.clockTopY * 0.56))
        opacity: gs.shown && !gs.leaving ? 1.0 : 0.0
        scale: gs.leaving ? 0.96 : 1.0
        Behavior on y { NumberAnimation { duration: gs.leaving ? gs.leaveDur : gs.animBase; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: gs.leaving ? gs.leaveDur : gs.animBase; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: gs.leaving ? gs.leaveDur : gs.animBase; easing.type: Easing.OutCubic } }

        dateText: I18n.locale().toString(gs.st.now, gs.ckShortDate ? I18n.tr("ddd MMM d") : I18n.tr("dddd, MMMM d"))
        timeText: gs.clockOverride !== ""
            ? gs.clockOverride
            : (gs.st.use24h
                ? Qt.formatTime(gs.st.now, "H:mm")
                : ((gs.st.now.getHours() % 12) || 12) + Qt.formatTime(gs.st.now, ":mm"))
        bannerText: gs.st.config.bannerMessage
        dateFontFamily: gs.fam
        timeFontFamily: gs.fam
        bannerFontFamily: gs.fam
        datePixelSize: 23 * gs.u * (gs.st.largeText ? 1.12 : 1.0)
        clockPx: gs.clockPx
        bannerPixelSize: 12.5 * gs.u * gs.ts
        timeLetterSpacing: -1.5 * gs.u
        timeTopMargin: -12 * gs.u
        u: gs.u
        glassSrc: backdrop.glassTexture
        frame: gs
        glassMode: gs.ckGlass
        glassIntensity: gs.ckIntensity
        heightBlurFactor: 0.035
        morphDuration: gs.animOn ? 520 : 1
        dateShadowOpacity: 0.28
        glassShadowOpacity: 0.20
        shadowOffsetY: 6 * gs.u
        animateMaterial: false
        maskPadFactor: 0.45
    }

    Column {
        id: loginCluster
        visible: gs.isPrimary
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: gs.loginBottomMargin
        Behavior on anchors.bottomMargin { NumberAnimation { duration: gs.animFast; easing.type: Easing.OutCubic } }
        spacing: 9 * gs.u
        width: Math.max(272 * gs.u * (gs.st.largeText ? 1.12 : 1.0), userRow.implicitWidth)
        opacity: gs.shown && !gs.leaving ? 1.0 : 0.0
        scale: gs.leaving ? 0.96 : 1.0
        Behavior on opacity { NumberAnimation { duration: gs.leaving ? gs.leaveDur : gs.animBase; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: gs.leaving ? gs.leaveDur : gs.animBase; easing.type: Easing.OutCubic } }

        property real shakeOffset: 0
        property real leaveOffset: gs.leaving ? 18 * gs.u : 0
        Behavior on leaveOffset { NumberAnimation { duration: gs.leaveDur; easing.type: Easing.OutCubic } }
        transform: Translate { x: loginCluster.shakeOffset; y: loginCluster.leaveOffset }
        SequentialAnimation {
            id: shakeAnim
            NumberAnimation { target: loginCluster; property: "shakeOffset"; to: -14 * gs.u; duration: 55; easing.type: Easing.OutQuint }
            NumberAnimation { target: loginCluster; property: "shakeOffset"; to: 12 * gs.u; duration: 75; easing.type: Easing.InOutQuad }
            NumberAnimation { target: loginCluster; property: "shakeOffset"; to: -8 * gs.u; duration: 70; easing.type: Easing.InOutQuad }
            NumberAnimation { target: loginCluster; property: "shakeOffset"; to: 5 * gs.u; duration: 65; easing.type: Easing.InOutQuad }
            NumberAnimation { target: loginCluster; property: "shakeOffset"; to: 0; duration: 80; easing.type: Easing.OutQuint }
        }

        Row {
            id: userRow
            visible: !gs.st.customUserMode && gs.st.users.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 14 * gs.u

            Repeater {
                model: gs.st.users
                delegate: Item {
                    id: uTile
                    required property var modelData
                    required property int index
                    readonly property bool selected: gs.st.userIndex === index
                    width: (gs.st.users.length === 1 || selected ? 56 : 46) * gs.u
                    height: width
                    opacity: selected ? 1.0 : 0.62
                    anchors.verticalCenter: parent.verticalCenter
                    Behavior on width { NumberAnimation { duration: gs.animFast; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: gs.animFast } }

                    UserAvatar {
                        anchors.fill: parent
                        avatarPath: uTile.modelData.avatar
                        initials: uTile.modelData.initials
                        fontFamily: gs.fam
                        initialsPixelSize: (uTile.selected ? 19 : 16) * gs.u
                        borderWidth: gs.hc && uTile.selected ? 2 : 1
                        borderColor: Qt.rgba(1, 1, 1, uTile.selected ? (gs.hc ? 0.95 : 0.34) : 0.18)
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: gs.st.users.length > 1 ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            gs.st.poke();
                            gs.st.selectUserByIndex(uTile.index);
                            gs.activeField = "password";
                            gs.forceActiveFocus();
                        }
                    }
                }
            }
        }

        Text {
            visible: !gs.st.customUserMode && gs.st.activeDisplayName !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            text: gs.st.activeDisplayName
            color: "white"
            font.family: gs.fam
            font.pixelSize: 14.5 * gs.u * gs.ts
            font.weight: Font.DemiBold
            layer.enabled: true
            layer.effect: MultiEffect { shadowEnabled: true; shadowBlur: 0.5; shadowOpacity: 0.35; shadowVerticalOffset: 1 }
        }

        Item {
            id: userBox
            visible: gs.st.customUserMode
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.round(228 * gs.u * (gs.st.largeText ? 1.12 : 1.0))
            height: Math.round(36 * gs.u * gs.ts)

            Glass {
                visible: !gs.hc
                anchors.fill: parent
                src: backdrop.glassTexture
                frame: gs
                cornerR: height / 2
                thickness: 18
                uiScale: gs.u
                tint: gs.dark ? 0.50 : 0.72
                rim: 0.45
                shadowAmt: 0.38
                dark: gs.dark
            }
            Rectangle {
                visible: gs.hc
                anchors.fill: parent
                radius: height / 2
                color: gs.dark ? "#0d0f14" : "#ffffff"
                border.width: 2
                border.color: gs.dark ? "#ffffff" : "#111318"
            }
            Text {
                anchors.left: parent.left
                anchors.leftMargin: 15 * gs.u
                anchors.right: parent.right
                anchors.rightMargin: 15 * gs.u
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                text: gs.st.customUsername !== "" ? gs.st.customUsername : I18n.tr("Username")
                color: gs.st.customUsername !== "" ? gs.pillInk : gs.pillMuted
                font.family: gs.fam
                font.pixelSize: 13 * gs.u * gs.ts
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.IBeamCursor
                onClicked: {
                    gs.activeField = "username";
                    gs.forceActiveFocus();
                    gs.st.poke();
                }
            }
        }

        PasswordPill {
            id: pwBox
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.round((gs.st.input.length > 0 || gs.st.engaged ? 256 : 228) * gs.u * (gs.st.largeText ? 1.12 : 1.0))
            height: Math.round(36 * gs.u * gs.ts)
            Behavior on width { NumberAnimation { duration: gs.animOn ? 420 : 1; easing.type: Easing.OutQuint } }

            text: gs.st.input
            placeholder: gs.st.promptMessage !== "" ? gs.st.promptMessage : I18n.tr("Enter Password")
            busy: gs.st.busy
            capsLock: gs.st.capsLock
            enterHeld: gs.enterHeld
            revealText: gs.revealPassword
            allowRevealToggle: !gs.st.echoInput
            showPassword: gs.showPassword
            showCaret: gs.activeField === "password"
            dark: gs.dark
            highContrast: gs.hc
            reduceMotion: gs.st.reduceMotion
            u: gs.u
            textScale: gs.ts
            fontFamily: gs.fam
            placeholderPixelSize: 13 * gs.u * gs.ts
            glassSrc: backdrop.glassTexture
            glassFrame: gs
            squishX: 1.03
            squishY: 0.90
            glowBoost: 1.5
            capsBadge: true
            inkColor: gs.pillInk
            mutedColor: gs.pillMuted
            capsColor: gs.capsTint

            onFieldPressed: {
                gs.activeField = "password";
                gs.forceActiveFocus();
                gs.st.poke();
            }
            onRevealToggled: {
                gs.showPassword = !gs.showPassword;
                gs.st.poke();
                gs.forceActiveFocus();
            }
            onSubmitted: gs.submitAuth()
        }

        MorphText {
            anchors.horizontalCenter: parent.horizontalCenter
            horizontalAlignment: Text.AlignHCenter
            text: gs.st.errorMessage !== ""
                ? I18n.tr(gs.st.errorMessage)
                : (gs.st.infoMessage !== ""
                    ? gs.st.infoMessage
                    : (gs.st.capsLock
                        ? I18n.tr("Caps Lock is on")
                        : I18n.tr("Your password is required to log in")))
            color: gs.st.errorMessage !== ""
                ? Qt.rgba(1, 0.78, 0.76, 0.98)
                : (gs.st.capsLock ? "#ffe066" : Qt.rgba(1, 1, 1, 0.78))
            font.family: gs.fam
            font.pixelSize: 11.5 * gs.u * gs.ts
            font.weight: gs.st.capsLock || gs.st.errorMessage !== "" ? Font.Medium : Font.Normal
            layer.enabled: true
            layer.effect: MultiEffect { shadowEnabled: true; shadowBlur: 0.4; shadowOpacity: 0.35; shadowVerticalOffset: 1 }
        }
    }

    Item {
        id: sessionPill
        visible: gs.isPrimary && gs.st.sessions.length > 0 && gs.st.activeSession !== null
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 20 * gs.u
        anchors.bottomMargin: 18 * gs.u
        width: sessRow.implicitWidth + 22 * gs.u
        height: Math.round(30 * gs.u * gs.ts)
        opacity: gs.shown && !gs.leaving ? 1 : 0
        z: 12
        Behavior on opacity { NumberAnimation { duration: gs.leaving ? gs.leaveDur : gs.animBase; easing.type: Easing.OutCubic } }

        Glass {
            visible: !gs.hc
            anchors.fill: parent
            src: backdrop.glassTexture
            frame: gs
            cornerR: height / 2
            thickness: 16
            uiScale: gs.u
            tint: gs.dark ? 0.50 : 0.72
            rim: 0.45
            shadowAmt: 0.35
            dark: gs.dark
        }

        Rectangle {
            visible: gs.hc
            anchors.fill: parent
            radius: height / 2
            color: gs.dark ? "#0d0f14" : "#ffffff"
            border.width: 2
            border.color: gs.dark ? "#ffffff" : "#111318"
        }

        Row {
            id: sessRow
            anchors.centerIn: parent
            spacing: 6 * gs.u

            Glyph {
                kind: "session"
                color: gs.pillInk
                width: 14 * gs.u * gs.ts
                height: width
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                text: gs.st.activeSession ? gs.st.activeSession.name : ""
                color: gs.pillInk
                font.family: gs.fam
                font.pixelSize: 12 * gs.u * gs.ts
                font.weight: Font.Medium
                anchors.verticalCenter: parent.verticalCenter
            }

            Glyph {
                visible: gs.st.sessions.length > 1
                kind: "chevron-down"
                color: gs.pillMuted
                width: 12 * gs.u * gs.ts
                height: width
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: gs.st.sessions.length > 1 ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: {
                if (gs.st.sessions.length > 1) gs.toggleMenu("session");
            }
        }
    }

    GreeterMenu {
        visible: gs.isPrimary && gs.openMenu === "session"
        mode: "session"
        preview: gs.preview
        anchors.right: sessionPill.right
        anchors.bottom: sessionPill.top
        anchors.bottomMargin: 8 * gs.u
        z: 30
        st: gs.st
        glassSrc: backdrop.glassTexture
        glassFrame: gs
        u: gs.u
        fontFamily: gs.fam
        onClosed: gs.openMenu = ""
    }

    GreeterOsk {
        id: oskPanel
        visible: gs.isPrimary && gs.st.oskOpen
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16 * gs.u
        z: 25
        st: gs.st
        glassSrc: backdrop.glassTexture
        glassFrame: gs
        u: gs.u
        fontFamily: gs.fam
        onTypeChar: ch => gs.typeIntoActive(ch)
        onBackspace: gs.backspaceActive(false)
        onSubmit: {
            if (gs.st.customUserMode && gs.activeField === "username")
                gs.activeField = "password";
            else
                gs.submitAuth();
        }
        onCloseRequested: gs.st.toggleOsk()
    }

    // Hide the cursor while the login chrome fades out so seamless handover
    // does not leave a stale greeter software cursor baked onto the wallpaper.
    MouseArea {
        anchors.fill: parent
        visible: gs.leaving
        z: 100
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        cursorShape: Qt.BlankCursor
    }

    // Kernel LED / XKB state lags slightly behind Key_CapsLock press.
    Timer {
        id: capsSoon
        interval: 120
        running: false
        onTriggered: gs.st.checkCaps()
    }

    Keys.onReleased: event => {
        if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !event.isAutoRepeat)
            gs.enterHeld = false;
    }

    Keys.onPressed: event => {
        if (!gs.isPrimary) gs.requestPrimary();
        gs.st.poke();
        if (event.key === Qt.Key_CapsLock) {
            if (gs.preview) gs.st.togglePreviewCaps();
            else capsSoon.restart();
        }

        var ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
        if (gs.preview && ctrl && event.key === Qt.Key_Q) {
            gs.requestPreviewQuit();
            event.accepted = true;
            return;
        }
        if (gs.st.busy || gs.leaving) {
            event.accepted = true;
            return;
        }

        if (ctrl && event.key === Qt.Key_H && !gs.st.echoInput) {
            gs.showPassword = !gs.showPassword;
            event.accepted = true;
            return;
        }

        if (event.key === Qt.Key_Tab) {
            if (gs.st.customUserMode)
                gs.activeField = gs.activeField === "username" ? "password" : "username";
            event.accepted = true;
            return;
        }

        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (gs.st.customUserMode && gs.activeField === "username") {
                gs.activeField = "password";
            } else {
                gs.enterHeld = true;
                if (!event.isAutoRepeat) gs.submitAuth();
            }
            event.accepted = true;
            return;
        }

        if (event.key === Qt.Key_Escape) {
            if (gs.openMenu !== "") {
                gs.openMenu = "";
                gs.st.pendingPowerAction = "";
            } else if (gs.st.oskOpen) {
                gs.st.toggleOsk();
            } else if (gs.st.input.length > 0) {
                gs.st.input = "";
            } else if (gs.st.machine.sessionActive) {
                gs.st.cancelAuth();
            } else if (gs.preview) {
                gs.requestPreviewQuit();
            }
            event.accepted = true;
            return;
        }

        if (!gs.st.customUserMode && gs.st.input.length === 0 && gs.st.users.length > 1) {
            if (event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
                var step = event.key === Qt.Key_Left ? -1 : 1;
                gs.st.selectUserByIndex((gs.st.userIndex + step + gs.st.users.length) % gs.st.users.length);
                event.accepted = true;
                return;
            }
        }

        if (event.key === Qt.Key_Backspace) {
            gs.backspaceActive(ctrl);
            event.accepted = true;
            return;
        }

        if (ctrl && event.key === Qt.Key_U) {
            gs.backspaceActive(true);
            event.accepted = true;
            return;
        }

        if (event.text !== "" && event.text.charCodeAt(0) >= 32 && !ctrl) {
            gs.typeIntoActive(event.text);
            event.accepted = true;
        }
    }

    MouseArea {
        anchors.fill: parent
        z: -1
        hoverEnabled: true
        property point last: Qt.point(-1, -1)
        onPositionChanged: mouse => {
            if (last.x >= 0 && (Math.abs(mouse.x - last.x) > 2 || Math.abs(mouse.y - last.y) > 2))
                gs.st.poke();
            last = Qt.point(mouse.x, mouse.y);
        }
        onClicked: {
            if (!gs.isPrimary) gs.requestPrimary();
            gs.openMenu = "";
            gs.st.pendingPowerAction = "";
            gs.forceActiveFocus();
            gs.st.poke();
        }
    }
}
