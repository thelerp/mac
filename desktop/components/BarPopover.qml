import QtQuick
import UI

Item {
    id: pop

    required property var host
    required property var panel
    required property var barPal
    required property string popKey
    property real anchorOffset: 14
    property real minHeight: 76
    property real fallbackHeight: 76
    property bool clampToPanelHeight: false
    property Component bodyComponent: null

    readonly property alias glassCtx: popGlass.ctx

    // Latch anchor X on open so another popover writing menuX cannot shift the fade-out.
    property real mx: 0
    z: 10

    readonly property bool shown: panel.pop === popKey
    readonly property real ps: panel.barPopupScale !== undefined ? panel.barPopupScale : host.barPopupScale
    readonly property int barH: panel.barH !== undefined ? panel.barH : host.barH
    readonly property real fullW: 306
    readonly property var contentItem: contentLoader.item
    readonly property real contentH: (contentItem ? (contentItem.implicitHeight || contentItem.height) : fallbackHeight) + 12
    readonly property real rawH: clampToPanelHeight
        ? Math.min(Math.max(minHeight, contentH), panel.height - pop.barH - 40)
        : Math.max(minHeight, contentH)
    property real fullH: rawH
    Behavior on fullH {
        enabled: pop.shown && pop.fadeT > 0.9
        NumberAnimation { duration: Theme.slow; easing.type: Easing.OutQuint }
    }

    property real fadeT: 0
    Component.onCompleted: {
        if (shown) {
            mx = panel.menuX;
            if (Theme.reduceMotion) fadeT = 1;
            else openAnim.restart();
        }
    }
    onShownChanged: {
        if (shown) mx = panel.menuX;
        if (Theme.reduceMotion) {
            openAnim.stop(); closeAnim.stop();
            fadeT = shown ? 1 : 0;
        } else if (shown) {
            closeAnim.stop();
            openAnim.restart();
        } else {
            openAnim.stop();
            closeAnim.restart();
        }
    }
    NumberAnimation { id: openAnim; target: pop; property: "fadeT"; to: 1; duration: Theme.base; easing.type: Easing.OutQuint }
    NumberAnimation { id: closeAnim; target: pop; property: "fadeT"; to: 0; duration: Theme.fast; easing.type: Easing.OutCubic }

    width: fullW
    height: fullH
    x: Math.max(6, Math.min(panel.width - fullW * ps - 8, (mx - (panel.windowX || 0)) + anchorOffset - fullW * ps / 2))
    y: pop.barH + 6
    opacity: fadeT
    visible: fadeT > 0.005
    scale: ps
    transformOrigin: Item.TopLeft

    PopGlassCtx { id: popGlass; host: pop.host }
    Item {
        anchors.fill: parent
        transform: Translate { y: -(1 - pop.fadeT) * 5 }

        GGlass { anchors.fill: parent; gx: popGlass.ctx; cornerR: 22 }
        MenuBorder { z: 2; anchors.fill: parent; cornerR: 22; dark: popGlass.ctx.dark; tint: popGlass.ctx.borderTint; amount: 1 }
        MouseArea { z: 1; anchors.fill: parent; acceptedButtons: Qt.AllButtons }

        Item {
            z: 3
            anchors.fill: parent
            anchors.margins: 1
            clip: true
            Loader {
                id: contentLoader
                active: pop.shown || pop.visible
                x: 5; y: 5
                width: pop.fullW - 12
                sourceComponent: pop.bodyComponent
            }
        }
    }
}
