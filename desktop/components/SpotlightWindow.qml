pragma ComponentBehavior: Bound
import QtQuick
import UI
import Quickshell
import Quickshell.Wayland
import "SpotlightMorph.js" as SpotlightMorph
import Lerp.Core
import "spotlight"

PanelWindow {
    id: spotWin
    required property var host
    required property var panel
    readonly property var dock: host && host.hub ? host.hub.dock : null
    required property var screenInfo
    required property var barPal

    readonly property string inputText: spRow.inputText
    function clearInputs() { spRow.clearInput(); modeHeader.clearInput(); spot.resetModeState(); }
    function setText(t) { spRow.setInputText(t); }
    function restartFocus() { spFocusTimer.restart(); }
    function dismissModeOverlay() { return spot.dismissModeOverlay(); }

    screen: screenInfo
    // Mapped only while open on Overlay: Hyprland ignores layer changes on already-mapped surfaces.
    visible: host.spotlightEnabled && openish
    readonly property bool openish: panel.pop === "spot" || spot.vis > 0.001
    property bool ready: false

    // Open-only stagger for initial result rows; calm opens and reduced motion skip it.
    readonly property int spStepMs: 12
    readonly property int spStepCap: 7
    property bool entering: false
    function syncOpenState() {
        // Toggle so reopening within the fade window still restarts the row entrance.
        spotWin.entering = false;
        spotWin.entering = panel.pop === "spot" && !host.reduceMotion && !panel.spCalm;
        if (panel.pop === "spot") {
            if (!host.reduceMotion && !panel.spCalm && !panel.spFull && panel.spQuery === "")
                spot.startSplitMorph(true);
            else
                spot.stopSplitMorph(true);
        } else {
            // Freeze current morph frame while fading out; onVisChanged resets once hidden.
            spot.stopSplitMorph(false);
        }
    }
    Component.onCompleted: {
        ready = true;
        if (panel.pop === "spot") {
            var q = panel.spQueryPending || panel.spQuery || "";
            if (q !== "" && spRow.inputText !== q) spRow.setInputText(q);
            syncOpenState();
            spFocusTimer.restart();
        }
    }
    Connections {
        target: spotWin.panel
        function onPopChanged() { spotWin.syncOpenState(); }
        function onSpFullChanged() {
            if (spotWin.panel.spFull) spot.stopSplitMorph(true);
        }
    }
    Timer { interval: 260; running: spotWin.entering; onTriggered: spotWin.entering = false }

    readonly property real screenW: (screenInfo && screenInfo.width > 0) ? screenInfo.width : 1536
    readonly property real screenH: (screenInfo && screenInfo.height > 0) ? screenInfo.height : 864
    readonly property int barH: panel.barH !== undefined ? panel.barH : host.barH
    readonly property real uiS: panel.barPopupScale !== undefined ? panel.barPopupScale : host.barPopupScale
    readonly property int homeW: Math.min(680, Math.max(380, Math.floor((screenW - 48) / Math.max(0.5, uiS))))
    readonly property int appsGridW: Math.min(792, Math.max(homeW, Math.floor((screenW - 48) / Math.max(0.5, uiS))))
    readonly property real screenAnchorY: Math.max(barH + 16, Math.min(Math.round(screenH * 0.24), Math.round((screenH - 542 * uiS) / 2)))
    readonly property int winTop: Math.max(0, Math.floor(screenAnchorY - 28))
    // Keep surface dimensions constant across Home / Results / Apps so Wayland never resizes mid-transition.
    readonly property int winW: Math.min(Math.round(screenW), Math.ceil(appsGridW * uiS + 64))
    readonly property real winLeft: Math.round((screenW - winW) / 2)

    // Cover both animated and target bounds so compositor input-region damage never clips morphs.
    Item {
        id: spotMask
        readonly property real curH: Math.max(spRow.height,
            fullCard.visible ? fullCard.height : 0,
            resPanel.visible ? resPanel.y + resPanel.height : 0)
        readonly property real sw: Math.max(spot.width, spot.targetW) * spot.uiS
        readonly property real topY: Math.min(spot.y, spot.targetY)
        readonly property real botY: Math.max(spot.y + curH * spot.uiS, spot.targetY + spot.openH * spot.uiS)
        x: Math.round((spotRoot.width - sw) / 2)
        y: Math.floor(topY)
        width: spot.visible ? Math.ceil(sw) : 0
        height: spot.visible ? Math.ceil(Math.max(0, botY - topY)) : 0
    }
    mask: Region {
        Region { item: spotWin.panel.pop === "spot" ? spotMask : null }
    }

    anchors { top: true; bottom: true }
    implicitWidth: spotWin.winW
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.namespace: "lerp-spotlight"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.margins.top: spotWin.winTop
    WlrLayershell.keyboardFocus: panel.pop === "spot" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Click-through fullscreen drag overlay loaded only while dragging a clip or pinning an app.
    DeferredLoader {
        id: dragGhostLoader
        property bool dragRequested: false
        property var pendingClip: null
        property var pendingPin: null
        property real lastClipX: 0
        property real lastClipY: 0
        readonly property var overlayItem: item
        readonly property bool appOverDock: overlayItem ? Boolean(overlayItem.appOverDock) : false

        wantOpen: dragRequested || (overlayItem !== null && Boolean(overlayItem.anyVisible))
        unloadMs: 600

        function startClip(entry) {
            pendingClip = { entry: entry, px: lastClipX, py: lastClipY };
            dragRequested = true;
            if (overlayItem && pendingClip) {
                var p = pendingClip;
                pendingClip = null;
                overlayItem.startClip(p.entry, p.px, p.py);
            }
        }
        function moveClip(px, py) {
            lastClipX = px;
            lastClipY = py;
            if (pendingClip) { pendingClip.px = px; pendingClip.py = py; }
            if (overlayItem) overlayItem.moveClip(px, py);
        }
        function dropClip(outside) {
            pendingClip = null;
            dragRequested = false;
            if (overlayItem) overlayItem.dropClip(outside);
        }

        function startAppPin(entry, x, y, src) {
            pendingPin = { entry: entry, x: x, y: y, src: src };
            dragRequested = true;
            if (overlayItem && pendingPin) {
                var p = pendingPin;
                pendingPin = null;
                overlayItem.startAppPin(p.entry, p.x, p.y, p.src);
            }
        }
        function moveAppPin(x, y) {
            if (pendingPin) { pendingPin.x = x; pendingPin.y = y; }
            if (overlayItem) overlayItem.moveAppPin(x, y);
        }
        function dropAppPin(commit) {
            pendingPin = null;
            dragRequested = false;
            if (overlayItem) overlayItem.dropAppPin(commit);
        }

        PanelWindow {
            id: dragOverlay
            readonly property bool anyVisible: clipGhost.visible || appPinGhost.visible
            readonly property bool appOverDock: appPinGhost.overDock

            function startClip(entry, px, py) { clipGhost.px = px; clipGhost.py = py; clipGhost.start(entry); }
            function moveClip(px, py) { clipGhost.px = px; clipGhost.py = py; }
            function dropClip(outside) { clipGhost.drop(outside); }
            function startAppPin(entry, x, y, src) { appPinGhost.start(entry, x, y, src); }
            function moveAppPin(x, y) { appPinGhost.move(x, y); }
            function dropAppPin(commit) { appPinGhost.drop(commit && appPinGhost.overDock); }

            Component.onCompleted: {
                if (dragGhostLoader.pendingClip) {
                    var c = dragGhostLoader.pendingClip;
                    dragGhostLoader.pendingClip = null;
                    startClip(c.entry, c.px, c.py);
                }
                if (dragGhostLoader.pendingPin) {
                    var p = dragGhostLoader.pendingPin;
                    dragGhostLoader.pendingPin = null;
                    startAppPin(p.entry, p.x, p.y, p.src);
                }
            }

            screen: spotWin.screenInfo
            anchors { left: true; right: true; top: true; bottom: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            visible: anyVisible
            mask: Region {}
            WlrLayershell.namespace: "lerp-dock-drag"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            ClipDragGhost {
                id: clipGhost
                darkMode: spotWin.host.panelDarkMode
                textWhite: spotWin.host.panelTextWhite
                textFont: spotWin.host.fontForWeight(Font.Normal, spotWin.host.fontFamily)
                onLaunched: function (e) {
                    spotWin.panel.pop = "";
                    if (e) spotWin.host.clipOpen(e);
                }
            }

            // Cross-surface drag ghost for pinning apps onto the Dock.
            AppPinGhost {
                id: appPinGhost
                property bool pinActive: false
                textWhite: spotWin.host.panelTextWhite
                boldFont: spotWin.host.fontForWeight(Font.Bold, spotWin.host.fontFamily)
                fallbackIconSrc: spotWin.host.iconSrc("application-x-executable", 56)
                onDragStarted: {
                    pinActive = false;
                    if (spotWin.dock) spotWin.dock.clearPinDrag();
                }
                onDragMoved: function (x, y) {
                    overDock = !!(spotWin.dock && spotWin.dock.canPinAt(spotWin.screenInfo.name, spotWin.screenInfo.x + x, spotWin.screenInfo.y + y));
                    if (!spotWin.dock) return;
                    if (overDock) {
                        if (!pinActive) spotWin.dock.beginPinDrag(spotWin.screenInfo.name, spotWin.screenInfo.x + x, entry);
                        spotWin.dock.updatePinDrag(spotWin.screenInfo.name, spotWin.screenInfo.x + x);
                        pinActive = true;
                    } else if (pinActive) {
                        spotWin.dock.clearPinDrag();
                        pinActive = false;
                    }
                }
                onDragDropped: function (pin, droppedEntry) {
                    if (pin && droppedEntry && spotWin.dock) spotWin.dock.dropPin(spotWin.screenInfo.name);
                    else if (spotWin.dock) spotWin.dock.clearPinDrag();
                    pinActive = false;
                }
            }
        }
    }

    Item {
        id: spotRoot
        anchors.fill: parent

        GlassCtx {
            id: spg
            dark: spotWin.host.panelDarkMode
            veil: spotWin.host.panelDarkMode ? 0.6 : 0
            tint: spotWin.host.glassOpacity
            whiteEdge: false
            // Stay 100% analytical (zero JFA) when compositor supports v2 smooth-union metaball shapes.
            analytical: !spot.showMetaGlass || spRow.analyticalMetaAvailable
        }

        Item {
            id: spot
            z: 10
            readonly property int homeW: spotWin.homeW
            readonly property int appsGridW: spotWin.appsGridW
            readonly property int headerH: 58
            readonly property real cardCornerR: 28
            property bool appsListView: false
            property string appsCat: ""
            property string appsHoverName: ""
            property bool appsMenu: false
            property var appsCtxEntry: null
            property real appsCtxX: 0
            property real appsCtxY: 0
            property string actionsTab: "all"       // all | system
            property string clipFilter: "all"       // all | text | url | image | color

            function resetModeState() {
                appsCat = "";
                appsHoverName = "";
                appsMenu = false;
                appsCtxEntry = null;
                actionsTab = "all";
                clipFilter = "all";
            }
            function dismissModeOverlay() {
                if (appsCtxEntry !== null) { appsCtxEntry = null; return true; }
                if (appsMenu) { appsMenu = false; return true; }
                if (spotWin.panel.spMode === "apps" && appsCat !== "") { appsCat = ""; appsHoverName = ""; return true; }
                if (spotWin.panel.spMode === "clip" && clipFilter !== "all") { clipFilter = "all"; spotWin.panel.spSel = 0; return true; }
                return false;
            }

            readonly property int barH: spotWin.barH
            readonly property real anchorY: spotWin.screenAnchorY - spotWin.winTop
            readonly property real maxPanelH: Math.max(240, (spotWin.screenH - spotWin.screenAnchorY - 24) / Math.max(0.5, spot.uiS))
            readonly property var appsBody: appsBodyLoader.item
            readonly property var actionsBody: actionsBodyLoader.item
            readonly property var clipBody: clipBodyLoader.item
            readonly property var emojiBody: emojiBodyLoader.item
            readonly property real targetPanelH: {
                var raw = spRow.height;
                if (spotWin.panel.spMode === "apps") raw = spot.appsBody ? spot.appsBody.preferredHeight : spRow.height;
                else if (spotWin.panel.spMode === "actions") raw = spot.actionsBody ? spot.actionsBody.preferredHeight : spRow.height;
                else if (spotWin.panel.spMode === "clip") raw = spot.clipBody ? spot.clipBody.preferredHeight : spRow.height;
                else if (spotWin.panel.spMode === "emoji") raw = spot.emojiBody ? spot.emojiBody.preferredHeight : spRow.height;
                return Math.min(maxPanelH, raw);
            }
            readonly property real targetW: (spotWin.panel.spMode === "apps" && !appsListView) ? appsGridW : homeW
            width: targetW
            Behavior on width {
                enabled: spot.vis > 0.99
                NumberAnimation { duration: spotWin.host.reduceMotion ? 0 : Theme.slow; easing.type: Easing.OutCubic }
            }
            height: spotWin.panel.spFull ? fullCard.height : (resPanel.visible ? resPanel.y + resPanel.height : spRow.height)
            readonly property real openH: spotWin.panel.spFull ? targetPanelH : (resPanel.visible ? resPanel.y + resPanel.targetH : spRow.height)
            readonly property real targetY: spot.anchorY
            x: Math.round((spotRoot.width - width) / 2)
            y: targetY
            Behavior on y {
                enabled: spot.vis > 0.99
                NumberAnimation { duration: spotWin.host.reduceMotion ? 0 : Theme.slow; easing.type: Easing.OutCubic }
            }

            readonly property bool spotOpen: spotWin.ready && spotWin.panel.pop === "spot"
            readonly property int visMs: spotWin.host.reduceMotion ? 0 : (spotOpen ? Theme.base : 160)
            readonly property int visEase: spotOpen ? Easing.OutCubic : Easing.InCubic
            // Behaviors avoid State/Transition dipping vis to 0 and briefly unmapping the window on close.
            property real vis: spotOpen ? 1 : 0
            Behavior on vis { NumberAnimation { duration: spot.visMs; easing.type: spot.visEase } }
            onVisChanged: if (vis <= 0.001 && spotWin.panel.pop !== "spot") { stopSplitMorph(true); spotWin.panel.spResetClosed(); }
            opacity: vis
            visible: vis > 0.001
            readonly property real uiS: spotWin.panel.barPopupScale !== undefined ? spotWin.panel.barPopupScale : spotWin.host.barPopupScale
            scale: spotOpen ? uiS : uiS * (spotWin.panel.spCalm ? 0.98 : 0.97)
            Behavior on scale { NumberAnimation { duration: spot.visMs; easing.type: spot.visEase } }
            transformOrigin: Item.Top

            readonly property bool joined: !spotWin.panel.spFull && resPanel.items.length > 0
            onJoinedChanged: {
                if (joined) stopSplitMorph(true);
                else if (spotWin.panel.pop === "spot" && !spotWin.panel.spFull && !spotWin.host.reduceMotion && vis > 0.5) startSplitMorph(false);
            }

            readonly property int navGap: 10
            readonly property int navPitch: spot.headerH + navGap
            readonly property real restPillW: spot.homeW - 4 * navPitch
            property bool splitMorphActive: false
            property real splitT: 1
            property int splitHoldMs: 0
            readonly property var metaState: SpotlightMorph.evaluate(spot.splitT, spot.homeW, spot.headerH, spot.navGap, 4)
            // Keep zero-JFA analytical BackdropShape during the 210ms static hold (splitT == 0);
            // only switch to the metaball JFA shader while pills are actively splitting apart.
            readonly property bool showMetaGlass: spot.splitMorphActive && spot.splitT > 0.001 && spot.splitT < 0.999 && !spot.joined && !spotWin.panel.spFull

            function startSplitMorph(withHold) {
                splitAnim.stop();
                if (spotWin.host.reduceMotion || spotWin.panel.spCalm || spotWin.panel.spFull) {
                    splitMorphActive = false;
                    splitT = 1;
                    return;
                }
                splitHoldMs = withHold ? 210 : 0;
                splitT = 0;
                splitMorphActive = true;
                splitAnim.restart();
            }
            function stopSplitMorph(reset) {
                splitAnim.stop();
                if (reset) {
                    splitMorphActive = false;
                    splitT = 1;
                }
            }

            SequentialAnimation {
                id: splitAnim
                PauseAnimation { duration: spot.splitHoldMs }
                NumberAnimation { target: spot; property: "splitT"; from: 0; to: 1; duration: 460; easing.type: Easing.Linear }
                ScriptAction { script: { spot.splitT = 1; spot.splitMorphActive = false; } }
            }

            Connections {
                target: spotWin.panel
                function onSpFullChanged() {
                    if (!spotWin.panel.spFull && spotWin.panel.pop === "spot" && !spotWin.host.reduceMotion && spot.vis > 0.5 && !spot.joined)
                        spot.startSplitMorph(false);
                }
            }

            Timer {
                id: spFocusTimer
                interval: 60
                running: spotWin.openish
                onTriggered: { if (spotWin.panel.spFull) modeHeader.focusInput(); else spRow.focusInput(); }
            }

            SpotlightSearchRow {
                id: spRow
                z: 2
                x: Math.round((spot.width - spot.homeW) / 2)
                host: spotWin.host
                panel: spotWin.panel
                barPal: spotWin.barPal
                glassCtx: spg
                homeW: spot.homeW
                restPillW: spot.restPillW
                navGap: spot.navGap
                navPitch: spot.navPitch
                joined: spot.joined
                splitMorphActive: spot.splitMorphActive
                splitT: spot.splitT
                metaState: spot.metaState
                showMetaGlass: spot.showMetaGlass
                resultsOpacity: resPanel.opacity
            }

            SpotlightResultsPanel {
                id: resPanel
                x: Math.round((spot.width - spot.homeW) / 2)
                y: 0
                host: spotWin.host
                panel: spotWin.panel
                barPal: spotWin.barPal
                glassCtx: spg
                homeW: spot.homeW
                cornerR: spot.cardCornerR
                maxPanelH: spot.maxPanelH
                searchRowHeight: spRow.height
                entering: spotWin.entering
                stepMs: spotWin.spStepMs
                stepCap: spotWin.spStepCap
            }

            Item {
                id: fullCard
                z: 3
                x: 0; y: 0
                width: spot.width
                height: spotWin.panel.spFull ? spot.targetPanelH : spot.headerH
                Behavior on height {
                    enabled: spot.vis > 0.99
                    NumberAnimation { duration: spotWin.host.reduceMotion ? 0 : Theme.slow; easing.type: Easing.OutCubic }
                }
                readonly property real cornerR: spot.cardCornerR
                opacity: spotWin.panel.spFull ? 1 : 0
                visible: opacity > 0.001
                Behavior on opacity { NumberAnimation { duration: spotWin.host.reduceMotion ? 0 : Theme.fast; easing.type: Easing.OutCubic } }

                GGlass { anchors.fill: parent; gx: spg; cornerR: fullCard.cornerR }
                MenuBorder { visible: !Theme.glassCompositorRim; amount: 0.3; anchors.fill: parent; cornerR: fullCard.cornerR; dark: spotWin.host.panelDarkMode; tint: spotWin.host.menuBorderColor }

                ModeHeader {
                    id: modeHeader
                    x: 0; y: 0
                    width: parent.width
                    height: spot.headerH
                    host: spotWin.host
                    panel: spotWin.panel
                    barPal: spotWin.barPal
                    activeChipLabel: panel.spMode === "apps" ? spot.appsCat
                        : (panel.spMode === "clip" && spot.clipFilter !== "all" && spot.clipBody ? spot.clipBody.filterLabel(spot.clipFilter) : "")
                    appsCat: spot.appsCat
                    appsHoverName: spot.appsHoverName
                    actionsTab: spot.actionsTab
                    clipFilter: spot.clipFilter
                    appsMenuOpen: spot.appsMenu
                    clipFilteredItems: spot.clipBody ? spot.clipBody.filteredItems : []
                    actionsFilteredItems: spot.actionsBody ? spot.actionsBody.filteredItems : []
                    onChipCleared: {
                        if (panel.spMode === "apps") { spot.appsCat = ""; spot.appsHoverName = ""; }
                        else if (panel.spMode === "clip") { spot.clipFilter = "all"; panel.spSel = 0; }
                    }
                    onMenuToggled: {
                        if (panel.spMode === "apps") { spot.appsCtxEntry = null; spot.appsMenu = !spot.appsMenu; }
                        else if (panel.spMode === "clip") panel.clipMenu = !panel.clipMenu;
                    }
                }

                Item {
                    id: modeContentHost
                    x: 0; y: spot.headerH
                    width: parent.width
                    height: Math.max(0, parent.height - spot.headerH)
                    clip: true

                    Connections {
                        target: spotWin.panel
                        function onSpSelChanged() {
                            if (!spotWin.panel.spFull) return;
                            if (spotWin.panel.spHover) { spotWin.panel.spHover = false; return; }
                            if (spotWin.panel.spMode === "actions" && spot.actionsBody) spot.actionsBody.scrollToSelected();
                            else if (spotWin.panel.spMode === "clip" && spot.clipBody) spot.clipBody.scrollToSelected();
                            else if (spotWin.panel.spMode === "emoji" && spot.emojiBody) spot.emojiBody.scrollToSelected();
                        }
                    }

                    component ModeBodyLoader: Loader {
                        property string modeName: ""
                        property bool visited: false
                        anchors.fill: parent
                        active: spotWin.panel.spMode === modeName || visited
                        onLoaded: visited = true
                    }

                    // Mount each full-mode view only on first visit so Super+Space search stays instant.
                    ModeBodyLoader {
                        id: appsBodyLoader
                        modeName: "apps"
                        sourceComponent: Component {
                            AppsBody {
                                host: spotWin.host
                                panel: spotWin.panel
                                barPal: spotWin.barPal
                                openish: spotWin.openish
                                listView: spot.appsListView
                                category: spot.appsCat
                                dragRoot: spotRoot
                                cardRoot: fullCard
                                onCategorySelected: function (cat) {
                                    spot.appsCat = cat;
                                    spot.appsHoverName = "";
                                    modeHeader.focusInput();
                                }
                                onAppHoverChanged: function (name, hovered) {
                                    if (hovered) spot.appsHoverName = name;
                                    else if (spot.appsHoverName === name) spot.appsHoverName = "";
                                }
                                onContextRequested: function (entry, cx, cy) {
                                    spot.appsMenu = false;
                                    spot.appsCtxEntry = entry;
                                    spot.appsCtxX = Math.min(fullCard.width - 172, Math.max(12, cx));
                                    spot.appsCtxY = Math.min(fullCard.height - 96, Math.max(spot.headerH + 4, cy));
                                }
                                onPinDragStarted: function (cell, x, y, src) { dragGhostLoader.startAppPin(cell.e, x + spotWin.winLeft, y + spotWin.winTop, src); }
                                onPinDragMoved: function (x, y) { dragGhostLoader.moveAppPin(x + spotWin.winLeft, y + spotWin.winTop); }
                                onPinDragEnded: function (commit) { dragGhostLoader.dropAppPin(commit); }
                                onAppActivated: function (entry) { panel.pop = ""; host.launchApp(entry); }
                            }
                        }
                    }

                    ModeBodyLoader {
                        id: actionsBodyLoader
                        modeName: "actions"
                        sourceComponent: Component {
                            ActionsBody {
                                host: spotWin.host
                                panel: spotWin.panel
                                barPal: spotWin.barPal
                                actionsTab: spot.actionsTab
                                onTabSelected: function (tabId) {
                                    spot.actionsTab = tabId;
                                    panel.spSel = 0;
                                    modeHeader.focusInput();
                                }
                            }
                        }
                    }

                    ModeBodyLoader {
                        id: clipBodyLoader
                        modeName: "clip"
                        sourceComponent: Component {
                            ClipBody {
                                host: spotWin.host
                                panel: spotWin.panel
                                barPal: spotWin.barPal
                                clipFilter: spot.clipFilter
                                dragRoot: spotRoot
                                cardBounds: spot
                                onFilterSelected: function (filterId) {
                                    spot.clipFilter = filterId;
                                    panel.spSel = 0;
                                    modeHeader.focusInput();
                                }
                                onDragStarted: function (entry) { dragGhostLoader.startClip(entry); }
                                onDragMoved: function (px, py) { dragGhostLoader.moveClip(px + spotWin.winLeft, py + spotWin.winTop); }
                                onDragDropped: function (outside) { dragGhostLoader.dropClip(outside); }
                            }
                        }
                    }

                    ModeBodyLoader {
                        id: emojiBodyLoader
                        modeName: "emoji"
                        sourceComponent: Component {
                            EmojiBody {
                                modeId: "emoji"
                                currentMode: spotWin.panel.spMode
                                reduceMotion: spotWin.host.reduceMotion
                                items: active ? spotWin.panel.spResults : []
                                selectedIndex: spotWin.panel.spSel
                                category: spotWin.panel.emCat
                                columns: spotWin.panel.emCols
                                query: spotWin.panel.spQuery
                                emojiFont: spotWin.host.emojiFont
                                textFont: spotWin.host.fontForWeight(Font.Normal, spotWin.barPal.fam)
                                accentColor: spotWin.host.accent
                                fgColor: spotWin.barPal.fg
                                fg2Color: spotWin.barPal.fg2
                                fg3Color: spotWin.barPal.fg3
                                sepColor: spotWin.barPal.sep
                                darkMode: spotWin.host.panelDarkMode
                                emptyText: spotWin.panel.spQuery.trim() !== "" ? I18n.tr("No Results") : I18n.tr("No recently used emoji")
                                hintLabel: spotWin.host.clipAutoPaste ? I18n.tr("\u21B5 Insert") : I18n.tr("\u21B5 Copy")
                                onCategorySelected: function (cat) {
                                    modeHeader.clearInput();
                                    spotWin.panel.emCat = cat;
                                    spotWin.panel.spSel = 0;
                                    modeHeader.focusInput();
                                }
                                onItemHovered: function (idx) {
                                    if (spotWin.panel.spSel !== idx) {
                                        spotWin.panel.spHover = true;
                                        spotWin.panel.spSel = idx;
                                    }
                                }
                                onItemPicked: function (entry) {
                                    spotWin.panel.pop = "";
                                    spotWin.host.emojiPick(entry);
                                }
                            }
                        }
                    }
                }

                SpotlightPopovers {
                    host: spotWin.host
                    panel: spotWin.panel
                    barPal: spotWin.barPal
                    dock: spotWin.dock
                    appsListView: spot.appsListView
                    appsMenu: spot.appsMenu
                    appsCtxEntry: spot.appsCtxEntry
                    appsCtxX: spot.appsCtxX
                    appsCtxY: spot.appsCtxY
                    clipFilteredItems: spot.clipBody ? spot.clipBody.filteredItems : []
                    onDismissAll: { spot.appsMenu = false; spot.appsCtxEntry = null; panel.clipMenu = false; }
                    onAppsListViewPicked: function (listView) { spot.appsListView = listView; spot.appsMenu = false; }
                    onAppsCtxCleared: spot.appsCtxEntry = null
                }
            }
        }
    }
}
