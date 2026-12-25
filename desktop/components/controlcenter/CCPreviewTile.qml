import QtQuick
import UI
import Look.Surface
import Lerp.Core
import ".."

Item {
    id: tile

    required property var item
    required property string demiFont
    property real cornerRadius: 32
    property color glassTintColor: Theme.dark
        ? Qt.rgba(0.24, 0.25, 0.28, 0.68)
        : Qt.rgba(0.18, 0.19, 0.22, 0.56)
    property real glassBodyOpacity: Theme.dark ? 0.68 : 0.56
    property real glassRim: Theme.dark ? 0.60 : 0.68
    property bool interactiveLight: false
    property bool pointerActive: false
    property point pointerPos: Qt.point(0, 0)
    property real hoverFactor: 0.0
    property real pressFactor: 0.0
    property real shadowAlpha: Theme.dark ? 0.28 : 0.18
    property real shadowSpread: 8
    property real shadowOffsetY: 3

    readonly property int defW: item ? (item.w || 1) : 1
    readonly property int defH: item ? (item.h || 1) : 1
    readonly property bool isSlider: item ? (item.id === "display" || item.id === "sound" || item.kind === "slider") : false
    readonly property bool isNowPlaying: item ? (item.id === "nowplaying") : false
    readonly property string labelText: item ? (item.label || item.id || "") : ""
    readonly property string glyphKind: item ? (item.glyph || "cc") : "cc"

    LiquidGlass {
        anchors.fill: parent
        style: "tinted"
        dark: true
        hasBackdrop: false
        cornerRadius: tile.cornerRadius
        tintColor: tile.glassTintColor
        bodyOpacity: tile.glassBodyOpacity
        rim: tile.glassRim
        interactiveLight: tile.interactiveLight
        pointerActive: tile.pointerActive
        pointerPos: tile.pointerPos
        hoverFactor: tile.hoverFactor
        pressFactor: tile.pressFactor
        shadowAlpha: tile.shadowAlpha
        shadowSpread: tile.shadowSpread
        shadowOffsetY: tile.shadowOffsetY
        Behavior on hoverFactor { NumberAnimation { duration: Theme.fast } }
        Behavior on pressFactor { NumberAnimation { duration: Theme.fast } }
    }

    // 1x1 circular icon preview
    BarGlyph {
        visible: !tile.isSlider && !tile.isNowPlaying && tile.defW === 1
        anchors.centerIn: parent
        width: 24
        height: 24
        kind: tile.glyphKind
        color: "#FFFFFF"
    }

    // 2x1 pill preview
    Row {
        visible: !tile.isSlider && !tile.isNowPlaying && tile.defW >= 2 && tile.defH === 1
        x: 13
        anchors.verticalCenter: parent.verticalCenter
        spacing: 9

        Rectangle {
            width: 34
            height: 34
            radius: 17
            color: Qt.rgba(1, 1, 1, 0.18)
            BarGlyph {
                anchors.centerIn: parent
                width: 18
                height: 18
                kind: tile.glyphKind
                color: "#FFFFFF"
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, tile.width - 66)
            text: tile.labelText
            color: "#FFFFFF"
            font.family: tile.demiFont
            font.pixelSize: 12
            font.weight: Font.DemiBold
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            lineHeight: 1.08
            elide: Text.ElideRight
        }
    }

    // 2x2 square preview (Now Playing or 2x2 plugin)
    Item {
        visible: tile.isNowPlaying || (!tile.isSlider && tile.defH >= 2)
        anchors.fill: parent

        Rectangle {
            x: 14
            y: 14
            width: 42
            height: 42
            radius: 10
            color: Qt.rgba(1, 1, 1, 0.18)
            BarGlyph {
                anchors.centerIn: parent
                width: 20
                height: 20
                kind: tile.isNowPlaying ? (tile.item && tile.item.glyph ? tile.item.glyph : "note") : tile.glyphKind
                color: "#FFFFFF"
            }
        }

        Text {
            x: 14
            y: tile.isNowPlaying ? 66 : (parent.height - height - 14)
            width: parent.width - 28
            text: tile.isNowPlaying ? I18n.tr("Not Playing") : tile.labelText
            color: "#FFFFFF"
            font.family: tile.demiFont
            font.pixelSize: 12
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }

        Row {
            visible: tile.isNowPlaying
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            spacing: 16
            opacity: 0.78
            BarGlyph { width: 15; height: 15; kind: "prev"; color: "#FFFFFF" }
            BarGlyph { width: 15; height: 15; kind: "play"; color: "#FFFFFF" }
            BarGlyph { width: 15; height: 15; kind: "next"; color: "#FFFFFF" }
        }
    }

    // 4x1 slider preview (Display / Sound / slider plugin)
    Item {
        visible: tile.isSlider
        anchors.fill: parent

        Text {
            x: 16
            y: 11
            text: tile.labelText
            color: "#FFFFFF"
            font.family: tile.demiFont
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }

        BarGlyph {
            x: 14
            y: 34
            width: 15
            height: 15
            kind: tile.item && tile.item.glyph ? tile.item.glyph : "sun"
            color: "#FFFFFF"
        }

        Rectangle {
            x: 36
            y: 39
            width: parent.width - 72
            height: 4
            radius: 2
            color: Qt.rgba(1, 1, 1, 0.28)
            Rectangle {
                width: parent.width * 0.62
                height: parent.height
                radius: 2
                color: "#FFFFFF"
            }
        }

        BarGlyph {
            x: parent.width - 29
            y: 34
            width: 15
            height: 15
            kind: tile.item && tile.item.glyph ? tile.item.glyph : "sun"
            color: "#FFFFFF"
        }
    }
}
