pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import UI
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Lerp.Core
import "BarLayout.js" as BarLayout

Rectangle {
    id: barBg
    required property var host
    required property var panel
    required property var barPal
    required property var pluginHost
    required property ShellScreen screenInfo
    required property ScreenBar screenBar
    readonly property int barH: host.barHFor(screenInfo)
    readonly property real barWidgetScale: host.barWidgetScaleFor(screenInfo)
    visible: host.barEnabled
    z: 20
    x: 0; y: 0
    width: parent ? parent.width : panel.width
    height: barBg.barH
    color: "transparent"
    MouseArea { anchors.fill: parent; onClicked: barBg.panel.pop = "" }

    function wifiAnchorX(): real {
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
        id: pluginSlot
        required property var widgets
        spacing: 2
        height: 28
        visible: Array.isArray(widgets) && widgets.length > 0
        Repeater {
            model: pluginSlot.widgets
            delegate: PluginLoader {
                required property var modelData
                descriptor: modelData
                host: barBg.pluginHost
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
        property color pillColor: (active || btnMa.containsMouse) ? barBg.barPal.hover : "transparent"
        property int acceptedButtons: Qt.LeftButton
        property alias hovered: btnMa.containsMouse
        signal activated()
        signal rightActivated()
        signal wheeled(int deltaY)
        function activate(): void { activated(); }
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

    readonly property real leftNatural: leftRow.implicitWidth * barBg.barWidgetScale
    readonly property real centerNatural: centerRow.implicitWidth * barBg.barWidgetScale
    readonly property real rightNatural: rightRow.implicitWidth * barBg.barWidgetScale
    readonly property var fit: BarLayout.fit(width, leftNatural, centerNatural, rightNatural)

    readonly property string screenName: screenInfo ? screenInfo.name : ""
    readonly property bool mixed: host.barMixedFor(screenName)

    readonly property bool leftShowSystem: screenBar.widgetEnabled("systemMenu")
    readonly property bool leftShowApp: screenBar.widgetEnabled("workspaces") || screenBar.widgetEnabled("appMenus")
    readonly property var leftMenuEntries: BarLayout.visibleMenuEntries(leftShowSystem, leftShowApp)

    function menuName(activeApp: bool, label: string): string {
        if (activeApp) return I18n.tr(host.appName);
        return label !== "" ? I18n.tr(label) : I18n.tr("Menu");
    }
    function trayName(d: SystemTrayItem): string {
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
            scale: barBg.barWidgetScale
            Repeater {
                model: barBg.leftMenuEntries
                delegate: Item {
                    id: mt
                    required property var modelData
                    readonly property string entryId: String(modelData.id || "")
                    readonly property string entryLabel: String(modelData.label || "")
                    readonly property bool open: barBg.panel.pop === entryId
                    readonly property bool activeApp: entryId === "app"
                    width: entryId === "system" ? 30 : (activeApp && barBg.screenBar.widgetEnabled("workspaces") ? wsBox.width : tl.implicitWidth + 20)
                    height: 28
                    Accessible.role: Accessible.MenuItem
                    Accessible.name: barBg.menuName(mt.activeApp, mt.entryLabel)
                    Accessible.focusable: true
                    Accessible.onPressAction: mt.activate()
                    function activate(): void {
                        if (activeApp && wsBox.visible) { barBg.panel.pop = ""; barBg.host.hlWorkspace("e+1"); return; }
                        barBg.panel.openPop(entryId, mt.mapToItem(barBg, 0, 0).x);
                    }
                    Rectangle {
                        visible: mt.open && !wsBox.visible
                        anchors.centerIn: parent
                        width: parent.width - 2
                        height: parent.height - 6
                        radius: 6
                        color: barBg.barPal.hover
                    }
                    BarGlyph {
                        visible: mt.entryId === "system" && barBg.screenBar.barLogoMode === "arch"
                        anchors.centerIn: parent
                        width: 15; height: 15
                        kind: "arch"
                        color: barBg.barPal.fg
                    }
                    Image {
                        visible: mt.entryId === "system" && barBg.screenBar.barLogoMode === "lerp"
                        anchors.centerIn: parent
                        width: 15; height: 15
                        source: barBg.barPal.dark ? Qt.resolvedUrl("../lerp-logo-white.svg") : Qt.resolvedUrl("../lerp-logo-black.svg")
                        sourceSize: Qt.size(128, 160)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                    }
                    Image {
                        id: customBarLogo
                        visible: mt.entryId === "system" && barBg.screenBar.barLogoMode === "custom" && barBg.screenBar.barCustomLogoUrl !== ""
                        anchors.centerIn: parent
                        width: 17; height: 17
                        source: barBg.screenBar.barCustomLogoUrl
                        sourceSize: Qt.size(64, 64)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                    }
                    BarGlyph {
                        visible: mt.entryId === "system" && barBg.screenBar.barLogoMode === "custom"
                                 && (barBg.screenBar.barCustomLogoUrl === "" || customBarLogo.status === Image.Error)
                        anchors.centerIn: parent
                        width: 15; height: 15
                        kind: "arch"
                        color: barBg.barPal.fg
                    }
                    Text {
                        id: tl
                        visible: mt.entryId !== "system" && !wsBox.visible
                        anchors.centerIn: parent
                        text: I18n.tr(mt.activeApp ? barBg.host.appName : mt.entryLabel)
                        color: barBg.barPal.fg
                        font.family: barBg.host.fontForWeight(mt.activeApp ? Font.DemiBold : Font.Normal, barBg.host.fontFamily)
                        font.pixelSize: 14
                        font.weight: mt.activeApp ? Font.DemiBold : Font.Normal
                    }
                    Item {
                        id: wsBox
                        visible: mt.activeApp && barBg.screenBar.widgetEnabled("workspaces")
                        anchors.verticalCenter: parent.verticalCenter
                        readonly property int margin: 5
                        readonly property int dotW: 11
                        readonly property int activeW: 23
                        readonly property int gap: 5
                        readonly property int wsCount: barBg.host.wsIds.length
                        height: 28
                        width: visible && wsCount > 0 ? (wsCount * dotW + Math.max(0, wsCount - 1) * gap + (activeW - dotW) + margin * 2) : 0

                        Row {
                            id: wsRow
                            anchors.left: parent.left
                            anchors.leftMargin: wsBox.margin
                            anchors.verticalCenter: parent.verticalCenter
                            height: wsBox.dotW
                            spacing: wsBox.gap
                            readonly property HyprlandMonitor mon: Hyprland.monitorFor(barBg.screenInfo)
                            readonly property int activeId: mon && mon.activeWorkspace ? mon.activeWorkspace.id : (Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1)
                            Repeater {
                                model: barBg.host.wsIds.length
                                delegate: Item {
                                    id: wsi
                                    required property int index
                                    readonly property int wsId: index + 1
                                    readonly property bool cur: wsRow.activeId === wsId
                                    width: cur ? wsBox.activeW : wsBox.dotW
                                    height: wsBox.dotW
                                    Accessible.role: Accessible.Button
                                    Accessible.name: I18n.tr("Workspace ") + wsId
                                    Accessible.checkable: true
                                    Accessible.checked: wsi.cur
                                    Accessible.focusable: true
                                    Accessible.onPressAction: { barBg.panel.pop = ""; barBg.host.hlWorkspace("" + wsi.wsId); }
                                    Behavior on width { NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic } }
                                    Rectangle {
                                        visible: opacity > 0.001
                                        anchors.fill: parent
                                        anchors.margins: -3
                                        radius: height / 2
                                        color: barBg.barPal.workspaceTrack
                                        opacity: wsMa.containsMouse ? 1 : 0
                                        Behavior on opacity { NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic } }
                                    }
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: height / 2
                                        color: wsi.cur ? barBg.barPal.workspaceActive : barBg.barPal.workspaceInactive
                                        Behavior on color { ColorAnimation { duration: Theme.base; easing.type: Easing.OutCubic } }
                                    }
                                    MouseArea {
                                        id: wsMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: wsTip.hoverAt(wsi.wsId, wsi.mapToItem(barBg, 0, 0).x + wsi.width / 2)
                                        onExited: wsTip.clear()
                                        onClicked: { wsTip.clear(); barBg.panel.pop = ""; barBg.host.hlWorkspace("" + wsi.wsId); }
                                    }
                                }
                            }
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
                                barBg.host.hlWorkspace(accumY > 0 ? "e-1" : "e+1");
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
                        onEntered: barBg.panel.hoverPop(mt.entryId, mt.mapToItem(barBg, 0, 0).x)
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
            scale: barBg.barWidgetScale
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
        Item {
            id: rightRow
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: 28
            width: implicitWidth
            transformOrigin: Item.Right
            scale: barBg.barWidgetScale

            readonly property int itemSpacing: 4
            readonly property list<string> slotOrder: (barBg.host && barBg.host.barRightOrder && barBg.host.barRightOrder.length > 0)
                ? barBg.host.barRightOrder
                : ["tray", "rightBeginPlugins", "bluetooth", "volume", "keyboard", "ime", "recording", "battery", "wifi", "search", "controlCenter", "rightPlugins", "privacy"]

            function slotFor(key: string): Item {
                switch (key) {
                case "tray": return trayRow;
                case "rightBeginPlugins": return rightBeginBarWidgets;
                case "bluetooth": return btBtn;
                case "volume": return volBtn;
                case "keyboard": return kbBtn;
                case "ime": return imeBtn;
                case "recording": return recBtn;
                case "battery": return batBtn;
                case "wifi": return wifiBtn;
                case "search": return searchBtn;
                case "controlCenter": return ccBtn;
                case "rightPlugins": return pluginBarWidgets;
                case "privacy": return privacyDotsBox;
                default: return null;
                }
            }

            function relayout(): void {
                var cx = 0;
                var first = true;
                var list = rightRow.slotOrder;
                for (var i = 0; i < list.length; i++) {
                    var item = rightRow.slotFor(list[i]);
                    if (!item || !item.visible) continue;
                    var w = item.width > 0 ? item.width : item.implicitWidth;
                    if (w <= 0) continue;
                    if (!first) cx += rightRow.itemSpacing;
                    item.x = cx;
                    cx += w;
                    first = false;
                }
                rightRow.implicitWidth = cx;
            }

            readonly property real _measureSum: (
                (trayRow.visible ? trayRow.implicitWidth : 0)
                + (rightBeginBarWidgets.visible ? rightBeginBarWidgets.implicitWidth : 0)
                + (btBtn.visible ? btBtn.width : 0)
                + (volBtn.visible ? volBtn.width : 0)
                + (kbBtn.visible ? kbBtn.width : 0)
                + (imeBtn.visible ? imeBtn.width : 0)
                + (recBtn.visible ? recBtn.width : 0)
                + (batBtn.visible ? batBtn.width : 0)
                + (wifiBtn.visible ? wifiBtn.width : 0)
                + (searchBtn.visible ? searchBtn.width : 0)
                + (ccBtn.visible ? ccBtn.width : 0)
                + (pluginBarWidgets.visible ? pluginBarWidgets.implicitWidth : 0)
                + (privacyDotsBox.visible ? privacyDotsBox.width : 0)
            )
            on_MeasureSumChanged: Qt.callLater(rightRow.relayout)
            onSlotOrderChanged: Qt.callLater(rightRow.relayout)
            Component.onCompleted: rightRow.relayout()

            Item {
                id: trayRow
                readonly property int slotWidth: 26
                readonly property int slotSpacing: 4
                readonly property int slotStride: slotWidth + slotSpacing
                readonly property var entries: barBg.screenBar.showTray
                    ? barBg.host.trayEntries((SystemTray.items && SystemTray.items.values) ? SystemTray.items.values : [], false)
                    : []
                readonly property int entryCount: entries.length
                readonly property list<string> sortedKeys: barBg.host.sortTrayKeys(entries)
                property string draggingKey: ""
                property real dragX: 0
                property list<string> dragOrder: []
                readonly property list<string> effectiveOrder: draggingKey !== "" ? dragOrder : sortedKeys

                height: 28
                implicitWidth: entryCount > 0 ? (entryCount * slotStride - slotSpacing) : 0
                width: implicitWidth
                visible: barBg.screenBar.showTray && entryCount > 0

                function slotIndexOf(key: string): int {
                    var idx = effectiveOrder.indexOf(key);
                    return idx >= 0 ? idx : 0;
                }
                function beginDrag(key: string, initialX: real): void {
                    dragOrder = sortedKeys.slice();
                    dragX = initialX;
                    draggingKey = key;
                }
                function updateDrag(nextX: real): void {
                    if (draggingKey === "") return;
                    dragX = nextX;
                    if (dragOrder.length < 2) return;
                    var targetIdx = Math.max(0, Math.min(dragOrder.length - 1, Math.round(nextX / slotStride)));
                    var curIdx = dragOrder.indexOf(draggingKey);
                    if (curIdx >= 0 && targetIdx !== curIdx) {
                        var next = dragOrder.slice();
                        next.splice(curIdx, 1);
                        next.splice(targetIdx, 0, draggingKey);
                        dragOrder = next;
                    }
                }
                function finishDrag(commit: bool): void {
                    var committed = commit && dragOrder.length > 0 ? dragOrder.slice() : null;
                    draggingKey = "";
                    dragOrder = [];
                    if (committed) barBg.host.setBarTrayOrder(barBg.host.mergeTrayOrder(committed));
                }
                onEntriesChanged: {
                    if (draggingKey !== "") {
                        var stillHere = false;
                        for (var i = 0; i < entries.length; i++) {
                            if (entries[i].key === draggingKey) { stillHere = true; break; }
                        }
                        if (!stillHere) finishDrag(false);
                    }
                }

                Repeater {
                    id: trayRep
                    model: trayRow.entries
                    delegate: Item {
                        id: tray
                        required property var modelData
                        readonly property string trayKey: modelData.key
                        readonly property SystemTrayItem trayItem: modelData.item
                        readonly property string rawIcon: String(trayItem ? (trayItem.icon || "") : "")
                        readonly property bool maskable: rawIcon.indexOf("image://icon/") === 0 && rawIcon.indexOf("?") < 0
                        readonly property int slotIndex: trayRow.slotIndexOf(trayKey)
                        readonly property bool isDragged: trayRow.draggingKey === trayKey

                        width: trayRow.slotWidth
                        height: 28
                        z: isDragged ? 20 : 1
                        x: isDragged ? trayRow.dragX : (slotIndex * trayRow.slotStride)
                        Behavior on x {
                            enabled: !tray.isDragged && !barBg.host.reduceMotion
                            NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic }
                        }

                        Accessible.role: Accessible.Button
                        Accessible.name: barBg.trayName(tray.trayItem)
                        Accessible.focusable: true
                        Accessible.onPressAction: tray.activate()
                        function activate(): void {
                            if (!tray.trayItem) return;
                            var p = tray.mapToItem(barBg, 0, 0);
                            if (tray.trayItem.onlyMenu) barBg.panel.openTray(tray.trayItem, p.x);
                            else tray.trayItem.activate();
                        }

                        Item {
                            anchors.fill: parent
                            scale: tray.isDragged ? 1.08 : 1.0
                            Behavior on scale {
                                enabled: !barBg.host.reduceMotion
                                NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic }
                            }

                            Rectangle {
                                anchors.centerIn: parent
                                width: parent.width - 2
                                height: parent.height - 6
                                radius: height / 2
                                color: (tray.isDragged
                                        || (trayRow.draggingKey === "" && ((barBg.panel.pop === "tray" && barBg.panel.trayItem === tray.trayItem) || trayMa.containsMouse)))
                                    ? barBg.barPal.hover
                                    : "transparent"
                            }
                            Image {
                                anchors.centerIn: parent
                                width: 16; height: 16
                                source: tray.trayItem ? Icons.resolve(tray.trayItem.icon, 16) : ""
                                sourceSize: Qt.size(32, 32)
                                cache: tray.rawIcon.indexOf("image://qsimage/") !== 0
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                layer.enabled: tray.maskable
                                layer.effect: tray.maskable ? trayMaskFx : null
                            }
                            Component {
                                id: trayMaskFx
                                MultiEffect {
                                    brightness: barBg.barPal.dark ? 0.35 : 0
                                    colorization: 1
                                    colorizationColor: barBg.barPal.fg
                                }
                            }
                        }

                        MouseArea {
                            id: trayMa
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            preventStealing: movedBeyondThreshold
                            cursorShape: tray.isDragged ? Qt.ClosedHandCursor : Qt.ArrowCursor

                            property bool dragCandidate: false
                            property bool movedBeyondThreshold: false
                            property bool suppressNextClick: false
                            property real pressRowX: 0
                            property real startItemX: 0

                            onPressed: mouse => {
                                suppressNextClick = false;
                                if (mouse.button === Qt.LeftButton && trayRow.entryCount > 1) {
                                    dragCandidate = true;
                                    movedBeyondThreshold = false;
                                    pressRowX = trayMa.mapToItem(trayRow, mouse.x, 0).x;
                                    startItemX = tray.slotIndex * trayRow.slotStride;
                                } else {
                                    dragCandidate = false;
                                    movedBeyondThreshold = false;
                                }
                            }
                            onPositionChanged: mouse => {
                                if (!dragCandidate) return;
                                var curRowX = trayMa.mapToItem(trayRow, mouse.x, 0).x;
                                var dx = curRowX - pressRowX;
                                if (!movedBeyondThreshold && Math.abs(dx) > 6) {
                                    movedBeyondThreshold = true;
                                    suppressNextClick = true;
                                    if (barBg.panel.pop === "tray") barBg.panel.pop = "";
                                    trayRow.beginDrag(tray.trayKey, startItemX);
                                }
                                if (movedBeyondThreshold) {
                                    var maxX = Math.max(0, (trayRow.entryCount - 1) * trayRow.slotStride);
                                    var nextX = Math.max(0, Math.min(maxX, startItemX + dx));
                                    trayRow.updateDrag(nextX);
                                }
                            }
                            onReleased: {
                                if (movedBeyondThreshold) trayRow.finishDrag(true);
                                dragCandidate = false;
                                movedBeyondThreshold = false;
                            }
                            onCanceled: {
                                if (movedBeyondThreshold) trayRow.finishDrag(false);
                                dragCandidate = false;
                                movedBeyondThreshold = false;
                                suppressNextClick = false;
                            }
                            onClicked: mouse => {
                                if (suppressNextClick) {
                                    suppressNextClick = false;
                                    return;
                                }
                                if (!tray.trayItem) return;
                                var p = tray.mapToItem(barBg, 0, 0);
                                if (mouse.button === Qt.RightButton || (mouse.button === Qt.LeftButton && tray.trayItem.onlyMenu))
                                    barBg.panel.openTray(tray.trayItem, p.x);
                                else if (mouse.button === Qt.MiddleButton)
                                    tray.trayItem.secondaryActivate();
                                else
                                    tray.trayItem.activate();
                            }
                        }
                    }
                }
            }

            PluginSlot { id: rightBeginBarWidgets; widgets: Plugins.barWidgetsFor("rightBegin") }

            BarBtn {
                id: btBtn
                shown: barBg.host.btPresent && barBg.screenBar.widgetEnabled("bluetooth")
                btnWidth: 28
                active: barBg.panel.pop === "bt"
                label: I18n.tr("Bluetooth")
                onActivated: barBg.panel.openPop("bt", btBtn.mapToItem(barBg, 0, 0).x)
                BarGlyph { anchors.centerIn: parent; width: 16; height: 16; kind: "bluetooth"; flag: !barBg.host.btOn; color: barBg.host.btOn ? barBg.barPal.fg : barBg.barPal.fg2 }
            }
            BarBtn {
                id: volBtn
                shown: barBg.screenBar.widgetEnabled("volume")
                btnWidth: 28
                active: barBg.panel.pop === "vol"
                label: I18n.tr("Volume")
                onActivated: barBg.panel.openPop("vol", volBtn.mapToItem(barBg, 0, 0).x + volBtn.width / 2)
                onWheeled: dy => barBg.host.setVolume(barBg.host.volume + (dy > 0 ? 0.03 : -0.03))
                BarGlyph { anchors.centerIn: parent; width: 16; height: 16; kind: "speaker"; level: barBg.host.volLevel; color: barBg.barPal.fg }
            }
            BarBtn {
                id: kbBtn
                shown: barBg.screenBar.widgetEnabled("keyboard") && barBg.host.kbLayouts.length !== 1
                btnWidth: 34
                active: barBg.panel.pop === "kb"
                label: I18n.tr("Keyboard layout")
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onActivated: barBg.host.cycleKeyboardLayout(1)
                onRightActivated: barBg.panel.openPop("kb", kbBtn.mapToItem(barBg, 0, 0).x + kbBtn.width / 2)
                onWheeled: dy => barBg.host.cycleKeyboardLayout(dy > 0 ? -1 : 1)
                Text {
                    anchors.centerIn: parent
                    text: barBg.host.keyboardLayout
                    color: barBg.barPal.fg
                    font.family: barBg.host.fontForWeight(Font.DemiBold, barBg.barPal.fam)
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
            }
            ImeIndicator { id: imeBtn; host: barBg.host; barPal: barBg.barPal }
            BarBtn {
                id: recBtn
                shown: barBg.host.recording
                btnWidth: 36
                label: I18n.tr("Stop recording")
                pillColor: hovered
                    ? (barBg.barPal.dark ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(0, 0, 0, 0.20))
                    : (barBg.barPal.dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.14))
                onActivated: barBg.host.toggleRecording()
                BarGlyph { anchors.centerIn: parent; width: 15; height: 15; kind: "stoprec"; color: barBg.barPal.fg }
            }
            BarBtn {
                id: batBtn
                shown: barBg.host.hasBattery
                btnWidth: batWrap.width + 10
                label: I18n.tr("Battery") + " " + barBg.host.batPct + "%"
                onActivated: barBg.panel.openPop("cc", 0)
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
                            color: barBg.barPal.dark ? Qt.rgba(1, 1, 1, 0.32) : Qt.rgba(0, 0, 0, 0.22)
                            clip: true
                            Rectangle {
                                x: 0; y: 0
                                width: Math.max(0, parent.width * Math.min(1, barBg.host.batPct / 100))
                                height: parent.height
                                radius: 3
                                color: barBg.host.charging ? "#30D158" : (barBg.host.batPct <= 15 ? "#FF453A" : barBg.barPal.fg)
                            }
                            Text {
                                visible: barBg.screenBar.showBatteryPercent
                                anchors.centerIn: parent
                                text: String(barBg.host.batPct)
                                color: barBg.barPal.dark ? "#111111" : "#FFFFFF"
                                font.family: barBg.host.fontForWeight(Font.Bold, barBg.barPal.fam)
                                font.pixelSize: 10
                                font.weight: Font.Bold
                            }
                            BarGlyph {
                                visible: barBg.host.charging && !barBg.screenBar.showBatteryPercent
                                anchors.centerIn: parent
                                width: 9; height: 9
                                kind: "bolt"
                                color: barBg.barPal.dark ? "#111111" : "#FFFFFF"
                            }
                        }
                        Rectangle { x: 26; y: 4.5; width: 2; height: 4; radius: 1; color: barBg.barPal.dark ? Qt.rgba(1, 1, 1, 0.45) : Qt.rgba(0, 0, 0, 0.35) }
                    }
                    BarGlyph {
                        visible: barBg.host.charging && barBg.screenBar.showBatteryPercent
                        anchors.verticalCenter: parent.verticalCenter
                        width: 10; height: 10
                        kind: "bolt"
                        color: "#30D158"
                    }
                }
            }
            BarBtn {
                id: wifiBtn
                shown: (barBg.host.wifiPresent || barBg.host.showEthernet) && barBg.screenBar.widgetEnabled("wifi")
                btnWidth: 30
                active: barBg.panel.pop === "wifi"
                label: barBg.host.showEthernet && !barBg.host.wifiPresent ? I18n.tr("Network") : I18n.tr("Wi-Fi and network")
                onActivated: barBg.panel.openPop("wifi", wifiBtn.mapToItem(barBg, 0, 0).x)
                BarGlyph { anchors.centerIn: parent; width: 17; height: 17; kind: barBg.host.showEthernet ? "ethernet" : "wifi"; level: barBg.host.wifiOn ? (barBg.host.wifiLevel || 1) : 3; flag: !barBg.host.wifiOn && !barBg.host.showEthernet; color: (barBg.host.wifiOn || barBg.host.showEthernet) ? barBg.barPal.fg : barBg.barPal.fg2 }
            }
            BarBtn {
                id: searchBtn
                shown: barBg.screenBar.showSearch
                btnWidth: 28
                active: barBg.panel.pop === "spot"
                label: I18n.tr("Search")
                onActivated: {
                    if (barBg.host.launcher !== "") { barBg.panel.pop = ""; barBg.host.search(); }
                    else barBg.panel.openPop("spot", 0);
                }
                BarGlyph { anchors.centerIn: parent; width: 16; height: 16; kind: "search"; color: barBg.barPal.fg }
            }
            BarBtn {
                id: ccBtn
                shown: barBg.host.ccEnabled && barBg.screenBar.widgetEnabled("controlCenter")
                btnWidth: 32
                active: barBg.panel.pop === "cc"
                label: I18n.tr("Control Center")
                onActivated: barBg.panel.openPop("cc", 0)
                BarGlyph { anchors.centerIn: parent; width: 17; height: 17; kind: "cc"; color: barBg.barPal.fg }
            }
            PluginSlot { id: pluginBarWidgets; widgets: Plugins.barWidgetsFor("right") }
            Item {
                id: privacyDotsBox
                readonly property bool dotsOn: barBg.host.privacyAny && barBg.screenBar.widgetEnabled("privacy")
                visible: dotsOn
                width: dotsOn ? ccDots.width + 4 : 0
                height: 28
                Row {
                    id: ccDots
                    anchors.centerIn: parent
                    spacing: 3
                    Repeater {
                        model: barBg.host.privacyDots
                        delegate: Rectangle {
                            required property string modelData
                            width: 7; height: 7; radius: 3.5
                            color: modelData
                            border.width: 0.5
                            border.color: Qt.rgba(0, 0, 0, 0.35)
                        }
                    }
                }
                MouseArea { anchors.fill: parent; onClicked: barBg.panel.openPop("cc", 0) }
            }
        }
    }
}
