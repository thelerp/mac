import QtQuick
import QtQuick.Window

Item {
    id: r
    property string title: ""
    property string subtitle: ""
    property url iconSource: ""
    property bool showDivider: y > 0.5
    property bool highlight: false
    property bool chevron: false
    property bool clickable: chevron
    property bool emphasized: false
    property bool locked: false
    property color titleColor: Theme.colors.text
    default property alias control: chrome.control
    property alias leading: lead.data
    signal clicked()
    readonly property bool hasLeading: ic.visible || lead.children.length > 0
    readonly property real textX: hasLeading ? (r.chevron ? 47 : 44) : Theme.control.inset
    width: parent ? parent.width : 0
    height: Math.max(r.chevron && r.hasLeading ? Theme.control.navRowHeight : Theme.control.row,
                     chrome.textHeight + 22, chrome.slotHeight + 16)

    activeFocusOnTab: r.clickable && !r.locked
    Accessible.role: r.clickable ? Accessible.Button : Accessible.Grouping
    Accessible.name: r.title
    Accessible.description: r.subtitle
    Accessible.onPressAction: if (r.clickable && !r.locked) r.clicked()
    Keys.onReturnPressed: if (r.clickable && !r.locked) r.clicked()
    Keys.onSpacePressed: if (r.clickable && !r.locked) r.clicked()

    Rectangle {
        anchors.fill: parent
        anchors.margins: 2
        radius: 10
        color: Theme.accent
        opacity: r.highlight ? 0.14 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
    }
    Rectangle {
        anchors.fill: parent
        radius: Theme.control.cardRadius
        visible: r.clickable && (rowMa.pressed || r.activeFocus)
        color: Theme.colors.hover
    }
    MouseArea {
        id: rowMa
        anchors.fill: parent
        enabled: r.clickable && !r.locked
        cursorShape: r.clickable && !r.locked ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: r.clicked()
    }
    Image {
        id: ic
        visible: r.iconSource.toString() !== ""
        source: r.iconSource
        x: 12
        width: 24; height: 24
        anchors.verticalCenter: parent.verticalCenter
        sourceSize: Qt.size(Math.ceil(24 * dpr), Math.ceil(24 * dpr))
        fillMode: Image.PreserveAspectFit
        smooth: true
        readonly property real dpr: Window.window ? Window.window.devicePixelRatio : 1
    }
    Item {
        id: lead
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 24
        height: childrenRect.height
    }
    SettingRowChrome {
        id: chrome
        showDivider: r.showDivider
        title: r.title
        subtitle: r.subtitle
        emphasized: r.emphasized
        locked: r.locked
        titleColor: r.titleColor
        textX: r.textX
        styledSubtitle: true
        slotRightMargin: r.chevron ? 28 : Theme.control.inset
    }
    Canvas {
        visible: r.chevron
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 7; height: 12
        property color ink: Theme.colors.text3
        onInkChanged: requestPaint()
        onPaint: {
            var c = getContext("2d"); c.reset();
            c.strokeStyle = ink; c.lineWidth = 1.6; c.lineCap = "round"; c.lineJoin = "round";
            c.beginPath(); c.moveTo(1.5, 1.5); c.lineTo(5.5, 6); c.lineTo(1.5, 10.5); c.stroke();
        }
    }
}
