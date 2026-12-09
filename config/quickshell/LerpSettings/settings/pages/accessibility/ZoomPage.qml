import QtQuick
import UI
import "../.."
import LerpCore
import LerpCore.I18n
import LerpSettingsBackend

PageBase {
    id: page
    title: I18n.tr("Zoom")
    description: I18n.tr("Magnify the screen around the pointer.")
    helpLabel: I18n.tr("Zoom help")
    helpUrl: "https://wiki.hypr.land/Configuring/Variables/#cursor"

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

    function applyStatus(info) {
        var st = info || ({});
        page.hyprAvailable = st.hypr === true;
        var f = Number(st.zoom);
        if (isFinite(f) && f >= 1.0) page.zoomFactor = Math.round(f * 100) / 100;
        page.zoomRigid = st.zoomRigid === true;
        page.zoomKbd = st.zoomKbd === true;
        page.zoomScroll = st.zoomScroll === true;
        if (page.modKeys.indexOf(st.zoomMod) >= 0) page.zoomMod = st.zoomMod;
        page.statusChecked = true;
    }

    function refreshStatus() {
        A11yBridge.refreshHyprStatus();
    }

    function applyZoom(v) {
        var clamped = Math.max(1.0, Math.min(5.0, Math.round(v * 20) / 20));
        page.zoomFactor = clamped;
        page.actionError = "";
        if (!A11yBridge.setZoom(clamped)) {
            page.actionError = I18n.tr("Could not apply zoom level.");
            page.refreshStatus();
        }
    }

    function applyBinds(kbd, scroll, mod) {
        page.zoomKbd = kbd;
        page.zoomScroll = scroll;
        page.zoomMod = mod;
        page.actionError = "";
        if (!A11yBridge.setZoomBinds(kbd, scroll, mod, Paths.asset("a11y-hypr.sh"))) {
            page.actionError = I18n.tr("Could not update zoom shortcuts.");
            page.refreshStatus();
        }
    }

    function applyRigid(rigid) {
        page.zoomRigid = rigid;
        page.actionError = "";
        if (!A11yBridge.setZoomRigid(rigid)) {
            page.actionError = I18n.tr("Could not update zoom style.");
            page.refreshStatus();
        }
    }

    Component.onCompleted: page.refreshStatus()
    Component.onDestruction: A11yBridge.cancelPending()

    Connections {
        target: A11yBridge
        function onHyprStatusReady(status) {
            page.applyStatus(status);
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
