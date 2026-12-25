pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import UI
import Lerp.Core
import "controlcenter"
import "ControlCenterLayout.js" as CCLayout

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

    // Live edit-mode drag/resize/add state (previewed without writing until release).
    property var previewControls: null
    property string movingId: ""
    property string resizingId: ""
    property var resizingRect: null
    property string addingId: ""
    property var addingItem: null
    property var dropSlot: null
    property string sizeMenuTileId: ""

    readonly property bool anyDragActive: movingId !== "" || resizingId !== "" || addingId !== ""
    readonly property real popupScale: panel.barPopupScale !== undefined ? panel.barPopupScale : host.barPopupScale
    readonly property real maxPanelH: Math.max(320, (panel.height - y - 16) / Math.max(0.5, popupScale))

    visible: opening || openT > 0.001
    enabled: opening
    opacity: Math.max(0.0, Math.min(1.0, openT))
    scale: popupScale * (0.95 + 0.05 * openT)
    transformOrigin: Item.TopRight

    // Whole-panel blur during open/close morph when native compositor material is off.
    layer.enabled: !GlassPolicy.nativeMaterial && cc.visible && cc.openT < 0.995
    layer.effect: !GlassPolicy.nativeMaterial ? ccBlurFx : null

    Component {
        id: ccBlurFx
        MultiEffect {
            blurEnabled: true
            blur: Math.max(0.0, 1.0 - cc.openT) * 0.42
            blurMax: 24
            autoPaddingEnabled: false
        }
    }

    Behavior on openT {
        NumberAnimation {
            duration: cc.opening ? Theme.slow : Theme.fast
            easing.type: cc.opening ? Easing.OutExpo : Easing.OutCubic
        }
    }

    function clearEditPreview() {
        previewControls = null;
        movingId = "";
        resizingId = "";
        resizingRect = null;
        addingId = "";
        addingItem = null;
        dropSlot = null;
        sizeMenuTileId = "";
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
            clearEditPreview();
            if (panel.ccPage !== "") panel.ccPage = "";
            if (panel.ccEdit) panel.ccEdit = false;
        }
    }

    Keys.onPressed: function (event) {
        if (event.key !== Qt.Key_Escape) return;
        if (cc.sizeMenuTileId !== "") cc.sizeMenuTileId = "";
        else if (cc.anyDragActive) cc.clearEditPreview();
        else if (panel.ccPage !== "") panel.ccPage = "";
        else if (panel.ccEdit) panel.ccEdit = false;
        else panel.pop = "";
        event.accepted = true;
    }

    readonly property var pluginDataMap: {
        void Plugins.generation;
        void cc.pluginTileTick;
        var m = {};
        if (Plugins.controlTiles.length === 0) return m;
        var h = Plugins.controlTileHost;
        var rows = (h && typeof h.list === "function") ? (h.list() || []) : [];
        for (var i = 0; i < rows.length; i++) {
            if (rows[i] && rows[i].pluginId) m[String(rows[i].pluginId)] = rows[i];
        }
        return m;
    }

    function pluginDataFor(tileId) {
        var pid = CCLayout.pluginIdOf(tileId);
        return pid !== "" ? (pluginDataMap[pid] || null) : null;
    }

    readonly property var activePlan: {
        if (previewControls !== null) {
            var vis = previewControls.filter(function (entry) {
                return host.ccHasHardware(CCLayout.entryId(entry));
            });
            return CCLayout.layout(vis, host.ccCellH, host.ccGap, host.ccSliderGap, host.ccCatalog);
        }
        return host.ccPlan;
    }

    readonly property var planMap: {
        var m = {};
        var items = (activePlan && activePlan.items) ? activePlan.items : [];
        for (var i = 0; i < items.length; i++) m[items[i].id] = items[i];
        return m;
    }

    readonly property var committedPlanMap: {
        var m = {};
        var items = (host.ccPlan && host.ccPlan.items) ? host.ccPlan.items : [];
        for (var i = 0; i < items.length; i++) m[items[i].id] = items[i];
        return m;
    }

    function planItemFor(id) {
        return planMap[id] || null;
    }

    function planRows() {
        return (activePlan && activePlan.rows !== undefined) ? activePlan.rows : 0;
    }

    function cornerRadiusFor(id, w, h) {
        if (id === "nowplaying") return (w === 4 && h === 1) ? 26 : 28;
        if (id === "display" || id === "sound") return (w === 4 && h === 1) ? 26 : 32;
        if (CCLayout.isPluginControlId(id)) {
            var pd = pluginDataFor(id);
            if (pd && pd.kind === "slider") return (w === 4 && h === 1) ? 26 : 32;
        }
        return (w > 1 && h > 1) ? 28 : 32;
    }

    function tileRectFor(pageId) {
        var tid = pageId === "bt" ? "bluetooth" : pageId;
        var catalog = cc.host.ccCatalog || [];
        for (var i = 0; i < catalog.length && i < ccRep.count; i++) {
            if (catalog[i].id === tid && planItemFor(tid) !== null && addingId !== tid) {
                var it = ccRep.itemAt(i);
                if (it) {
                    var p = it.mapToItem(cc, 0, 0);
                    return { x: p.x, y: p.y, w: it.width, h: it.height, r: 20 };
                }
            }
        }
        return { x: 0, y: 0, w: cc.width, h: 64, r: 22 };
    }

    function startExternalAddDrag(item, gx, gy) {
        sizeMenuTileId = "";
        addingItem = item;
        addingId = item ? item.id : "";
        updateAddDrag(gx, gy);
    }

    function endExternalAddDrag(id, gx, gy) {
        updateAddDrag(gx, gy);
        var slot = dropSlot;
        clearEditPreview();
        if (slot) host.ccAddAt(id, slot.col, slot.row);
    }

    function updateAddDrag(gx, gy) {
        if (!addingItem) return;
        var pt = cc.mapToItem(ccGrid, gx, gy);
        var step = ccGrid.unitW + ccGrid.gap;
        var overGrid = pt.x >= -28 && pt.x <= ccGrid.width + 28
            && pt.y >= -28 && pt.y <= ccGrid.height + 28;
        if (!overGrid) {
            previewControls = null;
            dropSlot = null;
            return;
        }
        var w = addingItem.w || 1;
        var h = addingItem.h || 1;
        var tw = w * ccGrid.unitW + Math.max(0, w - 1) * ccGrid.gap;
        var th = h * ccGrid.unitW + Math.max(0, h - 1) * ccGrid.gap;
        var tCol = Math.max(0, Math.min(ccGrid.cols - w, Math.round((pt.x - tw * 0.5) / step)));
        var tRow = Math.max(0, Math.min(ccGrid.rows - 1, Math.round((pt.y - th * 0.5) / step)));
        if (dropSlot && dropSlot.col === tCol && dropSlot.row === tRow && dropSlot.w === w && dropSlot.h === h)
            return;
        var next = CCLayout.addAt(host.ccControls, addingItem.id, tCol, tRow, host.ccHasHardware, host.ccCatalog);
        previewControls = next;
        dropSlot = { col: tCol, row: tRow, w: w, h: h, id: addingItem.id };
    }

    function ccComp(id) {
        if (CCLayout.isPluginControlId(id)) return cPlugin;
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
        function onCcEditChanged() {
            if (!cc.panel.ccEdit) cc.clearEditPreview();
        }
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
        dark: GlassPolicy.nativeLiquid ? true : cc.host.effDark
        variant: "liquid_control"
        tint: cc.grouped ? (cc.host.glassBlurActive ? Math.max(cc.host.glassOpacity * 0.30, cc.groupedFrostTintMin) : cc.host.glassOpacity * 0.30) : cc.host.glassOpacity
        borderTint: cc.host.menuBorderColor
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
                CornerBorder { z: 2; anchors.fill: parent; cornerR: 24; dark: ccg.dark; tint: cc.host.menuBorderColor; amount: ccg.borderAmount; lineW: 0.8 }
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
            readonly property real chromeH: (privacyPill.visible ? privacyPill.height + spacing : 0) + (editRow.visible ? editRow.height + spacing : 0) + topPadding + bottomPadding
            readonly property real maxScrollH: Math.max(180, cc.maxPanelH - chromeH)

            CCPrivacyPill {
                id: privacyPill
                anchors.horizontalCenter: parent.horizontalCenter
                host: cc.host
                t: cc.barPal
                gx: ccg
                maxWidth: ccCol.innerW
                demiFont: cc.demiFont
            }

            Flickable {
                id: ccScroll
                width: ccCol.innerW
                height: Math.min(ccGrid.height, ccCol.maxScrollH)
                contentWidth: width
                contentHeight: ccGrid.height
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height && !cc.anyDragActive
                clip: contentHeight > height

                Item {
                    id: ccGrid
                    width: ccScroll.width
                    height: rows > 0 ? (rows * unitW + (rows - 1) * gap) : 0

                    readonly property int cols: 4
                    readonly property real gap: 12
                    readonly property real unitW: (width - (cols - 1) * gap) / cols
                    readonly property int occupiedRows: cc.planRows()
                    // Keep at least one empty circular slot row at the bottom while customizing.
                    readonly property int rows: cc.panel.ccEdit ? Math.max(2, occupiedRows + 1) : occupiedRows

                    Behavior on height {
                        enabled: cc.panel.ccEdit && cc.mounted
                        NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic }
                    }

                    // Circular slot guide shown behind unoccupied cells and at the bottom in edit mode.
                    Repeater {
                        model: cc.panel.ccEdit ? (ccGrid.rows * ccGrid.cols) : 0

                        Rectangle {
                            id: slotDot
                            required property int index
                            readonly property int sCol: index % ccGrid.cols
                            readonly property int sRow: Math.floor(index / ccGrid.cols)
                            readonly property bool covered: {
                                if (cc.resizingRect) {
                                    var rx = sCol * (ccGrid.unitW + ccGrid.gap);
                                    var ry = sRow * (ccGrid.unitW + ccGrid.gap);
                                    var rr = cc.resizingRect;
                                    if (rx + ccGrid.unitW * 0.8 > rr.x && rx + ccGrid.unitW * 0.2 < rr.x + rr.w
                                        && ry + ccGrid.unitW * 0.8 > rr.y && ry + ccGrid.unitW * 0.2 < rr.y + rr.h)
                                        return true;
                                }
                                var items = (cc.activePlan && cc.activePlan.items) ? cc.activePlan.items : [];
                                for (var i = 0; i < items.length; i++) {
                                    var it = items[i];
                                    if (it.id === cc.movingId || it.id === cc.addingId) continue;
                                    if (sCol >= it.col && sCol < it.col + it.w && sRow >= it.row && sRow < it.row + it.h)
                                        return true;
                                }
                                return false;
                            }

                            z: 0
                            x: sCol * (ccGrid.unitW + ccGrid.gap)
                            y: sRow * (ccGrid.unitW + ccGrid.gap)
                            width: ccGrid.unitW
                            height: ccGrid.unitW
                            radius: ccGrid.unitW * 0.5
                            color: ccg.dark ? Qt.rgba(0, 0, 0, 0.24) : Qt.rgba(0, 0, 0, 0.08)
                            border.width: 0.8
                            border.color: ccg.dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.05)
                            opacity: covered ? 0 : 1
                            Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                        }
                    }

                    // Snapped drop footprint indicator while moving or dragging from the Controls Gallery.
                    Rectangle {
                        id: dropGuide
                        z: 2
                        visible: cc.dropSlot !== null && cc.resizingId === ""
                        readonly property int dCol: cc.dropSlot ? cc.dropSlot.col : 0
                        readonly property int dRow: cc.dropSlot ? cc.dropSlot.row : 0
                        readonly property int dW: cc.dropSlot ? cc.dropSlot.w : 1
                        readonly property int dH: cc.dropSlot ? cc.dropSlot.h : 1
                        readonly property string dId: cc.dropSlot && cc.dropSlot.id ? cc.dropSlot.id : ""

                        x: dCol * (ccGrid.unitW + ccGrid.gap)
                        y: dRow * (ccGrid.unitW + ccGrid.gap)
                        width: dW * ccGrid.unitW + Math.max(0, dW - 1) * ccGrid.gap
                        height: dH * ccGrid.unitW + Math.max(0, dH - 1) * ccGrid.gap
                        radius: cc.cornerRadiusFor(dId, dW, dH)
                        color: ccg.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.08)
                        border.width: 1.5
                        border.color: ccg.dark ? Qt.rgba(1, 1, 1, 0.42) : Qt.rgba(0, 0, 0, 0.24)

                        Behavior on x { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
                        Behavior on y { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
                        Behavior on width { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
                        Behavior on height { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
                        Behavior on radius { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
                    }

                    Repeater {
                        id: ccRep
                        model: cc.host.ccCatalog || []

                        Item {
                            id: tileWrap
                            required property var modelData

                            readonly property string tileId: modelData.id || ""
                            readonly property var planItem: cc.planItemFor(tileId)
                            readonly property bool inPlan: planItem !== null && cc.addingId !== tileId
                            readonly property int pCol: planItem ? (planItem.col || 0) : 0
                            readonly property int pRow: planItem ? (planItem.row || 0) : 0
                            readonly property int pW: planItem ? (planItem.w !== undefined ? planItem.w : (modelData.w || 1)) : (modelData.w || 1)
                            readonly property int pH: planItem ? (planItem.h !== undefined ? planItem.h : (modelData.h || 1)) : (modelData.h || 1)
                            readonly property bool resizable: !!(modelData.sizes && modelData.sizes.length > 1)
                            readonly property real gridX: pCol * (ccGrid.unitW + ccGrid.gap)
                            readonly property real gridY: pRow * (ccGrid.unitW + ccGrid.gap)
                            readonly property real gridW: pW * ccGrid.unitW + Math.max(0, pW - 1) * ccGrid.gap
                            readonly property real gridH: pH * ccGrid.unitW + Math.max(0, pH - 1) * ccGrid.gap

                            property real tileInT: inPlan ? 1 : 0
                            property bool dragActive: false
                            property real dragStartX: 0
                            property real dragStartY: 0
                            property real dragOffX: 0
                            property real dragOffY: 0
                            property var dragBaseControls: null
                            property int lastDropCol: -1
                            property int lastDropRow: -1

                            property bool resizeActive: false
                            property real resizeStartW: 0
                            property real resizeStartH: 0
                            property real resizeW: 0
                            property real resizeH: 0
                            property var resizeBaseControls: null
                            property int resizeSnapW: 1
                            property int resizeSnapH: 1

                            // Latch last rect so a removed tile fades out in place instead of snapping to (0,0).
                            property real lastX: 0
                            property real lastY: 0
                            property real lastW: ccGrid.unitW
                            property real lastH: ccGrid.unitW

                            visible: inPlan || tileInT > 0.01
                            z: (dragActive || resizeActive) ? 40 : (inPlan ? 5 : 3)
                            x: dragActive ? (dragStartX + dragOffX) : (inPlan ? gridX : lastX)
                            y: dragActive ? (dragStartY + dragOffY) : (inPlan ? gridY : lastY)
                            width: resizeActive ? resizeW : (inPlan ? gridW : lastW)
                            height: resizeActive ? resizeH : (inPlan ? gridH : lastH)
                            opacity: tileInT
                            scale: (0.94 + 0.06 * tileInT) * (dragActive ? 1.04 : (cc.panel.ccEdit ? 0.985 : 1.0))

                            onInPlanChanged: {
                                if (inPlan) {
                                    tileOut.stop();
                                    if (cc.opening && cc.mounted && cc.addingId !== tileId) {
                                        tileInT = 0;
                                        tileIn.restart();
                                    } else {
                                        tileInT = 1;
                                    }
                                } else {
                                    tileIn.stop();
                                    if (cc.opening && cc.mounted && cc.addingId !== tileId) {
                                        tileOut.restart();
                                    } else {
                                        tileInT = 0;
                                    }
                                }
                            }
                            onGridXChanged: if (inPlan) lastX = gridX
                            onGridYChanged: if (inPlan) lastY = gridY
                            onGridWChanged: if (inPlan) lastW = gridW
                            onGridHChanged: if (inPlan) lastH = gridH
                            Component.onCompleted: {
                                if (inPlan) { lastX = gridX; lastY = gridY; lastW = gridW; lastH = gridH; }
                            }

                            Behavior on scale {
                                enabled: cc.panel.ccEdit
                                NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic }
                            }
                            Behavior on x {
                                enabled: !tileWrap.dragActive && cc.panel.ccEdit && tileWrap.inPlan
                                NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic }
                            }
                            Behavior on y {
                                enabled: !tileWrap.dragActive && cc.panel.ccEdit && tileWrap.inPlan
                                NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic }
                            }
                            Behavior on width {
                                enabled: !tileWrap.resizeActive && cc.panel.ccEdit && tileWrap.inPlan
                                NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic }
                            }
                            Behavior on height {
                                enabled: !tileWrap.resizeActive && cc.panel.ccEdit && tileWrap.inPlan
                                NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic }
                            }

                            SequentialAnimation {
                                id: tileIn
                                PauseAnimation { duration: Theme.reduceMotion ? 0 : Math.min(Theme.fast, tileWrap.pRow * 14) }
                                NumberAnimation { target: tileWrap; property: "tileInT"; from: 0; to: 1; duration: 460; easing.type: Easing.OutExpo }
                            }

                            NumberAnimation {
                                id: tileOut
                                target: tileWrap
                                property: "tileInT"
                                to: 0
                                duration: Theme.fast
                                easing.type: Easing.OutCubic
                            }

                            Connections {
                                target: cc
                                function onOpenSeqChanged() {
                                    if (tileWrap.inPlan) { tileWrap.tileInT = 0; tileIn.restart(); }
                                }
                            }

                            function sizeBounds() {
                                var list = tileWrap.modelData.sizes || [[tileWrap.pW, tileWrap.pH]];
                                var minW = 4, maxW = 1, minH = 2, maxH = 1;
                                for (var i = 0; i < list.length; i++) {
                                    if (list[i][0] < minW) minW = list[i][0];
                                    if (list[i][0] > maxW) maxW = list[i][0];
                                    if (list[i][1] < minH) minH = list[i][1];
                                    if (list[i][1] > maxH) maxH = list[i][1];
                                }
                                return {
                                    minPxW: minW * ccGrid.unitW + Math.max(0, minW - 1) * ccGrid.gap,
                                    maxPxW: maxW * ccGrid.unitW + Math.max(0, maxW - 1) * ccGrid.gap,
                                    minPxH: minH * ccGrid.unitW + Math.max(0, minH - 1) * ccGrid.gap,
                                    maxPxH: maxH * ccGrid.unitW + Math.max(0, maxH - 1) * ccGrid.gap
                                };
                            }

                            function rubberClamp(v, lo, hi) {
                                if (v < lo) return lo + (v - lo) * 0.2;
                                if (v > hi) return hi + (v - hi) * 0.2;
                                return v;
                            }

                            Loader {
                                id: tileLoader
                                readonly property var tileItem: item
                                anchors.fill: parent
                                active: tileWrap.inPlan || tileWrap.tileInT > 0.01
                                sourceComponent: cc.ccComp(tileWrap.tileId)
                                onLoaded: {
                                    if (tileItem && tileItem.hasOwnProperty("pluginTileId"))
                                        tileItem.pluginTileId = tileWrap.tileId;
                                }
                            }

                            MouseArea {
                                id: editDragMa
                                anchors.fill: parent; z: 10
                                visible: cc.panel.ccEdit && tileWrap.inPlan
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                preventStealing: true
                                cursorShape: tileWrap.dragActive ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                                property real pressX: 0
                                property real pressY: 0
                                property bool leftDown: false

                                onPressed: function (mouse) {
                                    if (mouse.button === Qt.RightButton) {
                                        cc.sizeMenuTileId = (cc.sizeMenuTileId === tileWrap.tileId) ? "" : tileWrap.tileId;
                                        leftDown = false;
                                        return;
                                    }
                                    cc.sizeMenuTileId = "";
                                    var pt = mapToItem(ccGrid, mouse.x, mouse.y);
                                    pressX = pt.x; pressY = pt.y;
                                    tileWrap.dragStartX = tileWrap.gridX;
                                    tileWrap.dragStartY = tileWrap.gridY;
                                    tileWrap.dragOffX = 0;
                                    tileWrap.dragOffY = 0;
                                    tileWrap.dragBaseControls = cc.host.ccControls.slice();
                                    tileWrap.lastDropCol = tileWrap.pCol;
                                    tileWrap.lastDropRow = tileWrap.pRow;
                                    leftDown = true;
                                }
                                onPositionChanged: function (mouse) {
                                    if (!leftDown) return;
                                    var pt = mapToItem(ccGrid, mouse.x, mouse.y);
                                    var dx = pt.x - pressX;
                                    var dy = pt.y - pressY;
                                    if (!tileWrap.dragActive) {
                                        if (dx * dx + dy * dy <= 16) return;
                                        tileWrap.dragActive = true;
                                        cc.movingId = tileWrap.tileId;
                                    }
                                    tileWrap.dragOffX = dx;
                                    tileWrap.dragOffY = dy;
                                    var step = ccGrid.unitW + ccGrid.gap;
                                    var tCol = Math.max(0, Math.min(ccGrid.cols - tileWrap.pW, Math.round((tileWrap.dragStartX + dx) / step)));
                                    var tRow = Math.max(0, Math.min(ccGrid.rows - 1, Math.round((tileWrap.dragStartY + dy) / step)));
                                    if (tCol !== tileWrap.lastDropCol || tRow !== tileWrap.lastDropRow || !cc.dropSlot) {
                                        tileWrap.lastDropCol = tCol;
                                        tileWrap.lastDropRow = tRow;
                                        var next = CCLayout.moveTo(tileWrap.dragBaseControls, tileWrap.tileId, tCol, tRow, cc.host.ccHasHardware, cc.host.ccCatalog);
                                        cc.previewControls = next;
                                        cc.dropSlot = { col: tCol, row: tRow, w: tileWrap.pW, h: tileWrap.pH, id: tileWrap.tileId };
                                    }
                                }
                                function finishDrag(commit) {
                                    leftDown = false;
                                    if (!tileWrap.dragActive) return;
                                    var toSave = commit ? cc.previewControls : null;
                                    tileWrap.dragOffX = 0; tileWrap.dragOffY = 0;
                                    tileWrap.dragActive = false;
                                    tileWrap.dragBaseControls = null;
                                    cc.clearEditPreview();
                                    if (toSave) cc.host.ccSetControls(CCLayout.compactEmptyRows(toSave, cc.host.ccHasHardware, cc.host.ccCatalog));
                                }
                                onReleased: finishDrag(true)
                                onCanceled: finishDrag(false)
                            }

                            Loader {
                                anchors.fill: parent
                                z: 20
                                active: cc.panel.ccEdit && tileWrap.inPlan && !tileWrap.dragActive
                                sourceComponent: Component {
                                    CCTileEditChrome {
                                        lightSurface: (tileLoader.tileItem && tileLoader.tileItem.onLightSurface !== undefined)
                                            ? tileLoader.tileItem.onLightSurface : !cc.barPal.dark
                                        resizable: tileWrap.resizable
                                        cornerRadius: cc.cornerRadiusFor(tileWrap.tileId, tileWrap.pW, tileWrap.pH)
                                        gridItem: ccGrid
                                        onRemoveClicked: {
                                            cc.sizeMenuTileId = "";
                                            cc.host.ccRemove(tileWrap.tileId);
                                        }
                                        onResizeClicked: {
                                            cc.sizeMenuTileId = "";
                                            cc.host.ccResize(tileWrap.tileId);
                                        }
                                        onResizeStarted: {
                                            cc.sizeMenuTileId = "";
                                            tileWrap.resizeStartW = tileWrap.gridW;
                                            tileWrap.resizeStartH = tileWrap.gridH;
                                            tileWrap.resizeW = tileWrap.gridW;
                                            tileWrap.resizeH = tileWrap.gridH;
                                            tileWrap.resizeBaseControls = cc.host.ccControls.slice();
                                            tileWrap.resizeSnapW = tileWrap.pW;
                                            tileWrap.resizeSnapH = tileWrap.pH;
                                        }
                                        onResizeMoved: function (dx, dy) {
                                            if (!tileWrap.resizeActive) {
                                                tileWrap.resizeActive = true;
                                                cc.resizingId = tileWrap.tileId;
                                            }
                                            var b = tileWrap.sizeBounds();
                                            tileWrap.resizeW = Math.max(52, tileWrap.rubberClamp(tileWrap.resizeStartW + dx, b.minPxW, b.maxPxW));
                                            tileWrap.resizeH = Math.max(52, tileWrap.rubberClamp(tileWrap.resizeStartH + dy, b.minPxH, b.maxPxH));
                                            var step = ccGrid.unitW + ccGrid.gap;
                                            var biasC = dx > 12 ? 0.18 : (dx < -12 ? -0.18 : 0);
                                            var biasR = dy > 12 ? 0.18 : (dy < -12 ? -0.18 : 0);
                                            var desiredCols = (tileWrap.resizeStartW + dx + ccGrid.gap) / step + biasC;
                                            var desiredRows = (tileWrap.resizeStartH + dy + ccGrid.gap) / step + biasR;
                                            var snapped = CCLayout.nearestSize(tileWrap.tileId, desiredCols, desiredRows, cc.host.ccCatalog);
                                            if (snapped[0] !== tileWrap.resizeSnapW || snapped[1] !== tileWrap.resizeSnapH) {
                                                tileWrap.resizeSnapW = snapped[0];
                                                tileWrap.resizeSnapH = snapped[1];
                                                cc.previewControls = CCLayout.setSize(tileWrap.resizeBaseControls, tileWrap.tileId, snapped[0], snapped[1], cc.host.ccHasHardware, cc.host.ccCatalog);
                                            }
                                            cc.resizingRect = { x: tileWrap.gridX, y: tileWrap.gridY, w: tileWrap.resizeW, h: tileWrap.resizeH };
                                        }
                                        onResizeEnded: function (dragged) {
                                            var toSave = dragged ? cc.previewControls : null;
                                            tileWrap.resizeActive = false;
                                            tileWrap.resizeBaseControls = null;
                                            cc.clearEditPreview();
                                            if (toSave) cc.host.ccSetControls(CCLayout.compactEmptyRows(toSave, cc.host.ccHasHardware, cc.host.ccCatalog));
                                        }
                                        onResizeCanceled: {
                                            tileWrap.resizeActive = false;
                                            tileWrap.resizeBaseControls = null;
                                            cc.clearEditPreview();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Item {
                id: editRow
                visible: !cc.panel.ccEdit
                width: ccCol.innerW
                height: visible ? 28 : 0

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

                CCPill {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    t: cc.barPal
                    gx: ccg
                    text: I18n.tr("Edit Controls")
                    strong: false
                    onClicked: {
                        cc.clearEditPreview();
                        cc.panel.ccEdit = true;
                    }
                }
            }
        }

        // Dismiss scrim + right-click size menu for tiles in edit mode.
        MouseArea {
            visible: cc.sizeMenuTileId !== ""
            anchors.fill: parent
            z: 75
            onClicked: cc.sizeMenuTileId = ""
        }

        Loader {
            id: sizeMenuLoader
            z: 80
            active: cc.panel.ccEdit && cc.sizeMenuTileId !== "" && cc.planItemFor(cc.sizeMenuTileId) !== null
            sourceComponent: Component {
                CCSizeMenu {
                    readonly property var spec: CCLayout.findDef(cc.sizeMenuTileId, cc.host.ccCatalog)
                    readonly property var pItem: cc.planItemFor(cc.sizeMenuTileId)
                    readonly property var anchorRect: cc.tileRectFor(cc.sizeMenuTileId)

                    t: cc.barPal
                    gx: ccg
                    demiFont: cc.demiFont
                    sizes: spec && spec.sizes ? spec.sizes : []
                    currentW: pItem ? pItem.w : 1
                    currentH: pItem ? pItem.h : 1
                    x: Math.max(4, Math.min(cc.width - width - 4, anchorRect.x + anchorRect.w * 0.5 - width * 0.5))
                    y: Math.max(4, Math.min(cc.height - height - 4, anchorRect.y + anchorRect.h + 4 > cc.height - height ? anchorRect.y - height - 4 : anchorRect.y + anchorRect.h + 4))

                    onSizePicked: function (w, h) {
                        var tid = cc.sizeMenuTileId;
                        cc.sizeMenuTileId = "";
                        cc.host.ccSetSize(tid, w, h);
                    }
                    onRemovePicked: {
                        var tid = cc.sizeMenuTileId;
                        cc.sizeMenuTileId = "";
                        cc.host.ccRemove(tid);
                    }
                }
            }
        }

        Item {
            id: ccPageShell
            z: 20; clip: true
            visible: cc.activePage !== "" && cc.pageT > 0.001

            readonly property var pageItem: ccPageLoader.item
            readonly property real settledH: Math.max(180, pageItem ? (pageItem.implicitHeight || pageItem.height) + 12 : 260)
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
        id: cPlugin
        Item {
            id: plugRoot
            property string pluginTileId: ""
            readonly property var tileData: cc.pluginDataFor(pluginTileId)
            readonly property string pid: tileData && tileData.pluginId ? String(tileData.pluginId) : CCLayout.pluginIdOf(pluginTileId)
            readonly property string pKind: tileData && tileData.kind ? String(tileData.kind) : "toggle"
            readonly property string pIcon: tileData && tileData.icon && String(tileData.icon) !== "" ? String(tileData.icon) : "bolt"
            readonly property string pTitle: tileData && tileData.title ? String(tileData.title) : pid
            readonly property string pSub: tileData && tileData.subtitle ? String(tileData.subtitle) : ""
            readonly property bool pActive: !!(tileData && tileData.active)
            readonly property real pValue: (tileData && typeof tileData.value === "number") ? tileData.value : 0
            readonly property var sliderItem: plugSliderLoader.item
            readonly property var toggleItem: plugToggleLoader.item
            readonly property bool onLightSurface: sliderItem
                ? sliderItem.onLightSurface
                : (toggleItem ? toggleItem.onLightSurface : !cc.barPal.dark)

            anchors.fill: parent

            Loader {
                id: plugSliderLoader
                anchors.fill: parent
                active: plugRoot.pKind === "slider"
                sourceComponent: CCSliderTile {
                    t: cc.barPal
                    gx: ccg
                    demiFont: cc.demiFont
                    editing: cc.panel.ccEdit
                    openable: false
                    title: plugRoot.pTitle
                    value: plugRoot.pValue
                    leftKind: plugRoot.pIcon
                    rightKind: plugRoot.pIcon
                    onMoved: function (v) {
                        var h = Plugins.controlTileHost;
                        if (h && typeof h.setValue === "function" && plugRoot.pid !== "") {
                            h.setValue(plugRoot.pid, v);
                            cc.pluginTileTick += 1;
                        }
                    }
                }
            }

            Loader {
                id: plugToggleLoader
                anchors.fill: parent
                active: plugRoot.pKind !== "slider"
                sourceComponent: CCTile {
                    id: plugToggle
                    anchors.fill: parent
                    t: cc.barPal
                    gx: ccg
                    clickable: true
                    on: plugRoot.pActive
                    onClicked: {
                        var h = Plugins.controlTileHost;
                        if (h && typeof h.toggle === "function" && plugRoot.pid !== "") {
                            h.toggle(plugRoot.pid);
                            cc.pluginTileTick += 1;
                        }
                    }
                    CCToggleBody {
                        t: cc.barPal
                        gx: ccg
                        fg: plugToggle.fg
                        fg2: plugToggle.fg2
                        demiFont: cc.demiFont
                        medFont: cc.medFont
                        editing: cc.panel.ccEdit
                        kind: plugRoot.pIcon
                        on: plugToggle.on
                        compactOnTint: "#121216"
                        title: plugRoot.pTitle
                        subtitle: plugRoot.pSub
                    }
                }
            }
        }
    }

    Component {
        id: cWifi
        CCTile {
            id: wifiTile
            anchors.fill: parent; clickable: true; t: cc.barPal; gx: ccg; on: cc.host.wifiOn
            onClicked: cc.host.toggleWifi()
            CCConnectivityBody {
                t: cc.barPal; gx: ccg; fg: wifiTile.fg; fg2: wifiTile.fg2
                demiFont: cc.demiFont; medFont: cc.medFont; editing: cc.panel.ccEdit
                kind: "wifi"; level: cc.host.wifiOn ? (cc.host.wifiLevel || 1) : 3
                flag: !cc.host.wifiOn; on: cc.host.wifiOn
                title: I18n.tr("Wi-Fi")
                subtitle: !cc.host.wifiOn ? I18n.tr("Off") : (cc.host.wifiSsid !== "" ? cc.host.wifiSsid : I18n.tr("Not Connected"))
                onClicked: { cc.host.clearWifiError(); cc.host.scanWifi(); cc.panel.ccPage = "wifi"; }
            }
        }
    }

    Component {
        id: cBt
        CCTile {
            id: btTile
            anchors.fill: parent; clickable: true; t: cc.barPal; gx: ccg; on: cc.host.btOn
            onClicked: cc.host.toggleBt()
            CCConnectivityBody {
                t: cc.barPal; gx: ccg; fg: btTile.fg; fg2: btTile.fg2
                demiFont: cc.demiFont; medFont: cc.medFont; editing: cc.panel.ccEdit
                kind: "bluetooth"; flag: !cc.host.btOn; on: cc.host.btOn
                title: I18n.tr("Bluetooth")
                subtitle: !cc.host.btOn ? I18n.tr("Off") : (cc.host.btConnected > 0 ? (cc.host.btConnectedName || (cc.host.btConnected + I18n.tr(" Connected"))) : I18n.tr("Not Connected"))
                onClicked: { cc.host.clearBtError(); cc.host.scanBt(); cc.host.refreshBt(); cc.panel.ccPage = "bt"; }
            }
        }
    }

    Component {
        id: cAirplane
        CCTile {
            id: airplaneTile
            anchors.fill: parent; clickable: true; t: cc.barPal; gx: ccg; on: cc.host.airplane; fillWhole: true
            onClicked: cc.host.toggleAirplane()
            CCToggleBody {
                t: cc.barPal; gx: ccg; fg: airplaneTile.fg; fg2: airplaneTile.fg2
                demiFont: cc.demiFont; medFont: cc.medFont; editing: cc.panel.ccEdit
                kind: "airplane"; on: cc.host.airplane; wideOnTint: "#FF9F0A"; compactOnTint: "#121216"
                title: I18n.tr("Airplane Mode")
                subtitle: cc.host.airplane ? I18n.tr("On") : I18n.tr("Off")
            }
        }
    }

    Component {
        id: cFocus
        CCTile {
            id: focusTile
            anchors.fill: parent; clickable: true; t: cc.barPal; gx: ccg; on: cc.host.dnd
            onClicked: cc.host.toggleDnd()
            CCToggleBody {
                t: cc.barPal; gx: ccg; fg: focusTile.fg; fg2: focusTile.fg2
                demiFont: cc.demiFont; medFont: cc.medFont; editing: cc.panel.ccEdit
                kind: "moon"; on: cc.host.dnd; wideOnTint: "#5E5CE6"; compactOnTint: "#121216"
                title: I18n.tr("Do Not Disturb")
                subtitle: cc.host.dnd ? I18n.tr("On") : I18n.tr("Off")
            }
        }
    }

    Component {
        id: cNight
        CCTile {
            id: nightTile
            anchors.fill: parent; clickable: true; t: cc.barPal; gx: ccg; on: cc.host.nightOn; fillWhole: true
            onClicked: cc.host.toggleNight()
            CCToggleBody {
                t: cc.barPal; gx: ccg; fg: nightTile.fg; fg2: nightTile.fg2
                demiFont: cc.demiFont; medFont: cc.medFont; editing: cc.panel.ccEdit
                kind: "nightshift"; on: cc.host.nightOn; wideOnTint: "#FF9F0A"; compactOnTint: "#121216"
                title: I18n.tr("Night Shift")
                subtitle: cc.host.nightOn ? I18n.tr("On") : I18n.tr("Off")
            }
        }
    }

    Component {
        id: cAwake
        CCTile {
            id: awakeTile
            anchors.fill: parent; clickable: true; t: cc.barPal; gx: ccg; on: cc.host.keepAwake; fillWhole: true
            onClicked: cc.host.toggleKeepAwake()
            CCToggleBody {
                t: cc.barPal; gx: ccg; fg: awakeTile.fg; fg2: awakeTile.fg2
                demiFont: cc.demiFont; medFont: cc.medFont; editing: cc.panel.ccEdit
                kind: "coffee"; on: cc.host.keepAwake; wideOnTint: "#FF9F0A"; compactOnTint: "#121216"
                title: I18n.tr("Keep Awake")
                subtitle: cc.host.keepAwake ? I18n.tr("On") : I18n.tr("Off")
            }
        }
    }

    Component {
        id: cDark
        CCTile {
            id: darkTile
            anchors.fill: parent; clickable: true; t: cc.barPal; gx: ccg; on: cc.host.darkMode; fillWhole: true
            onClicked: cc.host.setAppearance(cc.host.darkMode ? "light" : "dark")
            CCToggleBody {
                t: cc.barPal; gx: ccg; fg: darkTile.fg; fg2: darkTile.fg2
                demiFont: cc.demiFont; medFont: cc.medFont; editing: cc.panel.ccEdit
                kind: "contrast"; on: cc.host.darkMode; wideOnTint: "#121216"; compactOnTint: "#121216"
                title: I18n.tr("Dark Mode")
                subtitle: cc.host.darkMode ? I18n.tr("On") : I18n.tr("Off")
            }
        }
    }

    Component {
        id: cNowPlaying
        CCNowPlayingTile {
            id: np
            readonly property var pl: cc.host.player
            t: cc.barPal; gx: ccg
            demiFont: cc.demiFont; medFont: cc.medFont
            source: np.pl ? cc.host.mediaArtUrl(np.pl.trackArtUrl) : ""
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
                    fg: cc.barPal.fg
                    enabled: cc.host.mediaCan(pbtn.modelData, np.pl)
                    onClicked: cc.host.mediaAction(pbtn.modelData, np.pl)
                }
            }
        }
    }

    Component {
        id: cDisplay
        CCSliderTile {
            t: cc.barPal; gx: ccg; demiFont: cc.demiFont; editing: cc.panel.ccEdit
            title: I18n.tr("Display")
            value: cc.host.brightness !== undefined ? cc.host.brightness : 0.5
            leftKind: "sun"; rightKind: "sun"
            onOpened: { cc.host.refreshBrightness(); cc.panel.ccPage = "display"; }
            onMoved: function (v) { cc.host.setBrightness(v); }
        }
    }

    Component {
        id: cSound
        CCSliderTile {
            t: cc.barPal; gx: ccg; demiFont: cc.demiFont; editing: cc.panel.ccEdit
            title: I18n.tr("Sound")
            value: cc.host.muted ? 0 : (cc.host.volume !== undefined ? cc.host.volume : 0.5)
            leftKind: "speaker"; rightKind: "speaker"
            accessoryKind: "airplayaudio"
            onOpened: cc.panel.ccPage = "sound"
            onMoved: function (v) { cc.host.setVolume(v); }
        }
    }

    Component {
        id: cRecord
        CCTile {
            id: recordTile
            anchors.fill: parent; clickable: true; t: cc.barPal; gx: ccg; on: cc.host.recording; fillWhole: true
            onClicked: cc.host.toggleRecording()
            CCToggleBody {
                t: cc.barPal; gx: ccg; fg: recordTile.fg; fg2: recordTile.fg2
                demiFont: cc.demiFont; medFont: cc.medFont; editing: cc.panel.ccEdit
                kind: cc.host.recording ? "stoprec" : "record"; on: cc.host.recording
                wideOnTint: "#FF453A"; compactOnTint: "#FF453A"
                title: I18n.tr("Record Screen")
                subtitle: cc.host.recording ? cc.host.recTime() : I18n.tr("Off")
            }
        }
    }

    Component {
        id: cCapture
        CCTile {
            id: capTile
            anchors.fill: parent; clickable: true; t: cc.barPal; gx: ccg
            onClicked: { cc.panel.pop = ""; cc.host.shot(""); }
            CCToggleBody {
                t: cc.barPal; gx: ccg; fg: capTile.fg; demiFont: cc.demiFont; editing: cc.panel.ccEdit
                kind: "monitor"; title: I18n.tr("Capture Screen")
            }
        }
    }

    Component {
        id: cCaptureSel
        CCTile {
            id: capSelTile
            anchors.fill: parent; clickable: true; t: cc.barPal; gx: ccg
            onClicked: { cc.panel.pop = ""; cc.host.shot("sel"); }
            CCToggleBody {
                t: cc.barPal; gx: ccg; fg: capSelTile.fg; demiFont: cc.demiFont; editing: cc.panel.ccEdit
                kind: "photo"; title: I18n.tr("Capture Selection")
            }
        }
    }

    Component {
        id: cGaming
        CCTile {
            id: gamingTile
            anchors.fill: parent; clickable: true; t: cc.barPal; gx: ccg; on: cc.host.gaming; onTint: "#30D158"
            onClicked: cc.host.setGamingMode(!cc.host.gaming)
            CCToggleBody {
                t: cc.barPal; gx: ccg; fg: gamingTile.fg; fg2: gamingTile.fg2
                demiFont: cc.demiFont; medFont: cc.medFont; editing: cc.panel.ccEdit
                kind: "gamepad"; on: cc.host.gaming; wideOnTint: "#30D158"; compactOnTint: "#121216"
                wrapTitle: false
                title: I18n.tr("Game Mode")
                subtitle: (cc.host.gamingAutoActive && !cc.host.gamingMode) ? I18n.tr("On (game detected)") : (cc.host.gaming ? I18n.tr("On") : (cc.host.gamingAuto ? I18n.tr("Auto") : I18n.tr("Off")))
            }
        }
    }
}
