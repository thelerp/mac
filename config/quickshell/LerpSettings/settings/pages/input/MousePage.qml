import QtQuick
import Quickshell.Hyprland
import LerpSystem
import UI
import "../.."
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Mouse")
    description: I18n.tr("Global pointer speed, scroll direction and button behaviour.")
    helpLabel: I18n.tr("Mouse Help")
    helpUrl: "https://wiki.hypr.land/Configuring/Variables/#input"
    footerRight: [
        Button {
            text: I18n.tr("Set Up Bluetooth Mouse…")
            onClicked: if (page.ctx) page.ctx.push("bluetooth")
        },
        Button {
            text: I18n.tr("Advanced…")
            onClicked: advancedSheet.open()
        }
    ]

    property bool leftHanded: false
    property real scrollFactor: 1.0
    property string accelProfile: "flat"
    property string actionError: ""
    property var _pendingReqs: ({})

    function _send(cmd, kind) {
        var sock = Hyprland.requestSocketPath ? String(Hyprland.requestSocketPath) : "";
        if (sock === "") {
            if (kind === "apply")
                page.actionError = I18n.tr("Could not apply pointer option (active compositor session required).");
            return 0;
        }
        var id = HyprlandRequest.requestAsync(sock, cmd);
        if (id > 0) page._pendingReqs[id] = kind;
        return id;
    }

    function refreshStatus() {
        page._send("j/getoption input:left_handed", "left_handed");
        page._send("j/getoption input:scroll_factor", "scroll_factor");
        page._send("j/getoption input:accel_profile", "accel_profile");
    }

    function applyMouse(key, value) {
        page.actionError = "";
        var expr = "";
        if (key === "left_handed") {
            var b = value === true || value === "true";
            expr = "hl.config({ input = { left_handed = " + (b ? "true" : "false") + " } })";
        } else if (key === "scroll_factor") {
            var sf = Number(value);
            if (!isFinite(sf) || sf < 0.2 || sf > 3.0) return;
            expr = "hl.config({ input = { scroll_factor = " + sf.toFixed(1) + " } })";
        } else if (key === "accel_profile") {
            var p = String(value);
            if (p !== "flat" && p !== "adaptive" && p !== "") return;
            expr = 'hl.config({ input = { accel_profile = "' + p + '" } })';
        } else {
            return;
        }
        page._send("eval " + expr, "apply");
    }

    function setLeftHanded(on) {
        page.leftHanded = on;
        page.applyMouse("left_handed", on ? "true" : "false");
    }

    function setScrollFactor(v) {
        var rounded = Math.round(v * 10) / 10;
        page.scrollFactor = rounded;
        scrollTimer.restart();
    }

    function setAccelProfile(profile) {
        page.accelProfile = profile;
        page.applyMouse("accel_profile", profile);
    }

    Component.onCompleted: page.refreshStatus()
    Component.onDestruction: {
        for (var id in page._pendingReqs)
            HyprlandRequest.cancel(Number(id));
        page._pendingReqs = ({});
    }

    Timer {
        id: scrollTimer
        interval: 120
        onTriggered: page.applyMouse("scroll_factor", page.scrollFactor.toFixed(1))
    }

    Connections {
        target: HyprlandRequest
        function onFinished(requestId, reply, ok) {
            var kind = page._pendingReqs[requestId];
            if (!kind) return;
            delete page._pendingReqs[requestId];
            if (kind === "apply") {
                if (ok && reply === "ok") {
                    page.actionError = "";
                } else {
                    var msg = String(reply || "").trim();
                    page.actionError = (msg !== "" && msg !== "ok")
                        ? msg
                        : I18n.tr("Could not apply pointer option (active compositor session required).");
                    page.refreshStatus();
                }
                return;
            }
            if (!ok || !reply) return;
            try {
                var obj = JSON.parse(String(reply));
                if (kind === "left_handed") {
                    if (typeof obj.bool === "boolean") page.leftHanded = obj.bool;
                    else if (typeof obj.int === "number") page.leftHanded = obj.int !== 0;
                } else if (kind === "scroll_factor") {
                    var sf = Number(obj["float"]);
                    if (isFinite(sf) && sf >= 0.2 && sf <= 3.0) page.scrollFactor = sf;
                } else if (kind === "accel_profile") {
                    if (typeof obj.str === "string" && obj.str !== "")
                        page.accelProfile = obj.str;
                }
            } catch (e) {}
        }
    }

    Card {
        Field {
            title: I18n.tr("Tracking speed")
            Slider {
                label: I18n.tr("Tracking speed")
                resetValue: 0
                leftLabel: I18n.tr("Slow")
                rightLabel: I18n.tr("Fast")
                from: -1
                to: 1
                value: page.ctx && page.ctx.bar && page.ctx.bar.mouseSens !== undefined ? page.ctx.bar.mouseSens : 0
                onMoved: v => { if (page.ctx) page.ctx.setInput("mouseSens", v); }
            }
        }
        Field {
            title: I18n.tr("Natural scrolling")
            subtitle: I18n.tr("Content tracks finger movement")
            Toggle {
                checked: page.ctx && page.ctx.bar && page.ctx.bar.mouseNatural !== undefined ? page.ctx.bar.mouseNatural : false
                onToggled: v => { if (page.ctx) page.ctx.setInput("mouseNatural", v); }
            }
        }
        Field {
            title: I18n.tr("Secondary click")
            SPopUp {
                label: I18n.tr("Secondary click")
                model: [I18n.tr("Click Right Side"), I18n.tr("Click Left Side")]
                current: page.leftHanded ? 1 : 0
                onActivated: i => page.setLeftHanded(i === 1)
            }
        }
        Field {
            title: I18n.tr("Scrolling speed")
            Slider {
                label: I18n.tr("Scrolling speed")
                resetValue: 1.0
                leftLabel: I18n.tr("Slow")
                rightLabel: I18n.tr("Fast")
                from: 0.2
                to: 3.0
                stepSize: 0.1
                value: page.scrollFactor
                onMoved: v => page.setScrollFactor(v)
            }
        }
    }

    Label {
        text: I18n.tr("These settings apply to every pointer on this computer.")
        secondary: true
        wrapMode: Text.WordWrap
    }

    Label {
        visible: page.actionError !== ""
        text: page.actionError
        color: Theme.colors.danger
        wrapMode: Text.WordWrap
    }

    Sheet {
        id: advancedSheet
        title: I18n.tr("Pointer Acceleration")
        primaryText: I18n.tr("Done")
        sheetWidth: 480

        Card {
            Field {
                title: I18n.tr("Pointer acceleration")
                subtitle: I18n.tr("Move the pointer faster when you move the mouse quickly. Turn off for a flat 1:1 response.")
                Toggle {
                    checked: page.accelProfile !== "flat"
                    onToggled: v => page.setAccelProfile(v ? "adaptive" : "flat")
                }
            }
            Field {
                title: I18n.tr("Acceleration profile")
                subtitle: I18n.tr("libinput acceleration curve")
                SPopUp {
                    label: I18n.tr("Acceleration profile")
                    model: [I18n.tr("Flat"), I18n.tr("Adaptive")]
                    current: page.accelProfile === "flat" ? 0 : 1
                    onActivated: i => page.setAccelProfile(i === 0 ? "flat" : "adaptive")
                }
            }
        }

        Label {
            text: I18n.tr("Changes apply live. Persist custom pointer profiles in ~/.config/hypr/conf.d/99-local.lua.")
            secondary: true
            wrapMode: Text.WordWrap
        }
    }
}
