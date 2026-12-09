import QtQuick
import UI
import LerpSystem
import "../.."
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Audio")
    description: I18n.tr("Mono audio and visual alerts.")
    helpLabel: I18n.tr("Audio accessibility help")
    helpUrl: "https://wiki.archlinux.org/title/PipeWire"

    property bool statusChecked: false
    property bool audioAvailable: false
    property bool monoActive: false
    property bool audioBusy: false
    property string audioError: ""
    property bool gsettingsAvailable: false
    property bool visualBell: false

    function applyAudioStatus(st) {
        if (st) {
            page.audioAvailable = st.audioAvailable === true || st.audio === "1";
            page.monoActive = st.monoActive === true || st.mono === "1";
        } else {
            page.audioAvailable = false;
            page.monoActive = false;
        }
        page.statusChecked = true;
    }

    function refreshStatus() {
        page.gsettingsAvailable = GSettingsBridge.available
            && GSettingsBridge.hasKey("org.gnome.desktop.wm.preferences", "visual-bell");
        if (page.gsettingsAvailable) {
            page.visualBell = GSettingsBridge.get("org.gnome.desktop.wm.preferences", "visual-bell", false) === true;
        } else {
            page.visualBell = false;
        }
        SystemInfo.refreshAudioA11yStatus();
    }

    function setMono(on) {
        if (!page.audioAvailable || page.audioBusy) return;
        page.audioError = "";
        page.audioBusy = true;
        var ok = SystemInfo.setMonoAudio(on);
        page.audioBusy = false;
        if (ok) {
            page.monoActive = on;
        } else {
            page.audioError = I18n.tr("Could not change mono audio state.");
            page.refreshStatus();
        }
    }

    function setFlash(on) {
        page.visualBell = on;
        if (!page.gsettingsAvailable) return;
        GSettingsBridge.set("org.gnome.desktop.wm.preferences", "visual-bell", on);
        if (GSettingsBridge.hasKey("org.gnome.desktop.wm.preferences", "visual-bell-type"))
            GSettingsBridge.set("org.gnome.desktop.wm.preferences", "visual-bell-type", "fullscreen-flash");
    }

    Component.onCompleted: {
        if (GSettingsBridge.available)
            GSettingsBridge.watchSchema("org.gnome.desktop.wm.preferences");
        page.refreshStatus();
    }
    Component.onDestruction: SystemInfo.cancelPending()

    Connections {
        target: SystemInfo
        function onAudioA11yStatusReady(status) {
            page.applyAudioStatus(status);
        }
    }

    Connections {
        target: GSettingsBridge
        function onKeyChanged(schema, key, value) {
            if (schema === "org.gnome.desktop.wm.preferences" && key === "visual-bell")
                page.visualBell = value === true;
        }
    }

    Card {
        Field {
            title: I18n.tr("Flash the screen when an alert sound occurs")
            subtitle: page.gsettingsAvailable || !page.statusChecked
                      ? I18n.tr("Uses visual bell for supported apps and terminals.")
                      : I18n.tr("Requires GSettings (org.gnome.desktop.wm.preferences).")
            Toggle {
                label: I18n.tr("Flash the screen when an alert sound occurs")
                enabled: page.gsettingsAvailable
                checked: page.visualBell
                onToggled: v => page.setFlash(v)
            }
        }
        Field {
            title: I18n.tr("Play stereo audio as mono")
            subtitle: page.audioAvailable
                      ? (page.audioError !== ""
                         ? page.audioError
                         : (page.monoActive
                            ? I18n.tr("Active via PipeWire mono remap sink (lerp_a11y_mono).")
                            : I18n.tr("Combines left and right channels into a single mono output.")))
                      : (page.statusChecked
                         ? I18n.tr("PipeWire / PulseAudio (pactl) is unavailable in this session.")
                         : I18n.tr("Checking audio session\u2026"))
            Toggle {
                label: I18n.tr("Play stereo audio as mono")
                enabled: page.audioAvailable && !page.audioBusy
                checked: page.monoActive
                onToggled: v => page.setMono(v)
            }
        }
    }

    Card {
        Field {
            title: I18n.tr("Sound settings")
            subtitle: I18n.tr("System volume, alert sounds and output balance can be adjusted in Sound settings.")
            Button {
                text: I18n.tr("Sound Settings\u2026")
                onClicked: if (page.ctx) page.ctx.push("sound")
            }
        }
    }
}
