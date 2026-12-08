import QtQuick
import UI
import Quickshell.Io
import "../.."
import "../../PageHelpers.js" as Helpers
import LerpCore
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Read & Speak")
    description: I18n.tr("Screen reader and spoken content.")
    helpLabel: I18n.tr("Read & Speak help")
    helpUrl: "https://wiki.archlinux.org/title/Orca"

    readonly property string speechHelper: Paths.asset("a11y-speech.sh")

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

    function parseStatus(raw) {
        var kv = Helpers.parseKeyValues(raw);
        if ("has_orca" in kv) page.hasOrca = kv.has_orca === "1";
        if ("screen_reader" in kv) page.screenReaderOn = kv.screen_reader === "1";
        if ("has_spd" in kv) page.hasSpd = kv.has_spd === "1";
        if ("has_espeak" in kv) page.hasEspeak = kv.has_espeak === "1";
        if ("engine" in kv) page.ttsEngine = kv.engine;
        if ("speak_selection" in kv) page.speakSelectionOn = kv.speak_selection === "1";
        var r = parseInt(kv.rate, 10);
        if (isFinite(r) && r >= 80 && r <= 320) page.speechRate = r;
        if (kv.voice) page.selectedVoice = kv.voice;
        if (kv.voices) {
            var list = kv.voices.split(",").filter(s => s.length > 0);
            if (list.length > 0) page.voices = list;
        }
        page.statusChecked = true;
    }

    function toggleOrca(on) {
        page.screenReaderOn = on;
        orcaProc.enqueue(["sh", page.speechHelper, "orca", on ? "1" : "0"], "orca");
    }

    function saveSpeech(key, val) {
        saveProc.enqueue(["sh", page.speechHelper, "save", key, String(val)], String(key));
    }

    function speak(mode) {
        page.speakError = "";
        speakProc.command = ["sh", page.speechHelper, "speak", mode];
        speakProc.running = true;
    }

    Component.onCompleted: statusProc.running = true

    Process {
        id: statusProc
        command: ["sh", page.speechHelper, "status"]
        stdout: StdioCollector { onStreamFinished: page.parseStatus(text) }
        onExited: page.statusChecked = true
    }

    QueuedProcess { id: orcaProc }
    QueuedProcess { id: saveProc }
    Process {
        id: speakProc
        command: []
        stderr: StdioCollector {
            onStreamFinished: {
                var err = String(text || "").trim();
                if (err !== "") page.speakError = err;
            }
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
                subtitle: I18n.tr("Use lerp-a11y orca to launch Orca, or bind a11y-speech.sh speak selection to a shortcut.")
            }
        }
    }
}
