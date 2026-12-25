import QtQuick
import UI
import "../.."
import Lerp.Core.I18n

PageBase {
    id: page
    title: I18n.tr("Control Centre")
    description: I18n.tr("Choose which controls appear in Control Centre.")
    helpLabel: I18n.tr("Control Centre Help")
    footerRight: [
        Button {
            variant: resetConfirm.armed ? "destructive" : "secondary"
            text: resetConfirm.armed ? I18n.tr("Confirm Reset") : I18n.tr("Reset Control Centre…")
            onClicked: page.resetDefaults()
        }
    ]

    // Wait for SettingsStore snapshot; ccControls is [] until ready.
    readonly property var store: page.ctx ? page.ctx.settings : null
    readonly property bool storeReady: page.store ? page.store.ready === true : false
    readonly property string writeError: page.store ? page.store.writeError : ""

    ConfirmTimer { id: resetConfirm }

    function controlIdOf(entry) {
        var s = String(entry || "");
        var c = s.indexOf(":");
        var a = s.indexOf("@");
        var i = c >= 0 && a >= 0 ? Math.min(c, a) : (c >= 0 ? c : a);
        return i >= 0 ? s.slice(0, i) : s;
    }

    function hasControl(id) {
        if (!page.ctx || !page.ctx.bar) return false;
        var list = page.ctx.bar.ccControls || [];
        for (var i = 0; i < list.length; i++) if (controlIdOf(list[i]) === id) return true;
        return false;
    }

    function iconTintFor(id) {
        if (id === "wifi" || id === "bluetooth" || id === "display") return Qt.rgba(0.24, 0.61, 1.0, 1.0);
        if (id === "airplane" || id === "nightshift" || id === "keepawake") return Qt.rgba(1.0, 0.62, 0.04, 1.0);
        if (id === "focus" || id === "gaming") return Qt.rgba(0.49, 0.48, 1.0, 1.0);
        if (id === "record" || id === "sound" || id === "nowplaying") return Qt.rgba(1.0, 0.37, 0.49, 1.0);
        return Qt.rgba(0.72, 0.72, 0.75, 1.0);
    }

    function resetDefaults() {
        if (!page.ctx || !resetConfirm.check()) return;
        page.ctx.setBar("ccControls", page.ctx.defaultCcControls.slice());
    }

    StatusRow {
        visible: !page.storeReady
        busy: true
        title: I18n.tr("Reading Control Centre…")
        subtitle: I18n.tr("Waiting for the settings store.")
    }
    StatusRow {
        visible: page.storeReady && page.writeError !== ""
        variant: "warning"
        title: page.writeError === "rejected"
               ? I18n.tr("The shell rejected the Control Centre change")
               : I18n.tr("The shell did not accept the Control Centre change")
        subtitle: I18n.tr("Retry the toggle or check that the desktop shell is running.")
    }

    Section {
        visible: page.storeReady
        title: I18n.tr("Control Centre Modules")
        footer: I18n.tr("You can also drag controls to reorder them in Control Centre \u2192 Edit Controls.")

        Repeater {
            model: page.ctx && page.ctx.bar ? page.ctx.bar.ccCatalog : []
            delegate: Field {
                required property var modelData
                title: I18n.tr(modelData.label)
                leading: Glyph {
                    width: 24
                    height: 24
                    wg: modelData.glyph || "cc"
                    c1: page.iconTintFor(modelData.id)
                    c2: page.iconTintFor(modelData.id)
                }
                Toggle {
                    checked: page.hasControl(modelData.id)
                    onToggled: v => {
                        if (!page.ctx || !page.ctx.bar) return;
                        var cl = page.ctx.bar.ccControls.filter(function (x) { return page.controlIdOf(x) !== modelData.id; });
                        if (v) cl.push(modelData.id);
                        page.ctx.setBar("ccControls", cl);
                    }
                }
            }
        }
    }
}
