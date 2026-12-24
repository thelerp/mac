import QtQuick
import QtQuick.Effects
import UI
import Lerp.Core
import "controlcenter"

Item {
    id: cc

    required property var host
    required property var panel
    required property var barPal

    readonly property bool grouped: host.ccStyle === "grouped"

    z: 10
    width: grouped ? 312 : 292
    height: cc.activePage === "" ? ccCol.height : (cc.pageT >= 0.999 ? ccPageShell.settledH : Math.max(ccCol.height, ccPageShell.settledH))
    x: Math.max(8, panel.width - width - 12)
    y: (panel.barH !== undefined ? panel.barH : host.barH) + 8
    focus: panel.pop === "cc"

    readonly property string demiFont: Theme.fontForWeight(Font.DemiBold, host.boldFontFamily)
    readonly property string medFont: Theme.fontForWeight(Font.Medium, barPal.fam)
    readonly property real groupedFrostTintMin: 0.15

    readonly property bool opening: panel.pop === "cc"
    property bool mounted: false
    property int openSeq: 0
    property int pluginTileTick: 0
    property real openT: mounted && opening ? 1 : 0

    property string activePage: ""
    property real srcX: 0
    property real srcY: 0
    property real srcW: cc.width
    property real srcH: 64
    property real srcR: 20
    property real pageT: 0

    readonly property real popupScale: panel.barPopupScale !== undefined ? panel.barPopupScale : host.barPopupScale
    visible: opening || openT > 0.001
    enabled: opening
    opacity: Math.max(0.0, Math.min(1.0, openT))
    scale: popupScale * (0.95 + 0.05 * openT)
    transformOrigin: Item.TopRight

    // Whole-panel blur during open/close morph when native compositor material is off.
    layer.enabled: !GlassPolicy.nativeMaterial && cc.visible && cc.openT < 0.995
    layer.effect: MultiEffect {
        blurEnabled: true
        blur: Math.max(0.0, 1.0 - cc.openT) * 0.42
        blurMax: 24
        autoPaddingEnabled: false
    }

    Behavior on openT {
        NumberAnimation {
            duration: cc.opening ? Theme.slow : Theme.fast
            easing.type: cc.opening ? Easing.OutExpo : Easing.OutCubic
        }
    }

    Component.onCompleted: {
        if (opening) {
            openSeq += 1;
            forceActiveFocus();
        }
        Qt.callLater(function () { cc.mounted = true; });
    }

    onOpeningChanged: {
        if (opening) {
            openSeq += 1;
            forceActiveFocus();
        }
    }

    onVisibleChanged: {
        if (visible) {
            pluginTileTick += 1;
            host.refreshWifi();
            host.refreshBt();
            host.refreshBrightness();
        } else {
            pageOpenAnim.stop();
            pageCloseAnim.stop();
            activePage = "";
            pageT = 0;
            if (panel.ccPage !== "") panel.ccPage = "";
            if (panel.ccEdit) panel.ccEdit = false;
        }
    }

    Keys.onPressed: function (event) {
        if (event.key !== Qt.Key_Escape) return;
        if (panel.ccPage !== "") panel.ccPage = "";
        else panel.pop = "";
        event.accepted = true;
    }

    function planItemFor(id) {
        var items = (host.ccPlan && host.ccPlan.items) ? host.ccPlan.items : [];
        for (var i = 0; i < items.length; i++) {
            if (items[i].id === id) return items[i];
        }
        return null;
    }

    function planRows() {
        if (host.ccPlan && host.ccPlan.rows !== undefined) return host.ccPlan.rows;
        var items = (host.ccPlan && host.ccPlan.items) ? host.ccPlan.items : [];
        var maxR = 0;
        for (var i = 0; i < items.length; i++) {
            var r = items[i].row !== undefined ? items[i].row : (items[i].y !== undefined ? items[i].y : 0);
            var h = items[i].h !== undefined ? items[i].h : 1;
            if (r + h > maxR) maxR = r + h;
        }
        return maxR;
    }

    function availableControls() {
        var cat = host.ccCatalog || [];
        var out = [];
        for (var i = 0; i < cat.length; i++) {
            if (!planItemFor(cat[i].id)) out.push(cat[i]);
        }
        return out;
    }

    function tileRectFor(pageId) {
        var tid = pageId === "bt" ? "bluetooth" : pageId;
        for (var i = 0; i < ccRep.count; i++) {
            var it = ccRep.itemAt(i);
            if (it && it.tileId === tid && it.inPlan) {
                var p = it.mapToItem(cc, 0, 0);
                return { x: p.x, y: p.y, w: it.width, h: it.height, r: 20 };
            }
        }
        return { x: 0, y: 0, w: cc.width, h: 64, r: 22 };
    }

    function dropTargetAt(fromId, gx, gy) {
        var bestId = "";
        var bestDist = 1e9;
        for (var i = 0; i < ccRep.count; i++) {
            var it = ccRep.itemAt(i);
            if (!it || !it.inPlan) continue;
            if (gx >= it.x && gx <= it.x + it.width && gy >= it.y && gy <= it.y + it.height)
                return it.tileId;
            var cx = it.x + it.width * 0.5;
            var cy = it.y + it.height * 0.5;
            var d = (gx - cx) * (gx - cx) + (gy - cy) * (gy - cy);
            if (d < bestDist) { bestDist = d; bestId = it.tileId; }
        }
        return bestId;
    }

    function ccComp(id) {
        switch (id) {
        case "wifi": return cWifi;
        case "bluetooth": return cBt;
        case "airplane": return cAirplane;
        case "focus": return cFocus;
        case "nightshift": return cNight;
        case "keepawake": return cAwake;
        case "darkmode": return cDark;
        case "nowplaying": return cNowPlaying;
        case "display": return cDisplay;
        case "sound": return cSound;
        case "record": return cRecord;
        case "capture": return cCapture;
        case "capture_sel": return cCaptureSel;
        case "gaming": return cGaming;
        default: return null;
        }
    }

    NumberAnimation { id: pageOpenAnim; target: cc; property: "pageT"; to: 1; duration: 420; easing.type: Easing.OutExpo }

    NumberAnimation {
        id: pageCloseAnim
        target: cc; property: "pageT"; to: 0; duration: Theme.slow; easing.type: Easing.OutQuint
        onStopped: {
            if (cc.panel.ccPage === "" && cc.pageT <= 0.001) cc.activePage = "";
        }
    }

    Connections {
        target: cc.panel
        function onCcPageChanged() {
            if (cc.panel.ccPage !== "") {
                pageCloseAnim.stop();
                var r = cc.tileRectFor(cc.panel.ccPage);
                cc.srcX = r.x; cc.srcY = r.y; cc.srcW = r.w; cc.srcH = r.h; cc.srcR = r.r;
                cc.activePage = cc.panel.ccPage;
                pageOpenAnim.restart();
            } else {
                pageOpenAnim.stop();
                if (cc.activePage !== "") {
                    var cr = cc.tileRectFor(cc.activePage);
                    cc.srcX = cr.x; cc.srcY = cr.y; cc.srcW = cr.w; cc.srcH = cr.h; cc.srcR = cr.r;
                    pageCloseAnim.restart();
                } else {
                    cc.pageT = 0;
                }
            }
        }
    }

    GlassCtx {
        id: ccg
        dark: GlassPolicy.nativeLiquid ? true : host.effDark
        variant: "liquid_control"
        tint: cc.grouped ? (host.glassBlurActive ? Math.max(host.glassOpacity * 0.30, cc.groupedFrostTintMin) : host.glassOpacity * 0.30) : host.glassOpacity
        borderTint: host.menuBorderColor
        whiteEdge: false
    }

    Item {
        id: ui
        anchors.fill: parent

        Loader {
            id: slabLoader
            x: -12; y: -12; width: cc.width + 24; height: cc.height + 24
            active: cc.grouped
            sourceComponent: Item {
                GGlass { anchors.fill: parent; gx: ccg; cornerR: 24 }
                CornerBorder { z: 2; anchors.fill: parent; cornerR: 24; dark: ccg.dark; tint: host.menuBorderColor; amount: ccg.borderAmount; lineW: 0.8 }
            }
        }

        Column {
            id: ccCol
            width: parent.width
            padding: cc.grouped ? 10 : 0
            spacing: 12
            opacity: Math.max(0.0, 1.0 - cc.pageT * 1.4)
            enabled: cc.activePage === ""

            readonly property real innerW: width - leftPadding - rightPadding

            CCPrivacyPill {
                anchors.horizontalCenter: parent.horizontalCenter
                host: cc.host
                t: barPal
                gx: ccg
                maxWidth: ccCol.innerW
                demiFont: cc.demiFont
            }

            Item {
                id: ccGrid
                width: ccCol.innerW
                height: rows > 0 ? (rows * unitW + (rows - 1) * gap) : 0

                readonly property int cols: 4
                readonly property real gap: 12
                readonly property real unitW: (width - (cols - 1) * gap) / cols
                readonly property int rows: cc.planRows()

                Repeater {
                    id: ccRep
                    model: host.ccCatalog || []

                    Item {
                        id: tileWrap
                        required property var modelData

                        readonly property string tileId: modelData.id || ""
                        readonly property var planItem: cc.planItemFor(tileId)
                        readonly property bool inPlan: planItem !== null
                        readonly property int pCol: planItem ? (planItem.col !== undefined ? planItem.col : (planItem.x !== undefined ? planItem.x : 0)) : 0
                        readonly property int pRow: planItem ? (planItem.row !== undefined ? planItem.row : (planItem.y !== undefined ? planItem.y : 0)) : 0
                        readonly property int pW: planItem ? (planItem.w !== undefined ? planItem.w : (modelData.w || 1)) : (modelData.w || 1)
                        readonly property int pH: planItem ? (planItem.h !== undefined ? planItem.h : (modelData.h || 1)) : (modelData.h || 1)
                        readonly property bool resizable: !!(modelData.sizes && modelData.sizes.length > 1)

                        property real tileInT: 1
                        property bool dragActive: false
                        property real dragOffX: 0
                        property real dragOffY: 0

                        visible: inPlan
                        z: dragActive ? 40 : 1
                        x: pCol * (ccGrid.unitW + ccGrid.gap) + dragOffX
                        y: pRow * (ccGrid.unitW + ccGrid.gap) + dragOffY
                        width: pW * ccGrid.unitW + Math.max(0, pW - 1) * ccGrid.gap
                        height: pH * ccGrid.unitW + Math.max(0, pH - 1) * ccGrid.gap
                        opacity: inPlan ? tileInT : 0
                        scale: (0.94 + 0.06 * tileInT) * (dragActive ? 1.04 : (panel.ccEdit ? 0.985 : 1.0))

                        Behavior on scale {
                            enabled: panel.ccEdit
                            NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic }
                        }
                        Behavior on x {
                            enabled: !tileWrap.dragActive && panel.ccEdit
                            NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic }
                        }
                        Behavior on y {
                            enabled: !tileWrap.dragActive && panel.ccEdit
                            NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic }
                        }
                        Behavior on width {
                            enabled: panel.ccEdit
                            NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic }
                        }
                        Behavior on height {
                            enabled: panel.ccEdit
                            NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic }
                        }

                        SequentialAnimation {
                            id: tileIn
                            PauseAnimation { duration: Theme.reduceMotion ? 0 : Math.min(Theme.fast, tileWrap.pRow * 14) }
                            NumberAnimation { target: tileWrap; property: "tileInT"; from: 0; to: 1; duration: 460; easing.type: Easing.OutExpo }
                        }

                        Connections {
                            target: cc
                            function onOpenSeqChanged() {
                                if (tileWrap.inPlan) { tileWrap.tileInT = 0; tileIn.restart(); }
                            }
                        }

                        Loader { anchors.fill: parent; active: tileWrap.inPlan; sourceComponent: cc.ccComp(tileWrap.tileId) }

                        MouseArea {
                            id: editDragMa
                            anchors.fill: parent; z: 10
                            visible: panel.ccEdit && tileWrap.inPlan
                            cursorShape: tileWrap.dragActive ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                            property real pressX: 0
                            property real pressY: 0

                            onPressed: function (mouse) {
                                var pt = mapToItem(ccGrid, mouse.x, mouse.y);
                                pressX = pt.x; pressY = pt.y;
                                tileWrap.dragActive = true;
                            }
                            onPositionChanged: function (mouse) {
                                if (!tileWrap.dragActive) return;
                                var pt = mapToItem(ccGrid, mouse.x, mouse.y);
                                tileWrap.dragOffX = pt.x - pressX;
                                tileWrap.dragOffY = pt.y - pressY;
                            }
                            function finishDrag() {
                                if (!tileWrap.dragActive) return;
                                var cx = tileWrap.x + tileWrap.width * 0.5;
                                var cy = tileWrap.y + tileWrap.height * 0.5;
                                var targetId = cc.dropTargetAt(tileWrap.tileId, cx, cy);
                                tileWrap.dragOffX = 0; tileWrap.dragOffY = 0;
                                tileWrap.dragActive = false;
                                if (targetId !== "" && targetId !== tileWrap.tileId) host.ccDrop(tileWrap.tileId, targetId);
                            }
                            onReleased: finishDrag()
                            onCanceled: finishDrag()
                        }

                        CCTileEditChrome {
                            visible: panel.ccEdit && tileWrap.inPlan
                            dark: host.effDark
                            resizable: tileWrap.resizable
                            onRemoveClicked: host.ccRemove(tileWrap.tileId)
                            onResizeClicked: host.ccResize(tileWrap.tileId)
                        }
                    }
                }
            }

            Flow {
                id: pluginTileRow
                width: ccCol.innerW
                spacing: 12
                visible: Plugins.controlTiles.length > 0
                height: visible ? implicitHeight : 0

                readonly property var tileItems: {
                    void Plugins.generation;
                    void cc.pluginTileTick;
                    if (Plugins.controlTiles.length === 0) return [];
                    var h = Plugins.controlTileHost;
                    return h && typeof h.list === "function" ? h.list() : [];
                }

                Repeater {
                    model: pluginTileRow.tileItems

                    Item {
                        id: pluginTile
                        required property var modelData
                        readonly property string tileSize: modelData && modelData.size ? String(modelData.size) : "1x1"
                        readonly property string tileKind: modelData && modelData.kind ? String(modelData.kind) : "toggle"
                        readonly property string tileIcon: (modelData && modelData.icon && String(modelData.icon) !== "")
                            ? String(modelData.icon)
                            : "bolt"
                        readonly property string tileTitle: (modelData && modelData.title) ? String(modelData.title) : ""
                        readonly property bool isSlider: tileKind === "slider"
                        readonly property bool isWide: isSlider || tileSize === "2x1" || tileSize === "2x2"
                        readonly property bool isTall: tileSize === "2x2"

                        width: isWide ? ccCol.innerW : Math.floor((ccCol.innerW - 12) / 2)
                        height: isTall ? (ccGrid.unitW * 2 + ccGrid.gap) : ccGrid.unitW

                        Loader {
                            anchors.fill: parent
                            active: pluginTile.isSlider
                            sourceComponent: CCSliderTile {
                                t: barPal
                                gx: ccg
                                demiFont: cc.demiFont
                                openable: false
                                title: pluginTile.tileTitle
                                value: (pluginTile.modelData && typeof pluginTile.modelData.value === "number") ? pluginTile.modelData.value : 0
                                leftKind: pluginTile.tileIcon
                                rightKind: pluginTile.tileIcon
                                onMoved: function (v) {
                                    var h = Plugins.controlTileHost;
                                    if (h && typeof h.setValue === "function" && pluginTile.modelData && pluginTile.modelData.pluginId) {
                                        h.setValue(pluginTile.modelData.pluginId, v);
                                        cc.pluginTileTick += 1;
                                    }
                                }
                            }
                        }

                        Loader {
                            anchors.fill: parent
                            active: !pluginTile.isSlider
                            sourceComponent: CCTile {
                                id: toggleTile
                                anchors.fill: parent
                                radius: 32
                                t: barPal
                                gx: ccg
                                clickable: true
                                on: !!(pluginTile.modelData && pluginTile.modelData.active)
                                onClicked: {
                                    var h = Plugins.controlTileHost;
                                    if (h && typeof h.toggle === "function" && pluginTile.modelData && pluginTile.modelData.pluginId) {
                                        h.toggle(pluginTile.modelData.pluginId);
                                        cc.pluginTileTick += 1;
                                    }
                                }
                                CCToggleBody {
                                    t: barPal
                                    gx: ccg
                                    fg: toggleTile.fg
                                    fg2: toggleTile.fg2
                                    demiFont: cc.demiFont
                                    medFont: cc.medFont
                                    kind: pluginTile.tileIcon
                                    on: toggleTile.on
                                    title: pluginTile.tileTitle
                                    subtitle: (pluginTile.modelData && pluginTile.modelData.subtitle) ? String(pluginTile.modelData.subtitle) : ""
                                }
                            }
                        }
                    }
                }
            }

            CCAddControlsSection {
                width: ccCol.innerW
                editing: panel.ccEdit
                controls: panel.ccEdit ? cc.availableControls() : []
                t: barPal
                gx: ccg
                demiFont: cc.demiFont
                onControlAdded: function (id) { host.ccAdd(id); }
            }

            Item {
                id: editRow
                width: ccCol.innerW; height: 28

                property real editInT: 1
                opacity: editInT
                transform: Translate { y: (1 - editRow.editInT) * 16 }

                SequentialAnimation {
                    id: editIn
                    PauseAnimation { duration: Theme.reduceMotion ? 0 : Math.round(Theme.fast * 0.65) }
                    NumberAnimation { target: editRow; property: "editInT"; from: 0; to: 1; duration: 460; easing.type: Easing.OutExpo }
                }

                Connections {
                    target: cc
                    function onOpenSeqChanged() { editRow.editInT = 0; editIn.restart(); }
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    spacing: 8
                    CCPill { visible: panel.ccEdit; t: barPal; gx: ccg; text: I18n.tr("Reset"); strong: false; onClicked: host.ccReset() }
                    CCPill { t: barPal; gx: ccg; text: panel.ccEdit ? I18n.tr("Done") : I18n.tr("Edit Controls"); strong: panel.ccEdit; onClicked: panel.ccEdit = !panel.ccEdit }
                }
            }
        }

        Item {
            id: ccPageShell
            z: 20; clip: true
            visible: cc.activePage !== "" && cc.pageT > 0.001

            readonly property real settledH: Math.max(180, ccPageLoader.item ? (ccPageLoader.item.implicitHeight || ccPageLoader.item.height) + 12 : 260)
            readonly property real cornerR: cc.srcR + (22 - cc.srcR) * cc.pageT

            x: cc.srcX + (0 - cc.srcX) * cc.pageT
            y: cc.srcY + (0 - cc.srcY) * cc.pageT
            width: cc.srcW + (cc.width - cc.srcW) * cc.pageT
            height: cc.srcH + (settledH - cc.srcH) * cc.pageT

            Loader {
                anchors.fill: parent
                active: !cc.grouped
                sourceComponent: Item {
                    GGlass { anchors.fill: parent; gx: ccg; cornerR: ccPageShell.cornerR }
                    CornerBorder { z: 2; anchors.fill: parent; cornerR: ccPageShell.cornerR; dark: ccg.dark; tint: ccg.borderTint; amount: ccg.borderAmount; lineW: 0.8 }
                }
            }

            Loader {
                id: ccPageLoader
                x: 5; y: 5; width: cc.width - 10; height: ccPageShell.settledH - 10
                opacity: Math.max(0.0, Math.min(1.0, (cc.pageT - 0.14) / 0.66))
                sourceComponent: cc.activePage === "wifi" ? pWifi
                    : (cc.activePage === "bt" || cc.activePage === "bluetooth") ? pBt
                    : cc.activePage === "display" ? pDisplay
                    : cc.activePage === "sound" ? pSound
                    : null
            }
        }
    }

    Component { id: pWifi; WifiContent { host: cc.host; panel: cc.panel; pp: cc.barPal } }
    Component { id: pBt; BluetoothContent { host: cc.host; panel: cc.panel; pp: cc.barPal } }
    Component { id: pDisplay; DisplayContent { host: cc.host; panel: cc.panel; pp: cc.barPal; gx: ccg } }
    Component { id: pSound; SoundContent { host: cc.host; panel: cc.panel; pp: cc.barPal; gx: ccg } }

    Component {
        id: cWifi
        CCTile {
            id: wifiTile
            anchors.fill: parent; clickable: true; t: barPal; gx: ccg; on: host.wifiOn
            onClicked: host.toggleWifi()
            CCConnectivityBody {
                t: barPal; gx: ccg; fg: wifiTile.fg; fg2: wifiTile.fg2
                demiFont: cc.demiFont; medFont: cc.medFont; editing: panel.ccEdit
                kind: "wifi"; level: host.wifiOn ? (host.wifiLevel || 1) : 3
                flag: !host.wifiOn; on: host.wifiOn
                title: I18n.tr("Wi-Fi")
                subtitle: !host.wifiOn ? I18n.tr("Off") : (host.wifiSsid !== "" ? host.wifiSsid : I18n.tr("Not Connected"))
                onClicked: { host.clearWifiError(); host.scanWifi(); panel.ccPage = "wifi"; }
            }
        }
    }

    Component {
        id: cBt
        CCTile {
            id: btTile
            anchors.fill: parent; clickable: true; t: barPal; gx: ccg; on: host.btOn
            onClicked: host.toggleBt()
            CCConnectivityBody {
                t: barPal; gx: ccg; fg: btTile.fg; fg2: btTile.fg2
                demiFont: cc.demiFont; medFont: cc.medFont; editing: panel.ccEdit
                kind: "bluetooth"; flag: !host.btOn; on: host.btOn
                title: I18n.tr("Bluetooth")
                subtitle: !host.btOn ? I18n.tr("Off") : (host.btConnected > 0 ? (host.btConnectedName || (host.btConnected + I18n.tr(" Connected"))) : I18n.tr("Not Connected"))
                onClicked: { host.clearBtError(); host.scanBt(); host.refreshBt(); panel.ccPage = "bt"; }
            }
        }
    }

    component QuickToggleTile: CCTile {
        id: qt
        required property string iconKind
        anchors.fill: parent
        clickable: true
        t: barPal
        gx: ccg
        CCBtn { plain: true; t: barPal; gx: ccg; anchors.centerIn: parent; kind: qt.iconKind; on: qt.on; onTint: "#121216" }
    }

    Component {
        id: cAirplane
        QuickToggleTile { iconKind: "airplane"; on: host.airplane; onClicked: host.toggleAirplane() }
    }

    Component {
        id: cFocus
        CCTile {
            id: focusTile
            anchors.fill: parent; clickable: true; t: barPal; gx: ccg; on: host.dnd
            onClicked: host.toggleDnd()
            CCToggleBody {
                t: barPal; gx: ccg; fg: focusTile.fg; fg2: focusTile.fg2
                demiFont: cc.demiFont; medFont: cc.medFont
                kind: "moon"; on: host.dnd; wideOnTint: "#5E5CE6"; compactOnTint: "#121216"
                title: I18n.tr("Do Not Disturb")
                subtitle: host.dnd ? I18n.tr("On") : I18n.tr("Off")
            }
        }
    }

    Component {
        id: cNight
        QuickToggleTile { iconKind: "nightshift"; on: host.nightOn; onClicked: host.toggleNight() }
    }

    Component {
        id: cAwake
        QuickToggleTile { iconKind: "coffee"; on: host.keepAwake; onClicked: host.toggleKeepAwake() }
    }

    Component {
        id: cDark
        QuickToggleTile { iconKind: "contrast"; on: host.darkMode; onClicked: host.setAppearance(host.darkMode ? "light" : "dark") }
    }

    Component {
        id: cNowPlaying
        CCNowPlayingTile {
            id: np
            readonly property var pl: host.player
            t: barPal; gx: ccg
            demiFont: cc.demiFont; medFont: cc.medFont
            source: np.pl ? host.mediaArtUrl(np.pl.trackArtUrl) : ""
            retainWhileLoading: false
            title: np.pl && np.pl.trackTitle ? np.pl.trackTitle : I18n.tr("Not Playing")
            artist: np.pl && np.pl.trackArtist ? np.pl.trackArtist : ""
            hasPlayer: !!np.pl
            Repeater {
                model: ["prev", "play", "next"]
                CCMediaButton {
                    id: pbtn
                    required property string modelData
                    kind: pbtn.modelData === "play" && np.pl && np.pl.isPlaying ? "pause" : pbtn.modelData
                    fg: barPal.fg
                    enabled: host.mediaCan(pbtn.modelData, np.pl)
                    onClicked: host.mediaAction(pbtn.modelData, np.pl)
                }
            }
        }
    }

    Component {
        id: cDisplay
        CCSliderTile {
            t: barPal; gx: ccg; demiFont: cc.demiFont; editing: panel.ccEdit
            title: I18n.tr("Display")
            value: host.brightness !== undefined ? host.brightness : 0.5
            leftKind: "sun"; rightKind: "sun"
            onOpened: { host.refreshBrightness(); panel.ccPage = "display"; }
            onMoved: function (v) { host.setBrightness(v); }
        }
    }

    Component {
        id: cSound
        CCSliderTile {
            t: barPal; gx: ccg; demiFont: cc.demiFont; editing: panel.ccEdit
            title: I18n.tr("Sound")
            value: host.muted ? 0 : (host.volume !== undefined ? host.volume : 0.5)
            leftKind: "speaker"; rightKind: "speaker"
            accessoryKind: "airplayaudio"
            onOpened: panel.ccPage = "sound"
            onMoved: function (v) { host.setVolume(v); }
        }
    }

    Component {
        id: cRecord
        CCTile {
            id: recordTile
            anchors.fill: parent; clickable: true; t: barPal; gx: ccg; on: host.recording; fillWhole: true
            onClicked: host.toggleRecording()
            CCToggleBody {
                t: barPal; gx: ccg; fg: recordTile.fg; fg2: recordTile.fg2
                demiFont: cc.demiFont; medFont: cc.medFont
                kind: host.recording ? "stoprec" : "record"; on: host.recording
                wideOnTint: "#FF453A"; compactOnTint: "#FF453A"
                title: I18n.tr("Record Screen")
                subtitle: host.recording ? host.recTime() : I18n.tr("Off")
            }
        }
    }

    Component {
        id: cCapture
        CCTile {
            id: capTile
            anchors.fill: parent; clickable: true; t: barPal; gx: ccg
            onClicked: { panel.pop = ""; host.shot(""); }
            CCToggleBody {
                t: barPal; gx: ccg; fg: capTile.fg; demiFont: cc.demiFont
                kind: "monitor"; title: I18n.tr("Capture Screen")
            }
        }
    }

    Component {
        id: cCaptureSel
        CCTile {
            id: capSelTile
            anchors.fill: parent; clickable: true; t: barPal; gx: ccg
            onClicked: { panel.pop = ""; host.shot("sel"); }
            CCToggleBody {
                t: barPal; gx: ccg; fg: capSelTile.fg; demiFont: cc.demiFont
                kind: "photo"; title: I18n.tr("Capture Selection")
            }
        }
    }

    Component {
        id: cGaming
        CCTile {
            id: gamingTile
            anchors.fill: parent; clickable: true; t: barPal; gx: ccg; on: host.gaming; onTint: "#30D158"
            onClicked: host.setGamingMode(!host.gaming)
            CCToggleBody {
                t: barPal; gx: ccg; fg: gamingTile.fg; fg2: gamingTile.fg2
                demiFont: cc.demiFont; medFont: cc.medFont
                kind: "gamepad"; on: host.gaming; wideOnTint: "#30D158"; compactOnTint: "#121216"
                wrapTitle: false
                title: I18n.tr("Game Mode")
                subtitle: (host.gamingAutoActive && !host.gamingMode) ? I18n.tr("On (game detected)") : (host.gaming ? I18n.tr("On") : (host.gamingAuto ? I18n.tr("Auto") : I18n.tr("Off")))
            }
        }
    }
}
