import QtQuick
import Quickshell
import Quickshell.Hyprland
import UI
import LerpCore.I18n
import "SettingsRegistry.js" as Registry
import "SettingsSearchIndex.js" as SearchIndex

Window {
    id: prefsWindow
    property var dock: null
    property var store: null
    title: "System Settings"
    // Imperative size: binding width/height snaps the window back during manual resize.
    width: 860
    height: 640
    minimumWidth: 600
    minimumHeight: 420
    visible: false
    color: "transparent"
    flags: Qt.Window | Qt.FramelessWindowHint

    property bool compositorBlurOn: true
    property bool missionControlActive: false

    readonly property bool hc: Theme.highContrast
    readonly property bool storeBlurOn: (store && typeof store.glassBlurOn === "function") ? store.glassBlurOn() : true
    readonly property bool windowBlurEnabled: !(store && store.glass && store.glass.windowBlur === 0)
    readonly property bool blurOn: storeBlurOn && windowBlurEnabled && compositorBlurOn && !missionControlActive
    readonly property color contentSolid: hc ? (dock.darkMode ? "#000000" : "#ffffff")
                                             : dock.darkMode ? "#1b1b1b" : "#FFFFFF"
    readonly property color sidebarGlass: {
        if (hc) {
            if (!blurOn) return dock.darkMode ? "#000000" : "#ffffff";
            return dock.darkMode ? Qt.rgba(0, 0, 0, 0.92) : Qt.rgba(1, 1, 1, 0.94);
        }
        if (!blurOn) return dock.darkMode ? "#232325" : "#F3F3F5";
        return dock.darkMode ? Qt.rgba(0.17, 0.17, 0.18, 0.55) : "#FBFBFB";
    }
    readonly property color sep: hc ? (dock.darkMode ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(0, 0, 0, 0.55))
                                    : dock.darkMode ? "#2a2a2a" : "#F2F2F2"

    readonly property string routeId: paneCtx ? paneCtx.routeId : ""

    // Maps schema sections and split keys to their owning route for key search.
    readonly property var keyRoutes: [
        { section: "appearance", route: "appearance" },
        { section: "bar", route: "menubar", fields: {
            accent: "appearance",
            appearanceMode: "appearance",
            darkMode: "appearance",
            fontFamily: "appearance",
            highContrast: "a11y-display",
            reduceMotion: "a11y-motion"
        } },
        { section: "input", route: "trackpad", fields: {
            kbLayout: "keyboard",
            kbOptions: "keyboard",
            kbRepeatRate: "keyboard",
            kbRepeatDelay: "keyboard",
            mouseSens: "mouse",
            mouseNatural: "mouse"
        } },
        { section: "power", route: "lockscreen", fields: {
            keepAwake: "battery"
        } },
        { section: "notifications", route: "notifications", fields: {
            notifDnd: "focus"
        } },
        { section: "spotlight", route: "spotlight" },
        { section: "system", route: "general", fields: {
            language: "language",
            nightTemp: "displays",
            nightOn: "displays",
            uiSounds: "sound",
            gamingMode: "battery",
            gamingAuto: "battery",
            gamingClassRegex: "battery",
            screenshotDir: "menubar",
            screenshotSave: "menubar",
            screenshotClipboard: "menubar",
            screenshotNotify: "menubar",
            recordAudio: "menubar",
            recordDir: "menubar",
            recordAllOutputs: "menubar",
            centerNewWindows: "dock"
        } },
        { section: "dock", route: "dock-appearance", fields: {
            accent: "appearance",
            appearanceMode: "appearance",
            darkMode: "appearance",
            fontFamily: "appearance",
            desktopIcons: "dock",
            desktopIconSize: "dock",
            pinnedFolders: "dock",
            hideMode: "dock-behavior",
            hideDelay: "dock-behavior",
            monitor: "dock-behavior",
            showLabels: "dock-behavior",
            showThumbs: "dock-behavior",
            showIndicators: "dock-behavior",
            windowCapture: "dock-behavior",
            bounceOnLaunch: "dock-behavior",
            showTrash: "dock-behavior"
        } },
        { section: "glass", route: "appearance" },
        { section: "tokens", route: "appearance" },
        { section: "plugins", route: "plugins" },
        { section: "titlebars", route: "dock" }
    ]

    function keySearch(query) {
        var q = String(query || "").trim().toLowerCase();
        if (q.length < 2 || !paneCtx.settings) return [];
        var maps = {
            appearance: paneCtx.settings.defaultsAppearance(),
            bar: paneCtx.settings.defaultsBar(),
            input: paneCtx.settings.defaultsInput(),
            power: paneCtx.settings.defaultsPower(),
            notifications: paneCtx.settings.defaultsNotifications(),
            spotlight: paneCtx.settings.defaultsSpotlight(),
            system: paneCtx.settings.defaultsSystem(),
            dock: paneCtx.settings.defaultsDock(),
            glass: paneCtx.settings.defaultGlass(),
            widgets: paneCtx.settings.defaultsWidgets(),
            tokens: paneCtx.settings.defaultTokens(),
            plugins: paneCtx.settings.defaultsPlugins(),
            titlebars: paneCtx.settings.defaultsTitlebars()
        };
        var out = [];
        for (var g = 0; g < keyRoutes.length; g++) {
            var group = keyRoutes[g], map = maps[group.section] || ({});
            for (var key in map) {
                var human = String(key).replace(/([A-Z])/g, " $1").replace(/^\s+/, "").toLowerCase();
                if (String(key).toLowerCase().indexOf(q) < 0 && human.indexOf(q) < 0) continue;
                var targetId = group.fields && group.fields[key] ? group.fields[key] : group.route;
                var owner = Registry.find(targetId);
                var page = owner ? I18n.tr(owner.title) : "";
                out.push({ id: "field:" + group.section + "." + key,
                           title: human,
                           subtitle: page + " " + I18n.tr("setting"),
                           route: targetId,
                           focus: "",
                           keywords: group.section + " " + key + " " + human + " " + page });
            }
        }
        return out;
    }

    readonly property var navItems: {
        var out = [];
        var q = navRouter.searchQuery.trim();
        if (q !== "") {
            var rows = SearchIndex.search(q);
            for (var r = 0; r < rows.length; r++) out.push(searchRowItem(rows[r]));
            var keys = keySearch(q);
            for (var k = 0; k < keys.length; k++) out.push(searchRowItem(keys[k]));
            var found = Registry.search(q);
            for (var i = 0; i < found.length; i++) out.push(navItem(found[i], true));
            return out;
        }
        var secs = Registry.sections();
        for (var s = 0; s < secs.length; s++) {
            var inSection = Registry.navigation(secs[s].id);
            for (var j = 0; j < inSection.length; j++) out.push(navItem(inSection[j], false));
        }
        return out;
    }

    function navItem(r, searched) {
        var parent = r.parent !== "" ? Registry.find(r.parent) : null;
        return {
            id: r.id,
            title: r.title,
            section: searched ? "search" : (r.section || ""),
            glyph: r.glyph || "",
            wg: r.wg || "",
            c1: r.c1 || Theme.glyph.c1,
            c2: r.c2 || Theme.glyph.c2,
            parentTitle: searched && parent ? parent.title : "",
            focus: ""
        };
    }

    function searchRowItem(row) {
        var page = Registry.find(row.route);
        return {
            id: row.route,
            title: row.title,
            section: "search",
            glyph: page ? (page.glyph || "") : "",
            wg: page ? (page.wg || "") : "",
            c1: page ? (page.c1 || Theme.glyph.c1) : Theme.glyph.c1,
            c2: page ? (page.c2 || Theme.glyph.c2) : Theme.glyph.c2,
            parentTitle: page ? I18n.tr("Setting") + " · " + I18n.tr(page.title) : "",
            focus: row.focus || ""
        };
    }

    function isSelected(id) {
        var r = navRouter.route;
        while (r) {
            if (r.id === id) return true;
            if (!r.parent) break;
            r = Registry.find(r.parent);
        }
        return false;
    }

    function openRoute(id, focus) {
        var target = Registry.landing(id);
        if (target === "") return;
        var props = focus !== undefined && focus !== null && focus !== "" ? { focus: focus } : undefined;
        var route = Registry.find(target);
        // Deep-linking straight into a hidden detail route seeds its parent beneath it so Back works.
        if (navRouter.stack.length === 0) {
            if (route && route.hidden === true) {
                navRouter.reset(route.parent !== "" ? route.parent : navRouter.homeId);
                navRouter.push(target, props);
            } else {
                navRouter.reset(target, props);
            }
        } else {
            navRouter.push(target, props);
        }
        navRouter.closeSearch();
    }

    function selfClient() {
        var tls = Hyprland.toplevels ? Hyprland.toplevels.values : [];
        for (var i = 0; i < tls.length; i++) {
            var c = tls[i] && tls[i].lastIpcObject;
            if (!c) continue;
            if (c.class === "org.lerp.Settings" || c.title === prefsWindow.title)
                return c;
        }
        return null;
    }

    function syncFloatingState() {
        var cl = selfClient();
        if (cl)
            isFloating = cl.floating === true;
        return cl;
    }

    function startWindowSync(reposition) {
        syncTries = 0;
        if (reposition)
            positionedFloating = false;
        if (Hyprland.refreshToplevels) Hyprland.refreshToplevels();
        syncFloatingState();
        windowSyncTimer.restart();
    }

    onVisibleChanged: if (visible) {
        showNormal(); applyScaledSize(); startWindowSync(true);
    } else {
        if (saveSizeTimer.running) {
            saveSizeTimer.stop();
            if (userWidth > 0 && userHeight > 0) userSizeChanged(userWidth, userHeight);
        }
        navRouter.closeSearch();
    }
    onScreenChanged: {
        applyScaledSize();
        if (visible) startWindowSync(false);
    }

    property int syncTries: 0
    property bool isFloating: false
    property bool positionedFloating: false
    property int userWidth: 0
    property int userHeight: 0
    property bool applyingSize: false
    signal userSizeChanged(int w, int h)

    function screenDim(prop, fallback) {
        if (prefsWindow.screen && prefsWindow.screen[prop] > 0) return prefsWindow.screen[prop];
        var sc = Quickshell.screens;
        return (sc && sc.length > 0) ? sc[0][prop] : fallback;
    }
    readonly property real screenHeight: screenDim("height", 1080)
    readonly property real screenWidth: screenDim("width", 1920)
    readonly property real screenComfort: 1.0
    readonly property real uiScale: (dock ? (dock.uiScaleFor ? dock.uiScaleFor(prefsWindow.screen) : dock.uiS) : 1) * screenComfort
    readonly property int preferredWidth: Math.min(Math.round(screenWidth * 0.86), Math.round(860 * uiScale))
    readonly property int preferredHeight: Math.min(Math.round(screenHeight * 0.78), Math.round(640 * uiScale))
    readonly property int targetWidth: userWidth > 0
        ? Math.min(Math.round(screenWidth * 0.96), Math.max(minimumWidth, userWidth))
        : preferredWidth
    readonly property int targetHeight: userHeight > 0
        ? Math.min(Math.round(screenHeight * 0.94), Math.max(minimumHeight, userHeight))
        : preferredHeight

    function recordUserSize(nw, nh) {
        var w = Math.max(minimumWidth, Math.round(nw));
        var h = Math.max(minimumHeight, Math.round(nh));
        if (w === userWidth && h === userHeight) return;
        userWidth = w;
        userHeight = h;
        saveSizeTimer.restart();
    }
    function maybeRecordSize() {
        if (visible && isFloating && visibility === Window.Windowed && !applyingSize && !windowSyncTimer.running && width >= minimumWidth && height >= minimumHeight)
            recordUserSize(width, height);
    }
    function toggleMaximize() {
        if (prefsWindow.visibility === Window.Maximized || prefsWindow.visibility === Window.FullScreen)
            prefsWindow.showNormal();
        else
            prefsWindow.showMaximized();
    }
    Timer {
        id: saveSizeTimer
        interval: 250
        onTriggered: if (prefsWindow.userWidth > 0 && prefsWindow.userHeight > 0)
            prefsWindow.userSizeChanged(prefsWindow.userWidth, prefsWindow.userHeight)
    }
    onWidthChanged: maybeRecordSize()
    onHeightChanged: maybeRecordSize()

    // Edge grips resize once on release; left/top drags also shift to anchor the opposite edge.
    property var rs: null
    function rsBegin(edges, p) { windowSyncTimer.stop(); rs = { e: edges, x: p.x, y: p.y, w: width, h: height }; }
    function _titleSelector(t) {
        var raw = String(t || "");
        if (/[\x00-\x1f\x7f]/.test(raw)) return "";
        var rx = raw.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
        var esc = rx.replace(/\\/g, "\\\\").replace(/"/g, '\\"');
        return 'window = "title:^(' + esc + ')$"';
    }

    function rsEnd(p) {
        if (!rs) return;
        var e = rs.e, dx = p.x - rs.x, dy = p.y - rs.y;
        rs = null;
        if (!isFloating) return;
        var minW = Math.round(600 * uiScale), minH = Math.round(420 * uiScale);
        var nw = width, nh = height;
        if (e & Qt.RightEdge)  nw = width + dx;
        if (e & Qt.LeftEdge)   nw = width - dx;
        if (e & Qt.BottomEdge) nh = height + dy;
        if (e & Qt.TopEdge)    nh = height - dy;
        nw = Math.max(minW, Math.round(nw)); nh = Math.max(minH, Math.round(nh));
        if (nw === width && nh === height) return;
        recordUserSize(nw, nh);
        var sel = _titleSelector(title);
        if (!sel) return;
        Hyprland.dispatch('hl.dsp.window.resize({ x = ' + nw + ', y = ' + nh + ', "exact", ' + sel + ' })');
        if (e & (Qt.LeftEdge | Qt.TopEdge)) {
            var mx = (e & Qt.LeftEdge) ? width - nw : 0;
            var my = (e & Qt.TopEdge) ? height - nh : 0;
            Hyprland.dispatch('hl.dsp.window.move({ x = ' + mx + ', y = ' + my + ', relative = true, ' + sel + ' })');
        }
    }

    function applyScaledSize() {
        applyingSize = true;
        minimumWidth = Math.round(600 * uiScale); minimumHeight = Math.round(420 * uiScale);
        if (!visible || isFloating) {
            width = targetWidth; height = targetHeight;
        }
        applyingSize = false;
    }
    Component.onCompleted: applyScaledSize()
    Connections {
        target: prefsWindow.dock
        function onUiSChanged() {
            prefsWindow.applyScaledSize();
            if (prefsWindow.visible) prefsWindow.startWindowSync(false);
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            var n = event.name;
            if (n === "missioncontrol") {
                var d = String(event.data || "").trim();
                prefsWindow.missionControlActive = (d !== "" && d !== "0");
                return;
            }
            if (!prefsWindow.visible) return;
            if (n === "changefloatingmode" || n === "openwindow" || n === "movewindow" || n === "movewindowv2") {
                if (Hyprland.refreshToplevels) Hyprland.refreshToplevels();
                prefsWindow.syncFloatingState();
            }
        }
    }
    Connections {
        target: Hyprland.toplevels
        function onValuesChanged() { prefsWindow.syncFloatingState(); }
    }
    Instantiator {
        active: prefsWindow.visible
        model: Hyprland.toplevels
        delegate: Connections {
            required property var modelData
            target: modelData
            function onLastIpcObjectChanged() { prefsWindow.syncFloatingState(); }
        }
    }
    Timer {
        id: windowSyncTimer
        interval: 40
        repeat: true
        running: prefsWindow.visible && prefsWindow.syncTries < 6
        onTriggered: {
            // Compositor maps the window slightly after visible=true; retry briefly until applied.
            if (Hyprland.refreshToplevels) Hyprland.refreshToplevels();
            var cl = prefsWindow.syncFloatingState();
            var sel = prefsWindow._titleSelector(prefsWindow.title);
            if (!sel) { stop(); return; }
            Hyprland.dispatch('hl.dsp.window.set_prop({ prop = "rounding", value = "' + Math.round(frame.radius * prefsWindow.uiScale) + '", ' + sel + ' })');
            if (prefsWindow.syncTries >= 1 && cl && !prefsWindow.positionedFloating) {
                prefsWindow.positionedFloating = true;
                if (cl.floating === true && !(cl.fullscreen | 0)) {
                    Hyprland.dispatch('hl.dsp.window.resize({ x = ' + prefsWindow.targetWidth + ', y = ' + prefsWindow.targetHeight + ', "exact", ' + sel + ' })');
                    Hyprland.dispatch('hl.dsp.window.center({ ' + sel + ' })');
                }
            }
            if (++prefsWindow.syncTries >= 6 || prefsWindow.positionedFloating) stop();
        }
    }

    SettingsContext {
        id: paneCtx
        sourceBar: prefsWindow.dock.bar
        sourceDock: prefsWindow.dock
        store: prefsWindow.store
        router: navRouter
    }

    Connections {
        target: navRouter
        function onSearchQueryChanged() {
            if (searchField.text !== navRouter.searchQuery) searchField.text = navRouter.searchQuery;
        }
    }

    Shortcut { sequences: ["Escape", "Ctrl+W"]; onActivated: prefsWindow.visible = false }

    Rectangle {
        id: frame
        width: parent.width / prefsWindow.uiScale; height: parent.height / prefsWindow.uiScale
        scale: prefsWindow.uiScale; transformOrigin: Item.TopLeft
        radius: 26
        color: "transparent"

        // Covers the 1 px seam between the outer frame and inner surfaces.
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: "transparent"
            border.width: 1
            border.color: prefsWindow.contentSolid
        }

        Rectangle {
            x: sidebar.x + sidebar.width; y: 1
            width: parent.width - x - 1; height: parent.height - 2
            radius: 25
            color: prefsWindow.contentSolid
            Rectangle { anchors.left: parent.left; width: 26; height: parent.height; color: parent.color }
        }

        Rectangle {
            x: sidebar.x + sidebar.width + 12
            y: parent.height - height - 12
            width: parent.width - x - 12
            height: 42
            radius: 8
            z: 900
            visible: prefsWindow.store && prefsWindow.store.writeError !== ""
            color: prefsWindow.dock.darkMode ? "#692b2b" : "#ffdddd"
            Label {
                anchors.fill: parent
                anchors.margins: 10
                verticalAlignment: Text.AlignVCenter
                text: prefsWindow.store && prefsWindow.store.writeError === "rejected"
                      ? I18n.tr("Could not save this setting.")
                      : I18n.tr("Could not save settings. Check that the desktop shell is running.")
                color: prefsWindow.dock.darkMode ? "#ffffff" : "#4d1010"
                font.pixelSize: 12
                elide: Text.ElideRight
            }
        }

        WindowResizeHandles {
            anchors.fill: parent
            z: 1000
            visible: prefsWindow.isFloating && prefsWindow.visibility === Window.Windowed
            onResizeStarted: (edges, p) => prefsWindow.rsBegin(edges, p)
            onResizeFinished: p => prefsWindow.rsEnd(p)
        }

        Rectangle {
            id: sidebar
            z: 4
            x: 1; y: 1
            width: 231
            height: parent.height - 2
            radius: 25
            color: "transparent"
            // Single unlayered fill avoids doubled seam alpha and fractional-scale text softening.
            Rectangle {
                anchors.fill: parent
                z: -1
                color: prefsWindow.sidebarGlass
                radius: sidebar.radius
                topRightRadius: 0
                bottomRightRadius: 0
            }
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: prefsWindow.sep }

            Item {
                width: parent.width; height: 44
                DragHandler {
                    target: null
                    onActiveChanged: if (active) prefsWindow.startSystemMove()
                }
                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onDoubleTapped: prefsWindow.toggleMaximize()
                }
            }

            WindowButtons {
                x: 18; y: 18
                spacing: 9
                window: prefsWindow
                active: prefsWindow.active
            }

            SearchField {
                id: searchField
                x: 10; y: 54
                width: parent.width - 21
                placeholder: I18n.tr("Search")
                text: navRouter.searchQuery
                onTextChanged: if (text !== navRouter.searchQuery) navRouter.setSearchQuery(text)
            }

            NavRow {
                id: acct
                x: 10; y: 94; width: parent.width - 21
                height: 46
                visible: navRouter.searchQuery === ""
                textX: 52
                selected: prefsWindow.isSelected("users")
                active: prefsWindow.active
                label: dock.userName
                subtitle: I18n.tr("Local Account")
                Accessible.name: dock.userName || I18n.tr("Local Account")
                Accessible.description: I18n.tr("Local Account")
                onClicked: prefsWindow.openRoute("users")
                Avatar {
                    size: 34
                    source: "file://" + Quickshell.env("HOME") + "/.face?" + (paneCtx ? paneCtx.faceVersion : 0)
                    fallback: dock.userName ? dock.userName.charAt(0) : ""
                }
            }

            // Plain clip (no MultiEffect layer mask) keeps sidebar text crisp at fractional scale.
            // 3px gutter around navCol leaves room for NavRow's 2px outer FocusRing without clipping.
            ScrollArea {
                id: navScroll
                x: 7; y: (acct.visible ? 150 : 94) - 3
                width: parent.width - 15
                height: parent.height - y - 5
                showScrollBar: false
                Column {
                    id: navCol
                    x: 3
                    width: parent.width - 6
                    topPadding: 3
                    bottomPadding: 3
                    spacing: 1

                    Repeater {
                        model: prefsWindow.navItems
                        delegate: Item {
                            id: navItemRow
                            required property var modelData
                            required property int index
                            readonly property bool gap: index > 0 &&
                                prefsWindow.navItems[index - 1].section !== modelData.section
                            width: navCol.width
                            height: navRow.height + (gap ? 13 : 0)

                            NavRow {
                                id: navRow
                                y: navItemRow.gap ? 13 : 0
                                width: parent.width
                                selected: prefsWindow.isSelected(modelData.id)
                                active: prefsWindow.active
                                label: I18n.tr(modelData.title)
                                subtitle: I18n.tr(modelData.parentTitle)
                                onClicked: prefsWindow.openRoute(modelData.id, modelData.focus)
                                Glyph {
                                    width: 22
                                    height: 22
                                    kind: modelData.glyph || ""
                                    wg: modelData.wg || ""
                                    c1: modelData.c1
                                    c2: modelData.c2
                                }
                            }
                        }
                    }

                    StatusRow {
                        visible: prefsWindow.navItems.length === 0
                        width: parent.width
                        title: I18n.tr("No Results")
                    }
                }
            }
        }

        Item {
            id: toolbar
            z: 6
            x: sidebar.x + sidebar.width + 1
            y: 1
            width: parent.width - x - 1
            height: 51
            readonly property var route: navRouter.route
            readonly property bool hub: route ? Registry.isHub(route.id) : false

            Item {
                anchors.fill: parent
                DragHandler {
                    target: null
                    onActiveChanged: if (active) prefsWindow.startSystemMove()
                }
                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onDoubleTapped: prefsWindow.toggleMaximize()
                }
            }
            NavCapsule {
                id: navCapsule
                x: 9; y: 7
                canBack: navRouter.canBack
                canForward: navRouter.canForward
                onBack: navRouter.back()
                onForward: navRouter.forward()
            }
            Label {
                title: true
                x: 93
                anchors.verticalCenter: navCapsule.verticalCenter
                width: parent.width - x - 16
                leftPadding: 0
                wrapMode: Text.NoWrap
                visible: !toolbar.hub && navRouter.searchQuery === ""
                text: toolbar.route ? I18n.tr(toolbar.route.title) : ""
                elide: Text.ElideRight
                font.family: Theme.fontForWeight(Font.Bold)
                font.weight: Font.Bold
            }
        }

        // Full height beneath the floating toolbar (z: 6) so pages scroll under its topInset blur.
        Item {
            id: pageHost
            z: 5
            x: sidebar.x + sidebar.width + 1
            y: 1
            width: parent.width - sidebar.x - sidebar.width - 2
            height: parent.height - 2
            clip: true

            SettingsRouter {
                id: navRouter
                anchors.fill: parent
                ctx: paneCtx
                active: prefsWindow.visible
            }
        }
    }
}
