pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import UI
import Lerp.Core

Item {
    id: root

    required property var t
    property string app: ""
    property string summary: ""
    property string body: ""
    property string icon: ""
    property int urgency: 1
    property real stamp: 0
    property real nowMs: 0
    property bool showClose: false
    property bool showTime: false

    signal closeClicked()

    property bool _ready: false
    property real _refocus: 0

    width: parent ? parent.width : 340
    height: Math.max(74, bodyCol.height + 30)

    Component.onCompleted: _ready = true
    onSummaryChanged: if (_ready) refocusAnim.restart()
    onBodyChanged: if (_ready) refocusAnim.restart()

    function isRtl(text) {
        return /[\u0590-\u08FF]/.test(text || "");
    }

    function relTime() {
        if (root.stamp <= 0)
            return "";
        var now = root.nowMs > 0 ? root.nowMs : Date.now();
        var secs = Math.max(0, Math.floor((now - root.stamp) / 1000));
        if (secs < 60)
            return I18n.tr("now");
        var mins = Math.floor(secs / 60);
        if (mins < 60)
            return I18n.tr("%1m ago").arg(mins);
        var hrs = Math.floor(mins / 60);
        if (hrs < 24)
            return I18n.tr("%1h ago").arg(hrs);
        return I18n.tr("%1d ago").arg(Math.floor(hrs / 24));
    }

    NumberAnimation {
        id: refocusAnim
        target: root
        property: "_refocus"
        from: 1
        to: 0
        duration: 460
        easing.type: Easing.OutQuint
    }

    Item {
        x: 14
        y: 15
        width: 44
        height: 44

        Rectangle {
            anchors.fill: parent
            radius: 10
            color: root.t.accent
            visible: iconImg.status !== Image.Ready

            BarGlyph {
                anchors.centerIn: parent
                kind: "bell"
                width: 24
                height: 24
                color: "#ffffff"
            }
        }

        Image {
            id: iconImg
            anchors.fill: parent
            source: root.icon
            fillMode: Image.PreserveAspectFit
            sourceSize: Qt.size(96, 96)
            visible: status === Image.Ready
        }
    }

    Column {
        id: bodyCol
        x: 70
        y: 14
        width: parent.width - 114
        spacing: 2
        opacity: 1 - root._refocus * 0.45
        // Enable GPU blur layer only during active refocus transitions.
        layer.enabled: root._refocus > 0.001
        layer.effect: root._refocus > 0.001 ? refocusBlurFx : null

        Component {
            id: refocusBlurFx
            MultiEffect {
                blurEnabled: true
                blur: root._refocus * 0.5
                blurMax: 16
            }
        }

        Text {
            width: parent.width
            readonly property string eyebrow: root.urgency === 2 ? I18n.tr("TIME SENSITIVE") : root.app
            text: eyebrow
            visible: eyebrow.length > 0 && (root.urgency === 2 || eyebrow !== root.summary)
            color: root.urgency === 2 ? root.t.accent : root.t.fg2
            font.pixelSize: 11
            font.weight: root.urgency === 2 ? Font.Bold : Font.DemiBold
            elide: Text.ElideRight
            maximumLineCount: 1
            horizontalAlignment: root.isRtl(text) ? Text.AlignRight : Text.AlignLeft
        }

        Text {
            width: parent.width
            text: root.summary
            visible: text.length > 0
            color: root.t.fg
            font.pixelSize: 14
            font.bold: true
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            horizontalAlignment: root.isRtl(text) ? Text.AlignRight : Text.AlignLeft
        }

        Text {
            width: parent.width
            text: root.body
            visible: text.length > 0
            color: root.t.fg
            opacity: 0.85
            font.pixelSize: 13
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            horizontalAlignment: root.isRtl(text) ? Text.AlignRight : Text.AlignLeft
        }
    }

    Text {
        anchors.top: parent.top
        anchors.topMargin: 14
        anchors.right: parent.right
        anchors.rightMargin: 14
        visible: root.showTime && text.length > 0
        text: root.relTime()
        color: root.t.fg2
        font.pixelSize: 12
    }

    Rectangle {
        x: -6
        y: -6
        z: 10
        width: 22
        height: 22
        radius: 11
        visible: root.showClose
        readonly property bool isDark: root.t.dark !== false
        color: closeMouse.containsMouse
            ? (isDark ? Qt.rgba(0.34, 0.34, 0.38, 0.94) : Qt.rgba(0.88, 0.88, 0.92, 0.96))
            : (isDark ? Qt.rgba(0.24, 0.24, 0.26, 0.88) : Qt.rgba(0.96, 0.96, 0.98, 0.92))
        border.width: 1
        border.color: isDark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.14)

        Behavior on color {
            ColorAnimation {
                duration: Theme.fast
            }
        }

        BarGlyph {
            anchors.centerIn: parent
            kind: "close"
            width: 10
            height: 10
            color: root.t.fg
        }

        MouseArea {
            id: closeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.closeClicked()
        }
    }
}
