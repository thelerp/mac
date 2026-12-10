import QtQuick
import UI
import "../.."
import LerpCore.I18n
import LerpSettingsBackend

PageBase {
    id: page
    title: I18n.tr("Read & Speak")
    description: I18n.tr("Screen reader and spoken content.")
    helpLabel: I18n.tr("Read & Speak help")
    helpUrl: "https://wiki.archlinux.org/title/Orca"

    property bool statusChecked: false
    property bool hasOrca: false
    property bool screenReaderOn: false
    property bool hasSpd: false
    property bool hasEspeak: false
    readonly property bool hasTts: page.hasSpd || page.hasEspeak
    property string ttsEngine: ""
    property var voices: [I18n.tr("Default")]
    property string selectedVoice: "default"
    property bool speakSelectionOn: false
    property int speechRate: 175
    property string speakError: ""

    readonly property int voiceIndex: Math.max(0, page.voices.indexOf(page.selectedVoice))

    function applyStatus(info) {
        var st = info || ({});
        page.hasOrca = st.hasOrca === true;
        page.screenReaderOn = st.screenReader === true;
        page.hasSpd = st.hasSpd === true;
        page.hasEspeak = st.hasEspeak === true;
        page.ttsEngine = String(st.engine || "");
        page.speakSelectionOn = st.speakSelection === true;
        var r = Number(st.rate);
        if (isFinite(r) && r >= 80 && r <= 320) page.speechRate = Math.round(r);
        if (st.voice) page.selectedVoice = String(st.voice);
        if (st.voices && typeof st.voices === "object" && typeof st.voices.length === "number" && st.voices.length > 0) {
            var nextVoices = [];
            for (var i = 0; i < st.voices.length; i++)
                nextVoices.push(String(st.voices[i]));
            page.voices = nextVoices;
        }
        page.statusChecked = true;
    }

    function refreshStatus() {
        A11yBridge.refreshSpeechStatus();
    }

    function toggleOrca(on) {
        page.screenReaderOn = on;
        if (!A11yBridge.setOrca(on))
            page.refreshStatus();
    }

    function saveSpeech(key, val) {
        if (!A11yBridge.saveSpeech(String(key), String(val)))
            page.refreshStatus();
    }

    function speak(mode) {
        page.speakError = "";
        A11yBridge.speak(mode);
    }

    Component.onCompleted: page.refreshStatus()
    Component.onDestruction: A11yBridge.cancelPending()

    Connections {
        target: A11yBridge
        function onSpeechStatusReady(status) {
            page.applyStatus(status);
        }
        function onSpeakFinished(ok, error) {
            if (!ok) page.speakError = String(error || "").trim();
        }
    }

    Card {
        PaneHeaderRow {
            wg: "speech"
            c1: Theme.glyph.c1
            c2: Theme.glyph.c2
            title: I18n.tr("Screen Reader")
            description: page.hasOrca
                         ? I18n.tr("Orca provides spoken and braille descriptions of items on the screen and allows control through the keyboard.")
                         : I18n.tr("Orca provides spoken and braille descriptions of items on the screen. Install the orca package to enable it.")
            Toggle {
                large: true
                label: I18n.tr("Screen Reader")
                enabled: page.hasOrca
                checked: page.screenReaderOn
                onToggled: v => page.toggleOrca(v)
            }
        }
        Divider {
            visible: page.statusChecked && !page.hasOrca
            x: Theme.control.inset
            width: parent.width - 2 * Theme.control.inset
        }
        StatusRow {
            visible: page.statusChecked && !page.hasOrca
            variant: "warning"
            title: I18n.tr("Orca is not installed")
            subtitle: I18n.tr("Install orca (and speech-dispatcher) with your package manager to use the screen reader.")
        }
    }

    Card {
        Field {
            title: I18n.tr("Speak selection")
            subtitle: page.hasTts
                      ? I18n.tr("Hear selected text spoken aloud using ") + page.ttsEngine + "."
                      : I18n.tr("Install speech-dispatcher (spd-say) or espeak-ng to speak selected text.")
            Row {
                spacing: 10
                Toggle {
                    anchors.verticalCenter: parent.verticalCenter
                    label: I18n.tr("Speak selection")
                    enabled: page.hasTts
                    checked: page.speakSelectionOn
                    onToggled: v => {
                        page.speakSelectionOn = v;
                        page.saveSpeech("speak_selection", v ? "1" : "0");
                    }
                }
                InfoButton {
                    anchors.verticalCenter: parent.verticalCenter
                    label: I18n.tr("Speak selection options")
                    onClicked: speechSheet.open()
                }
            }
        }
    }

    Card {
        Field {
            title: I18n.tr("System voice")
            subtitle: page.hasTts
                      ? I18n.tr("Engine: ") + page.ttsEngine
                      : I18n.tr("No speech synthesiser installed (speech-dispatcher or espeak-ng).")
            Row {
                spacing: 10
                SPopUp {
                    anchors.verticalCenter: parent.verticalCenter
                    label: I18n.tr("System voice")
                    enabled: page.hasTts && page.voices.length > 0
                    opacity: enabled ? 1 : 0.45
                    model: page.voices
                    current: page.voiceIndex
                    onActivated: i => {
                        if (i >= 0 && i < page.voices.length) {
                            page.selectedVoice = page.voices[i];
                            page.saveSpeech("voice", page.selectedVoice);
                        }
                    }
                }
                InfoButton {
                    anchors.verticalCenter: parent.verticalCenter
                    label: I18n.tr("System voice details")
                    onClicked: speechSheet.open()
                }
            }
        }
        Field {
            title: I18n.tr("Speaking rate")
            subtitle: page.speechRate + " " + I18n.tr("wpm")
            Slider {
                width: 200
                label: I18n.tr("Speaking rate")
                enabled: page.hasTts
                opacity: enabled ? 1 : 0.45
                from: 80
                to: 320
                stepSize: 10
                resetValue: 175
                leftLabel: I18n.tr("Slow")
                rightLabel: I18n.tr("Fast")
                value: page.speechRate
                onMoved: v => {
                    var r = Math.round(v / 10) * 10;
                    page.speechRate = r;
                    page.saveSpeech("rate", r);
                }
            }
        }
        Field {
            title: I18n.tr("Voice preview")
            subtitle: page.speakError !== ""
                      ? page.speakError
                      : I18n.tr("Play a short sample or read the current Wayland selection.")
            Row {
                spacing: 8
                Button {
                    text: I18n.tr("Speak Selection")
                    enabled: page.hasTts
                    onClicked: page.speak("selection")
                }
                Button {
                    text: I18n.tr("Test Voice")
                    enabled: page.hasTts
                    onClicked: page.speak("sample")
                }
            }
        }
    }

    Sheet {
        id: speechSheet
        title: I18n.tr("Speech Options")
        primaryText: I18n.tr("Done")

        Card {
            Field {
                title: I18n.tr("Screen reader")
                subtitle: page.hasOrca
                          ? I18n.tr("Orca is installed and toggled through org.gnome.desktop.a11y.applications.")
                          : I18n.tr("Orca is not installed. Install package: orca.")
            }
            Field {
                title: I18n.tr("Speech synthesis")
                subtitle: page.hasTts
                          ? I18n.tr("Using ") + page.ttsEngine + " (" + page.selectedVoice + ", " + page.speechRate + " wpm)."
                          : I18n.tr("Install speech-dispatcher (spd-say) or espeak-ng.")
            }
            Field {
                title: I18n.tr("Command-line helper")
                subtitle: I18n.tr("Use lerp-a11y orca to launch Orca, or configure Read and Speak shortcuts in Keyboard settings.")
            }
        }
    }
}
