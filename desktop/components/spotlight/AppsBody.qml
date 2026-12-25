pragma ComponentBehavior: Bound
import QtQuick
import UI
import Lerp.Core

ModeBody {
    id: appsBody

    required property var host
    required property var panel
    required property var barPal
    required property bool openish
    required property bool listView
    required property string category
    required property Item dragRoot
    required property Item cardRoot

    signal categorySelected(string cat)
    signal appHoverChanged(string name, bool hovered)
    signal contextRequested(var entry, real cardX, real cardY)
    signal pinDragStarted(var cell, real x, real y, string src)
    signal pinDragMoved(real x, real y)
    signal pinDragEnded(bool commit)
    signal appActivated(var entry)

    modeId: "apps"
    currentMode: panel.spMode
    reduceMotion: host.reduceMotion

    function sortByName(arr) {
        arr.sort((a, b) => String(a.entry.name || "").toLowerCase().localeCompare(String(b.entry.name || "").toLowerCase()));
        return arr;
    }

    readonly property bool appsActive: openish && panel.spMode === "apps"
    readonly property bool searching: panel.spQuery.trim() !== ""
    readonly property bool showHomeLayout: !listView && category === "" && !searching
    readonly property var suggestions: (host.appSections && host.appSections.length > 0 && host.appSections[0].apps)
        ? host.appSections[0].apps.slice(0, 7) : []
    readonly property var categoryNames: {
        const out = [];
        const secs = host.appSections || [];
        for (let i = 1; i < secs.length; i++) {
            if (secs[i].apps && secs[i].apps.length > 0) out.push(secs[i].name);
        }
        return out;
    }
    readonly property var allAppsAlpha: {
        const seen = {};
        const out = [];
        const secs = host.appSections || [];
        const start = secs.length > 1 ? 1 : 0;
        for (let i = start; i < secs.length; i++) {
            const list = secs[i].apps || [];
            for (let j = 0; j < list.length; j++) {
                const e = list[j];
                if (!e || seen[e.id]) continue;
                seen[e.id] = true;
                out.push({ entry: e, cat: secs[i].name });
            }
        }
        return sortByName(out);
    }
    readonly property var filteredApps: {
        if (searching) {
            const secs = host.appSearchSection(panel.spQuery) || [];
            const hits = (secs.length > 0 && secs[0].apps) ? secs[0].apps : [];
            const out = [];
            const catMap = {};
            const all = allAppsAlpha;
            for (let a = 0; a < all.length; a++) catMap[all[a].entry.id] = all[a].cat;
            for (let i = 0; i < hits.length; i++) {
                const h = hits[i];
                const c = catMap[h.id] || "";
                if (category !== "" && c !== category) continue;
                out.push({ entry: h, cat: c });
            }
            return out;
        }
        if (category !== "") {
            const secs = host.appSections || [];
            for (let k = 1; k < secs.length; k++) {
                if (secs[k].name === category)
                    return sortByName((secs[k].apps || []).map(e => ({ entry: e, cat: secs[k].name })));
            }
            return [];
        }
        return allAppsAlpha;
    }
    readonly property real preferredHeight: listView
        ? Math.max(320, Math.min(520, 48 + (showHomeLayout ? 44 : 0) + filteredApps.length * 44 + 20))
        : 542
    readonly property int cellW: Math.floor((width - 32) / 7)
    readonly property int cellH: 98

    Flickable {
        id: appsCatStrip
        visible: appsBody.category === "" && !appsBody.searching && appsBody.categoryNames.length > 0
        x: 18; y: 0
        width: parent.width - 36
        height: visible ? 44 : 0
        contentWidth: appsCatRow.implicitWidth
        contentHeight: height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.HorizontalFlick

        Row {
            id: appsCatRow
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Repeater {
                model: appsBody.categoryNames
                delegate: FilterPill {
                    required property string modelData
                    label: modelData
                    toggleable: false
                    darkMode: appsBody.host.panelDarkMode
                    reduceMotion: appsBody.host.reduceMotion
                    fgColor: appsBody.barPal.fg
                    fontFamily: appsBody.host.fontForWeight(Font.Normal, appsBody.barPal.fam)
                    onTriggered: {
                        appsFlick.contentY = 0;
                        appsBody.categorySelected(modelData);
                    }
                }
            }
        }
    }

    component SpotAppCell: AppGridCell {
        id: cell
        property bool trackHover: false
        width: appsBody.cellW; height: appsBody.cellH
        darkMode: appsBody.host.panelDarkMode; reduceMotion: appsBody.host.reduceMotion; fgColor: appsBody.barPal.fg
        normalFont: appsBody.host.fontForWeight(Font.Normal, appsBody.barPal.fam)
        boldFont: appsBody.host.fontForWeight(Font.Bold, appsBody.barPal.fam)
        iconSource: appsBody.host.iconSrc(e.icon, 56)
        dragRoot: appsBody.dragRoot; cardRoot: appsBody.cardRoot
        onHoverChanged: function (h) {
            if (!trackHover) return;
            appsBody.appHoverChanged(cell.e.name, h);
        }
        onContextRequested: function (cx, cy) {
            appsBody.contextRequested(cell.e, cx, cy);
        }
        onPinDragStarted: function (x, y, src) { appsBody.pinDragStarted(cell, x, y, src); }
        onPinDragMoved: function (x, y) { appsBody.pinDragMoved(x, y); }
        onPinDragEnded: function (commit) { appsBody.pinDragEnded(commit); }
        onActivated: appsBody.appActivated(cell.e)
    }

    GridView {
        id: appsFlick
        visible: !appsBody.listView
        x: 16
        y: appsCatStrip.visible ? 44 : 10
        width: Math.max(0, parent.width - 32)
        height: Math.max(0, parent.height - y - 6)
        cellWidth: Math.max(1, appsBody.cellW)
        cellHeight: appsBody.cellH
        cacheBuffer: appsBody.cellH * 2
        bottomMargin: 16
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: appsBody.appsActive && !appsBody.listView ? appsBody.filteredApps : []

        header: Column {
            id: appsHeader
            width: appsFlick.width
            readonly property bool showSuggestions: appsBody.showHomeLayout && appsBody.suggestions.length > 0
            height: showSuggestions ? implicitHeight : 0
            spacing: 0

            Grid {
                visible: appsHeader.showSuggestions
                width: parent.width
                columns: 7
                Repeater {
                    model: appsBody.appsActive && !appsBody.listView && appsHeader.showSuggestions ? appsBody.suggestions : []
                    delegate: SpotAppCell {
                        required property var modelData
                        e: modelData
                    }
                }
            }

            Item {
                visible: appsHeader.showSuggestions
                width: parent.width
                height: appsHeader.showSuggestions ? 14 : 0
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width; height: 1
                    color: appsBody.barPal.sep
                }
            }
        }

        delegate: SpotAppCell {
            required property var modelData
            e: modelData.entry
            trackHover: true
        }
    }

    Text {
        visible: !appsBody.listView && appsBody.filteredApps.length === 0
        x: appsFlick.x; y: appsFlick.y
        width: appsFlick.width
        height: 120
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: I18n.tr("No Results")
        color: appsBody.barPal.fg2
        font.family: appsBody.host.fontForWeight(Font.Normal, appsBody.barPal.fam); font.pixelSize: 14
    }

    LiquidScrollBar {
        visible: !appsBody.listView
        flick: appsFlick; compact: true; alwaysVisible: true
        anchors.right: parent.right; anchors.rightMargin: 4
        anchors.top: appsFlick.top; anchors.topMargin: 4
        anchors.bottom: appsFlick.bottom; anchors.bottomMargin: 4
        dark: appsBody.host.panelDarkMode
    }

    ListView {
        id: appsList
        visible: appsBody.listView
        x: 10
        y: appsCatStrip.visible ? 44 : 8
        width: parent.width - 20
        height: Math.max(0, parent.height - y - 8)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: appsBody.appsActive && appsBody.listView ? appsBody.filteredApps : []
        delegate: Item {
            id: alr
            required property var modelData
            required property int index
            readonly property var e: modelData.entry
            readonly property bool sel: alMa.containsMouse
            width: ListView.view.width
            height: 44
            Rectangle {
                anchors.fill: parent
                anchors.topMargin: 2; anchors.bottomMargin: 2
                radius: 12
                color: appsBody.host.accent
                opacity: alr.sel ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: appsBody.host.reduceMotion ? 0 : Theme.fast } }
            }
            TintedIconImage {
                x: 12; anchors.verticalCenter: parent.verticalCenter
                width: 26; height: 26
                source: appsBody.host.iconSrc(alr.e.icon, 26)
                sourceSize: Qt.size(64, 64)
            }
            Text {
                x: 48; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 170
                elide: Text.ElideRight
                text: alr.e.name
                color: alr.sel ? "white" : appsBody.barPal.fg
                font.family: appsBody.host.fontForWeight(Font.Medium, appsBody.barPal.fam); font.pixelSize: 14; font.weight: Font.Medium
            }
            Text {
                anchors.right: parent.right; anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                text: alr.modelData.cat
                color: alr.sel ? Qt.rgba(1, 1, 1, 0.78) : appsBody.barPal.fg3
                font.family: appsBody.host.fontForWeight(Font.Normal, appsBody.barPal.fam); font.pixelSize: 12
            }
            MouseArea {
                id: alMa
                anchors.fill: parent
                hoverEnabled: true
                onEntered: appsBody.appHoverChanged(alr.e.name, true)
                onExited: appsBody.appHoverChanged(alr.e.name, false)
                onClicked: appsBody.appActivated(alr.e)
            }
        }
    }
}
