import QtQuick
import LerpCore
import "../.."

DesktopSheet {
    id: previewSheet
    required property var app
    z: 60
    property var item: null
    title: item ? app.itemDisplayName(item) : I18n.tr("Quick Look")
    centerTitle: true
    showHeaderDivider: true
    actionLabel: I18n.tr("Open")
    contentW: 440
    // Lock row count at open so the frozen glass panel never resizes mid-fade.
    property int lockedRows: 4
    property bool pending: false
    contentH: 118 + lockedRows * 22 + 22

    signal placementNeeded()

    onCloseRequested: open = false
    onActionRequested: {
        if (!item) return;
        var target = item;
        open = false;
        app.openItem(target);
    }

    function begin(it) {
        item = it;
        pending = true;
        pvWait.restart();
        app.loadInfo(it);
    }

    function openNow() {
        if (!pending) return;
        pending = false; pvWait.stop();
        lockedRows = pvRows.length;
        placementNeeded();
        open = true;
    }

    Timer { id: pvWait; interval: 400; onTriggered: previewSheet.openNow() }
    Connections {
        target: previewSheet.app
        function onInfoChanged() {
            if (previewSheet.pending && previewSheet.app.info && previewSheet.app.info.ready)
                previewSheet.openNow();
        }
    }

    readonly property var pvRows: {
        var it = item, f = app.info, r = [];
        if (!it) return r;
        r.push([I18n.tr("Kind"), app.kindOf(it, f)]);
        r.push([I18n.tr("Size"), it.isDir ? (f.ready ? app.dirCountText(f) : "\u2014") : app.humanSize(f.size)]);
        r.push([I18n.tr("Created"), app.fmtDate(f.birth)]);
        r.push([I18n.tr("Modified"), app.fmtDate(f.mod)]);
        if (it.kind === "Image" && probe.status === Image.Ready) r.push([I18n.tr("Dimensions"), probe.implicitWidth + " \u00D7 " + probe.implicitHeight]);
        r.push([I18n.tr("Where"), app.dir]);
        if (f.link) r.push([I18n.tr("Links to"), f.link]);
        if (f.perms) r.push([I18n.tr("Permissions"), f.perms + (f.owner ? "  \u2022  " + f.owner : "")]);
        return r;
    }

    Image {
        id: probe
        visible: false
        asynchronous: true
        cache: false
        source: (previewSheet.open || previewSheet.pending) && previewSheet.item && previewSheet.item.kind === "Image"
            ? Paths.fileUrl(previewSheet.item.path) : ""
    }

    Item {
        anchors.fill: parent
        Item {
            id: pvHero
            x: Math.round(22 * previewSheet.k); y: Math.round(14 * previewSheet.k)
            width: Math.round(84 * previewSheet.k); height: width
            Image {
                id: pvIcon
                anchors.fill: parent
                smooth: true; mipmap: true
                fillMode: previewSheet.item && previewSheet.item.kind === "Image" ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                sourceSize: Qt.size(256, 256)
                source: previewSheet.item ? previewSheet.app.iconSourceFor(previewSheet.item) : ""
            }
            DesktopFolderBadge {
                anchors.fill: parent
                emoji: previewSheet.item && previewSheet.item.isDir ? previewSheet.app.folderBadgeEmoji(previewSheet.item.path) : ""
                symbol: previewSheet.item && previewSheet.item.isDir ? previewSheet.app.folderBadgeKind(previewSheet.item.path) : ""
                badgeColor: previewSheet.item ? previewSheet.app.folderBadgeColor(previewSheet.item.path) : Qt.rgba(0, 0, 0, 0.34)
                emojiPx: Math.max(18, Math.round(34 * previewSheet.k))
                symbolSize: Math.round(32 * previewSheet.k)
            }
        }
        Column {
            x: pvHero.x + pvHero.width + Math.round(18 * previewSheet.k)
            y: Math.round(20 * previewSheet.k)
            width: previewSheet.width - x - Math.round(22 * previewSheet.k)
            spacing: Math.round(4 * previewSheet.k)
            Text {
                width: parent.width
                text: previewSheet.app.itemDisplayName(previewSheet.item)
                color: previewSheet.fg
                font.family: previewSheet.fam; font.weight: Font.DemiBold; font.pixelSize: Math.max(12, Math.round(16 * previewSheet.k))
                wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideMiddle
            }
            Text {
                width: parent.width
                text: {
                    var it = previewSheet.item, f = previewSheet.app.info;
                    if (!it) return "";
                    var kind = previewSheet.app.kindOf(it, f);
                    var sz = it.isDir ? (f.ready ? previewSheet.app.dirCountText(f) : "") : previewSheet.app.humanSize(f.size);
                    return sz ? (kind + " \u2014 " + sz) : kind;
                }
                color: previewSheet.fg2
                font.family: previewSheet.fam; font.pixelSize: Math.max(10, Math.round(12 * previewSheet.k))
                elide: Text.ElideRight
            }
            Row {
                readonly property var sw: previewSheet.item && previewSheet.item.isDir ? previewSheet.app.folderSwatchByName(previewSheet.app.folderColors[previewSheet.item.path]) : null
                visible: sw !== null
                spacing: Math.round(6 * previewSheet.k)
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.round(10 * previewSheet.k); height: width; radius: width / 2
                    color: parent.sw ? parent.sw.color : "transparent"
                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.7)
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.sw ? I18n.tr(parent.sw.label) : ""
                    color: previewSheet.fg2
                    font.family: previewSheet.fam; font.pixelSize: Math.max(9, Math.round(11 * previewSheet.k))
                }
            }
        }
        Rectangle {
            x: Math.round(20 * previewSheet.k); y: Math.round(108 * previewSheet.k)
            width: previewSheet.width - 2 * x; height: 1
            color: previewSheet.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.10)
        }
        Column {
            x: Math.round(20 * previewSheet.k)
            y: Math.round(118 * previewSheet.k)
            width: previewSheet.width - 2 * x
            spacing: 0
            Repeater {
                model: previewSheet.pvRows
                delegate: Item {
                    id: pr
                    required property var modelData
                    width: parent.width; height: Math.round(22 * previewSheet.k)
                    Text {
                        width: Math.round(92 * previewSheet.k)
                        horizontalAlignment: Text.AlignRight
                        anchors.verticalCenter: parent.verticalCenter
                        text: pr.modelData[0]
                        color: previewSheet.fg2
                        font.family: previewSheet.fam; font.pixelSize: Math.max(9, Math.round(12 * previewSheet.k))
                    }
                    Text {
                        x: Math.round(104 * previewSheet.k)
                        width: parent.width - x
                        anchors.verticalCenter: parent.verticalCenter
                        text: pr.modelData[1]
                        color: previewSheet.fg
                        font.family: previewSheet.fam; font.pixelSize: Math.max(9, Math.round(12 * previewSheet.k))
                        elide: Text.ElideMiddle
                    }
                }
            }
        }
    }
}
