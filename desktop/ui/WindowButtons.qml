// Close / minimise / zoom window controls matching Theme.trafficLights ("liquid" | "flat").
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window

Item {
    id: b
    property Window window: null
    property bool active: true
    property bool colorOnHover: false
    property bool alwaysSymbols: false
    property bool minimizable: true
    property var closeAction: null
    property real diameter: 14
    property real spacing: 8

    readonly property bool hovered: hover.hovered
    readonly property bool lit: b.hovered || (b.active && !b.colorOnHover)
    readonly property bool symbols: b.hovered || b.alwaysSymbols
    readonly property string style: Theme.trafficLights === "flat" ? "flat" : "liquid"
    readonly property color liquidOff: Theme.dark ? Qt.rgba(0.43, 0.43, 0.46, 1) : Qt.rgba(0.96, 0.96, 0.98, 1)

    implicitWidth: diameter * 3 + spacing * 2
    implicitHeight: diameter
    width: implicitWidth
    height: implicitHeight

    Accessible.role: Accessible.Grouping
    Accessible.name: "Window controls"
    Accessible.description: "Close, minimise and zoom"

    function closeWindow() {
        if (b.closeAction) b.closeAction();
        else if (b.window) b.window.close();
    }
    function minimizeWindow() { if (b.minimizable && b.window) b.window.showMinimized(); }
    function zoomWindow() {
        if (!b.window) return;
        if (b.window.visibility === Window.FullScreen) b.window.showNormal();
        else b.window.showFullScreen();
    }

    Row {
        spacing: b.spacing
        Repeater {
            model: [
                { c: Theme.windowButtons.close, g: "×" },
                { c: Theme.windowButtons.minimize, g: "−" },
                { c: Theme.windowButtons.zoom, g: "↗" }
            ]
            delegate: Item {
                id: btn
                required property var modelData
                required property int index
                readonly property bool on: b.lit && (index !== 1 || b.minimizable)
                readonly property real lightness: btn.on ? 1 : 0
                readonly property string label: index === 0 ? "Close" : (index === 1 ? "Minimise" : "Zoom")
                width: b.diameter; height: b.diameter

                function activate() {
                    if (btn.index === 0) b.closeWindow();
                    else if (btn.index === 1) b.minimizeWindow();
                    else b.zoomWindow();
                }
                activeFocusOnTab: btn.index !== 1 || b.minimizable
                Accessible.role: Accessible.Button
                Accessible.name: btn.label
                Accessible.description: btn.index === 0 ? "Close the window"
                                      : (btn.index === 1 ? "Minimise the window" : "Zoom the window")
                Accessible.pressed: btnMa.pressed
                Accessible.focusable: btn.activeFocusOnTab
                Accessible.focused: btn.activeFocus
                Accessible.onPressAction: btn.activate()
                Keys.onReturnPressed: btn.activate()
                Keys.onSpacePressed: btn.activate()
                FocusRing { target: btn; radius: btn.width / 2 + 2 }
                MouseArea {
                    id: btnMa
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: btn.activate()
                }

                TLDisc {
                    visible: b.style === "liquid"
                    anchors.centerIn: parent
                    diameter: b.diameter
                    active: false
                    tint: b.liquidOff
                    opacity: 1 - btn.lightness
                    Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                }
                TLDisc {
                    visible: b.style === "liquid"
                    anchors.centerIn: parent
                    diameter: b.diameter
                    active: true
                    tint: btn.modelData.c
                    opacity: btn.lightness
                    Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                }

                Rectangle {
                    visible: b.style === "flat"
                    anchors.fill: parent
                    radius: width / 2
                    color: btn.on ? btn.modelData.c : Theme.windowButtons.inactive
                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                }

                TLGlyph {
                    anchors.fill: parent
                    kind: btn.modelData.g
                    opacity: b.symbols && btn.on ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                }
            }
        }
    }

    HoverHandler { id: hover }

    // Gaps between discs route clicks to the nearest button; discs sit above.
    MouseArea {
        anchors.fill: parent
        z: -1
        onClicked: mouse => {
            var half = b.spacing / 2;
            if (mouse.x < b.diameter + half) b.closeWindow();
            else if (mouse.x < 2 * b.diameter + 1.5 * b.spacing) b.minimizeWindow();
            else b.zoomWindow();
        }
    }
}
