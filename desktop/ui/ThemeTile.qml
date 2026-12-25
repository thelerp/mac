import QtQuick
import QtQuick.Window
import "CanvasDraw.js" as CD

Item {
    id: tile
    property bool dark: false
    property bool split: false
    property bool selected: false
    property string label: ""
    property string description: ""
    property url lightSource: ""
    property url darkSource: ""
    signal clicked()
    width: 68
    height: 64

    readonly property real thumbW: 68
    readonly property real thumbH: 44
    readonly property real dpr: tile.Window.window ? tile.Window.window.devicePixelRatio : 1
    readonly property real pxScale: Math.max(3, Math.ceil(tile.dpr * 2))

    activeFocusOnTab: true
    Accessible.role: Accessible.RadioButton
    Accessible.name: label !== "" ? label : (split ? "Automatic" : (dark ? "Dark" : "Light"))
    Accessible.description: description
    Accessible.checked: selected
    Accessible.selected: selected
    Accessible.focusable: true
    Accessible.focused: tile.activeFocus
    Accessible.onPressAction: tile.clicked()

    function paintScene(c, w, h, pal) {
        var bg = c.createLinearGradient(0, 0, w * 0.25, h);
        bg.addColorStop(0.0, pal.bgTop);
        bg.addColorStop(0.45, pal.bgMid);
        bg.addColorStop(1.0, pal.bgBot);
        c.fillStyle = bg;
        c.fillRect(0, 0, w, h);

        c.fillStyle = pal.streak;
        c.beginPath();
        c.moveTo(w * 0.32, 0);
        c.lineTo(w * 0.85, 0);
        c.lineTo(w * 0.22, h);
        c.lineTo(0, h);
        c.lineTo(0, h * 0.55);
        c.closePath();
        c.fill();

        c.fillStyle = pal.streak2;
        c.beginPath();
        c.moveTo(w * 0.72, 0);
        c.lineTo(w, 0);
        c.lineTo(w, h * 0.55);
        c.lineTo(w * 0.15, h);
        c.lineTo(0, h);
        c.closePath();
        c.fill();

        c.fillStyle = Qt.rgba(1, 1, 1, pal === Theme.tile.dark ? 0.16 : 0.42);
        CD.roundRect(c, 3, 2.5, 9.5, 6.5, 3.2, true);
        c.fillStyle = Theme.colors.knob;
        CD.circ(c, 7.6, 5.7, 1.7, true);

        c.fillStyle = pal.menuBg;
        CD.roundRect(c, 3, 10.5, 37, 14, 4, true);
        c.strokeStyle = pal.menuBorder;
        c.lineWidth = 0.8;
        c.stroke();

        c.fillStyle = pal.menuPill;
        CD.roundRect(c, 5.5, 13.5, 32, 4.5, 2, true);

        var wx = 17.5, wy = 24.5, wr = 9.5;
        c.fillStyle = pal.window;
        CD.roundRect(c, wx, wy, w - wx + 10, h - wy + 10, wr, true);
        c.strokeStyle = pal.windowEdge;
        c.lineWidth = 1;
        c.stroke();

        var dots = [Theme.windowButtons.close, Theme.windowButtons.minimize, Theme.windowButtons.zoom];
        for (var i = 0; i < 3; i++) {
            c.fillStyle = dots[i];
            CD.circ(c, wx + 12 + i * 9.5, wy + 11, 3.0, true);
        }
    }

    Rectangle {
        visible: tile.selected
        x: -3; y: -3
        width: tile.thumbW + 6
        height: tile.thumbH + 6
        radius: 10
        color: "transparent"
        border.width: 2.5
        border.color: Theme.accent
    }

    Canvas {
        id: art
        visible: tile.lightSource.toString() === "" && tile.darkSource.toString() === ""
        width: Math.ceil(tile.thumbW * tile.pxScale)
        height: Math.ceil(tile.thumbH * tile.pxScale)
        scale: 1 / tile.pxScale
        transformOrigin: Item.TopLeft
        property bool isDark: tile.dark
        property bool isSplit: tile.split
        property real ps: tile.pxScale
        onIsDarkChanged: requestPaint()
        onIsSplitChanged: requestPaint()
        onPsChanged: requestPaint()
        onPaint: {
            var c = getContext("2d");
            c.reset();
            var s = tile.pxScale;
            c.scale(s, s);
            var w = tile.thumbW, h = tile.thumbH;
            c.save();
            CD.roundRect(c, 0, 0, w, h, 8);
            c.clip();
            if (tile.split) {
                c.save();
                c.beginPath(); c.rect(0, 0, w / 2, h); c.clip();
                tile.paintScene(c, w, h, Theme.tile.light);
                c.restore();
                // Translate right half so both window corners and buttons remain visible.
                c.save();
                c.beginPath(); c.rect(w / 2, 0, w / 2, h); c.clip();
                c.translate(w / 2, 0);
                tile.paintScene(c, w, h, Theme.tile.dark);
                c.restore();
            } else {
                tile.paintScene(c, w, h, tile.dark ? Theme.tile.dark : Theme.tile.light);
            }
            c.restore();
        }
    }

    Item {
        visible: tile.lightSource.toString() !== "" || tile.darkSource.toString() !== ""
        width: tile.thumbW
        height: tile.thumbH
        clip: true
        Image {
            anchors.fill: parent
            source: (!tile.split && tile.dark) ? tile.darkSource : tile.lightSource
            sourceSize: Qt.size(Math.ceil(tile.thumbW * tile.dpr), Math.ceil(tile.thumbH * tile.dpr))
            fillMode: Image.PreserveAspectCrop
            smooth: true
        }
        Item {
            visible: tile.split && tile.darkSource.toString() !== ""
            x: tile.thumbW / 2; width: tile.thumbW / 2; height: tile.thumbH
            clip: true
            Image {
                x: -tile.thumbW / 2; width: tile.thumbW; height: tile.thumbH
                source: tile.darkSource
                sourceSize: Qt.size(Math.ceil(tile.thumbW * tile.dpr), Math.ceil(tile.thumbH * tile.dpr))
                fillMode: Image.PreserveAspectCrop
                smooth: true
            }
        }
    }

    Rectangle {
        width: tile.thumbW; height: tile.thumbH
        radius: 8
        color: "transparent"
        border.width: 1
        border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.14)
    }

    Text {
        y: tile.thumbH + 5
        anchors.horizontalCenter: parent.horizontalCenter
        text: tile.label
        color: tile.selected ? Theme.colors.text : Theme.colors.text2
        font.family: Theme.fontForWeight(tile.selected ? Font.DemiBold : Font.Normal, Theme.fontFamily)
        font.weight: tile.selected ? Font.DemiBold : Font.Normal
        font.pixelSize: Theme.type.footnote
    }
    FocusRing {
        target: tile
        x: -3; y: -3; width: tile.thumbW + 6; height: tile.thumbH + 6
        radius: 10
        lineWidth: 2
        ringOpacity: 0.8
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: { tile.forceActiveFocus(); tile.clicked(); }
    }
    Keys.onReturnPressed: tile.clicked()
    Keys.onSpacePressed: tile.clicked()
}
