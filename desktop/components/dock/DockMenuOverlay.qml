import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: menuWin

    required property var dockWindow
    required property Item dockUi
    required property DockPointerState pointerState
    required property var host

    readonly property real menuY: menu.y
    readonly property real menuTailX: menu.menuTailX
    function updateMenuTail(): void { menu.updateMenuTail(); }

    screen: dockWindow.screenInfo
    anchors { left: true; right: true; top: true; bottom: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    visible: pointerState.menuOpen || menu.opacity > 0
    WlrLayershell.namespace: "lerp-bar"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: pointerState.menuOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: Region { item: menuWin.pointerState.menuOpen ? menuScrim : null }

    FocusScope {
        id: menuKeys
        anchors.fill: parent
        focus: menuWin.pointerState.menuOpen
        Component.onCompleted: if (menuWin.pointerState.menuOpen) forceActiveFocus()
        Keys.onEscapePressed: menuWin.pointerState.menuItem = null

        Connections {
            target: menuWin.pointerState
            function onMenuOpenChanged(): void {
                if (menuWin.pointerState.menuOpen) menuKeys.forceActiveFocus();
            }
        }

        MouseArea {
            id: menuScrim
            anchors.fill: parent
            enabled: menuWin.pointerState.menuOpen
            acceptedButtons: Qt.AllButtons
            onPressed: menuWin.pointerState.menuItem = null
        }

        Item {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: menuWin.dockWindow.dWindowHeight

            DockContextMenu {
                id: menu
                host: menuWin.host
                open: menuWin.pointerState.menuOpen
                menuModel: menuWin.pointerState.menuModel
                menuCx: menuWin.pointerState.menuCx
                menuIconTop: menuWin.pointerState.menuIconTop
                panelWidth: menuWin.dockUi.width
                fallbackY: menuWin.dockUi.height - menuWin.dockWindow.dMargin - menuWin.dockWindow.dBgHeight - menuWin.dockWindow.dIconSize * (menuWin.dockWindow.dEffMag - 1)
                shadowDark: 0.20
                shadowLight: 0.18
                onDismissed: menuWin.pointerState.menuItem = null
            }
        }
    }
}
