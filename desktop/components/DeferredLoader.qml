import QtQuick
import Quickshell

// Loads its child component or URL on demand, keeping it mounted briefly for exit fades.
Scope {
    id: root

    property bool wantOpen: false
    property int unloadMs: 400
    property bool keepAlive: false
    property string source: ""
    property var initialProperties: ({})
    default property alias content: loader.component
    readonly property alias item: loader.item
    readonly property Item quickItem: loader.quickItem

    onWantOpenChanged: {
        if (wantOpen) {
            unloadTimer.stop();
            keepAlive = true;
        } else if (keepAlive) {
            unloadTimer.restart();
        }
    }

    Timer {
        id: unloadTimer
        interval: root.unloadMs
        onTriggered: root.keepAlive = false
    }

    LazyLoader {
        id: loader
        active: root.wantOpen || root.keepAlive
        initialProperties: root.initialProperties
    }

    // Only bind source when non-empty so inline `content` components aren't cleared.
    Binding {
        target: loader
        property: "source"
        value: root.source
        when: root.source !== ""
    }
}
