pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Lerp.Core

PanelWindow {
    id: shotWin

    required property var host
    required property var screenInfo

    readonly property var frozenFrame: ScreenshotService.frameFor(screenInfo.name)
    readonly property var screenWindows: ScreenshotService.windowsFor(screenInfo.name)
    readonly property string serviceMode: ScreenshotService.shotMode
    readonly property bool isColorMode: serviceMode === "color" || serviceMode === "portal_color"
    readonly property bool allowWindowToggle: serviceMode === "region" || serviceMode === "portal"

    readonly property real kx: (frozenFrame && frozenFrame.sourceSize.width > 0 && width > 0)
        ? (frozenFrame.sourceSize.width / width) : 1
    readonly property real ky: (frozenFrame && frozenFrame.sourceSize.height > 0 && height > 0)
        ? (frozenFrame.sourceSize.height / height) : 1

    property bool windowMode: false
    property var hoveredWin: null
    property real ax: 0
    property real ay: 0
    property real px: 0
    property real py: 0
    property real hoverX: -1
    property real hoverY: -1
    property bool dragging: false
    property bool committed: false

    property color previewColor: "#000000"
    property string previewHex: ""
    property bool _sampleInFlight: false

    readonly property real selX: Math.min(ax, px)
    readonly property real selY: Math.min(ay, py)
    readonly property real selW: Math.abs(px - ax)
    readonly property real selH: Math.abs(py - ay)
    readonly property bool hasDragSel: selW > 0 && selH > 0

    readonly property bool hasCutout: (!isColorMode) && (windowMode ? (hoveredWin !== null) : hasDragSel)
    readonly property real cutX: windowMode && hoveredWin ? Math.max(0, hoveredWin.x) : selX
    readonly property real cutY: windowMode && hoveredWin ? Math.max(0, hoveredWin.y) : selY
    readonly property real cutW: windowMode && hoveredWin
        ? Math.max(0, Math.min(width, hoveredWin.x + hoveredWin.w) - cutX) : selW
    readonly property real cutH: windowMode && hoveredWin
        ? Math.max(0, Math.min(height, hoveredWin.y + hoveredWin.h) - cutY) : selH

    function toPixelRect(x, y, w, h) {
        const rx = Math.max(0, Math.round(x * kx));
        const ry = Math.max(0, Math.round(y * ky));
        const rw = Math.max(1, Math.round(w * kx));
        const rh = Math.max(1, Math.round(h * ky));
        return Qt.rect(rx, ry, rw, rh);
    }

    function updateHoveredWindow(mx, my) {
        const list = screenWindows;
        for (let i = 0; i < list.length; i++) {
            const w = list[i];
            if (mx >= w.x && mx <= w.x + w.w && my >= w.y && my <= w.y + w.h) {
                hoveredWin = w;
                return;
            }
        }
        hoveredWin = null;
    }

    function requestColorSample(mx, my) {
        if (!isColorMode || !frozenFrame || !frozenFrame.valid || _sampleInFlight)
            return;
        const sw = frozenFrame.sourceSize.width;
        const sh = frozenFrame.sourceSize.height;
        if (sw <= 0 || sh <= 0)
            return;
        const sx = Math.max(0, Math.min(sw - 1, Math.round(mx * kx)));
        const sy = Math.max(0, Math.min(sh - 1, Math.round(my * ky)));
        _sampleInFlight = true;
        frozenFrame.samplePixel(sx, sy);
    }

    function commitArea(x, y, w, h) {
        if (committed || !(w > 0 && h > 0))
            return;
        committed = true;
        ScreenshotService.commitRegion(screenInfo.name, toPixelRect(x, y, w, h));
    }

    function commitWholeScreen() {
        if (committed || isColorMode)
            return;
        committed = true;
        ScreenshotService.commitRegion(screenInfo.name, Qt.rect(0, 0, 0, 0));
    }

    screen: screenInfo
    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.namespace: "lerp-screenshot"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    Connections {
        target: shotWin.frozenFrame
        function onPixelSampled(x, y, color, ok) {
            shotWin._sampleInFlight = false;
            if (!ok) return;
            shotWin.previewColor = color;
            const r = Math.round(color.r * 255);
            const g = Math.round(color.g * 255);
            const b = Math.round(color.b * 255);
            shotWin.previewHex = "#" + ((1 << 24) + (r << 16) + (g << 8) + b).toString(16).slice(1).toUpperCase();
        }
    }

    Item {
        id: overlayRoot
        anchors.fill: parent
        focus: true

        Component.onCompleted: forceActiveFocus()

        Keys.onPressed: function(event) {
            if (shotWin.committed) {
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_Escape) {
                ScreenshotService.shotClose();
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                shotWin.commitWholeScreen();
                event.accepted = true;
            } else if ((event.key === Qt.Key_Space || event.key === Qt.Key_W) && shotWin.allowWindowToggle && !shotWin.dragging) {
                shotWin.windowMode = !shotWin.windowMode;
                if (shotWin.windowMode && shotWin.hoverX >= 0) {
                    shotWin.updateHoveredWindow(shotWin.hoverX, shotWin.hoverY);
                } else {
                    shotWin.hoveredWin = null;
                }
                event.accepted = true;
            }
        }

        // Single zero-copy DMABUF/SHM frozen frame captured before this overlay mapped.
        ScreencopyView {
            id: frozenView
            anchors.fill: parent
            captureSource: shotWin.frozenFrame
            live: false
        }

        // Full-screen scrim when no cutout is active (hidden in color-picker mode so colors stay exact).
        Rectangle {
            anchors.fill: parent
            visible: !shotWin.isColorMode && !shotWin.hasCutout
            color: Qt.rgba(0, 0, 0, 0.42)
        }

        // Four-rect scrim around the active cutout (no duplicate texture needed).
        Rectangle {
            visible: shotWin.hasCutout
            x: 0
            y: 0
            width: overlayRoot.width
            height: Math.max(0, shotWin.cutY)
            color: Qt.rgba(0, 0, 0, 0.42)
        }
        Rectangle {
            visible: shotWin.hasCutout
            x: 0
            y: shotWin.cutY + shotWin.cutH
            width: overlayRoot.width
            height: Math.max(0, overlayRoot.height - (shotWin.cutY + shotWin.cutH))
            color: Qt.rgba(0, 0, 0, 0.42)
        }
        Rectangle {
            visible: shotWin.hasCutout
            x: 0
            y: shotWin.cutY
            width: Math.max(0, shotWin.cutX)
            height: shotWin.cutH
            color: Qt.rgba(0, 0, 0, 0.42)
        }
        Rectangle {
            visible: shotWin.hasCutout
            x: shotWin.cutX + shotWin.cutW
            y: shotWin.cutY
            width: Math.max(0, overlayRoot.width - (shotWin.cutX + shotWin.cutW))
            height: shotWin.cutH
            color: Qt.rgba(0, 0, 0, 0.42)
        }

        // Crisp border around selection or hovered window.
        Rectangle {
            visible: shotWin.hasCutout
            x: shotWin.cutX
            y: shotWin.cutY
            width: shotWin.cutW
            height: shotWin.cutH
            radius: shotWin.windowMode ? 8 : 0
            color: shotWin.windowMode ? Qt.rgba(0.25, 0.58, 1.0, 0.10) : "transparent"
            border.width: shotWin.windowMode ? 2 : 1.5
            border.color: shotWin.windowMode ? Qt.rgba(0.42, 0.72, 1.0, 0.95) : "#ffffff"
        }

        // Selection dimensions badge (physical pixels).
        Rectangle {
            visible: !shotWin.isColorMode && !shotWin.windowMode && shotWin.hasDragSel
            width: dimLabel.implicitWidth + 16
            height: dimLabel.implicitHeight + 8
            radius: 6
            color: Qt.rgba(0, 0, 0, 0.74)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.2)
            x: Math.min(Math.max(8, shotWin.px + 14), overlayRoot.width - width - 8)
            y: Math.min(Math.max(8, shotWin.py + 14), overlayRoot.height - height - 8)

            Text {
                id: dimLabel
                anchors.centerIn: parent
                text: Math.round(shotWin.selW * shotWin.kx) + " \u00d7 " + Math.round(shotWin.selH * shotWin.ky)
                color: "#ffffff"
                font.pixelSize: 12
                font.weight: Font.Medium
            }
        }

        // Hovered window title badge in Window mode.
        Rectangle {
            visible: shotWin.windowMode && shotWin.hoveredWin !== null
            width: Math.min(360, winLabel.implicitWidth + 20)
            height: winLabel.implicitHeight + 10
            radius: 7
            color: Qt.rgba(0, 0, 0, 0.78)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.22)
            x: Math.min(Math.max(8, shotWin.cutX + (shotWin.cutW - width) / 2), overlayRoot.width - width - 8)
            y: Math.max(8, shotWin.cutY + 14)

            Text {
                id: winLabel
                anchors.centerIn: parent
                width: parent.width - 16
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
                text: shotWin.hoveredWin ? (shotWin.hoveredWin.title || shotWin.hoveredWin.appId || I18n.tr("Window")) : ""
                color: "#ffffff"
                font.pixelSize: 12
                font.weight: Font.Medium
            }
        }

        // Live color swatch badge in Color Picker mode.
        Rectangle {
            visible: shotWin.isColorMode && shotWin.previewHex !== "" && shotWin.hoverX >= 0
            width: colorRow.implicitWidth + 18
            height: colorRow.implicitHeight + 12
            radius: 8
            color: Qt.rgba(0.08, 0.08, 0.10, 0.86)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.22)
            x: Math.min(Math.max(8, shotWin.hoverX + 18), overlayRoot.width - width - 8)
            y: Math.min(Math.max(8, shotWin.hoverY + 18), overlayRoot.height - height - 8)

            Row {
                id: colorRow
                anchors.centerIn: parent
                spacing: 8

                Rectangle {
                    width: 16
                    height: 16
                    radius: 4
                    anchors.verticalCenter: parent.verticalCenter
                    color: shotWin.previewColor
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.45)
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: shotWin.previewHex
                    color: "#ffffff"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }
            }
        }

        // Top floating hint pill.
        Rectangle {
            visible: !shotWin.hasDragSel
            anchors.top: parent.top
            anchors.topMargin: 28
            anchors.horizontalCenter: parent.horizontalCenter
            width: hintLabel.implicitWidth + 28
            height: hintLabel.implicitHeight + 14
            radius: height / 2
            color: Qt.rgba(0, 0, 0, 0.74)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.18)

            Text {
                id: hintLabel
                anchors.centerIn: parent
                text: shotWin.isColorMode
                    ? I18n.tr("Click to pick color   \u2022   Esc: cancel")
                    : shotWin.windowMode
                        ? I18n.tr("Click a window to capture   \u2022   Space: area mode   \u2022   Esc: cancel")
                        : shotWin.allowWindowToggle
                            ? I18n.tr("Drag to select   \u2022   Space: window mode   \u2022   Return: screen   \u2022   Esc: cancel")
                            : I18n.tr("Drag to select an area   \u2022   Esc: cancel")
                color: "#ffffff"
                font.pixelSize: 13
                font.weight: Font.Medium
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: shotWin.windowMode ? Qt.PointingHandCursor : Qt.CrossCursor
            hoverEnabled: true

            onPressed: function(mouse) {
                if (shotWin.committed)
                    return;
                if (mouse.button === Qt.RightButton) {
                    ScreenshotService.shotClose();
                    return;
                }
                if (mouse.button !== Qt.LeftButton)
                    return;

                if (shotWin.isColorMode) {
                    shotWin.committed = true;
                    ScreenshotService.commitColor(shotWin.screenInfo.name, mouse.x * shotWin.kx, mouse.y * shotWin.ky);
                    return;
                }

                if (shotWin.windowMode) {
                    shotWin.updateHoveredWindow(mouse.x, mouse.y);
                    if (shotWin.hoveredWin) {
                        shotWin.committed = true;
                        const w = shotWin.hoveredWin;
                        ScreenshotService.commitWindow(
                            w.toplevel,
                            shotWin.screenInfo.name,
                            shotWin.toPixelRect(shotWin.cutX, shotWin.cutY, shotWin.cutW, shotWin.cutH)
                        );
                    }
                    return;
                }

                shotWin.ax = mouse.x;
                shotWin.ay = mouse.y;
                shotWin.px = mouse.x;
                shotWin.py = mouse.y;
                shotWin.dragging = true;
            }

            onPositionChanged: function(mouse) {
                if (shotWin.committed)
                    return;
                shotWin.hoverX = mouse.x;
                shotWin.hoverY = mouse.y;

                if (shotWin.isColorMode) {
                    shotWin.requestColorSample(mouse.x, mouse.y);
                    return;
                }
                if (shotWin.windowMode) {
                    shotWin.updateHoveredWindow(mouse.x, mouse.y);
                    return;
                }
                if (!shotWin.dragging)
                    return;
                shotWin.px = Math.max(0, Math.min(overlayRoot.width, mouse.x));
                shotWin.py = Math.max(0, Math.min(overlayRoot.height, mouse.y));
            }

            onReleased: function(mouse) {
                if (mouse.button !== Qt.LeftButton || !shotWin.dragging || shotWin.committed)
                    return;
                shotWin.dragging = false;
                shotWin.px = Math.max(0, Math.min(overlayRoot.width, mouse.x));
                shotWin.py = Math.max(0, Math.min(overlayRoot.height, mouse.y));
                if (shotWin.selW >= 4 && shotWin.selH >= 4) {
                    shotWin.commitArea(shotWin.selX, shotWin.selY, shotWin.selW, shotWin.selH);
                } else {
                    shotWin.ax = 0;
                    shotWin.ay = 0;
                    shotWin.px = 0;
                    shotWin.py = 0;
                }
            }
        }
    }
}
