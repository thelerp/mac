import QtQuick

Item {
    id: root
    property bool ethernet: false
    property int wifiLevel: -1
    property color color: "white"
    property real size: 18

    readonly property bool showEthernet: ethernet && wifiLevel <= 0
    readonly property bool showWifi: wifiLevel > 0 || (wifiLevel === 0 && !ethernet)

    visible: showEthernet || showWifi
    width: size
    height: size

    Glyph {
        anchors.fill: parent
        kind: root.showEthernet ? "ethernet" : "wifi"
        level: Math.max(0, root.wifiLevel)
        flag: !root.showEthernet && root.wifiLevel === 0
        color: root.color
    }
}
