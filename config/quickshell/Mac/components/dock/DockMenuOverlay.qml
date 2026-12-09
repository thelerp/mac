import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: menuWin

    required property var dockWindow
    required property var dockUi
    required property var host

    readonly property real menuY: menu.y
    readonly property real menuTailX: menu.menuTailX
    function updateMenuTail() { menu.updateMenuTail(); }

    screen: dockWindow.screenInfo
    anchors { left: true; right: true; top: true; bottom: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    visible: dockUi.menuOpen || menu.opacity > 0
    WlrLayershell.namespace: "lerp-dock"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: dockUi.menuOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: Region { item: dockUi.menuOpen ? menuScrim : null }

    FocusScope {
        id: menuKeys
        anchors.fill: parent
        focus: menuWin.dockUi.menuOpen
        Component.onCompleted: if (menuWin.dockUi.menuOpen) forceActiveFocus()
        Keys.onEscapePressed: menuWin.dockUi.menuItem = null

        Connections {
            target: menuWin.dockUi
            function onMenuOpenChanged() {
                if (menuWin.dockUi.menuOpen) menuKeys.forceActiveFocus();
            }
        }

        MouseArea {
            id: menuScrim
            anchors.fill: parent
            enabled: menuWin.dockUi.menuOpen
            acceptedButtons: Qt.AllButtons
            onPressed: menuWin.dockUi.menuItem = null
        }

        Item {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: menuWin.dockWindow.dWindowHeight

            DockContextMenu {
                id: menu
                host: menuWin.host
                open: menuWin.dockUi.menuOpen
                menuModel: menuWin.dockUi.menuModel
                menuCx: menuWin.dockUi.menuCx
                menuIconTop: menuWin.dockUi.menuIconTop
                panelWidth: menuWin.dockUi.width
                fallbackY: menuWin.dockUi.height - menuWin.dockWindow.dMargin - menuWin.dockWindow.dBgHeight - menuWin.dockWindow.dIconSize * (menuWin.dockWindow.dEffMag - 1)
                shadowDark: 0.20
                shadowLight: 0.18
                onDismissed: menuWin.dockUi.menuItem = null
            }
        }
    }
}
