import QtQuick
import UI
import Quickshell
import LerpSystem
import "../.."
import LerpCore
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("About")
    description: I18n.tr("Name, hardware, software versions and Lerp credits.")
    helpUrl: page.homeUrl

    property string model: ""
    property string sub: ""
    property string deviceKind: "desktop"
    property string hostname: ""
    property string serial: ""
    property string cpu: ""
    property string cpusub: ""
    property string gpu: ""
    property string mem: ""
    property string disk: ""
    property string disksub: ""
    property string kernel: ""
    property string hyprland: ""
    property string quickshell: ""
    property string osname: "Linux"
    property string osver: ""
    property string pretty: "Linux"
    property string homeUrl: "https://www.kernel.org"

    function applyInfo(kv) {
        if (!kv) return;
        if (kv.model !== undefined) page.model = String(kv.model);
        if (kv.sub !== undefined) page.sub = String(kv.sub);
        if (kv.kind) page.deviceKind = String(kv.kind);
        if (kv.hostname !== undefined) page.hostname = String(kv.hostname);
        if (kv.serial !== undefined) page.serial = String(kv.serial);
        if (kv.cpu !== undefined) page.cpu = String(kv.cpu);
        if (kv.cpusub !== undefined) page.cpusub = String(kv.cpusub);
        if (kv.gpu !== undefined) page.gpu = String(kv.gpu);
        if (kv.mem !== undefined) page.mem = String(kv.mem);
        if (kv.disk !== undefined) page.disk = String(kv.disk);
        if (kv.disksub !== undefined) page.disksub = String(kv.disksub);
        if (kv.kernel !== undefined) page.kernel = String(kv.kernel);
        if (kv.hyprland !== undefined) page.hyprland = String(kv.hyprland);
        if (kv.quickshell !== undefined) page.quickshell = String(kv.quickshell);
        if (kv.osname) page.osname = String(kv.osname);
        if (kv.osver !== undefined) page.osver = String(kv.osver);
        if (kv.pretty) page.pretty = String(kv.pretty);
        if (kv.home) page.homeUrl = String(kv.home);
    }

    function loadInfo() {
        SystemInfo.refreshAboutInfo();
    }

    Component.onCompleted: page.loadInfo()
    Component.onDestruction: SystemInfo.cancelPending()

    Connections {
        target: SystemInfo
        function onAboutInfoReady(info) {
            page.applyInfo(info);
        }
    }

    Column {
        width: parent.width
        topPadding: 10
        bottomPadding: 12
        spacing: 6

        DevicePicture {
            anchors.horizontalCenter: parent.horizontalCenter
            kind: page.deviceKind
        }
        Label {
            width: parent.width
            title: true
            topPadding: 6
            leftPadding: 0
            horizontalAlignment: Text.AlignHCenter
            text: page.model !== "" ? page.model : (page.hostname !== "" ? page.hostname : I18n.tr("Linux Computer"))
            font.pixelSize: 22
            font.family: Theme.fontForWeight(Font.Bold)
            font.weight: Font.Bold
        }
        Label {
            visible: page.sub !== ""
            width: parent.width
            leftPadding: 0
            horizontalAlignment: Text.AlignHCenter
            text: page.sub
            font.pixelSize: Theme.type.footnote
        }
    }

    Card {
        Field {
            title: I18n.tr("Name")
            Label {
                width: implicitWidth
                secondary: false
                text: page.hostname !== "" ? page.hostname : "\u2014"
                font.pixelSize: Theme.type.body
            }
        }
        Field {
            title: I18n.tr("Chip")
            subtitle: page.cpusub
            Label {
                width: implicitWidth
                secondary: true
                text: page.cpu !== "" ? page.cpu : "\u2014"
                font.pixelSize: Theme.type.body
            }
        }
        Field {
            visible: page.gpu !== ""
            title: I18n.tr("Graphics")
            Label {
                width: implicitWidth
                secondary: true
                text: page.gpu.replace(/\|/g, ", ")
                font.pixelSize: Theme.type.body
            }
        }
        Field {
            title: I18n.tr("Memory")
            Label {
                width: implicitWidth
                secondary: true
                text: page.mem !== "" ? page.mem : "\u2014"
                font.pixelSize: Theme.type.body
            }
        }
        Field {
            visible: page.serial !== ""
            title: I18n.tr("Serial number")
            Label {
                width: implicitWidth
                secondary: true
                text: page.serial
                font.pixelSize: Theme.type.body
            }
        }
    }

    Section {
        title: page.osname
        Field {
            title: page.pretty
            subtitle: page.kernel !== "" ? I18n.tr("Kernel ") + page.kernel : ""
            leading: Glyph {
                width: 24; height: 24; radius: 6
                wg: "laptop"
                c1: Theme.colors.ctrlSel; c2: Theme.colors.surfaceHigh
            }
            Label {
                width: implicitWidth
                secondary: true
                text: page.osver !== "" ? (/^[0-9]/.test(page.osver) ? I18n.tr("Version ") + page.osver : page.osver) : ""
                font.pixelSize: Theme.type.body
            }
        }
        Field {
            title: "Lerp"
            subtitle: (page.hyprland !== "" ? "Hyprland " + page.hyprland : "Hyprland")
                      + " \u00b7 "
                      + (page.quickshell !== "" ? "Quickshell " + page.quickshell : "Quickshell")
            leading: Image {
                width: 24; height: 24
                source: Qt.resolvedUrl("../../../assets/lerp-logo.svg")
                sourceSize.width: 48; sourceSize.height: 48
                fillMode: Image.PreserveAspectFit
                smooth: true; mipmap: true
            }
            Label {
                width: implicitWidth
                secondary: true
                text: I18n.tr("Version ") + (page.ctx ? page.ctx.version : "")
                font.pixelSize: Theme.type.body
            }
        }
    }

    Section {
        title: I18n.tr("Storage")
        Field {
            title: page.disk !== "" ? page.disk : I18n.tr("Internal Storage")
            subtitle: page.disksub
            Button {
                text: I18n.tr("Storage Settings\u2026")
                onClicked: if (page.ctx) page.ctx.push("storage")
            }
        }
    }

    Section {
        title: I18n.tr("Configuration")
        Field {
            title: I18n.tr("Configuration Folder")
            subtitle: page.ctx ? page.ctx.configDir : ""
            Button {
                text: I18n.tr("Open")
                onClicked: if (page.ctx) Quickshell.execDetached(["xdg-open", page.ctx.configDir])
            }
        }
        Field {
            title: I18n.tr("Configuration Health")
            subtitle: I18n.tr("Validation, quarantine and migration notes")
            chevron: true
            onClicked: if (page.ctx) page.ctx.push("diagnostics")
        }
        Field {
            title: I18n.tr("Install Dependencies")
            subtitle: I18n.tr("On Arch Linux, installs the curated Quickshell, wallpaper, capture, font and icon package list with pacman/paru in a terminal.")
            Button {
                text: I18n.tr("Install\u2026")
                onClicked: if (page.ctx) page.ctx.openTerminal('"' + Paths.bin("lerp-bootstrap") + '" --packages')
            }
        }
    }
}
