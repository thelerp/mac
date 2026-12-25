import QtQuick
import ".."
import Lerp.Core

CCTile {
    id: pill

    required property var host
    required property real maxWidth
    required property string demiFont

    function privacyKinds() {
        var rows = host.privacyRows || [];
        var seen = {};
        var out = [];
        for (var i = 0; i < rows.length; i++) {
            var k = rows[i].kind || rows[i].icon || "";
            if (k && !seen[k]) {
                seen[k] = true;
                out.push(k);
            }
        }
        return out;
    }

    function privacyText() {
        if (host.recording) return I18n.tr("Screen Recording ") + host.recTime();
        var rows = host.privacyRows || [];
        var names = [];
        var seen = {};
        for (var i = 0; i < rows.length; i++) {
            var n = rows[i].app || rows[i].name || rows[i].label || "";
            if (n && !seen[n]) {
                seen[n] = true;
                names.push(n);
            }
        }
        return names.join(", ");
    }

    visible: host.privacyAny && host.barWidgetEnabled("privacy")
    width: Math.min(maxWidth, privRow.implicitWidth + 16)
    height: 24
    clickable: false
    radius: 12

    Row {
        id: privRow
        anchors.centerIn: parent
        spacing: 6

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3
            Repeater {
                model: pill.privacyKinds()
                Rectangle {
                    id: privDot
                    required property string modelData
                    width: 16
                    height: 16
                    radius: 8
                    color: modelData === "mic" ? "#FF9F0A" : (modelData === "cam" ? "#30D158" : "#6E6CE8")
                    BarGlyph {
                        anchors.centerIn: parent
                        width: 10
                        height: 10
                        kind: privDot.modelData
                        color: "#FFFFFF"
                    }
                }
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, pill.maxWidth - 72)
            text: pill.privacyText()
            color: pill.fg
            font.family: pill.demiFont
            font.pixelSize: 12
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }

        Rectangle {
            visible: pill.host.recording
            anchors.verticalCenter: parent.verticalCenter
            width: stopRecTxt.implicitWidth + 12
            height: 18
            radius: 9
            color: stopRecMa.pressed ? "#D70015" : "#FF3B30"
            Text {
                id: stopRecTxt
                anchors.centerIn: parent
                text: I18n.tr("Stop")
                color: "#FFFFFF"
                font.family: pill.demiFont
                font.pixelSize: 10
            }
            MouseArea {
                id: stopRecMa
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: pill.host.toggleRecording()
            }
        }
    }
}
