import QtQuick
import Quickshell
import Quickshell.Wayland
import Lerp.Core

PanelWindow {
    id: ctxWin

    required property var app
    required property PanelWindow surface
    required property ShellScreen screenInfo

    readonly property alias open: dctx.open
    property alias item: dctx.item

    signal actionRequested(string actionKey, var targetItem, var selection)

    function show(targetItem: var, x: real, y: real): void { dctx.show(targetItem, x, y); }

    screen: screenInfo
    anchors { left: true; right: true; top: true; bottom: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    visible: dctx.open || dctx.prog > 0.01
    WlrLayershell.namespace: "lerp-bar"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: dctx.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: Region { item: dctx.open ? ctxScrim : null }

    Item {
        id: ctxRoot
        anchors.fill: parent
        focus: dctx.open
        Keys.onEscapePressed: dctx.item = undefined

        Connections {
            target: dctx
            function onOpenChanged(): void {
                if (dctx.open) ctxRoot.forceActiveFocus();
            }
        }

        MouseArea {
            id: ctxScrim
            anchors.fill: parent
            enabled: dctx.open
            acceptedButtons: Qt.AllButtons
            onPressed: dctx.item = undefined
        }

        DesktopContextMenu {
            id: dctx
            app: ctxWin.app
            dark: ctxWin.app.darkMode
            menuScale: ctxWin.app.dock ? ctxWin.app.dock.labelK : 1
            surfaceWidth: ctxWin.surface.width
            surfaceHeight: ctxWin.surface.height
            screenName: ctxWin.screenInfo.name
            opacity: prog
            Behavior on prog {
                NumberAnimation {
                    duration: Settings.bar.reduceMotion === true ? 0 : (dctx.open ? 90 : 60)
                    easing.type: Easing.OutQuad
                }
            }
            onActionRequested: (actionKey, item, sel) => ctxWin.actionRequested(actionKey, item, sel)
        }
    }
}
