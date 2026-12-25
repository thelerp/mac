//@ pragma DropExpensiveFonts
pragma ComponentBehavior: Bound
// Visual frontend for Lerp's greetd greeter.
// All authentication, session discovery, and system state live in LerpGreeterBackend.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Lerp.Greeter
import Look.Surface

ShellRoot {
    id: shell

    property string primaryScreenName: ""

    Component.onCompleted: {
        if ("watchFiles" in Quickshell) Quickshell.watchFiles = false;
    }

    SurfaceFonts {}

    GreeterBackend { id: backend }

    function hasScreen(name) {
        if (!name) return false;
        var list = Quickshell.screens;
        if (!list) return false;
        for (var i = 0; i < list.length; i++) {
            if (list[i] && list[i].name === name) return true;
        }
        return false;
    }

    function ensurePrimary() {
        if (shell.primaryScreenName === "" || hasScreen(shell.primaryScreenName)) return;
        var list = Quickshell.screens;
        shell.primaryScreenName = (list && list.length > 0 && list[0] && list[0].name) ? list[0].name : "";
    }

    function isPrimaryScreen(screen) {
        if (!screen) return false;
        if (shell.primaryScreenName !== "" && hasScreen(shell.primaryScreenName))
            return screen.name === shell.primaryScreenName;
        return Quickshell.screens.length > 0 && Quickshell.screens[0].name === screen.name;
    }

    function focusScreen(screen) {
        if (screen && screen.name && screen.name !== shell.primaryScreenName)
            shell.primaryScreenName = screen.name;
    }

    Connections {
        target: Quickshell
        function onScreensChanged() { shell.ensurePrimary(); }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: backend.preview ? "lerp-greeter-preview" : "lerp-greeter"
            WlrLayershell.keyboardFocus: shell.isPrimaryScreen(win.screen)
                ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

            GreeterScreen {
                anchors.fill: parent
                st: backend
                isPrimary: shell.isPrimaryScreen(win.screen)
                preview: backend.preview
                clockOverride: backend.debugFlags.clockText
                onRequestPrimary: shell.focusScreen(win.screen)
                onRequestPreviewQuit: backend.exitPreview()
            }
        }
    }
}
