pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import UI
import Quickshell
import Quickshell.Wayland
import Lerp.Core

PanelWindow {
    id: swWin

    required property var host
    required property var panel
    required property var screenInfo
    required property var barPal

    readonly property bool shown: Boolean(host.swOpen && panel.toastScreen)
    readonly property real screenW: (screenInfo && screenInfo.width > 0) ? screenInfo.width : 1536
    readonly property real screenH: (screenInfo && screenInfo.height > 0) ? screenInfo.height : 864
    readonly property int desiredW: Math.min(Math.round(screenW), Math.ceil(dockPanel.width + 64))
    readonly property int desiredH: Math.min(Math.round(screenH), Math.ceil(dockPanel.height + 64))
    property int winW: desiredW
    property int winH: desiredH
    onDesiredWChanged: if (!visible) winW = desiredW
    onDesiredHChanged: if (!visible) winH = desiredH

    screen: screenInfo
    anchors {
        top: true
    }
    implicitWidth: swWin.winW
    implicitHeight: swWin.winH
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    Item {
        id: swMask
        x: dockPanel.x
        y: dockPanel.y
        width: swWin.shown ? dockPanel.width : 0
        height: swWin.shown ? dockPanel.height : 0
    }
    mask: Region { item: swWin.shown ? swMask : null }

    WlrLayershell.namespace: "lerp-switcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.margins.top: Math.max(0, Math.round(swWin.screenH * 0.42 - swWin.winH / 2))
    WlrLayershell.keyboardFocus: (host.swOpen && panel.toastScreen) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    visible: (host.swOpen && panel.toastScreen) || dockPanel.opacity > 0

    onShownChanged: {
        if (shown)
            root.forceActiveFocus();
    }

    onVisibleChanged: {
        if (visible && shown)
            root.forceActiveFocus();
        else if (!visible) {
            winW = desiredW;
            winH = desiredH;
        }
    }

    Item {
        id: root
        anchors.fill: parent
        focus: true

        Keys.onPressed: function(event) {
            if (!swWin.shown)
                return;
            if (event.key === Qt.Key_Tab || event.key === Qt.Key_Right) {
                swWin.host.swNext(1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Backtab || event.key === Qt.Key_Left) {
                swWin.host.swNext(-1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Escape) {
                swWin.host.swCancel();
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                swWin.host.swCommit();
                event.accepted = true;
            }
        }

        Keys.onReleased: function(event) {
            if (!swWin.shown)
                return;
            if (event.key === Qt.Key_Alt && !event.isAutoRepeat) {
                swWin.host.swCommit();
                event.accepted = true;
            }
        }

        Item {
            id: dockPanel

            readonly property string style: GlassPolicy.nativeLiquid ? "glass" : (swWin.host.glassBlurActive ? "frosted" : "opaque")
            readonly property int n: swWin.host.swApps ? swWin.host.swApps.length : 0
            readonly property real cellW: Math.min(92, (swWin.screenW - 160) / Math.max(n, 1))
            readonly property real iconSz: Math.round(cellW * 0.70)
            readonly property real cellH: Math.round(cellW * 0.80)
            readonly property real pad: 14
            readonly property real padY: 9
            readonly property var activeApp: (swWin.host.swApps && swWin.host.swIndex >= 0 && swWin.host.swIndex < swWin.host.swApps.length)
                ? swWin.host.swApps[swWin.host.swIndex]
                : null
            readonly property string activeLabel: activeApp
                ? (activeApp.title || activeApp.name || activeApp.appId || activeApp.class || "")
                : ""

            property real panelBlur: swWin.shown ? 0.0 : 0.5

            width: Math.max(120, Math.round(Math.max(1, n) * cellW + pad * 2))
            height: Math.round(cellH + padY * 2 + 22)
            anchors.centerIn: parent

            opacity: swWin.shown ? 1 : 0
            scale: swWin.shown ? 1.0 : 0.92

            Behavior on opacity {
                NumberAnimation {
                    duration: swWin.shown ? 220 : 160
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on scale {
                NumberAnimation {
                    duration: swWin.shown ? 420 : 200
                    easing.type: Easing.OutQuint
                }
            }

            Behavior on panelBlur {
                NumberAnimation {
                    duration: swWin.shown ? 300 : 160
                    easing.type: Easing.OutCubic
                }
            }

            layer.enabled: !GlassPolicy.nativeMaterial && panelBlur > 0.005
            layer.effect: !GlassPolicy.nativeMaterial ? swBlurFx : null

            Component {
                id: swBlurFx
                MultiEffect {
                    blurEnabled: true
                    blurMax: 16
                    blur: dockPanel.panelBlur
                }
            }

            // Swallow clicks inside the panel so they don't hit the dismiss backdrop.
            MouseArea {
                anchors.fill: parent
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: -1
                radius: 27
                visible: dockPanel.style === "opaque"
                color: Qt.rgba(0, 0, 0, 0.28)
            }

            Rectangle {
                anchors.fill: parent
                radius: 26
                visible: dockPanel.style === "opaque"
                color: (swWin.barPal && swWin.barPal.bg) ? swWin.barPal.bg : "#1e1e22"
                border.width: 1
                border.color: (swWin.barPal && swWin.barPal.border) ? swWin.barPal.border : Qt.rgba(1, 1, 1, 0.14)
            }

            LGlass {
                id: glassBg
                anchors.fill: parent
                visible: dockPanel.style !== "opaque"
                dark: swWin.host.effDark
                cornerR: 26
                tint: dockPanel.style === "frosted" ? 0.58 : swWin.host.glassOpacity
            }

            MenuBorder {
                anchors.fill: parent
                visible: dockPanel.style !== "opaque" && !Theme.glassCompositorRim
            }

            Rectangle {
                id: selHighlight
                visible: dockPanel.n > 0 && swWin.host.swIndex >= 0 && swWin.host.swIndex < dockPanel.n
                x: dockPanel.pad + Math.max(0, swWin.host.swIndex) * dockPanel.cellW
                y: dockPanel.padY
                width: dockPanel.cellW
                height: dockPanel.cellH
                radius: 17
                color: Qt.rgba(1, 1, 1, 0.18)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.22)

                Behavior on x {
                    NumberAnimation {
                        duration: Theme.slow
                        easing.type: Easing.OutQuint
                    }
                }
            }

            Repeater {
                model: swWin.host.swApps

                Item {
                    id: appCell
                    required property int index
                    required property var modelData

                    readonly property string rawIcon: modelData ? (modelData.iconPath || modelData.icon || "") : ""

                    x: dockPanel.pad + index * dockPanel.cellW
                    y: dockPanel.padY
                    width: dockPanel.cellW
                    height: dockPanel.cellH

                    Image {
                        anchors.centerIn: parent
                        width: dockPanel.iconSz
                        height: dockPanel.iconSz
                        sourceSize: Qt.size(128, 128)
                        source: appCell.rawIcon.indexOf("/") === 0
                            ? ("file://" + appCell.rawIcon)
                            : (appCell.rawIcon.indexOf("://") !== -1
                                ? appCell.rawIcon
                                : Quickshell.iconPath(appCell.rawIcon, true))
                        smooth: true
                        mipmap: true
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: if (swWin.host.swIndex !== appCell.index) SwitcherService.select(appCell.index)
                        onClicked: {
                            SwitcherService.select(appCell.index);
                            swWin.host.swCommit();
                        }
                    }
                }
            }

            TextMetrics {
                id: labelMetrics
                font.pixelSize: 12
                font.weight: Font.Medium
                text: dockPanel.activeLabel
                elide: Text.ElideRight
                elideWidth: Math.max(40, dockPanel.width - dockPanel.pad * 2)
            }

            MorphText {
                id: appLabel

                readonly property real maxLabelW: Math.max(40, dockPanel.width - dockPanel.pad * 2)
                readonly property real labelW: Math.min(Math.max(1, labelMetrics.advanceWidth), maxLabelW)
                readonly property real desiredCenterX: dockPanel.pad + Math.max(0, swWin.host.swIndex) * dockPanel.cellW + dockPanel.cellW / 2

                y: dockPanel.padY + dockPanel.cellH + 3
                width: labelW
                x: Math.max(dockPanel.pad, Math.min(dockPanel.width - dockPanel.pad - labelW, desiredCenterX - labelW / 2))
                visible: dockPanel.activeLabel.length > 0
                animateWidth: false
                stretch: false
                horizontalAlignment: Text.AlignHCenter
                font: labelMetrics.font
                text: labelMetrics.elidedText
                color: (swWin.barPal && swWin.barPal.fg) ? swWin.barPal.fg : "#ffffff"

                Behavior on x {
                    NumberAnimation {
                        duration: Theme.slow
                        easing.type: Easing.OutQuint
                    }
                }
            }
        }
    }
}
