pragma ComponentBehavior: Bound
import QtQuick
import UI
import Lerp.Core
import ".."

Item {
    id: resPanel

    required property var host
    required property var panel
    required property var barPal
    required property var glassCtx
    required property int homeW
    property real cornerR: 28
    required property real maxPanelH
    required property real searchRowHeight
    required property bool entering
    required property int stepMs
    required property int stepCap

    readonly property int pad: 8
    readonly property int listTop: searchRowHeight + 6
    readonly property var items: panel.spFull ? [] : panel.spResults
    readonly property int liveRows: items.length > 0
        ? Math.min(items.length, /^(file|find)\s+/i.test(panel.spQuery) ? 5 : 99)
        : 0
    property int keepRows: 1
    onLiveRowsChanged: if (liveRows > 0) keepRows = liveRows
    readonly property int selIdx: Math.max(0, Math.min(panel.spSel, items.length - 1))
    onSelIdxChanged: {
        if (panel.spHover) { panel.spHover = false; return; }
        var top = selIdx * 46, vh = resFlick.height;
        if (top < resFlick.contentY) resFlick.contentY = top;
        else if (top + 46 > resFlick.contentY + vh) resFlick.contentY = top + 46 - vh;
    }

    width: homeW
    opacity: (!panel.spFull && items.length > 0) ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: resPanel.host.reduceMotion ? 0 : 160; easing.type: Easing.OutCubic } }

    readonly property real targetH: Math.min(maxPanelH, listTop + (liveRows > 0 ? liveRows : keepRows) * 46 + pad)
    height: targetH
    Behavior on height { enabled: resPanel.visible; NumberAnimation { duration: resPanel.host.reduceMotion ? 0 : Theme.base; easing.type: Easing.OutCubic } }

    GGlass { anchors.fill: parent; gx: resPanel.glassCtx; cornerR: resPanel.cornerR }
    MenuBorder { visible: !Theme.glassCompositorRim; amount: 0.3; anchors.fill: parent; cornerR: resPanel.cornerR; dark: resPanel.host.panelDarkMode; tint: resPanel.host.menuBorderColor }

    Rectangle {
        x: 0; y: resPanel.searchRowHeight - 1
        width: parent.width; height: 1
        color: resPanel.barPal.sep
    }

    Item {
        x: 10; y: resPanel.listTop
        width: parent.width - 20
        height: parent.height - resPanel.listTop - resPanel.pad
        clip: true

        Flickable {
            id: resFlick
            anchors.fill: parent
            contentWidth: width
            contentHeight: resPanel.items.length * 46
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            flickableDirection: Flickable.VerticalFlick
            Behavior on contentY { enabled: !resFlick.moving && !resFlick.dragging; NumberAnimation { duration: resPanel.host.reduceMotion ? 0 : Theme.fast; easing.type: Easing.OutCubic } }

            Rectangle {
                y: resPanel.selIdx * 46 + 2
                width: parent.width; height: 42; radius: 12
                color: (resPanel.items[resPanel.selIdx] && resPanel.items[resPanel.selIdx].confirm === true
                        && resPanel.panel.armed === resPanel.items[resPanel.selIdx].title) ? "#FF453A" : resPanel.host.accent
                Behavior on y { NumberAnimation { duration: resPanel.host.reduceMotion ? 0 : Theme.fast; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: resPanel.host.reduceMotion ? 0 : Theme.fast } }
            }

            Column {
                width: parent.width
                Repeater {
                    model: resPanel.items
                    delegate: Item {
                        id: rr
                        required property var modelData
                        required property int index
                        readonly property string ico: (modelData && modelData.icon) ? String(modelData.icon) : ""
                        readonly property bool twoLine: !!(modelData && modelData.path)
                        readonly property bool sel: index === Math.min(resPanel.panel.spSel, resPanel.items.length - 1)
                        readonly property bool armedNow: modelData.confirm === true && resPanel.panel.armed === modelData.title
                        width: parent.width
                        height: 46
                        property real enterY: 0
                        transform: Translate { y: rr.enterY }
                        Component.onCompleted: {
                            if (resPanel.entering) { rr.opacity = 0; rr.enterY = 4; rowEnter.start(); }
                        }
                        SequentialAnimation {
                            id: rowEnter
                            PauseAnimation { duration: Math.min(rr.index, resPanel.stepCap) * resPanel.stepMs }
                            ParallelAnimation {
                                NumberAnimation { target: rr; property: "opacity"; to: 1; duration: resPanel.host.reduceMotion ? 0 : Theme.fast; easing.type: Easing.OutCubic }
                                NumberAnimation { target: rr; property: "enterY"; to: 0; duration: resPanel.host.reduceMotion ? 0 : Theme.fast; easing.type: Easing.OutCubic }
                            }
                        }
                        Item {
                            x: 12
                            anchors.verticalCenter: parent.verticalCenter
                            width: 30; height: 30
                            TintedIconImage {
                                visible: rr.ico !== ""
                                anchors.fill: parent
                                source: resPanel.host.iconSrc(rr.ico, 30)
                                sourceSize: Qt.size(64, 64)
                                asynchronous: true
                                tintEnabled: !rr.twoLine
                            }
                            BarGlyph {
                                visible: rr.ico === ""
                                anchors.centerIn: parent
                                width: 20; height: 20
                                kind: (rr.modelData && rr.modelData.glyph) ? rr.modelData.glyph : ""
                                color: rr.sel ? "white" : resPanel.barPal.fg
                            }
                        }
                        Text {
                            x: 54
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.verticalCenterOffset: rr.twoLine ? -8 : 0
                            width: rr.twoLine ? parent.width - 54 - 16
                                   : parent.width - 54 - 16 - Math.min(rowSub.implicitWidth, parent.width * 0.4) - 12
                            elide: Text.ElideRight
                            text: rr.armedNow ? I18n.tr("Press Return again to confirm") : ((rr.modelData && rr.modelData.title) ? rr.modelData.title : "")
                            color: rr.sel ? "white" : resPanel.barPal.fg
                            font.family: resPanel.host.fontForWeight(Font.Medium, resPanel.barPal.fam); font.pixelSize: 14; font.weight: Font.Medium
                        }
                        Text {
                            id: rowSub
                            x: rr.twoLine ? 54 : parent.width - 16 - width
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.verticalCenterOffset: rr.twoLine ? 9 : 0
                            width: rr.twoLine ? parent.width - 54 - 16 : Math.min(implicitWidth, parent.width * 0.4)
                            elide: rr.twoLine ? Text.ElideMiddle : Text.ElideRight
                            text: (rr.modelData && rr.modelData.sub) ? rr.modelData.sub : ""
                            color: rr.sel ? Qt.rgba(1, 1, 1, 0.80) : resPanel.barPal.fg3
                            font.family: resPanel.host.fontForWeight(Font.Normal, resPanel.barPal.fam); font.pixelSize: 12
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: { if (resPanel.panel.spSel !== rr.index) { resPanel.panel.spHover = true; resPanel.panel.spSel = rr.index; } }
                            onClicked: resPanel.panel.spActivate(rr.index)
                        }
                    }
                }
            }
        }

        LiquidScrollBar {
            flick: resFlick
            compact: true
            alwaysVisible: true
            anchors.right: parent.right
            anchors.rightMargin: 2
            anchors.top: parent.top
            anchors.topMargin: 4
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            dark: resPanel.host.panelDarkMode
        }
    }
}
