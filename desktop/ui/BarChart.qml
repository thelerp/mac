pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: chart
    property var values: []
    property real maxValue: 100
    property var axisLabels: []
    property int gridLines: 5
    property var guides: []
    property var xLabels: []
    property var subLabels: []
    property var highlights: []
    property color barColor: Theme.colors.ok
    property color highlightColor: Qt.rgba(barColor.r, barColor.g, barColor.b, 0.22)
    property real barFill: 0.6
    property real plotHeight: 90
    property real axisWidth: 54
    property string label: ""

    readonly property real plotWidth: Math.max(1, width - axisWidth)
    readonly property int slots: Math.max(1, values.length)
    readonly property real slotWidth: plotWidth / slots
    readonly property real labelRow: 22
    readonly property bool hasBolt: highlights.length > 0

    implicitHeight: plotHeight + (hasBolt ? 20 : 8) + labelRow * ((xLabels.length > 0 ? 1 : 0) + (subLabels.length > 0 ? 1 : 0))
    height: implicitHeight

    Accessible.role: Accessible.Chart
    Accessible.name: chart.label

    onValuesChanged: art.requestPaint()
    onHighlightsChanged: art.requestPaint()
    onGuidesChanged: art.requestPaint()
    onWidthChanged: art.requestPaint()
    onBarColorChanged: art.requestPaint()

    Canvas {
        id: art
        anchors.fill: parent
        property color grid: Theme.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.12)
        property color guide: Theme.dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.16)
        onGridChanged: requestPaint()
        onPaint: {
            var c = getContext("2d");
            c.reset();
            var pw = chart.plotWidth, ph = chart.plotHeight, sw = chart.slotWidth;

            c.fillStyle = chart.highlightColor;
            for (var h = 0; h < chart.highlights.length; h++) {
                var hl = chart.highlights[h];
                c.fillRect(Math.round(hl.from * sw), 0, Math.max(1, Math.round((hl.to - hl.from) * sw)), ph + (chart.hasBolt ? 18 : 0));
            }

            c.strokeStyle = grid;
            c.lineWidth = 1;
            var n = Math.max(2, chart.gridLines);
            for (var g = 0; g < n; g++) {
                var gy = Math.round(g * ph / (n - 1)) + 0.5;
                c.beginPath(); c.moveTo(0, gy); c.lineTo(pw, gy); c.stroke();
            }
            c.beginPath(); c.moveTo(pw + 0.5, 0); c.lineTo(pw + 0.5, chart.height); c.stroke();

            c.strokeStyle = guide;
            c.setLineDash([2, 3]);
            for (var v = 0; v < chart.guides.length; v++) {
                var gx = Math.round(chart.guides[v] * sw) + 0.5;
                c.beginPath(); c.moveTo(gx, 0); c.lineTo(gx, chart.height); c.stroke();
            }
            c.setLineDash([]);

            c.fillStyle = chart.barColor;
            var bw = Math.max(1, sw * chart.barFill);
            var r = Math.min(bw / 2, 4);
            for (var i = 0; i < chart.values.length; i++) {
                var val = Number(chart.values[i]);
                if (!isFinite(val) || val <= 0) continue;
                var bh = Math.max(1, Math.min(1, val / chart.maxValue) * ph);
                var bx = i * sw + (sw - bw) / 2, by = ph - bh;
                var rr = Math.min(r, bh);
                c.beginPath();
                c.moveTo(bx, ph);
                c.lineTo(bx, by + rr);
                c.arcTo(bx, by, bx + rr, by, rr);
                c.lineTo(bx + bw - rr, by);
                c.arcTo(bx + bw, by, bx + bw, by + rr, rr);
                c.lineTo(bx + bw, ph);
                c.closePath();
                c.fill();
            }

            c.fillStyle = chart.barColor;
            for (var b = 0; b < chart.highlights.length; b++) {
                var hb = chart.highlights[b];
                var cx = Math.round(hb.from * sw) + 2, cy = ph + 9;
                c.beginPath();
                c.moveTo(cx + 6, cy - 7); c.lineTo(cx + 1, cy + 1); c.lineTo(cx + 5, cy + 1);
                c.lineTo(cx + 3, cy + 7); c.lineTo(cx + 9, cy - 1); c.lineTo(cx + 5, cy - 1);
                c.closePath(); c.fill();
                var ex = Math.round(hb.to * sw);
                if (ex - cx > 18) c.fillRect(cx + 12, cy - 1.5, ex - cx - 14, 3);
            }
        }
    }

    Repeater {
        model: chart.axisLabels
        delegate: Text {
            required property var modelData
            required property int index
            x: chart.plotWidth + 6
            y: (chart.axisLabels.length > 1 ? index * chart.plotHeight / (chart.axisLabels.length - 1) : 0) - height / 2
            text: modelData
            color: Theme.colors.text2
            font.family: Theme.fontFamily
            font.pixelSize: Theme.type.body
        }
    }
    Repeater {
        model: chart.xLabels
        delegate: Text {
            required property var modelData
            x: modelData.at * chart.slotWidth + 3
            y: chart.plotHeight + (chart.hasBolt ? 20 : 8) + 3
            text: modelData.text
            color: Theme.colors.text2
            font.family: Theme.fontFamily
            font.pixelSize: Theme.type.body
        }
    }
    Repeater {
        model: chart.subLabels
        delegate: Text {
            required property var modelData
            x: modelData.at * chart.slotWidth + 3
            y: chart.plotHeight + (chart.hasBolt ? 20 : 8) + chart.labelRow + 3
            text: modelData.text
            color: Theme.colors.text2
            font.family: Theme.fontFamily
            font.pixelSize: Theme.type.body
        }
    }
}
