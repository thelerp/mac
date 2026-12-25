import QtQuick

Item {
    id: ub
    property real total: 1
    property var segments: []
    property bool legend: true
    property real barHeight: 18
    property string label: "Storage"

    width: parent ? parent.width : 0
    implicitHeight: barHeight + (legend && segments.length > 0 ? legendFlow.height + 10 : 0)
    height: implicitHeight

    Accessible.role: Accessible.Chart
    Accessible.name: ub.label

    onTotalChanged: barCanvas.requestPaint()
    onSegmentsChanged: barCanvas.requestPaint()
    onWidthChanged: barCanvas.requestPaint()

    Canvas {
        id: barCanvas
        width: parent.width
        height: ub.barHeight
        property color trackCol: Theme.colors.track
        onTrackColChanged: requestPaint()
        onPaint: {
            var c = getContext("2d");
            c.reset();
            var w = width, h = height, r = Math.min(5, h / 2);
            if (w <= 0 || h <= 0) return;
            c.save();
            c.beginPath();
            c.moveTo(r, 0);
            c.lineTo(w - r, 0);
            c.arcTo(w, 0, w, r, r);
            c.lineTo(w, h - r);
            c.arcTo(w, h, w - r, h, r);
            c.lineTo(r, h);
            c.arcTo(0, h, 0, h - r, r);
            c.lineTo(0, r);
            c.arcTo(0, 0, r, 0, r);
            c.closePath();
            c.clip();

            c.fillStyle = trackCol;
            c.fillRect(0, 0, w, h);

            var x = 0;
            var denom = Math.max(1, ub.total);
            for (var i = 0; i < ub.segments.length; i++) {
                var seg = ub.segments[i];
                var val = Number(seg.value);
                if (!isFinite(val) || val <= 0) continue;
                var sw = Math.max(2, w * val / denom);
                c.fillStyle = seg.color;
                c.fillRect(x, 0, sw, h);
                if (x > 0) {
                    c.fillStyle = Qt.rgba(0, 0, 0, 0.35);
                    c.fillRect(x, 0, 1, h);
                }
                x += sw;
            }
            c.restore();
        }
    }
    Flow {
        id: legendFlow
        visible: ub.legend && ub.segments.length > 0
        y: ub.barHeight + 10
        width: parent.width
        spacing: 14
        Repeater {
            model: ub.segments
            delegate: Row {
                id: legendRow
                required property var modelData
                spacing: 5
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8; height: 8; radius: 4
                    color: legendRow.modelData.color
                }
                Text {
                    text: legendRow.modelData.label
                    color: Theme.colors.text2
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.type.footnote
                }
            }
        }
    }
}
