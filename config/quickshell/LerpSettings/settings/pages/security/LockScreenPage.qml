import QtQuick
import UI
import Quickshell
import "../.."
import LerpCore
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Lock Screen")
    description: I18n.tr("When the screen locks or turns off, and how the lock clock looks.")
    helpLabel: I18n.tr("Lock Screen Help")
    footerLeft: [
        Button {
            text: I18n.tr("Lock Screen Now")
            onClicked: {
                if (page.ctx && page.ctx.dock) page.ctx.dock.closeSettings();
                Quickshell.execDetached(["sh", "-c", "pgrep -f -- \"-c [L]erpLock\" >/dev/null 2>&1 || qs -c LerpLock"]);
            }
        }
    ]
    footerRight: [
        Button {
            text: I18n.tr("Accessibility Options\u2026")
            onClicked: if (page.ctx) page.ctx.push("a11y-display")
        }
    ]

    readonly property var bar: ctx ? ctx.bar : null
    readonly property var idleLockChoices: [0, 1, 5, 10, 15, 20, 30, 45, 60]
    readonly property var idleBlankLabels: [
        I18n.tr("Never"), I18n.tr("For 1 minute"), I18n.tr("For 5 minutes"),
        I18n.tr("For 10 minutes"), I18n.tr("For 15 minutes"), I18n.tr("For 20 minutes"),
        I18n.tr("For 30 minutes"), I18n.tr("For 45 minutes"), I18n.tr("For 1 hour")
    ]
    readonly property var idleLockLabels: [
        I18n.tr("Never"), I18n.tr("After 1 minute"), I18n.tr("After 5 minutes"),
        I18n.tr("After 10 minutes"), I18n.tr("After 15 minutes"), I18n.tr("After 20 minutes"),
        I18n.tr("After 30 minutes"), I18n.tr("After 45 minutes"), I18n.tr("After 1 hour")
    ]
    readonly property var idleSuspendChoices: [0, 15, 30, 45, 60, 120]
    readonly property var idleSuspendLabels: [
        I18n.tr("Never"), I18n.tr("After 15 minutes"), I18n.tr("After 30 minutes"),
        I18n.tr("After 45 minutes"), I18n.tr("After 1 hour"), I18n.tr("After 2 hours")
    ]

    function idleMinutes(key, fallback) {
        var gen = page.ctx && page.ctx.settings ? page.ctx.settings.generation : 0;
        var v = page.ctx && page.ctx.settings ? page.ctx.settings.get("power", key) : undefined;
        var n = Number(v);
        return isFinite(n) && n >= 0 ? n : fallback;
    }

    readonly property string clockFontId: page.bar && page.bar.lockClockFont ? String(page.bar.lockClockFont) : "rounded"
    readonly property int clockWeight: page.bar && page.bar.lockClockWeight !== undefined
                                       ? Math.max(100, Math.min(1000, Math.round(Number(page.bar.lockClockWeight)))) : 680
    readonly property bool clockIsGlass: !page.bar || page.bar.lockClockMaterial !== "solid"
    readonly property color clockTint: page.bar && page.bar.lockClockTint ? page.bar.lockClockTint : "#FFFFFF"
    readonly property bool clockShortDate: !!(page.bar && page.bar.lockClockDate === "short")
    readonly property bool clockUse24h: !page.bar || page.bar.use24h !== false
    readonly property string clockFamily: {
        if (clockFontId === "serif") return fSerif.status === FontLoader.Ready ? fSerif.name : "Noto Serif Display";
        if (clockFontId === "inter") return Theme.fontFamily;
        return fNunito.status === FontLoader.Ready ? fNunito.name : "Nunito";
    }
    readonly property url fallbackWallUrl: Qt.resolvedUrl("../../../assets/liquid-glass-preview.jpg")
    readonly property url activeWallUrl: {
        var wp = "";
        if (page.ctx && page.ctx.bar && (page.ctx.bar.wallpaperPath || "") !== "")
            wp = String(page.ctx.bar.wallpaperPath);
        else if (page.ctx && page.ctx.dock && page.ctx.dock.wallpaperPath)
            wp = String(page.ctx.dock.wallpaperPath);
        if (wp === "" || /\.(mp4|webm|mkv|mov)$/i.test(wp)) return fallbackWallUrl;
        return wp.indexOf("://") >= 0 ? wp : Paths.fileUrl(wp);
    }

    readonly property var fontIds: ["rounded", "serif", "inter"]
    readonly property var fontLabels: [I18n.tr("Rounded"), I18n.tr("Serif"), I18n.tr("Default")]

    FontLoader { id: fNunito; source: Paths.fileUrl(Paths.data("fonts/Nunito/Nunito.ttf")) }
    FontLoader { id: fSerif; source: Paths.fileUrl(Paths.data("fonts/NotoSerifDisplay/NotoSerifDisplay.ttf")) }

    Card {
        Field {
            title: I18n.tr("Turn display off when inactive")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("power", "idleBlankMinutes"))
            SPopUp {
                model: page.idleBlankLabels
                current: Math.max(0, page.idleLockChoices.indexOf(page.idleMinutes("idleBlankMinutes", 20)))
                onActivated: i => { if (page.ctx) page.ctx.setPower("idleBlankMinutes", page.idleLockChoices[i]); }
            }
        }
        Field {
            title: I18n.tr("Require password after display is turned off")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("power", "idleLockMinutes"))
            SPopUp {
                model: page.idleLockLabels
                current: Math.max(0, page.idleLockChoices.indexOf(page.idleMinutes("idleLockMinutes", 10)))
                onActivated: i => { if (page.ctx) page.ctx.setPower("idleLockMinutes", page.idleLockChoices[i]); }
            }
        }
        Field {
            title: I18n.tr("Suspend when inactive")
            subtitle: I18n.tr("Locks before the machine suspends")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("power", "idleSuspendMinutes"))
            SPopUp {
                model: page.idleSuspendLabels
                current: Math.max(0, page.idleSuspendChoices.indexOf(page.idleMinutes("idleSuspendMinutes", 0)))
                onActivated: i => { if (page.ctx) page.ctx.setPower("idleSuspendMinutes", page.idleSuspendChoices[i]); }
            }
        }
    }

    Section {
        title: I18n.tr("Clock")

        Item {
            id: lockPreviewStage
            width: parent.width
            height: 156

            Item {
                id: stageFrame
                anchors.fill: parent
                anchors.margins: 10

                RoundedPreviewMask {
                    anchors.fill: parent
                    radius: 14
                    textureScale: 2
                    borderColor: Theme.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.12)

                    Rectangle {
                        anchors.fill: parent
                        color: Theme.dark ? Theme.colors.card : Theme.colors.knob
                    }

                    Image {
                        id: stageWall
                        anchors.fill: parent
                        source: page.activeWallUrl
                        sourceSize: Qt.size(Math.ceil(width * 2), Math.ceil(height * 2))
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        mipmap: true
                        smooth: true
                        onStatusChanged: if (status === Image.Error && source !== page.fallbackWallUrl) source = page.fallbackWallUrl
                    }

                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.24) }
                            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.28) }
                        }
                    }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: -4

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: implicitWidth
                        text: page.clockShortDate ? "Fri Oct 16" : "Friday, October 16"
                        font.family: Theme.fontForWeight(Font.DemiBold, page.clockFamily)
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: Qt.rgba(page.clockTint.r, page.clockTint.g, page.clockTint.b, 0.88)
                    }

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: implicitWidth
                        text: page.clockUse24h ? "09:41" : "9:41"
                        font.family: Theme.fontForWeight(Math.min(900, page.clockWeight), page.clockFamily)
                        font.pixelSize: 64
                        font.weight: Math.min(900, page.clockWeight)
                        font.variableAxes: ({ "wght": page.clockWeight })
                        color: page.clockIsGlass
                            ? Qt.rgba(page.clockTint.r, page.clockTint.g, page.clockTint.b, 0.36)
                            : Qt.rgba(page.clockTint.r, page.clockTint.g, page.clockTint.b, 0.92)
                        style: page.clockIsGlass ? Text.Outline : Text.Raised
                        styleColor: page.clockIsGlass
                            ? Qt.rgba(page.clockTint.r, page.clockTint.g, page.clockTint.b, 0.82)
                            : Qt.rgba(0, 0, 0, 0.22)
                    }
                }
            }
        }

        Field {
            title: I18n.tr("Font")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("power", "lockClockFont"))
            SPopUp {
                model: page.fontLabels
                current: Math.max(0, page.fontIds.indexOf(page.clockFontId))
                onActivated: i => {
                    if (!page.bar) return;
                    ctx.setPower("lockClockFont", page.fontIds[i]);
                    ctx.setPower("lockClockStyle", "custom");
                }
            }
        }
        Field {
            title: I18n.tr("Weight")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("power", "lockClockWeight"))
            Slider {
                width: 200; from: 100; to: 1000; stepSize: 10
                leftLabel: I18n.tr("Thin"); rightLabel: I18n.tr("Heavy")
                value: page.clockWeight
                onMoved: v => {
                    if (!page.bar) return;
                    ctx.setPower("lockClockWeight", Math.round(v));
                    ctx.setPower("lockClockStyle", "custom");
                }
            }
        }
        Field {
            title: I18n.tr("Style")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("power", "lockClockMaterial"))
            Segmented {
                model: [I18n.tr("Solid"), I18n.tr("Glass")]; segWidth: 80
                current: page.clockIsGlass ? 1 : 0
                onPicked: i => {
                    if (!page.bar) return;
                    ctx.setPower("lockClockMaterial", i === 0 ? "solid" : "glass");
                    ctx.setPower("lockClockStyle", "custom");
                }
            }
        }
        Field {
            title: I18n.tr("Colour")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("power", "lockClockTint"))
            ColorSwatches {
                colors: ["#FFFFFF", "#FFE7C2", "#FFC2D6", "#D9C8FF", "#BFE3FF", "#C6F2D6", "#FFF3A8"]
                current: String(page.clockTint)
                style: "ring"
                onPicked: c => { if (page.bar) ctx.setPower("lockClockTint", c); }
            }
        }
        Field {
            title: I18n.tr("Date")
            locked: Boolean(page.ctx && page.ctx.isLocked && page.ctx.isLocked("power", "lockClockDate"))
            SPopUp {
                model: ["Friday, October 16", "Fri Oct 16"]
                current: page.clockShortDate ? 1 : 0
                onActivated: i => {
                    if (!page.bar) return;
                    ctx.setPower("lockClockDate", i === 1 ? "short" : "long");
                    ctx.setPower("lockClockStyle", "custom");
                }
            }
        }
    }
}
