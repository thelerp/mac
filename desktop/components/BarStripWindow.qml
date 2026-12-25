import QtQuick
import Quickshell
import Quickshell.Wayland
import Lerp.Core

PanelWindow {
    id: stripWin
    required property var host
    required property var screenInfo
    required property var pluginHost
    required property var bpal
    required property var panel

    screen: screenInfo
    readonly property int barH: host.barHFor(screenInfo)
    anchors { left: true; right: true; top: true }
    implicitHeight: stripWin.barH
    color: "transparent"
    visible: host.barEnabled

    exclusionMode: ExclusionMode.Normal
    exclusiveZone: host.barEnabled ? stripWin.barH : 0

    WlrLayershell.namespace: "lerp-bar-strip"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region { item: stripMask }

    IdleInhibitor { window: stripWin; enabled: DesktopToolsService.keepAwake }

    Item {
        id: stripRoot
        anchors.fill: parent

        property bool introSettled: Quickshell.env("GREETD_SEAMLESS_HANDOVER") !== "1" || stripWin.host.reduceMotion
        opacity: introSettled ? 1.0 : 0.0
        transform: Translate {
            y: stripRoot.introSettled ? 0 : -stripWin.barH
            Behavior on y { NumberAnimation { duration: 360; easing.type: Easing.OutQuint } }
        }
        Behavior on opacity { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
        Timer {
            interval: 16
            running: !stripRoot.introSettled
            onTriggered: stripRoot.introSettled = true
        }

        BarStrip {
            host: stripWin.host
            panel: stripWin.panel
            barPal: stripWin.bpal
            pluginHost: stripWin.pluginHost
            screenInfo: stripWin.screenInfo
            screenBar: stripWin.panel.screenBar
        }

        Item {
            x: 0; y: 0
            width: stripWin.width
            height: stripWin.barH
            HoverHandler {
                onHoveredChanged: if (stripWin.panel) stripWin.panel.barStripHovered = hovered
            }
        }
    }

    Item {
        id: stripMask
        width: stripWin.width
        height: stripWin.barH
    }
}
