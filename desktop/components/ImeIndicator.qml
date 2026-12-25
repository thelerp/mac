import QtQuick
import Lerp.Core

// Optional fcitx5 indicator in the menu bar. The host owns the availability and
// label; this component only draws it and toggles the input method.
Item {
    id: root
    required property var host
    required property var barPal
    visible: host.imeAvailable
    width: host.imeAvailable ? 34 : 0
    height: 28
    activeFocusOnTab: host.imeAvailable
    Accessible.role: Accessible.Button
    Accessible.name: I18n.tr("Input method") + ": " + root.host.imeLabel
    Accessible.focusable: true
    Accessible.focused: root.activeFocus
    Accessible.onPressAction: root.activate()
    Keys.onReturnPressed: root.activate()
    Keys.onEnterPressed: root.activate()
    Keys.onSpacePressed: root.activate()
    function activate() { root.host.toggleIme(); }

    Rectangle {
        anchors.centerIn: parent
        width: parent.width - 2
        height: parent.height - 6
        radius: height / 2
        color: mouse.containsMouse || root.activeFocus ? root.barPal.hover : "transparent"
    }
    Text {
        anchors.centerIn: parent
        text: root.host.imeLabel
        color: root.barPal.fg
        font.family: root.host.fontForWeight(Font.DemiBold, root.barPal.fam)
        font.pixelSize: 12
        font.weight: Font.DemiBold
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.activate()
    }
}
