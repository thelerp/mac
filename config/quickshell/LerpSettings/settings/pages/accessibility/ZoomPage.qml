import QtQuick
import UI
import Quickshell.Io
import "../.."
import "../../PageHelpers.js" as Helpers
import LerpCore
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Zoom")
    description: I18n.tr("Magnify the screen around the pointer.")
    helpLabel: I18n.tr("Zoom help")
    helpUrl: "https://wiki.hypr.land/Configuring/Variables/#cursor"

    readonly property string hyprHelper: Paths.asset("a11y-hypr.sh")
    property bool statusChecked: false
    property bool hyprAvailable: false
    property real zoomFactor: 1.0
    property bool zoomRigid: false
    property bool zoomKbd: false
    property bool zoomScroll: false
    property string zoomMod: "CTRL"
    property string actionError: ""

    readonly property var modKeys: ["CTRL", "ALT", "SUPER"]
    readonly property var modLabels: [I18n.tr("Control"), I18n.tr("Alt"), I18n.tr("Super")]
    readonly property int modIndex: Math.max(0, modKeys.indexOf(page.zoomMod))

    function parseStatus(raw) {
        var kv = Helpers.parseKeyValues(raw);
        if ("hypr" in kv) page.hyprAvailable = kv.hypr === "1";
        var f = parseFloat(kv.zoom);
        if (isFinite(f) && f >= 1.0) page.zoomFactor = Math.round(f * 100) / 100;
        if ("zoom_rigid" in kv) page.zoomRigid = kv.zoom_rigid === "1";
        if ("zoom_kbd" in kv) page.zoomKbd = kv.zoom_kbd === "1";
        if ("zoom_scroll" in kv) page.zoomScroll = kv.zoom_scroll === "1";
        if (page.modKeys.indexOf(kv.zoom_mod) >= 0) page.zoomMod = kv.zoom_mod;
        page.statusChecked = true;
    }

    function runAction(args) {
        page.actionError = "";
        var key = Array.isArray(args) && args.length > 0 ? String(args[0]) : "";
        actProc.enqueue(["sh", page.hyprHelper].concat(args), key);
    }

    function applyZoom(v) {
        var clamped = Math.max(1.0, Math.min(5.0, Math.round(v * 20) / 20));
        page.zoomFactor = clamped;
        page.runAction(["zoom-set", clamped.toFixed(2)]);
    }

    function applyBinds(kbd, scroll, mod) {
        page.zoomKbd = kbd;
        page.zoomScroll = scroll;
        page.zoomMod = mod;
        page.runAction(["zoom-binds", kbd ? "1" : "0", scroll ? "1" : "0", mod]);
    }

    function applyRigid(rigid) {
        page.zoomRigid = rigid;
        page.runAction(["zoom-rigid", rigid ? "1" : "0"]);
    }

    Component.onCompleted: statusProc.running = true

    Process {
        id: statusProc
        command: ["sh", page.hyprHelper, "status"]
        stdout: StdioCollector { onStreamFinished: page.parseStatus(text) }
        onExited: page.statusChecked = true
    }

    QueuedProcess {
        id: actProc
        onFinished: (code, stdoutText, stderrText) => {
            var err = String(stderrText || "").trim();
            if (err !== "") page.actionError = err;
        }
    }

    Card {
        Field {
            title: I18n.tr("Use keyboard shortcuts to zoom")
            subtitle: I18n.tr("Toggle zoom: Alt+Super+8<br>Zoom in: Alt+Super+=<br>Zoom out: Alt+Super+-")
            Toggle {
                label: I18n.tr("Use keyboard shortcuts to zoom")
                enabled: page.hyprAvailable
                checked: page.zoomKbd
                onToggled: v => page.applyBinds(v, page.zoomScroll, page.zoomMod)
            }
        }
        Field {
            title: I18n.tr("Use scroll gesture with modifier keys to zoom")
            Toggle {
                label: I18n.tr("Use scroll gesture with modifier keys to zoom")
                enabled: page.hyprAvailable
                checked: page.zoomScroll
                onToggled: v => page.applyBinds(page.zoomKbd, v, page.zoomMod)
            }
        }
        Field {
            title: I18n.tr("Modifier key for scroll gesture")
            SPopUp {
                variant: "button"
                width: 150
                label: I18n.tr("Modifier key for scroll gesture")
                enabled: page.hyprAvailable
                opacity: enabled ? 1 : 0.45
                model: page.modLabels
                current: page.modIndex
                onActivated: i => page.applyBinds(page.zoomKbd, page.zoomScroll, page.modKeys[i])
            }
        }
        Field {
            title: I18n.tr("Zoom style")
            subtitle: page.zoomRigid
                      ? I18n.tr("Keeps the pointer centred while zoomed (cursor:zoom_rigid).")
                      : ""
            SPopUp {
                label: I18n.tr("Zoom style")
                enabled: page.hyprAvailable
                opacity: enabled ? 1 : 0.45
                model: [I18n.tr("Full Screen"), I18n.tr("Picture-in-picture")]
                current: page.zoomRigid ? 1 : 0
                onActivated: i => page.applyRigid(i === 1)
            }
        }
        Field {
            title: I18n.tr("Zoom factor")
            subtitle: !page.hyprAvailable && page.statusChecked
                      ? I18n.tr("Compositor socket unavailable.")
                      : (page.actionError !== "" ? page.actionError : (page.zoomFactor.toFixed(2) + "\u00d7"))
            Slider {
                width: 200
                label: I18n.tr("Zoom factor")
                enabled: page.hyprAvailable
                opacity: enabled ? 1 : 0.45
                from: 1.0
                to: 5.0
                stepSize: 0.25
                resetValue: 1.0
                leftLabel: "1\u00d7"
                rightLabel: "5\u00d7"
                value: page.zoomFactor
                onMoved: v => page.applyZoom(v)
            }
        }
        Field {
            title: ""
            Button {
                text: I18n.tr("Advanced\u2026")
                onClicked: advancedSheet.open()
            }
        }
    }

    Sheet {
        id: advancedSheet
        title: I18n.tr("Zoom Options")
        primaryText: I18n.tr("Done")

        Card {
            Field {
                title: I18n.tr("Current zoom level")
                subtitle: page.hyprAvailable
                          ? (page.zoomFactor.toFixed(2) + "\u00d7 (cursor:zoom_factor)")
                          : I18n.tr("Unavailable (no active compositor session)")
                Button {
                    text: I18n.tr("Reset to 1.0\u00d7")
                    enabled: page.hyprAvailable && page.zoomFactor > 1.01
                    onClicked: page.applyZoom(1.0)
                }
            }
            Field {
                title: I18n.tr("Keep pointer centred")
                subtitle: I18n.tr("Moves the magnified view immediately with the pointer (cursor:zoom_rigid).")
                Toggle {
                    label: I18n.tr("Keep pointer centred")
                    enabled: page.hyprAvailable
                    checked: page.zoomRigid
                    onToggled: v => page.applyRigid(v)
                }
            }
            Field {
                title: I18n.tr("Compositor session")
                subtitle: page.hyprAvailable
                          ? I18n.tr("Connected to the compositor. Zoom settings persist in XDG state.")
                          : I18n.tr("No active compositor socket was detected in this session.")
            }
        }
    }
}
