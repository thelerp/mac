pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import UI
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Lerp.Core
import Lerp.Core.I18n

PanelWindow {
    id: ovWin

    required property var host
    required property var panel
    required property var screenInfo

    readonly property bool shown: Boolean(OverviewService.open && panel.toastScreen)
    readonly property bool isMission: OverviewService.mode === "mission"
    readonly property bool lightShelf: (host && host.barTextDark !== undefined) ? host.barTextDark : !host.effDark
    property bool entered: false

    readonly property string wallPath: {
        var map = (host && host.hub && host.hub.wallpaperMap) ? host.hub.wallpaperMap : ({});
        var p = map[screenInfo.name] || map["wallpaper.default"] || WallpaperService.wallpaperPath || "";
        return String(p);
    }
    readonly property string wallUrl: wallPath !== "" ? (wallPath.indexOf("file://") === 0 ? wallPath : ("file://" + wallPath)) : ""
    readonly property real screenAspect: (screenInfo && screenInfo.width > 0 && screenInfo.height > 0)
        ? (screenInfo.width / screenInfo.height) : (16.0 / 9.0)
    readonly property real screenDpr: (screenInfo && screenInfo.devicePixelRatio > 0) ? screenInfo.devicePixelRatio : 1.0
    readonly property int wallDecodeW: Math.min(2560, Math.max(960, Math.round((screenInfo && screenInfo.width > 0 ? screenInfo.width : 1920) * screenDpr)))

    screen: screenInfo
    anchors { left: true; right: true; top: true; bottom: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.namespace: "lerp-overview"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: ovWin.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    visible: ovWin.shown || ovWin.entered || canvas.opacity > 0.01

    Component.onCompleted: {
        if (shown) {
            root.forceActiveFocus();
            Qt.callLater(function() { if (ovWin.shown) ovWin.entered = true; });
        }
    }

    onShownChanged: {
        if (shown) {
            root.forceActiveFocus();
            Qt.callLater(function() { if (ovWin.shown) ovWin.entered = true; });
        } else {
            entered = false;
        }
    }

    Item {
        id: root
        anchors.fill: parent
        focus: true

        Keys.onPressed: function(event) {
            if (!ovWin.shown) return;
            if (event.key === Qt.Key_Escape) {
                OverviewService.close();
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                OverviewService.focusSelected();
                event.accepted = true;
            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) {
                OverviewService.stepSelection(1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab) {
                OverviewService.stepSelection(-1);
                event.accepted = true;
            }
        }

        Item {
            id: canvas
            anchors.fill: parent
            opacity: ovWin.entered ? 1.0 : 0.0
            Behavior on opacity {
                enabled: !Theme.reduceMotion
                NumberAnimation { duration: ovWin.entered ? 160 : 120; easing.type: Easing.OutCubic }
            }

            // Crisp unblurred desktop wallpaper behind Mission Control (matching macOS).
            Rectangle {
                anchors.fill: parent
                color: ovWin.host.effDark ? "#12151C" : "#C8D0DC"
            }

            // Instant low-res wallpaper placeholder (shares the 240px cache with topShelf/spaceThumb)
            // so cold open never flashes flat gray while the native-res PNG finishes decoding.
            Image {
                anchors.fill: parent
                visible: wallImage.status !== Image.Ready
                source: ovWin.wallUrl
                sourceSize.width: 240
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                smooth: true
            }

            Image {
                id: wallImage
                anchors.fill: parent
                source: ovWin.wallUrl
                sourceSize.width: ovWin.wallDecodeW
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                smooth: true
                opacity: status === Image.Ready ? 1.0 : 0.0
                Behavior on opacity {
                    enabled: !Theme.reduceMotion
                    NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic }
                }
            }

            // Click anywhere on empty wallpaper to exit Mission Control.
            MouseArea {
                anchors.fill: parent
                onClicked: OverviewService.close()
            }

            // Translucent frosted top Spaces shelf (macOS Mission Control style).
            Item {
                id: topShelf
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: ovWin.isMission ? 136 : 74
                clip: true

                // Low-res blurred wallpaper slice keeps the frosted shelf cheap on iGPUs.
                Image {
                    x: 0; y: 0
                    width: root.width
                    height: root.height
                    source: ovWin.wallUrl
                    sourceSize.width: 240
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    smooth: true
                    layer.enabled: true
                    layer.textureSize: Qt.size(256, 144)
                    layer.effect: MultiEffect {
                        blurEnabled: true
                        blurMax: 24
                        blur: 1.0
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    color: ovWin.lightShelf ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(0.06, 0.07, 0.10, 0.40)
                }

                // Subtle bottom glass hairline.
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 1
                    color: ovWin.lightShelf ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.14)
                }

                // Swallow background clicks on the shelf itself without accidentally triggering anything else.
                MouseArea {
                    anchors.fill: parent
                    onClicked: OverviewService.close()
                }

                // Centered miniature Desktop thumbnails (Mission Control mode).
                Row {
                    id: spacesRow
                    visible: ovWin.isMission
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: 16
                    spacing: 18

                    Repeater {
                        model: WorkspaceService.wsIds
                        delegate: Item {
                            id: spaceThumb
                            required property int modelData
                            readonly property bool activeWs: Hyprland.focusedWorkspace !== null && Hyprland.focusedWorkspace.id === modelData
                            readonly property var miniWins: (OverviewService.spaceWindows && OverviewService.spaceWindows[modelData])
                                ? OverviewService.spaceWindows[modelData] : []
                            readonly property real thumbH: 84
                            readonly property real thumbW: Math.round(thumbH * ovWin.screenAspect)
                            property bool hovered: false

                            width: thumbW
                            height: thumbH + 24

                            Item {
                                id: thumbFrame
                                width: spaceThumb.thumbW
                                height: spaceThumb.thumbH

                                // Miniature wallpaper + live/scaled windows inside this Space.
                                Rectangle {
                                    id: thumbBody
                                    anchors.fill: parent
                                    radius: 4
                                    clip: true
                                    color: ovWin.host.effDark ? "#151922" : "#B8C4D4"

                                    Image {
                                        anchors.fill: parent
                                        source: ovWin.wallUrl
                                        sourceSize.width: 240
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        cache: true
                                        smooth: true
                                    }

                                    Repeater {
                                        model: spaceThumb.miniWins
                                        delegate: Rectangle {
                                            id: miniWin
                                            required property var modelData
                                            x: Math.round(modelData.rx * thumbBody.width)
                                            y: Math.round(modelData.ry * thumbBody.height)
                                            width: Math.max(10, Math.round(modelData.rw * thumbBody.width))
                                            height: Math.max(8, Math.round(modelData.rh * thumbBody.height))
                                            radius: 2
                                            clip: true
                                            color: ovWin.host.effDark ? Qt.rgba(0.16, 0.18, 0.23, 0.94) : Qt.rgba(0.96, 0.97, 0.99, 0.95)
                                            border.width: 0.5
                                            border.color: Qt.rgba(0, 0, 0, 0.24)

                                            Rectangle {
                                                anchors.top: parent.top
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                height: Math.min(5, Math.max(3, Math.round(parent.height * 0.16)))
                                                color: ovWin.host.effDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.07)
                                            }

                                            Image {
                                                visible: parent.width >= 24 && parent.height >= 20
                                                anchors.centerIn: parent
                                                anchors.verticalCenterOffset: 2
                                                width: Math.min(18, Math.round(Math.min(parent.width, parent.height) * 0.48))
                                                height: width
                                                source: OverviewService.iconFor(miniWin.modelData)
                                                sourceSize.width: 24
                                                sourceSize.height: 24
                                                asynchronous: true
                                                smooth: true
                                            }
                                        }
                                    }

                                    // Active blue ring or subtle hover rim (macOS style).
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 4
                                        color: "transparent"
                                        border.width: spaceThumb.activeWs ? 2.5 : (spaceThumb.hovered ? 1.5 : 1)
                                        border.color: spaceThumb.activeWs
                                            ? Theme.accent
                                            : (spaceThumb.hovered ? Qt.rgba(1, 1, 1, 0.72) : Qt.rgba(0, 0, 0, 0.20))
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: spaceThumb.hovered = true
                                    onExited: spaceThumb.hovered = false
                                    onClicked: function(mouse) {
                                        mouse.accepted = true;
                                        OverviewService.switchWorkspace(spaceThumb.modelData);
                                    }
                                }
                            }

                            Text {
                                anchors.top: thumbFrame.bottom
                                anchors.topMargin: 5
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: WorkspaceService.wsIds.length === 1
                                    ? I18n.tr("Desktop")
                                    : (I18n.tr("Desktop ") + spaceThumb.modelData)
                                color: ovWin.lightShelf ? "#16181D" : "#FFFFFF"
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.weight: spaceThumb.activeWs ? Font.DemiBold : Font.Medium
                            }
                        }
                    }
                }

                // Far-right edge '+' Space peek card (matching macOS top-right '+' card).
                Item {
                    id: addSpacePeek
                    visible: ovWin.isMission
                    property bool hovered: false
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.topMargin: 16
                    width: hovered ? 68 : 48
                    height: 84
                    Behavior on width {
                        enabled: !Theme.reduceMotion
                        NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic }
                    }

                    Rectangle {
                        anchors.fill: parent
                        anchors.rightMargin: -6
                        radius: 4
                        clip: true
                        color: ovWin.host.effDark ? "#181C26" : "#A0B4CE"
                        border.width: 1
                        border.color: addSpacePeek.hovered ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(0, 0, 0, 0.22)

                        Image {
                            anchors.fill: parent
                            source: ovWin.wallUrl
                            sourceSize.width: 240
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            opacity: 0.85
                            smooth: true
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            anchors.horizontalCenterOffset: -2
                            width: 30; height: 30; radius: 15
                            color: addSpacePeek.hovered
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.88)
                                : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.62)
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.45)

                            Text {
                                anchors.centerIn: parent
                                text: "+"
                                color: "#FFFFFF"
                                font.family: Theme.fontFamily
                                font.pixelSize: 20
                                font.weight: Font.Medium
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: addSpacePeek.hovered = true
                        onExited: addSpacePeek.hovered = false
                        onClicked: function(mouse) {
                            mouse.accepted = true;
                            OverviewService.addWorkspace();
                        }
                    }
                }

                // App Exposé header (centered app icon + name).
                Row {
                    visible: !ovWin.isMission
                    anchors.centerIn: parent
                    spacing: 10
                    Image {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 28; height: 28
                        source: OverviewService.iconFor({ appId: OverviewService.exposeAppId, icon: OverviewService.exposeAppIcon })
                        sourceSize: Qt.size(56, 56)
                        smooth: true
                        mipmap: true
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: OverviewService.exposeAppName || I18n.tr("App Expos\u00e9")
                        color: ovWin.host.effDark ? "#FFFFFF" : "#16181D"
                        font.family: Theme.fontFamily
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                    }
                }
            }

            // Main organic macOS Exposé canvas (below shelf, above live Dock).
            Item {
                id: exposeArea
                anchors.top: topShelf.bottom
                anchors.topMargin: 28
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 108
                anchors.left: parent.left
                anchors.leftMargin: 48
                anchors.right: parent.right
                anchors.rightMargin: 48

                readonly property var rects: OverviewService.layoutWindows(OverviewService.windows, width, height)

                scale: ovWin.entered ? 1.0 : 1.04
                Behavior on scale {
                    enabled: !Theme.reduceMotion
                    NumberAnimation { duration: ovWin.entered ? 200 : 130; easing.type: Easing.OutQuint }
                }

                Text {
                    visible: OverviewService.windows.length === 0
                    anchors.centerIn: parent
                    text: ovWin.isMission ? I18n.tr("No Open Windows") : I18n.tr("No Windows for This App")
                    color: Qt.rgba(1, 1, 1, 0.85)
                    style: Text.Outline
                    styleColor: Qt.rgba(0, 0, 0, 0.25)
                    font.family: Theme.fontFamily
                    font.pixelSize: 16
                    font.weight: Font.Medium
                }

                Repeater {
                    model: OverviewService.windows
                    delegate: Item {
                        id: winItem
                        required property var modelData
                        required property int index

                        readonly property var box: (exposeArea.rects && index < exposeArea.rects.length && exposeArea.rects[index])
                            ? exposeArea.rects[index]
                            : ({ x: 0, y: 0, w: 320, h: 200 })
                        readonly property bool highlighted: hovered || (OverviewService.keyboardActive && index === OverviewService.selectedIndex)
                        property bool hovered: false

                        // Match the captured texture's true aspect ratio when armed so windows never stretch.
                        readonly property real texAspect: (capture.armed && capture.implicitWidth > 0 && capture.implicitHeight > 0)
                            ? (capture.implicitWidth / capture.implicitHeight)
                            : (box.w / Math.max(1, box.h))
                        readonly property real fitW: Math.min(box.w, Math.round(box.h * texAspect))
                        readonly property real fitH: Math.min(box.h, Math.round(fitW / Math.max(0.2, texAspect)))

                        x: box.x + Math.round((box.w - fitW) * 0.5)
                        y: box.y + Math.round((box.h - fitH) * 0.5)
                        width: fitW
                        height: fitH
                        z: highlighted ? 10 : 1

                        scale: hovered ? 1.018 : 1.0
                        Behavior on scale {
                            enabled: !Theme.reduceMotion
                            NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic }
                        }

                        // Analytical SDF drop shadow (single quad, zero FBOs or blur passes).
                        ShaderEffect {
                            readonly property real pad: 40.0
                            anchors.fill: parent
                            anchors.margins: -pad
                            property size itemSize: Qt.size(width, height)
                            property size boxSize: Qt.size(winItem.width, winItem.height)
                            property point offset: Qt.point(0.0, 10.0)
                            property real radius: 10.0
                            property real spread: pad
                            property color shadowColor: Qt.rgba(0, 0, 0, 0.42)
                            fragmentShader: Qt.resolvedUrl("../rectshadow.frag.qsb")
                        }

                        Item {
                            id: clippedWindow
                            anchors.fill: parent
                            layer.enabled: capture.armed
                            layer.smooth: true
                            layer.effect: ShaderEffect {
                                property size size: Qt.size(clippedWindow.width, clippedWindow.height)
                                property real radius: 10.0
                                fragmentShader: Qt.resolvedUrl("../roundedclip.frag.qsb")
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: 10
                                color: ovWin.host.effDark ? "#1C1E24" : "#F2F4F8"
                                visible: winItem.modelData.minimized || !capture.armed
                            }

                            SafeCapture {
                                id: capture
                                anchors.fill: parent
                                want: (ovWin.shown && !winItem.modelData.minimized) ? winItem.modelData.win : null
                                wantLive: false
                            }

                            Connections {
                                target: ovWin
                                function onShownChanged() {
                                    if (ovWin.shown && capture.armed)
                                        capture.snap();
                                }
                            }

                            Image {
                                anchors.centerIn: parent
                                width: 56; height: 56
                                visible: winItem.modelData.minimized
                                source: OverviewService.iconFor(winItem.modelData)
                                sourceSize: Qt.size(112, 112)
                                smooth: true
                                mipmap: true
                            }
                        }

                        // Subtle rim; soft translucent accent highlight only on hover or keyboard nav.
                        Rectangle {
                            anchors.fill: parent
                            radius: 10
                            color: "transparent"
                            border.width: winItem.highlighted ? 1.5 : 0.75
                            border.color: winItem.highlighted
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.78)
                                : Qt.rgba(1, 1, 1, 0.20)
                        }

                        // Clean macOS translucent dark title pill shown on hover / keyboard selection.
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 12
                            width: Math.min(parent.width - 20, pillRow.implicitWidth + 18)
                            height: 28
                            radius: 14
                            color: Qt.rgba(0.10, 0.11, 0.14, 0.78)
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.18)
                            opacity: winItem.highlighted ? 1.0 : 0.0
                            Behavior on opacity {
                                enabled: !Theme.reduceMotion
                                NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic }
                            }

                            Row {
                                id: pillRow
                                anchors.centerIn: parent
                                spacing: 6
                                Image {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 16; height: 16
                                    source: OverviewService.iconFor(winItem.modelData)
                                    sourceSize: Qt.size(32, 32)
                                    smooth: true
                                    mipmap: true
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.min(winItem.width - 56, implicitWidth)
                                    text: winItem.modelData.title || winItem.modelData.appName
                                    elide: Text.ElideRight
                                    color: "#FFFFFF"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: {
                                winItem.hovered = true;
                                OverviewService.keyboardActive = false;
                                OverviewService.selectedIndex = winItem.index;
                            }
                            onExited: winItem.hovered = false
                            onClicked: function(mouse) {
                                mouse.accepted = true;
                                OverviewService.focusEntry(winItem.modelData);
                            }
                        }
                    }
                }
            }
        }
    }
}
