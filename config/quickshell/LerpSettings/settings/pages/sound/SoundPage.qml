import QtQuick
import UI
import Quickshell
import Quickshell.Services.Pipewire
import LerpSystem
import "../.."
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Sound")
    description: I18n.tr("Output, input, alert sounds and per-application volume.")
    helpLabel: I18n.tr("Sound Help")

    readonly property var bar: ctx ? ctx.bar : null
    readonly property var outputs: bar ? bar.audioOutputs : []
    readonly property var inputs: bar ? bar.audioInputs : []
    readonly property var appKeys: bar ? bar.appAudioKeys : []
    readonly property bool hasOutput: !!(bar && bar.sink)
    readonly property bool hasInput: !!(bar && bar.micSource)

    property int tab: 0
    property string playerBin: "none"
    property bool hasPactl: false
    property real balance: 0
    property real alertVolume: 0.85
    property var alertSounds: []
    property int alertIndex: 0
    property int effectOutputIndex: 0

    readonly property var alertLabels: {
        if (page.alertSounds.length === 0) return [I18n.tr("Default")];
        var out = [];
        for (var i = 0; i < page.alertSounds.length; i++) out.push(page.alertSounds[i].label);
        return out;
    }

    readonly property var effectOutputLabels: {
        var out = [I18n.tr("Selected Sound Output Device")];
        for (var i = 0; i < page.outputs.length; i++) {
            var n = page.outputs[i];
            out.push(n.description || n.nickname || n.name || I18n.tr("Audio Output"));
        }
        return out;
    }

    readonly property var activeDevices: page.tab === 0 ? page.outputs : page.inputs

    function deviceTypeLabel(node) {
        if (!node) return I18n.tr("Built-in");
        var p = node.properties || {};
        var text = String((p["device.bus"] || "") + " " + (p["device.api"] || "") + " " + (node.name || "") + " " + (node.description || "")).toLowerCase();
        if (text.indexOf("bluez") >= 0 || text.indexOf("bluetooth") >= 0) return I18n.tr("Bluetooth");
        if (text.indexOf("usb") >= 0) return I18n.tr("USB");
        if (text.indexOf("hdmi") >= 0 || text.indexOf("displayport") >= 0) return I18n.tr("HDMI / DisplayPort");
        if (text.indexOf("pci") >= 0 || text.indexOf("alsa") >= 0 || text.indexOf("built-in") >= 0 || text.indexOf("analog") >= 0) return I18n.tr("Built-in");
        return I18n.tr("Audio");
    }

    function chooseDevice(node, output) {
        if (!node) return;
        if (output) Pipewire.preferredDefaultAudioSink = node;
        else Pipewire.preferredDefaultAudioSource = node;
    }

    function playAlert() {
        var item = page.alertSounds[page.alertIndex];
        var vol = Math.max(0.05, Math.min(1, page.alertVolume));
        var targetName = "";
        if (page.effectOutputIndex > 0 && page.effectOutputIndex - 1 < page.outputs.length) {
            var n = page.outputs[page.effectOutputIndex - 1];
            if (n && n.name) targetName = String(n.name);
        }
        if (item && item.path && page.playerBin === "pw-play") {
            var args = ["pw-play", "--volume=" + vol.toFixed(2)];
            if (targetName !== "") args.push("--target=" + targetName);
            args.push(item.path);
            Quickshell.execDetached(args);
        } else if (item && item.path && page.playerBin === "paplay") {
            var paArgs = ["paplay", "--volume=" + Math.round(vol * 65536)];
            if (targetName !== "") paArgs.push("--device=" + targetName);
            paArgs.push(item.path);
            Quickshell.execDetached(paArgs);
        } else if (page.playerBin === "canberra-gtk-play") {
            Quickshell.execDetached(["canberra-gtk-play", "-i", "bell"]);
        }
    }

    function applyBalance(b) {
        var clamped = Math.max(-1, Math.min(1, b));
        page.balance = clamped;
        if (!page.hasOutput || !page.hasPactl) return;
        balanceTimer.restart();
    }

    function commitBalance() {
        if (!page.hasOutput || !page.hasPactl) return;
        var clamped = Math.max(-1, Math.min(1, page.balance));
        SystemInfo.setSinkBalance(clamped);
    }

    function applyInfo(info) {
        if (!info) return;
        if (info.player !== undefined) page.playerBin = String(info.player);
        if (info.pulseAvailable !== undefined) page.hasPactl = info.pulseAvailable === true;
        else if (info.pactl !== undefined) page.hasPactl = info.pactl === "1";
        if (info.balance !== undefined) {
            var bv = Number(info.balance);
            if (isFinite(bv)) page.balance = Math.max(-1, Math.min(1, bv));
        }
        var rawSounds = (info.sounds && typeof info.sounds === "object" && typeof info.sounds.length === "number")
            ? info.sounds : [];
        var sounds = [], preferred = -1;
        for (var i = 0; i < rawSounds.length; i++) {
            var it = rawSounds[i];
            if (!it || !it.label || !it.path) continue;
            var lbl = String(it.label);
            var pth = String(it.path);
            if (preferred < 0 && (lbl === "Pop" || lbl === "Bell" || lbl === "Tink")) preferred = sounds.length;
            sounds.push({ label: lbl, path: pth });
        }
        page.alertSounds = sounds;
        page.alertIndex = preferred >= 0 ? preferred : 0;
    }

    function loadInfo() {
        SystemInfo.refreshSoundInfo();
    }

    Component.onCompleted: page.loadInfo()
    Component.onDestruction: SystemInfo.cancelPending()

    Connections {
        target: SystemInfo
        function onSoundInfoReady(info) {
            page.applyInfo(info);
        }
    }

    Timer {
        id: balanceTimer
        interval: 50
        onTriggered: page.commitBalance()
    }

    Section {
        title: I18n.tr("Sound Effects")

        Field {
            title: I18n.tr("Alert sound")
            Row {
                spacing: 6
                SPopUp {
                    anchors.verticalCenter: parent.verticalCenter
                    model: page.alertLabels
                    current: page.alertIndex
                    onActivated: i => { page.alertIndex = i; page.playAlert(); }
                }
                IconButton {
                    size: "small"
                    tip: I18n.tr("Play alert sound")
                    enabled: page.playerBin !== "none"
                    onClicked: page.playAlert()
                    Rectangle {
                        width: 20; height: 20; radius: 10
                        color: "transparent"
                        border.width: 1
                        border.color: Theme.colors.text2
                        WGlyph {
                            anchors.centerIn: parent
                            anchors.horizontalCenterOffset: 0.5
                            width: 10; height: 10
                            kind: "play"
                            color: Theme.colors.text
                        }
                    }
                }
            }
        }
        Field {
            title: I18n.tr("Play sound effects through")
            SPopUp {
                model: page.effectOutputLabels
                current: Math.min(page.effectOutputIndex, page.effectOutputLabels.length - 1)
                onActivated: i => { page.effectOutputIndex = i; }
            }
        }
        Field {
            title: I18n.tr("Alert volume")
            Row {
                spacing: 6
                WGlyph {
                    width: 14; height: 14
                    kind: "speaker"; level: 1
                    color: Theme.colors.text2
                    anchors.verticalCenter: parent.verticalCenter
                }
                Slider {
                    width: 196
                    from: 0; to: 1
                    value: page.alertVolume
                    label: I18n.tr("Alert volume")
                    onMoved: v => { page.alertVolume = v; }
                }
                WGlyph {
                    width: 14; height: 14
                    kind: "speaker"; level: 3
                    color: Theme.colors.text2
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
        Field {
            highlight: page.routeProps.focus === "sound.ui"
            title: I18n.tr("Play user interface sound effects")
            subtitle: I18n.tr("Includes feedback when volume is changed, notifications and screenshots")
            Toggle {
                checked: page.bar ? page.bar.uiSounds !== false : true
                onToggled: v => { if (page.ctx) page.ctx.setSystem("uiSounds", v); }
            }
        }
    }

    Label {
        header: true
        topPadding: 20
        text: I18n.tr("Output & Input")
    }

    Card {
        Item {
            width: parent.width
            height: 44
            Segmented {
                anchors.centerIn: parent
                model: [I18n.tr("Output"), I18n.tr("Input")]
                segWidth: Math.max(120, Math.floor((parent.width - 24) / 2))
                current: page.tab
                onPicked: i => { page.tab = i; }
            }
        }

        Divider {}

        Item {
            width: parent.width
            height: 28
            Label {
                x: Theme.control.inset
                anchors.verticalCenter: parent.verticalCenter
                width: implicitWidth
                text: I18n.tr("Name")
                font.pixelSize: Theme.type.footnote
                color: Theme.colors.text2
            }
            Label {
                anchors.right: parent.right
                anchors.rightMargin: Theme.control.inset
                anchors.verticalCenter: parent.verticalCenter
                width: implicitWidth
                text: I18n.tr("Type")
                font.pixelSize: Theme.type.footnote
                color: Theme.colors.text2
            }
        }

        Field {
            visible: page.activeDevices.length === 0
            title: page.tab === 0 ? I18n.tr("No audio output devices found") : I18n.tr("No audio input devices found")
            subtitle: I18n.tr("Connect a device or start PipeWire.")
        }

        Repeater {
            model: page.activeDevices
            delegate: Field {
                required property var modelData
                readonly property bool isOutput: page.tab === 0
                readonly property bool current: isOutput
                    ? (page.bar && page.bar.sink === modelData)
                    : (page.bar && page.bar.micSource === modelData)

                highlight: current || page.routeProps.focus === (isOutput ? "sound.output" : "sound.input")
                clickable: true
                title: modelData.description || modelData.nickname || modelData.name
                onClicked: page.chooseDevice(modelData, isOutput)

                Label {
                    width: implicitWidth
                    text: page.deviceTypeLabel(modelData)
                    color: current ? Theme.colors.text : Theme.colors.text2
                }
            }
        }
    }

    Card {
        Field {
            visible: page.tab === 0
            highlight: page.routeProps.focus === "sound.volume" || page.routeProps.focus === "sound.mute"
            title: I18n.tr("Output volume")
            subtitle: !page.hasOutput ? I18n.tr("No output device selected") : ""
            Column {
                spacing: 8
                Row {
                    spacing: 6
                    WGlyph {
                        width: 14; height: 14
                        kind: "speaker"; level: 1
                        color: Theme.colors.text2
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Slider {
                        width: 196
                        enabled: page.hasOutput
                        value: page.bar && !page.bar.muted && page.bar.volume !== undefined ? Number(page.bar.volume) : 0
                        label: I18n.tr("Output volume")
                        onMoved: v => { if (page.bar) page.bar.setVolume(v); }
                    }
                    WGlyph {
                        width: 14; height: 14
                        kind: "speaker"; level: 3
                        color: Theme.colors.text2
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                Checkbox {
                    anchors.right: parent.right
                    enabled: page.hasOutput
                    text: I18n.tr("Mute")
                    checked: page.bar ? page.bar.muted === true : false
                    onToggled: v => { if (page.bar && page.bar.muted !== v) page.bar.toggleMute(); }
                }
            }
        }
        Field {
            visible: page.tab === 0
            title: I18n.tr("Balance")
            Slider {
                width: 236
                enabled: page.hasOutput && page.hasPactl
                from: -1; to: 1
                value: page.balance
                leftLabel: I18n.tr("Left")
                rightLabel: I18n.tr("Right")
                label: I18n.tr("Balance")
                onMoved: v => page.applyBalance(v)
            }
        }

        Field {
            visible: page.tab === 1
            highlight: page.routeProps.focus === "sound.input"
            title: I18n.tr("Input volume")
            subtitle: !page.hasInput ? I18n.tr("No microphone selected") : ""
            Column {
                spacing: 8
                Row {
                    spacing: 6
                    WGlyph {
                        width: 14; height: 14
                        kind: "mic"; level: 1
                        color: Theme.colors.text2
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Slider {
                        width: 196
                        enabled: page.hasInput
                        value: page.bar && !page.bar.micMuted && page.bar.micVolume !== undefined ? Number(page.bar.micVolume) : 0
                        label: I18n.tr("Input volume")
                        onMoved: v => { if (page.bar) page.bar.setMicVolume(v); }
                    }
                    WGlyph {
                        width: 14; height: 14
                        kind: "mic"; level: 3
                        color: Theme.colors.text2
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                Checkbox {
                    anchors.right: parent.right
                    enabled: page.hasInput
                    text: I18n.tr("Mute")
                    checked: page.bar ? page.bar.micMuted === true : false
                    onToggled: v => { if (page.bar && page.bar.micMuted !== v) page.bar.toggleMicMute(); }
                }
            }
        }
    }

    Section {
        visible: page.appKeys.length > 0
        title: I18n.tr("Applications")

        Repeater {
            model: page.appKeys
            delegate: Field {
                required property var modelData
                highlight: page.routeProps.focus === "sound.apps"
                readonly property var app: page.bar ? page.bar.appByKey(modelData) : null

                title: app ? app.name : ""
                subtitle: app && app.muted ? I18n.tr("Muted") : I18n.tr("Playing")
                Slider {
                    width: 180
                    resetValue: 1.0
                    value: app ? app.volume : 0
                    onMoved: v => { if (page.bar && app) page.bar.setAppVolume(app, v); }
                }
            }
        }
    }
}
