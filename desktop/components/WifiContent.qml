pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import UI
import Lerp.Core
import "QrCode.js" as QrCode

Column {
    id: wifiCol
    required property var host
    required property var panel
    property var pp: null

    property bool otherExpanded: false
    property bool qrVisible: false
    property string qrPayload: ""
    property string qrSsid: ""
    property string qrError: ""

    readonly property var activeNet: {
        for (var i = 0; i < knownNets.length; i++)
            if (knownNets[i] && knownNets[i].inUse) return knownNets[i];
        return null;
    }

    onVisibleChanged: if (!visible && qrVisible) { qrVisible = false; qrPayload = ""; }
    onActiveNetChanged: {
        if (!qrVisible) return;
        if (!activeNet || String(activeNet.ssid || "") !== qrSsid) {
            qrVisible = false;
            qrPayload = "";
        }
    }

    function toggleWifiQr() {
        if (qrVisible) {
            qrVisible = false;
            qrPayload = "";
            return;
        }
        var net = activeNet;
        if (!net || !net.ssid) return;
        qrSsid = String(net.ssid);
        qrError = "";
        qrPayload = "";
        qrVisible = true;
        if (!net.secure) {
            qrPayload = QrCode.wifiPayload(qrSsid, "", "nopass");
            return;
        }
        if (!pskProc.running) {
            pskProc.command = ["nmcli", "-s", "-g", "802-11-wireless-security.psk", "connection", "show", "--", qrSsid];
            pskProc.running = true;
        }
    }

    Process {
        id: pskProc
        stdout: StdioCollector {
            onStreamFinished: {
                var psk = text.replace(/\r?\n$/, "");
                if (psk !== "") {
                    wifiCol.qrPayload = QrCode.wifiPayload(wifiCol.qrSsid, psk, "WPA");
                    wifiCol.qrError = "";
                } else {
                    wifiCol.qrError = I18n.tr("Password unavailable for this network");
                }
            }
        }
        onExited: code => {
            if (code !== 0 && wifiCol.qrPayload === "")
                wifiCol.qrError = I18n.tr("Could not read Wi-Fi password");
        }
    }

    readonly property string demiFont: host.fontForWeight(Font.DemiBold, pp.fam)
    readonly property string normalFont: host.fontForWeight(Font.Normal, pp.fam)
    readonly property var allNets: host.wifiNets || []
    readonly property var knownNets: allNets.filter(function (n) { return n.inUse || n.saved; })
    readonly property var otherNets: allNets.filter(function (n) { return !n.inUse && !n.saved; })
    function sigLevel(sig) { return sig > 66 ? 3 : (sig > 33 ? 2 : 1); }

    component NetworkRow: Item {
        id: nrow
        required property var net
        property bool busy: false
        width: parent.width
        height: 36
        Rectangle { anchors.fill: parent; radius: 10; color: wifiCol.pp.hover; visible: nma.containsMouse }
        Rectangle {
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            width: 26; height: 26; radius: 13
            color: nrow.net.inUse ? "white" : (wifiCol.pp.dark ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(0, 0, 0, 0.10))
            BarGlyph {
                anchors.centerIn: parent
                width: 14; height: 14
                kind: "wifi"
                level: wifiCol.sigLevel(nrow.net.signal)
                color: nrow.net.inUse ? wifiCol.host.accent : wifiCol.pp.fg
            }
        }
        Text {
            x: 42
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 42 - (nrow.busy ? 82 : 28)
            elide: Text.ElideRight
            text: nrow.net.ssid
            color: wifiCol.pp.fg
            font.family: wifiCol.normalFont
            font.pixelSize: 13
        }
        Text {
            visible: nrow.busy
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.tr("Connecting\u2026")
            color: wifiCol.pp.fg2
            font.family: wifiCol.normalFont
            font.pixelSize: 12
        }
        BarGlyph {
            visible: !nrow.busy && nrow.net.secure
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 12; height: 12
            kind: "lock"
            color: wifiCol.pp.fg2
        }
        MouseArea {
            id: nma
            anchors.fill: parent
            hoverEnabled: true
            enabled: !nrow.busy
            onClicked: wifiCol.panel.wifiPick(nrow.net)
        }
    }

    component ActionRow: Item {
        id: arow
        property string label: ""
        signal triggered()
        width: parent.width
        height: 28
        Rectangle { anchors.fill: parent; radius: 10; color: wifiCol.pp.hover; visible: ama.containsMouse }
        Text {
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            text: arow.label
            color: wifiCol.pp.fg
            font.family: wifiCol.normalFont
            font.pixelSize: 13
        }
        MouseArea {
            id: ama
            anchors.fill: parent
            hoverEnabled: true
            onClicked: arow.triggered()
        }
    }

    // Auto-expand Other Networks when a password prompt targets one of them.
    Connections {
        target: wifiCol.panel
        function onWifiPromptChanged() {
            var p = wifiCol.panel ? wifiCol.panel.wifiPrompt : "";
            if (!p) return;
            var others = wifiCol.otherNets || [];
            for (var i = 0; i < others.length; i++) {
                if (others[i].ssid === p) {
                    wifiCol.otherExpanded = true;
                    return;
                }
            }
        }
    }
    onAllNetsChanged: {
        if (!wifiCol.panel) return;
        if ((wifiCol.knownNets || []).length === 0 && (wifiCol.otherNets || []).length > 0 && wifiCol.panel.wifiPrompt !== "")
            wifiCol.otherExpanded = true;
    }

    width: parent ? parent.width : 294
    spacing: 0

    Item {
        width: parent.width
        height: 30
        Text {
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.tr("Wi-Fi")
            color: wifiCol.pp.fg
            font.family: wifiCol.demiFont
            font.pixelSize: 14
            font.weight: Font.DemiBold
        }
        PSwitch {
            host: wifiCol.host
            t: wifiCol.pp
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            checked: host.wifiOn
            onToggled: host.toggleWifi()
        }
    }

    Item { width: 1; height: 5 }
    Rectangle { x: 8; width: parent.width - 16; height: 1; color: wifiCol.pp.sep }

    Item {
        visible: wifiCol.host.wifiOn && wifiCol.knownNets.length > 0
        width: parent.width
        height: 24
        Text {
            x: 8
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 3
            text: wifiCol.knownNets.length === 1 ? I18n.tr("Known Network") : I18n.tr("Known Networks")
            color: wifiCol.pp.fg2
            font.family: wifiCol.demiFont
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
    }

    Column {
        visible: wifiCol.host.wifiOn && wifiCol.knownNets.length > 0
        width: parent.width
        spacing: 2
        Repeater {
            model: wifiCol.knownNets
            delegate: NetworkRow {
                required property var modelData
                width: wifiCol.width
                net: modelData
                busy: wifiCol.host.wifiBusy === modelData.ssid
            }
        }
    }

    Item { visible: wifiCol.host.wifiOn && wifiCol.knownNets.length > 0; width: 1; height: 5 }
    Rectangle { visible: wifiCol.host.wifiOn && wifiCol.knownNets.length > 0; x: 8; width: parent.width - 16; height: 1; color: wifiCol.pp.sep }

    Item { visible: wifiCol.host.wifiOn; width: 1; height: 3 }
    Item {
        visible: wifiCol.host.wifiOn
        width: parent.width
        height: 28
        Rectangle { anchors.fill: parent; radius: 10; color: wifiCol.pp.hover; visible: otherHdrMa.containsMouse }
        Text {
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.tr("Other Networks")
            color: wifiCol.pp.fg2
            font.family: wifiCol.demiFont
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
        BarGlyph {
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 10; height: 10
            kind: "chevR"
            color: wifiCol.pp.fg2
            rotation: wifiCol.otherExpanded ? 90 : 0
            Behavior on rotation { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
        }
        MouseArea {
            id: otherHdrMa
            anchors.fill: parent
            hoverEnabled: true
            onClicked: {
                wifiCol.otherExpanded = !wifiCol.otherExpanded;
                if (wifiCol.otherExpanded) wifiCol.host.scanWifi();
            }
        }
    }

    Item {
        id: otherSection
        visible: wifiCol.host.wifiOn && wifiCol.otherExpanded
        width: parent.width
        height: visible ? otherInner.height : 0
        clip: true

        Column {
            id: otherInner
            width: parent.width
            spacing: 2

            Text {
                visible: wifiCol.otherNets.length === 0
                width: parent.width
                height: 32
                leftPadding: 8
                verticalAlignment: Text.AlignVCenter
                text: wifiCol.host.wifiScanning ? I18n.tr("Searching\u2026") : I18n.tr("No networks found")
                color: wifiCol.pp.fg2
                font.family: wifiCol.normalFont
                font.pixelSize: 12
            }

            Flickable {
                id: wifiFlick
                visible: wifiCol.otherNets.length > 0
                width: parent.width
                height: Math.min(wifiList.height, 220)
                contentWidth: width
                contentHeight: wifiList.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: wifiList
                    width: wifiFlick.width
                    spacing: 2
                    Repeater {
                        model: wifiCol.otherNets
                        delegate: Column {
                            id: nr
                            required property var modelData
                            readonly property bool busy: wifiCol.host.wifiBusy === modelData.ssid
                            readonly property bool prompting: wifiCol.panel.wifiPrompt === modelData.ssid
                            width: wifiList.width

                            NetworkRow {
                                net: nr.modelData
                                busy: nr.busy
                                height: 34
                            }

                            Item {
                                visible: nr.prompting
                                width: parent.width
                                height: 38
                                Rectangle {
                                    x: 8; y: 3
                                    width: parent.width - 16; height: 30; radius: 9
                                    color: wifiCol.pp.btnOff
                                }
                                Text {
                                    x: 18; y: 3; height: 30
                                    verticalAlignment: Text.AlignVCenter
                                    visible: pw.text === ""
                                    text: I18n.tr("Password")
                                    color: wifiCol.pp.fg3
                                    font.family: wifiCol.normalFont
                                    font.pixelSize: 12
                                }
                                TextInput {
                                    id: pw
                                    x: 18; y: 3
                                    width: parent.width - 18 - 54; height: 30
                                    verticalAlignment: TextInput.AlignVCenter
                                    clip: true
                                    echoMode: TextInput.Password
                                    color: wifiCol.pp.fg
                                    selectionColor: wifiCol.host.accent
                                    selectedTextColor: "white"
                                    font.family: wifiCol.normalFont
                                    font.pixelSize: 12
                                    onVisibleChanged: if (visible) { text = ""; forceActiveFocus(); }
                                    Component.onCompleted: if (visible) { text = ""; forceActiveFocus(); }
                                    Keys.onPressed: event => {
                                        if (event.key === Qt.Key_Escape) { wifiCol.panel.wifiPrompt = ""; event.accepted = true; }
                                        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                            wifiCol.panel.wifiSubmit(nr.modelData.ssid, text); event.accepted = true;
                                        }
                                    }
                                }
                                Text {
                                    anchors.right: parent.right
                                    anchors.rightMargin: 16
                                    y: 3; height: 30
                                    verticalAlignment: Text.AlignVCenter
                                    text: I18n.tr("Join")
                                    color: pw.text.length > 0 ? wifiCol.host.accent : wifiCol.pp.fg3
                                    font.family: wifiCol.demiFont
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    MouseArea {
                                        anchors.fill: parent; anchors.margins: -6
                                        onClicked: wifiCol.panel.wifiSubmit(nr.modelData.ssid, pw.text)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            ActionRow {
                label: I18n.tr("Other\u2026")
                onTriggered: { wifiCol.panel.pop = ""; wifiCol.host.openSettings("wifi"); }
            }
        }
    }

    ActionRow {
        visible: wifiCol.host.wifiOn && wifiCol.activeNet !== null
        label: wifiCol.qrVisible ? I18n.tr("Hide Wi-Fi QR") : I18n.tr("Share Wi-Fi QR")
        onTriggered: wifiCol.toggleWifiQr()
    }

    Item {
        visible: wifiCol.host.wifiOn && wifiCol.qrVisible && wifiCol.activeNet !== null
        width: parent.width
        height: visible ? qrCol.implicitHeight + 12 : 0
        Column {
            id: qrCol
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 6
            spacing: 6
            QrView {
                visible: wifiCol.qrPayload !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                width: 152
                height: 152
                text: wifiCol.qrPayload
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                font.family: wifiCol.normalFont
                font.pixelSize: 11
                color: wifiCol.qrError !== "" ? "#FF6961" : wifiCol.pp.fg2
                text: wifiCol.qrError !== ""
                    ? wifiCol.qrError
                    : (wifiCol.qrPayload !== "" ? I18n.tr("Scan to join ") + wifiCol.qrSsid : I18n.tr("Loading\u2026"))
            }
        }
    }

    Text {
        visible: wifiCol.host.wifiError !== ""
        width: parent.width
        leftPadding: 8; rightPadding: 8
        topPadding: 3; bottomPadding: 3
        wrapMode: Text.WordWrap
        text: wifiCol.host.wifiError
        color: "#FF6961"
        font.family: wifiCol.normalFont
        font.pixelSize: 12
    }

    PopoverSettingsFooter {
        width: parent.width
        host: wifiCol.host
        panel: wifiCol.panel
        pp: pp
        fontFamily: wifiCol.normalFont
        showDivider: host.wifiOn
        topGap: 3
        label: I18n.tr("Wi-Fi Settings\u2026")
        settingsPage: "wifi"
    }
}
