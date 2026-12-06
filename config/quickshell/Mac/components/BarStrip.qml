import QtQuick
import QtQuick.Effects
import UI
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import LerpCore
import "BarLayout.js" as BarLayout

Rectangle {
    id: barBg
    required property var host
    required property var panel
    required property var barPal
    required property var pluginHost
    required property var screenInfo
    required property var screenBar
    visible: host.barEnabled
    z: 20
    x: 0; y: 0
    width: parent ? parent.width : panel.width
    height: host.barH
    color: "transparent"
    MouseArea { anchors.fill: parent; onClicked: panel.pop = "" }

    function wifiAnchorX() {
        return wifiBtn.visible ? wifiBtn.mapToItem(barBg, 0, 0).x : -1;
    }

    Binding {
        target: barBg.panel
        property: "stripRef"
        value: barBg
    }

    component TonePlate: Rectangle {
        required property Item target
        visible: barBg.mixed && target.width > 0
        x: target.x - 4
        y: (barBg.height - 22) / 2
        width: target.width + 8
        height: 22
        radius: 7
        color: Qt.rgba(0, 0, 0, 0.32)
    }

    component PluginSlot: Row {
        required property var widgets
        spacing: 2
        height: 28
        visible: Array.isArray(widgets) && widgets.length > 0
        Repeater {
            model: widgets
            delegate: PluginLoader {
                required property var modelData
                descriptor: modelData
                host: pluginHost
                anchorScreen: barBg.screenInfo
                height: 28
            }
        }
    }

    component BarBtn: Item {
        id: btn
        property bool shown: true
        property real btnWidth: 28
        property bool active: false
        property string label: ""
        property color pillColor: (active || btnMa.containsMouse) ? barPal.hover : "transparent"
        property int acceptedButtons: Qt.LeftButton
        property alias hovered: btnMa.containsMouse
        signal activated()
        signal rightActivated()
        signal wheeled(int deltaY)
        function activate() { activated(); }
        visible: shown
        width: shown ? btnWidth : 0
        height: 28
        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.focusable: true
        Accessible.onPressAction: activate()
        Rectangle {
            anchors.centerIn: parent
            width: parent.width - 2; height: parent.height - 6; radius: height / 2
            color: btn.pillColor
        }
        MouseArea {
            id: btnMa
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: btn.acceptedButtons
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) btn.rightActivated();
                else btn.activate();
            }
            onWheel: wheel => btn.wheeled(wheel.angleDelta.y)
        }
    }

    readonly property real leftNatural: leftRow.implicitWidth * host.barWidgetScale
    readonly property real centerNatural: centerRow.implicitWidth * host.barWidgetScale
    readonly property real rightNatural: rightRow.implicitWidth * host.barWidgetScale
    readonly property var fit: BarLayout.fit(width, leftNatural, centerNatural, rightNatural)

    readonly property string screenName: screenInfo ? screenInfo.name : ""
    readonly property bool mixed: host.barMixedFor(screenName)

    function menuName(item) {
        return item && item.modelData && item.modelData.label ? I18n.tr(item.modelData.label) : I18n.tr("Menu");
    }
    function trayName(item) {
        var d = item ? item.modelData : null;
        return d ? (d.tooltipTitle || d.title || d.id || I18n.tr("Tray item")) : I18n.tr("Tray item");
    }

    TonePlate { id: leftPlate; target: leftClip }
    TonePlate { id: centerPlate; target: centerClip }
    TonePlate { id: rightPlate; target: rightClip }

    WorkspaceTip {
        id: wsTip
        barPal: barBg.barPal
        labelY: barBg.height + 2
    }

    Item {
        id: leftClip
        x: 8
        width: barBg.fit.left
        height: 28
        anchors.verticalCenter: parent.verticalCenter
        clip: barBg.fit.clip.left
        Row {
            id: leftRow
            x: 0
            height: 28
            transformOrigin: Item.Left
            scale: host.barWidgetScale
            Repeater {
                model: host.menuTitles.filter(function (item) {
                    return item.id === "system" ? screenBar.widgetEnabled("systemMenu")
                        : item.id === "app" ? (screenBar.widgetEnabled("workspaces") || screenBar.widgetEnabled("appMenus"))
                        : screenBar.widgetEnabled("appMenus");
                })
                delegate: Item {
                    id: mt
                    required property var modelData
                    readonly property bool open: panel.pop === modelData.id
                    readonly property bool activeApp: modelData.id === "app"
                    width: modelData.id === "system" ? 30 : (activeApp && screenBar.widgetEnabled("workspaces") ? wsBox.width : tl.implicitWidth + 20)
                    height: 28
                    Accessible.role: Accessible.MenuItem
                    Accessible.name: barBg.menuName(mt)
                    Accessible.focusable: true
                    Accessible.onPressAction: mt.activate()
                    function activate() {
                        if (activeApp && wsBox.visible) { panel.pop = ""; host.hlWorkspace("e+1"); return; }
                        panel.openPop(modelData.id, mt.mapToItem(barBg, 0, 0).x);
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width - 2
                        height: parent.height - 6
                        radius: 6
                        color: mt.open && !wsBox.visible ? barPal.hover : "transparent"
                    }
                    BarGlyph {
                        visible: mt.modelData.id === "system" && screenBar.barLogoMode === "arch"
                        anchors.centerIn: parent
                        width: 15; height: 15
                        kind: "arch"
                        color: barPal.fg
                    }
                    Image {
                        visible: mt.modelData.id === "system" && screenBar.barLogoMode === "lerp"
                        anchors.centerIn: parent
                        width: 15; height: 15
                        source: barPal.dark ? Qt.resolvedUrl("../lerp-logo-white.svg") : Qt.resolvedUrl("../lerp-logo-black.svg")
                        sourceSize: Qt.size(128, 160)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                    }
                    Image {
                        id: customBarLogo
                        visible: mt.modelData.id === "system" && screenBar.barLogoMode === "custom" && screenBar.barCustomLogoUrl !== ""
                        anchors.centerIn: parent
                        width: 17; height: 17
                        source: screenBar.barCustomLogoUrl
                        sourceSize: Qt.size(64, 64)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                    }
                    BarGlyph {
                        visible: mt.modelData.id === "system" && screenBar.barLogoMode === "custom"
                                 && (screenBar.barCustomLogoUrl === "" || customBarLogo.status === Image.Error)
                        anchors.centerIn: parent
                        width: 15; height: 15
                        kind: "arch"
                        color: barPal.fg
                    }
                    Text {
                        id: tl
                        visible: mt.modelData.id !== "system" && !wsBox.visible
                        anchors.centerIn: parent
                        text: I18n.tr(mt.modelData.label)
                        color: barPal.fg
                        font.family: host.fontForWeight(mt.activeApp ? Font.DemiBold : Font.Normal, host.fontFamily)
                        font.pixelSize: 14
                        font.weight: mt.activeApp ? Font.DemiBold : Font.Normal
                    }
                    Item {
                        id: wsBox
                        visible: mt.activeApp && screenBar.widgetEnabled("workspaces")
                        anchors.verticalCenter: parent.verticalCenter
                        readonly property int margin: 5
                        height: 28
                        width: visible ? wsRow.width + margin * 2 : 0
                        Behavior on width { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }

                        Row {
                            id: wsRow
                            anchors.left: parent.left
                            anchors.leftMargin: wsBox.margin
                            anchors.verticalCenter: parent.verticalCenter
                            height: 11
                            spacing: 5
                            readonly property var mon: Hyprland.monitorFor(screenInfo)
                            readonly property int activeId: mon && mon.activeWorkspace ? mon.activeWorkspace.id : (Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1)
                            Repeater {
                                model: host.wsIds
                                delegate: Item {
                                    id: wsi
                                    required property var modelData
                                    readonly property bool cur: wsRow.activeId === modelData
                                    width: cur ? 23 : 11
                                    height: 11
                                    Accessible.role: Accessible.Button
                                    Accessible.name: I18n.tr("Workspace ") + modelData
                                    Accessible.checkable: true
                                    Accessible.checked: wsi.cur
                                    Accessible.focusable: true
                                    Accessible.onPressAction: { panel.pop = ""; host.hlWorkspace("" + wsi.modelData); }
                                    Behavior on width { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: -3
                                        radius: height / 2
                                        color: barPal.workspaceTrack
                                        opacity: wsMa.containsMouse ? 1 : 0
                                        Behavior on opacity { NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic } }
                                    }
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: height / 2
                                        color: wsi.cur ? barPal.workspaceActive : barPal.workspaceInactive
                                        Behavior on color { ColorAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
                                    }
                                    MouseArea {
                                        id: wsMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: wsTip.hoverAt(wsi.modelData, wsi.mapToItem(barBg, 0, 0).x + wsi.width / 2)
                                        onExited: wsTip.clear()
                                        onClicked: { wsTip.clear(); panel.pop = ""; host.hlWorkspace("" + wsi.modelData); }
                                    }
                                }
                            }
                            move: Transition { NumberAnimation { properties: "x"; duration: Theme.slow; easing.type: Easing.OutCubic } }
                        }

                        WheelHandler {
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                            property real accumY: 0
                            property double lastStepMs: 0
                            onWheel: event => {
                                var now = Date.now();
                                if (now - lastStepMs > 400) accumY = 0;
                                accumY += event.angleDelta.y;
                                if (Math.abs(accumY) < 120 || now - lastStepMs < 150) return;
                                host.hlWorkspace(accumY > 0 ? "e-1" : "e+1");
                                accumY = 0;
                                lastStepMs = now;
                            }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        visible: !wsBox.visible
                        onClicked: mt.activate()
                        onEntered: panel.hoverPop(mt.modelData.id, mt.mapToItem(barBg, 0, 0).x)
                    }
                }
            }
            PluginSlot { id: leftPluginBarWidgets; widgets: Plugins.barWidgetsFor("left") }
        }
    }

    Item {
        id: centerClip
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        width: barBg.fit.center
        height: 28
        clip: barBg.fit.clip.center
        Row {
            id: centerRow
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            height: 28
            transformOrigin: Item.Center
            scale: host.barWidgetScale
            spacing: 2

            PluginSlot { id: centerBeginBarWidgets; widgets: Plugins.barWidgetsFor("centerBegin") }
            PluginSlot { id: centerBarWidgets; widgets: Plugins.barWidgetsFor("center") }
            PluginSlot { id: centerEndBarWidgets; widgets: Plugins.barWidgetsFor("centerEnd") }
        }
    }

    Item {
        id: rightClip
        anchors.right: parent.right
        anchors.rightMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        width: barBg.fit.right
        height: 28
        clip: barBg.fit.clip.right
        Row {
            id: rightRow
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: 28
            transformOrigin: Item.Right
            scale: host.barWidgetScale
            spacing: 4

            Repeater {
                model: screenBar.showTray ? SystemTray.items : null
                delegate: Item {
                    id: tray
                    required property var modelData
                    readonly property string rawIcon: String(modelData.icon || "")
                    readonly property bool maskable: rawIcon.indexOf("image://icon/") === 0 && rawIcon.indexOf("?") < 0
                    width: 26; height: 28
                    Accessible.role: Accessible.Button
                    Accessible.name: barBg.trayName(tray)
                    Accessible.focusable: true
                    Accessible.onPressAction: tray.activate()
                    function activate() {
                        var p = tray.mapToItem(barBg, 0, 0);
                        if (tray.modelData.onlyMenu) panel.openTray(tray.modelData, p.x);
                        else tray.modelData.activate();
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width - 2
                        height: parent.height - 6
                        radius: height / 2
                        color: ((panel.pop === "tray" && panel.trayItem === tray.modelData) || trayMa.containsMouse) ? barPal.hover : "transparent"
                    }
                    Image {
                        anchors.centerIn: parent
                        width: 16; height: 16
                        source: Icons.resolve(tray.modelData.icon, 16)
                        sourceSize: Qt.size(32, 32)
                        cache: tray.rawIcon.indexOf("image://qsimage/") !== 0
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        layer.enabled: tray.maskable
                        layer.effect: MultiEffect {
                            brightness: barPal.dark ? 0.35 : 0
                            colorization: 1
                            colorizationColor: barPal.fg
                        }
                    }
                    MouseArea {
                        id: trayMa
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        onClicked: mouse => {
                            var p = tray.mapToItem(barBg, 0, 0);
                            if (mouse.button === Qt.RightButton || (mouse.button === Qt.LeftButton && tray.modelData.onlyMenu))
                                panel.openTray(tray.modelData, p.x);
                            else if (mouse.button === Qt.MiddleButton)
                                tray.modelData.secondaryActivate();
                            else
                                tray.modelData.activate();
                        }
                    }
                }
            }

            PluginSlot { id: rightBeginBarWidgets; widgets: Plugins.barWidgetsFor("rightBegin") }

            BarBtn {
                id: btBtn
                shown: screenBar.widgetEnabled("bluetooth")
                btnWidth: 28
                active: panel.pop === "bt"
                label: I18n.tr("Bluetooth")
                onActivated: panel.openPop("bt", btBtn.mapToItem(barBg, 0, 0).x)
                BarGlyph { anchors.centerIn: parent; width: 16; height: 16; kind: "bluetooth"; flag: !host.btOn; color: host.btOn ? barPal.fg : barPal.fg2 }
            }
            BarBtn {
                id: volBtn
                shown: screenBar.widgetEnabled("volume")
                btnWidth: 28
                active: panel.pop === "vol"
                label: I18n.tr("Volume")
                onActivated: panel.openPop("vol", volBtn.mapToItem(barBg, 0, 0).x + volBtn.width / 2)
                onWheeled: dy => host.setVolume(host.volume + (dy > 0 ? 0.03 : -0.03))
                BarGlyph { anchors.centerIn: parent; width: 16; height: 16; kind: "speaker"; level: host.volLevel; color: barPal.fg }
            }
            BarBtn {
                id: kbBtn
                shown: screenBar.widgetEnabled("keyboard") && host.kbLayouts.length !== 1
                btnWidth: 34
                active: panel.pop === "kb"
                label: I18n.tr("Keyboard layout")
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onActivated: host.cycleKeyboardLayout(1)
                onRightActivated: panel.openPop("kb", kbBtn.mapToItem(barBg, 0, 0).x + kbBtn.width / 2)
                onWheeled: dy => host.cycleKeyboardLayout(dy > 0 ? -1 : 1)
                Text {
                    anchors.centerIn: parent
                    text: host.keyboardLayout
                    color: barPal.fg
                    font.family: host.fontForWeight(Font.DemiBold, barPal.fam)
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
            }
            ImeIndicator { id: imeBtn; host: barBg.host; barPal: barBg.barPal }
            BarBtn {
                id: recBtn
                shown: host.recording
                btnWidth: 36
                label: I18n.tr("Stop recording")
                pillColor: hovered
                    ? (barPal.dark ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(0, 0, 0, 0.20))
                    : (barPal.dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.14))
                onActivated: host.toggleRecording()
                BarGlyph { anchors.centerIn: parent; width: 15; height: 15; kind: "stoprec"; color: barPal.fg }
            }
            BarBtn {
                id: batBtn
                shown: host.hasBattery
                btnWidth: batWrap.width + 10
                label: I18n.tr("Battery") + " " + host.batPct + "%"
                onActivated: panel.openPop("cc", 0)
                Row {
                    id: batWrap
                    anchors.centerIn: parent
                    spacing: 2
                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 28; height: 13
                        Rectangle {
                            id: bbody
                            width: 25; height: 13; radius: 4
                            color: barPal.dark ? Qt.rgba(1, 1, 1, 0.32) : Qt.rgba(0, 0, 0, 0.22)
                            clip: true
                            Rectangle {
                                x: 0; y: 0
                                width: Math.max(0, parent.width * Math.min(1, host.batPct / 100))
                                height: parent.height
                                radius: 3
                                color: host.charging ? "#30D158" : (host.batPct <= 15 ? "#FF453A" : barPal.fg)
                            }
                            Text {
                                visible: screenBar.showBatteryPercent
                                anchors.centerIn: parent
                                text: String(host.batPct)
                                color: barPal.dark ? "#111111" : "#FFFFFF"
                                font.family: host.fontForWeight(Font.Bold, barPal.fam)
                                font.pixelSize: 10
                                font.weight: Font.Bold
                            }
                            BarGlyph {
                                visible: host.charging && !screenBar.showBatteryPercent
                                anchors.centerIn: parent
                                width: 9; height: 9
                                kind: "bolt"
                                color: barPal.dark ? "#111111" : "#FFFFFF"
                            }
                        }
                        Rectangle { x: 26; y: 4.5; width: 2; height: 4; radius: 1; color: barPal.dark ? Qt.rgba(1, 1, 1, 0.45) : Qt.rgba(0, 0, 0, 0.35) }
                    }
                    BarGlyph {
                        visible: host.charging && screenBar.showBatteryPercent
                        anchors.verticalCenter: parent.verticalCenter
                        width: 10; height: 10
                        kind: "bolt"
                        color: "#30D158"
                    }
                }
            }
            BarBtn {
                id: wifiBtn
                shown: screenBar.widgetEnabled("wifi")
                btnWidth: 30
                active: panel.pop === "wifi"
                label: I18n.tr("Wi-Fi and network")
                onActivated: panel.openPop("wifi", wifiBtn.mapToItem(barBg, 0, 0).x)
                BarGlyph { anchors.centerIn: parent; width: 17; height: 17; kind: host.showEthernet ? "ethernet" : "wifi"; level: host.wifiOn ? (host.wifiLevel || 1) : 3; flag: !host.wifiOn && !host.showEthernet; color: (host.wifiOn || host.showEthernet) ? barPal.fg : barPal.fg2 }
            }
            BarBtn {
                id: searchBtn
                shown: screenBar.showSearch
                btnWidth: 28
                active: panel.pop === "spot"
                label: I18n.tr("Search")
                onActivated: {
                    if (host.launcher !== "") { panel.pop = ""; host.search(); }
                    else panel.openPop("spot", 0);
                }
                BarGlyph { anchors.centerIn: parent; width: 16; height: 16; kind: "search"; color: barPal.fg }
            }
            BarBtn {
                id: ccBtn
                shown: host.ccEnabled && screenBar.widgetEnabled("controlCenter")
                btnWidth: 32
                active: panel.pop === "cc"
                label: I18n.tr("Control Center")
                onActivated: panel.openPop("cc", 0)
                BarGlyph { anchors.centerIn: parent; width: 17; height: 17; kind: "cc"; color: barPal.fg }
            }
            PluginSlot { id: pluginBarWidgets; widgets: Plugins.barWidgetsFor("right") }
            Item {
                id: privacyDotsBox
                readonly property bool dotsOn: host.privacyAny && screenBar.widgetEnabled("privacy")
                visible: dotsOn
                width: dotsOn ? ccDots.width + 4 : 0
                height: 28
                Row {
                    id: ccDots
                    anchors.centerIn: parent
                    spacing: 3
                    Repeater {
                        model: host.privacyDots
                        delegate: Rectangle {
                            required property string modelData
                            width: 7; height: 7; radius: 3.5
                            color: modelData
                            border.width: 0.5
                            border.color: Qt.rgba(0, 0, 0, 0.35)
                        }
                    }
                }
                MouseArea { anchors.fill: parent; onClicked: panel.openPop("cc", 0) }
            }
        }
    }
}
