import QtQuick
import UI
import Quickshell
import "../.."
import LerpCore.I18n
import LerpSystem

PageBase {
    id: page
    title: I18n.tr("Storage")
    description: I18n.tr("Disk usage, categories and free space.")
    helpUrl: "https://wiki.archlinux.org/title/File_systems"
    footerRight: [
        Button {
            enabled: !page.loading
            text: I18n.tr("Refresh")
            onClicked: page.refresh()
        }
    ]

    readonly property var _bridge: typeof UDisks2Bridge !== "undefined" ? UDisks2Bridge : null

    property bool loading: true
    property real totalBytes: 0
    property real usedBytes: 0
    property real availBytes: 0
    property string fsType: ""
    property string mountPoint: "/"
    property string devicePath: ""
    property var categories: []
    property var volumes: []

    readonly property real categorySum: {
        var s = 0;
        for (var i = 0; i < page.categories.length; i++) s += page.categories[i].bytes;
        return s;
    }
    readonly property real effectiveUsed: Math.max(page.usedBytes, page.categorySum)
    readonly property real effectiveTotal: Math.max(page.totalBytes, page.effectiveUsed + page.availBytes, 1)

    function colorForKey(key) {
        if (key === "apps") return Theme.colors.danger;
        if (key === "docs") return Theme.accent;
        if (key === "downloads") return Theme.colors.warn;
        if (key === "pictures") return Theme.colors.ok;
        if (key === "videos") return Qt.rgba(0.69, 0.32, 0.87, 1);
        if (key === "music") return Qt.rgba(1.0, 0.37, 0.50, 1);
        return Theme.colors.ctrlSel;
    }

    readonly property var barSegments: {
        var out = [];
        for (var i = 0; i < page.categories.length; i++) {
            var c = page.categories[i];
            if (c.bytes > 0) out.push({ label: I18n.tr(c.name), value: c.bytes, color: page.colorForKey(c.key) });
        }
        return out;
    }

    function fmtBytes(b) {
        var v = Number(b);
        if (!isFinite(v) || v <= 0) return I18n.tr("Zero KB");
        if (v >= 1e12) return (v / 1e12).toFixed(2) + " TB";
        if (v >= 1e9) return (v / 1e9).toFixed(v >= 100e9 ? 0 : 1) + " GB";
        if (v >= 1e6) return (v / 1e6).toFixed(v >= 100e6 ? 0 : 1) + " MB";
        if (v >= 1e3) return Math.round(v / 1e3) + " KB";
        return Math.round(v) + " B";
    }

    function applyStorage(data, stillLoading) {
        if (!data || typeof data !== "object") {
            page.loading = false;
            return;
        }
        if (data.total !== undefined) page.totalBytes = Number(data.total) || 0;
        if (data.used !== undefined) page.usedBytes = Number(data.used) || 0;
        if (data.avail !== undefined) page.availBytes = Number(data.avail) || 0;
        if (data.fs !== undefined) page.fsType = String(data.fs || "");
        if (data.mount !== undefined) page.mountPoint = String(data.mount || "/");
        if (data.dev !== undefined) page.devicePath = String(data.dev || "");

        if (data.categories && typeof data.categories === "object" && typeof data.categories.length === "number") {
            var cats = [];
            for (var i = 0; i < data.categories.length; i++) {
                var c = data.categories[i];
                if (!c) continue;
                cats.push({
                    name: String(c.name || ""),
                    bytes: Number(c.bytes) || 0,
                    key: String(c.key || "system"),
                    path: String(c.path || "")
                });
            }
            page.categories = cats;
        }

        if (data.volumes && typeof data.volumes === "object" && typeof data.volumes.length === "number") {
            var vols = [];
            for (var j = 0; j < data.volumes.length; j++) {
                var v = data.volumes[j];
                if (!v) continue;
                vols.push({
                    mount: String(v.mount || ""),
                    total: Number(v.total) || 0,
                    used: Number(v.used) || 0,
                    avail: Number(v.avail) || 0,
                    fs: String(v.fs || "")
                });
            }
            page.volumes = vols;
        }

        page.loading = !!stillLoading;
    }

    function refresh() {
        if (!page._bridge) {
            page.loading = false;
            return;
        }
        page.loading = true;
        if (typeof page._bridge.refreshDiskSummary === "function")
            page._bridge.refreshDiskSummary();
        if (typeof page._bridge.refreshVolumes === "function")
            page._bridge.refreshVolumes();
        if (typeof page._bridge.refreshBreakdown === "function")
            page._bridge.refreshBreakdown();
        else
            page.loading = false;
    }

    Component.onCompleted: page.refresh()
    Component.onDestruction: {
        if (page._bridge && typeof page._bridge.cancelPending === "function")
            page._bridge.cancelPending();
    }

    Connections {
        target: page._bridge
        ignoreUnknownSignals: true
        function onDiskSummaryReady(summary) {
            page.applyStorage(summary, page.loading);
        }
        function onBreakdownReady(data) {
            page.applyStorage(data, false);
        }
    }

    Card {
        padding: 12
        spacing: 10

        Item {
            width: parent.width
            height: Math.max(volTitle.implicitHeight, volRight.implicitHeight)
            Label {
                id: volTitle
                secondary: false
                leftPadding: 0
                font.pixelSize: Theme.type.body
                font.weight: Font.DemiBold
                font.family: Theme.fontForWeight(Font.DemiBold)
                text: page.mountPoint === "/" ? I18n.tr("Internal Storage") : page.mountPoint
            }
            Row {
                id: volRight
                anchors.right: parent.right
                spacing: 8
                Spinner {
                    visible: page.loading
                    size: 14
                    running: page.loading
                    anchors.verticalCenter: parent.verticalCenter
                }
                Label {
                    width: implicitWidth
                    secondary: true
                    text: page.fmtBytes(page.effectiveUsed) + " " + I18n.tr("of") + " "
                          + page.fmtBytes(page.totalBytes) + " " + I18n.tr("used")
                    font.pixelSize: Theme.type.footnote
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        UsageBar {
            width: parent.width
            total: page.effectiveTotal
            segments: page.barSegments
            legend: true
            label: I18n.tr("Storage usage")
        }

        Label {
            leftPadding: 0
            text: page.fmtBytes(page.availBytes) + " " + I18n.tr("available")
                  + (page.fsType !== "" ? " \u00b7 " + page.fsType : "")
                  + (page.devicePath !== "" ? " \u00b7 " + page.devicePath : "")
        }
    }

    Card {
        Repeater {
            model: page.categories
            delegate: Field {
                required property var modelData
                title: I18n.tr(modelData.name)
                leading: Rectangle {
                    x: 5
                    width: 14; height: 14; radius: 4
                    color: page.colorForKey(modelData.key)
                }
                Row {
                    spacing: 8
                    Label {
                        width: implicitWidth
                        secondary: true
                        text: page.fmtBytes(modelData.bytes)
                        font.pixelSize: Theme.type.body
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    InfoButton {
                        visible: modelData.path !== "" && modelData.key !== "system"
                        label: I18n.tr("Open ") + I18n.tr(modelData.name)
                        anchors.verticalCenter: parent.verticalCenter
                        onClicked: Quickshell.execDetached(["xdg-open", modelData.path])
                    }
                }
            }
        }
        Field {
            title: I18n.tr("Available")
            leading: Rectangle {
                x: 5
                width: 14; height: 14; radius: 4
                color: Theme.colors.track
            }
            Label {
                width: implicitWidth
                secondary: true
                text: page.fmtBytes(page.availBytes)
                font.pixelSize: Theme.type.body
            }
        }
    }

    Section {
        visible: page.volumes.length > 0
        title: I18n.tr("Other Volumes")
        Repeater {
            model: page.volumes
            delegate: Field {
                required property var modelData
                title: modelData.mount
                subtitle: page.fmtBytes(modelData.avail) + " " + I18n.tr("available")
                          + (modelData.fs !== "" ? " \u00b7 " + modelData.fs : "")
                Label {
                    width: implicitWidth
                    secondary: true
                    text: page.fmtBytes(modelData.used) + " / " + page.fmtBytes(modelData.total)
                    font.pixelSize: Theme.type.body
                }
            }
        }
    }
}
