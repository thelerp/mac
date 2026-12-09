import QtQuick

Item {
    id: r
    property string title: ""
    property string subtitle: ""
    property bool checkable: true
    property bool checked: false
    property bool checkEnabled: true
    property bool locked: false
    property string wg: ""
    property string kind: ""
    property color c1: Theme.glyph.c1
    property color c2: Theme.glyph.c2
    property bool showDivider: y > 0.5
    default property alias control: chrome.control
    signal toggled(bool value)

    readonly property real iconX: Theme.control.inset + 14 + 10
    readonly property real textX: iconX + 20 + 10

    width: parent ? parent.width : 0
    height: Math.max(Theme.control.row, chrome.textHeight + 20, chrome.slotHeight + 16)

    Accessible.role: Accessible.Grouping
    Accessible.name: r.title
    Accessible.description: r.subtitle

    Checkbox {
        id: cb
        visible: r.checkable
        enabled: r.checkEnabled && !r.locked
        x: Theme.control.inset
        anchors.verticalCenter: parent.verticalCenter
        checked: r.checked
        description: r.title
        onToggled: v => r.toggled(v)
    }

    Glyph {
        id: badge
        visible: r.wg !== "" || r.kind !== ""
        x: r.iconX
        anchors.verticalCenter: parent.verticalCenter
        width: 20
        height: 20
        wg: r.wg
        kind: r.kind
        c1: r.c1
        c2: r.c2
    }

    SettingRowChrome {
        id: chrome
        showDivider: r.showDivider
        title: r.title
        subtitle: r.subtitle
        locked: r.locked
        textX: badge.visible ? r.textX : r.iconX
        slotGap: 14
    }
}
