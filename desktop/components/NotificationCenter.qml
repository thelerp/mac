pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import UI
import Lerp.Core

Item {
    id: notifPop
    required property var host
    required property var panel
    required property var barPal
    z: 10

    readonly property real targetH: notifPop.host.notifHist.count === 0
        ? 64
        : (52 + (host.notifClearing ? Math.max(58, nfl.height) : nfl.height) + 48)
    property real fullH: targetH
    Behavior on fullH { enabled: !notifPop.host.notifClearing; NumberAnimation { duration: 560; easing.type: Easing.OutQuint } }
    property int histRev: 0
    property var expandedApps: ({})
    function setExpanded(appKey, on) {
        var next = Object.assign({}, expandedApps);
        if (on) next[appKey] = true;
        else delete next[appKey];
        expandedApps = next;
    }
    Connections {
        target: notifPop.host.notifHist
        function onCountChanged() { notifPop.histRev++; }
        function onDataChanged() { notifPop.histRev++; }
        function onRowsInserted() { notifPop.histRev++; }
        function onRowsRemoved() { notifPop.histRev++; }
    }
    focus: panel.pop === "notif"
    onOpeningChanged: {
        if (opening) forceActiveFocus();
        else expandedApps = ({});
        if (merging || Theme.reduceMotion) {
            openAnim.stop(); closeAnim.stop();
            openT = opening ? 1 : 0;
        } else if (opening) {
            closeAnim.stop();
            openAnim.restart();
        } else {
            openAnim.stop();
            closeAnim.restart();
        }
    }
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) { panel.pop = ""; event.accepted = true; }
    }
    readonly property var groupedItems: {
        void notifPop.histRev;
        var m = notifPop.host.notifHist;
        var groups = [], byKey = ({});
        for (var i = 0; i < m.count; i++) {
            var it = m.get(i);
            var key = (it.app || "").trim() || ("#" + it.nid);
            if (!byKey[key]) {
                byKey[key] = { key: key, items: [] };
                groups.push(byKey[key]);
            }
            byKey[key].items.push({
                nid: it.nid, app: it.app || "", summary: it.summary || "",
                body: it.body || "", icon: it.icon || "",
                urgency: it.urgency || 1, time: it.time || 0
            });
        }
        function row(src, key, stackCount, nids, isHeader) {
            return {
                isHeader: isHeader, key: key, nid: src.nid, app: src.app,
                summary: isHeader ? "" : src.summary, body: isHeader ? "" : src.body,
                icon: isHeader ? "" : src.icon, urgency: isHeader ? 1 : src.urgency,
                time: isHeader ? 0 : src.time, stackCount: stackCount, nids: nids
            };
        }
        var out = [];
        for (var g = 0; g < groups.length; g++) {
            var grp = groups[g], items = grp.items;
            var allNids = items.map(function (x) { return x.nid; });
            if (items.length > 1 && notifPop.expandedApps[grp.key]) {
                out.push(row(items[0], grp.key, items.length, allNids, true));
                for (var j = 0; j < items.length; j++)
                    out.push(row(items[j], grp.key, 1, [items[j].nid], false));
            } else {
                out.push(row(items[0], grp.key, items.length, allNids, false));
            }
        }
        return out;
    }
    readonly property real ps: panel.barPopupScale !== undefined ? panel.barPopupScale : host.barPopupScale
    readonly property int barH: panel.barH !== undefined ? panel.barH : host.barH
    readonly property real fullW: 380
    readonly property real dstX: Math.max(6, panel.width - fullW * ps - 8)
    readonly property real dstY: notifPop.barH + 6
    readonly property real closedX: panel.width + 12

    readonly property bool merging: panel.toastsShown
    readonly property bool opening: panel.pop === "notif"
    property real openT: 0
    Component.onCompleted: {
        if (!opening) return;
        forceActiveFocus();
        if (merging || Theme.reduceMotion) openT = 1;
        else openAnim.restart();
    }
    NumberAnimation { id: openAnim; target: notifPop; property: "openT"; to: 1; duration: 460; easing.type: Easing.OutExpo }
    NumberAnimation { id: closeAnim; target: notifPop; property: "openT"; to: 0; duration: Theme.slow; easing.type: Easing.OutQuint }
    readonly property real t: Math.max(0, Math.min(1, openT))
    property real chromeM: panel.pop === "notif" ? 1 : 0
    Behavior on chromeM { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
    readonly property real chrome: merging ? chromeM : Math.min(1, t * 1.8)

    width: fullW
    height: fullH
    x: closedX + (dstX - closedX) * t
    y: dstY
    opacity: Math.min(1, t * 2.5)
    visible: t > 0.002
    scale: ps
    transformOrigin: Item.TopLeft

    component PillBtn: Item {
        id: pb
        property real cornerR: height / 2
        property string glyphKind: ""
        property real glyphSize: 12
        property string label: ""
        signal clicked()
        width: label !== "" ? pbTxt.implicitWidth + 26 : height
        LGlass {
            anchors.fill: parent
            dark: notifPop.host.effDark
            cornerR: pb.cornerR
            tint: notifPop.host.glassOpacity
        }
        MenuBorder { z: 2; anchors.fill: parent; cornerR: pb.cornerR; dark: notifPop.host.effDark; tint: notifPop.host.menuBorderColor; amount: 0.7 }
        Rectangle { z: 2; anchors.fill: parent; radius: pb.cornerR; color: pbMa.containsMouse ? notifPop.barPal.hover : "transparent" }
        BarGlyph { z: 3; visible: pb.glyphKind !== ""; anchors.centerIn: parent; width: pb.glyphSize; height: pb.glyphSize; kind: pb.glyphKind; color: notifPop.barPal.fg2 }
        Text {
            id: pbTxt
            z: 3
            visible: pb.label !== ""
            anchors.centerIn: parent
            text: pb.label
            color: notifPop.barPal.fg2
            font.family: notifPop.host.fontForWeight(Font.Medium, notifPop.barPal.fam); font.pixelSize: 12; font.weight: Font.Medium
        }
        MouseArea { id: pbMa; anchors.fill: parent; hoverEnabled: true; onClicked: pb.clicked() }
    }

    // Peeking card beneath a collapsed app group; maskInverted cuts out upper cards so
    // zero pixels overlap the front card's native Liquid Glass shape color.
    component StackPeek: Item {
        id: sp
        required property real cardW
        required property real baseH
        required property real inset
        required property real peekH
        required property real cardR
        required property color topColor
        required property color botColor
        required property color borderColor
        property bool clipFirstPeek: false
        x: 0; y: 0
        width: cardW
        height: baseH + peekH
        Item {
            id: spSrc
            anchors.fill: parent
            visible: false
            layer.enabled: true
            Rectangle {
                x: sp.inset
                y: sp.baseH + sp.peekH - 38
                width: Math.max(0, sp.cardW - sp.inset * 2)
                height: 38
                radius: sp.cardR
                gradient: Gradient {
                    GradientStop { position: 0.0; color: sp.topColor }
                    GradientStop { position: 1.0; color: sp.botColor }
                }
                border.width: 1
                border.color: sp.borderColor
            }
        }
        Item {
            id: spCutout
            anchors.fill: parent
            visible: false
            layer.enabled: true
            layer.smooth: true
            Rectangle {
                x: 0; y: 0
                width: sp.cardW
                height: sp.baseH
                radius: 20
                color: "#000000"
            }
            Rectangle {
                visible: sp.clipFirstPeek
                x: 12
                y: sp.baseH - 28
                width: Math.max(0, sp.cardW - 24)
                height: 38
                radius: 18
                color: "#000000"
            }
        }
        MultiEffect {
            anchors.fill: parent
            source: spSrc
            maskEnabled: true
            maskSource: spCutout
            maskInverted: true
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
    }

    MouseArea { anchors.fill: parent }

    Item {
        anchors.fill: parent
        clip: true
        Item {
            id: notifBody
            x: 0; y: 0
            width: notifPop.fullW; height: notifPop.fullH

            Item {
                visible: notifPop.host.notifHist.count > 0
                x: 14; y: 8; width: parent.width - 28; height: 32
                opacity: notifPop.chrome
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.tr("Notification Centre")
                    color: notifPop.barPal.fg
                    font.family: notifPop.host.fontForWeight(Font.DemiBold, notifPop.barPal.fam); font.pixelSize: 17; font.weight: Font.DemiBold
                }
                PillBtn {
                    id: clrTopBtn
                    visible: notifPop.host.notifHist.count > 0
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    height: 24
                    glyphKind: "close"; glyphSize: 11
                    onClicked: notifPop.host.notifClearAnimated()
                }
            }
            Text {
                opacity: notifPop.host.notifHist.count === 0 ? 1 : 0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
                x: 0; y: 18; width: parent.width; height: 28
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: I18n.tr("No recent notifications")
                color: notifPop.barPal.fg
                font.family: notifPop.host.fontForWeight(Font.DemiBold, notifPop.barPal.fam); font.pixelSize: 13; font.weight: Font.DemiBold
            }
            Flickable {
                id: nfl
                opacity: 1
                x: 4; y: 46
                width: parent.width - 8
                height: Math.min(ncol.height, Math.max(240, notifPop.panel.height - notifPop.barH - 160))
                contentHeight: ncol.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Column {
                    id: ncol
                    x: 8
                    width: nfl.width - 16
                    topPadding: 6
                    bottomPadding: 6
                    spacing: 10
                    Repeater {
                        model: notifPop.groupedItems
                        delegate: Dissolve {
                            id: hcd
                            required property var modelData
                            required property int index
                            readonly property bool isHeader: modelData.isHeader
                            readonly property string groupKey: modelData.key
                            readonly property int nid: modelData.nid
                            readonly property string app: modelData.app
                            readonly property string summary: modelData.summary
                            readonly property string body: modelData.body
                            readonly property string icon: modelData.icon
                            readonly property int urgency: modelData.urgency
                            readonly property real time: modelData.time
                            readonly property int stackCount: modelData.stackCount
                            readonly property var nids: modelData.nids
                            readonly property int stackLayers: isHeader ? 0 : Math.min(2, Math.max(0, stackCount - 1))
                            readonly property real stackH: stackLayers === 0 ? 0 : (stackLayers === 1 ? 10 : 19)
                            readonly property real totalCardH: isHeader ? 28 : (hc.height + stackH)
                            width: ncol.width
                            clip: false
                            property real inT: 0
                            property bool snapIn: false
                            Component.onCompleted: inT = 1
                            Behavior on inT { enabled: !hcd.snapIn && !notifPop.host.notifClearing; NumberAnimation { duration: 560; easing.type: Easing.OutQuint } }
                            property real flipX: 0
                            property real flipY: 0
                            property real flipS: 1
                            function flyFromPopup() {
                                var f = notifPop.host.notifMergeFrom[hcd.nid];
                                if (!f || flipAnim.running) return;
                                var cw = notifPop.fullW - 20;
                                if (!(cw > 0)) return;
                                var here = hcd.mapToItem(notifPop.panel, 0, 0);
                                hcd.flipX = f.x + f.w - (here.x + cw);
                                var listTop = nfl.mapToItem(notifPop.panel, 0, 0).y;
                                hcd.flipY = Math.max(f.y, listTop) - here.y;
                                hcd.flipS = Math.max(0.5, Math.min(1.5, f.w / cw));
                                flyDelay.interval = 1 + Math.max(0, hcd.index) * 40;
                                flyDelay.restart();
                            }
                            Timer { id: flyDelay; onTriggered: flipAnim.restart() }
                            ParallelAnimation {
                                id: flipAnim
                                NumberAnimation { target: hcd; property: "flipX"; to: 0; duration: 620; easing.type: Easing.OutQuint }
                                NumberAnimation { target: hcd; property: "flipY"; to: 0; duration: 620; easing.type: Easing.OutQuint }
                                NumberAnimation { target: hcd; property: "flipS"; to: 1; duration: 620; easing.type: Easing.OutQuint }
                            }
                            Connections {
                                target: notifPop.host
                                function onNotifMergeFromChanged() { Qt.callLater(hcd.flyFromPopup); }
                            }
                            height: totalCardH * inT
                            cardH: totalCardH
                            opacity: inT
                            transform: [
                                Scale { origin.x: hcd.width; origin.y: 0; xScale: hcd.flipS; yScale: hcd.flipS },
                                Translate { x: hcd.flipX; y: (hcd.inT - 1) * 18 + hcd.flipY }
                            ]
                            z: (flipAnim.running || flyDelay.running) ? 10 : 0
                            onDone: {
                                if (notifPop.host.notifClearing) return;
                                hcd.inT = 0;
                                delT.restart();
                            }
                            Timer {
                                id: delT; interval: 560
                                onTriggered: {
                                    var ids = hcd.nids || [hcd.nid];
                                    for (var k = 0; k < ids.length; k++) notifPop.host.notifDelete(ids[k]);
                                }
                            }
                            Timer { id: collapseT; onTriggered: collapseAnim.restart() }
                            NumberAnimation { id: collapseAnim; target: hcd; property: "inT"; to: 0; duration: 820; easing.type: Easing.InOutCubic }
                            Connections {
                                target: notifPop.host
                                function onNotifDustAll() {
                                    hcd.dissolve(hcd.index * 55);
                                    collapseT.interval = 120 + hcd.index * 55; collapseT.restart();
                                }
                            }
                            Item {
                                visible: hcd.isHeader
                                width: hcd.width
                                height: 28
                                Text {
                                    x: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(0, parent.width - headerBtns.width - 14)
                                    elide: Text.ElideRight
                                    text: hcd.app
                                    color: notifPop.barPal.fg
                                    font.family: notifPop.host.fontForWeight(Font.DemiBold, notifPop.barPal.fam); font.pixelSize: 13; font.weight: Font.DemiBold
                                }
                                Row {
                                    id: headerBtns
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 6
                                    PillBtn {
                                        height: 24
                                        label: I18n.tr("Show less")
                                        onClicked: notifPop.setExpanded(hcd.groupKey, false)
                                    }
                                    PillBtn {
                                        height: 24
                                        glyphKind: "close"
                                        glyphSize: 11
                                        onClicked: {
                                            var ids = hcd.nids || [];
                                            for (var k = 0; k < ids.length; k++) notifPop.host.notifDelete(ids[k]);
                                            notifPop.setExpanded(hcd.groupKey, false);
                                        }
                                    }
                                }
                            }
                            Item {
                                visible: !hcd.isHeader
                                width: hcd.width
                                height: hc.height + hcd.stackH
                                StackPeek {
                                    id: stackLayer1
                                    visible: hcd.stackLayers >= 1
                                    z: 4
                                    cardW: hcd.width; baseH: hc.height; inset: 12; peekH: 10; cardR: 18
                                    topColor: notifPop.barPal.dark ? Qt.rgba(0.030, 0.035, 0.070, 0.72) : Qt.rgba(0.92, 0.93, 0.98, 0.86)
                                    botColor: notifPop.barPal.dark ? Qt.rgba(0.055, 0.060, 0.098, 0.66) : Qt.rgba(0.95, 0.96, 1.00, 0.86)
                                    borderColor: notifPop.barPal.dark ? Qt.rgba(0.65, 0.72, 0.88, 0.13) : Qt.rgba(0.10, 0.12, 0.18, 0.10)
                                }
                                StackPeek {
                                    id: stackLayer2
                                    visible: hcd.stackLayers >= 2
                                    z: 3
                                    cardW: hcd.width; baseH: hc.height; inset: 24; peekH: 19; cardR: 16
                                    clipFirstPeek: true
                                    topColor: notifPop.barPal.dark ? Qt.rgba(0.020, 0.024, 0.055, 0.58) : Qt.rgba(0.90, 0.91, 0.97, 0.66)
                                    botColor: notifPop.barPal.dark ? Qt.rgba(0.038, 0.042, 0.076, 0.50) : Qt.rgba(0.92, 0.93, 0.99, 0.64)
                                    borderColor: notifPop.barPal.dark ? Qt.rgba(0.65, 0.72, 0.88, 0.08) : Qt.rgba(0.10, 0.12, 0.18, 0.07)
                                }
                                Item {
                                    id: hc
                                    z: 10
                                    readonly property int nid: hcd.nid
                                    readonly property string app: hcd.app
                                    readonly property string summary: hcd.summary
                                    readonly property string body: hcd.body
                                    readonly property string icon: hcd.icon
                                    readonly property int urgency: hcd.urgency
                                    readonly property real time: hcd.time
                                    width: hcd.width
                                    height: hbody.height
                                    LGlass {
                                        anchors.fill: parent
                                        dark: notifPop.host.effDark
                                        cornerR: 20
                                        tint: notifPop.host.glassOpacity
                                    }
                                    MenuBorder { z: 2; anchors.fill: parent; cornerR: 20; dark: notifPop.host.effDark; tint: notifPop.host.menuBorderColor; amount: 0.65 }
                                    HoverHandler { id: hhov }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: {
                                            if (hcd.stackCount > 1) notifPop.setExpanded(hcd.groupKey, true);
                                            else { notifPop.host.notifActivate(hc.nid); notifPop.panel.pop = ""; }
                                        }
                                    }
                                    NotifBody {
                                        id: hbody
                                        z: 3
                                        t: notifPop.barPal
                                        width: parent.width
                                        app: hc.app; summary: hc.summary; body: hc.body; icon: hc.icon
                                        urgency: hc.urgency; stamp: hc.time; nowMs: notifPop.host.currentDate.getTime()
                                        showTime: true
                                        showClose: hhov.hovered
                                        onCloseClicked: hcd.dissolve(1)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Row {
                id: notifFooter
                visible: notifPop.host.notifHist.count > 0
                opacity: notifPop.chrome
                anchors.horizontalCenter: parent.horizontalCenter
                y: nfl.y + nfl.height + 12
                spacing: 10
                PillBtn {
                    id: clrBotBtn
                    height: 28
                    glyphKind: "close"; glyphSize: 12
                    onClicked: notifPop.host.notifClearAnimated()
                }
            }
        }
    }
}
