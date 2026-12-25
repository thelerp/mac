pragma ComponentBehavior: Bound
import QtQuick
import UI
import Lerp.Core
import "../.."

DesktopSheetBase {
    id: glyphSheet
    required property var app

    z: 60
    property color accent: "#0A84FF"
    property list<string> paths: []
    property bool emojiMode: false
    property bool showExtraColors: false
    property string hoverColorLabel: ""

    signal placementNeeded(var targetPaths)

    readonly property list<var> appItems: app ? app.items : []
    readonly property list<var> swatches: app ? app.folderSwatches : []
    readonly property list<var> extraSwatches: app ? app.extraFolderSwatches : []
    readonly property list<var> symSections: app ? app.symbolSections : []
    readonly property list<var> emSections: app ? app.emojiSections : []

    readonly property string firstPath: paths.length > 0 ? paths[0] : ""
    readonly property string tint: firstPath !== "" ? (app.folderColors[firstPath] || "") : ""
    readonly property string curGlyph: firstPath !== "" ? (app.folderGlyphs[firstPath] || "") : ""
    readonly property string curSym: curGlyph.indexOf("sym:") === 0 ? curGlyph.substring(4) : ""
    readonly property string curEmoji: curGlyph.indexOf("emoji:") === 0 ? curGlyph.substring(6) : ""
    readonly property string folderLabel: {
        if (paths.length > 1) return paths.length + " " + I18n.tr("Folders");
        if (paths.length === 1) {
            var p0 = paths[0];
            var list = appItems;
            for (var i = 0; i < list.length; i++) if (list[i].path === p0) return String(list[i].name);
            return p0.split("/").pop();
        }
        return "";
    }
    readonly property bool hasCustom: tint !== "" || curGlyph !== ""
    readonly property var activeSwatch: app.folderSwatchByName(tint)
    readonly property real topH: Math.round((showExtraColors ? 210 : 178) * k)
    readonly property real footH: Math.round(46 * k)
    width: Math.round(316 * k)
    height: Math.round(456 * k)

    function begin(p: list<string>): void {
        if (!p || p.length === 0) return;
        paths = p;
        hoverColorLabel = "";
        showExtraColors = false;
        var g = String(app.folderGlyphs[p[0]] || "");
        emojiMode = g.indexOf("emoji:") === 0;
        placementNeeded(p);
        open = true;
    }
    function pickColor(name: string): void {
        app.setFolderColor(paths, (name === "none" || tint === name) ? "none" : name);
    }
    function pickBadge(prefix: string, value: string): void {
        var val = prefix + value;
        app.setFolderGlyph(paths, curGlyph === val ? "" : val);
    }
    function clearAll(): void {
        app.setFolderColor(paths, "none");
        app.setFolderGlyph(paths, "");
    }

    Item {
        id: cfPreview
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(14 * glyphSheet.k)
        width: Math.round(86 * glyphSheet.k); height: width
        Image {
            anchors.fill: parent
            sourceSize: Qt.size(256, 256)
            cache: true; smooth: true; mipmap: true
            fillMode: Image.PreserveAspectFit
            source: glyphSheet.app.folderBaseIcon(glyphSheet.tint, Math.round(96 * glyphSheet.k))
        }
        DesktopFolderBadge {
            anchors.fill: parent
            emoji: glyphSheet.curEmoji
            symbol: glyphSheet.curSym
            badgeColor: glyphSheet.firstPath !== "" ? glyphSheet.app.folderBadgeColor(glyphSheet.firstPath) : Qt.rgba(0, 0, 0, 0.34)
            emojiPx: Math.max(22, Math.round(36 * glyphSheet.k))
            symbolSize: Math.round(34 * glyphSheet.k)
        }
    }
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(102 * glyphSheet.k)
        width: glyphSheet.width - Math.round(32 * glyphSheet.k)
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideMiddle
        text: glyphSheet.folderLabel
        color: glyphSheet.fg
        font.family: glyphSheet.fam
        font.pixelSize: Math.max(10, Math.round(13 * glyphSheet.k))
        font.weight: Font.Medium
    }

    Row {
        id: colorBar
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(128 * glyphSheet.k)
        spacing: Math.round(6 * glyphSheet.k)
        Item {
            width: Math.round(25 * glyphSheet.k); height: width
            Rectangle {
                anchors.fill: parent; radius: width / 2
                color: clrColorMa.containsMouse ? glyphSheet.tintColor(0.16, 0.10) : "transparent"
            }
            DesktopGlyph {
                anchors.centerIn: parent
                width: Math.round(16 * glyphSheet.k); height: width
                kind: "tagslash"
                color: glyphSheet.tint === "" ? glyphSheet.fg2 : glyphSheet.fg
            }
            MouseArea {
                id: clrColorMa
                anchors.fill: parent; hoverEnabled: true
                onEntered: glyphSheet.hoverColorLabel = I18n.tr("No Color")
                onExited: glyphSheet.hoverColorLabel = ""
                onClicked: glyphSheet.pickColor("none")
            }
        }
        Repeater {
            model: glyphSheet.swatches
            delegate: DesktopColorDot {
                required property var modelData
                swatchColor: modelData.color
                active: glyphSheet.tint === modelData.name
                dotSize: Math.round(25 * glyphSheet.k)
                glyphSize: Math.round(13 * glyphSheet.k)
                onHovered: entered => { glyphSheet.hoverColorLabel = entered ? I18n.tr(modelData.label) : ""; }
                onClicked: glyphSheet.pickColor(modelData.name)
            }
        }
        Item {
            width: Math.round(25 * glyphSheet.k); height: width
            Rectangle {
                anchors.fill: parent; radius: width / 2
                color: glyphSheet.showExtraColors ? glyphSheet.tintColor(0.28, 0.18)
                    : (plusMa.containsMouse ? glyphSheet.tintColor(0.22, 0.14) : glyphSheet.tintColor(0.14, 0.08))
                border.width: 1
                border.color: glyphSheet.tintColor(0.20, 0.12)
            }
            DesktopGlyph {
                anchors.centerIn: parent
                width: Math.round(13 * glyphSheet.k); height: width
                kind: "plus"
                color: glyphSheet.fg
            }
            MouseArea {
                id: plusMa
                anchors.fill: parent; hoverEnabled: true
                onEntered: glyphSheet.hoverColorLabel = I18n.tr("More Colors")
                onExited: glyphSheet.hoverColorLabel = ""
                onClicked: glyphSheet.showExtraColors = !glyphSheet.showExtraColors
            }
        }
    }

    Row {
        visible: glyphSheet.showExtraColors
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(159 * glyphSheet.k)
        spacing: Math.round(8 * glyphSheet.k)
        Repeater {
            model: glyphSheet.extraSwatches
            delegate: DesktopColorDot {
                required property var modelData
                swatchColor: modelData.color
                active: glyphSheet.tint === modelData.name
                dotSize: Math.round(24 * glyphSheet.k)
                glyphSize: Math.round(12 * glyphSheet.k)
                onHovered: entered => { glyphSheet.hoverColorLabel = entered ? I18n.tr(modelData.label) : ""; }
                onClicked: glyphSheet.pickColor(modelData.name)
            }
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round((glyphSheet.showExtraColors ? 189 : 158) * glyphSheet.k)
        text: glyphSheet.hoverColorLabel !== ""
            ? glyphSheet.hoverColorLabel
            : (glyphSheet.activeSwatch ? I18n.tr(glyphSheet.activeSwatch.label) : "")
        color: glyphSheet.fg2
        font.family: glyphSheet.fam
        font.pixelSize: Math.max(9, Math.round(11 * glyphSheet.k))
        font.weight: Font.Medium
    }

    Rectangle {
        x: Math.round(12 * glyphSheet.k); y: glyphSheet.topH
        width: glyphSheet.width - 2 * x; height: 1
        color: glyphSheet.tintColor(0.14, 0.10)
    }

    Flickable {
        id: cfScroll
        x: Math.round(12 * glyphSheet.k)
        y: glyphSheet.topH + Math.round(6 * glyphSheet.k)
        width: glyphSheet.width - Math.round(24 * glyphSheet.k)
        height: glyphSheet.height - y - glyphSheet.footH - Math.round(4 * glyphSheet.k)
        contentWidth: width
        contentHeight: cfCol.height + Math.round(8 * glyphSheet.k)
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: cfCol
            width: cfScroll.width - Math.round(8 * glyphSheet.k)
            spacing: Math.round(10 * glyphSheet.k)

            Repeater {
                model: glyphSheet.emojiMode ? glyphSheet.emSections : glyphSheet.symSections
                delegate: Column {
                    id: secCol
                    required property var modelData
                    width: cfCol.width
                    spacing: Math.round(4 * glyphSheet.k)

                    Text {
                        x: Math.round(4 * glyphSheet.k)
                        text: I18n.tr(secCol.modelData.title)
                        color: glyphSheet.fg2
                        font.family: glyphSheet.fam
                        font.pixelSize: Math.max(9, Math.round(11 * glyphSheet.k))
                        font.weight: Font.DemiBold
                    }

                    Grid {
                        width: parent.width
                        columns: 6
                        Repeater {
                            model: secCol.modelData.items
                            delegate: Item {
                                id: cell
                                required property string modelData
                                readonly property bool selected: glyphSheet.emojiMode
                                    ? (glyphSheet.curEmoji === cell.modelData)
                                    : (glyphSheet.curSym === cell.modelData)
                                width: Math.floor(secCol.width / 6)
                                height: Math.round(38 * glyphSheet.k)

                                Rectangle {
                                    anchors.fill: parent; anchors.margins: Math.round(2 * glyphSheet.k)
                                    radius: Math.round(8 * glyphSheet.k)
                                    color: cell.selected
                                        ? Qt.rgba(glyphSheet.accent.r, glyphSheet.accent.g, glyphSheet.accent.b, 0.34)
                                        : (cellMa.containsMouse ? glyphSheet.tintColor(0.14, 0.08) : "transparent")
                                    border.width: cell.selected ? 1.5 : 0
                                    border.color: glyphSheet.accent
                                }
                                DesktopGlyph {
                                    visible: !glyphSheet.emojiMode
                                    anchors.centerIn: parent
                                    width: Math.round(21 * glyphSheet.k); height: width
                                    kind: glyphSheet.emojiMode ? "" : cell.modelData
                                    color: cell.selected ? "white" : glyphSheet.tintColor(0.80, 0.72)
                                }
                                Text {
                                    visible: glyphSheet.emojiMode
                                    anchors.centerIn: parent
                                    text: glyphSheet.emojiMode ? cell.modelData : ""
                                    font.pixelSize: Math.max(16, Math.round(21 * glyphSheet.k))
                                }
                                MouseArea {
                                    id: cellMa
                                    anchors.fill: parent; hoverEnabled: true
                                    onClicked: glyphSheet.pickBadge(glyphSheet.emojiMode ? "emoji:" : "sym:", cell.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        visible: cfScroll.contentHeight > cfScroll.height + 2
        x: glyphSheet.width - Math.round(9 * glyphSheet.k)
        y: cfScroll.y + Math.round((cfScroll.contentY / Math.max(1, cfScroll.contentHeight - cfScroll.height)) * (cfScroll.height - height))
        width: Math.max(4, Math.round(5 * glyphSheet.k))
        height: Math.max(Math.round(28 * glyphSheet.k), Math.round(cfScroll.height * (cfScroll.height / Math.max(1, cfScroll.contentHeight))))
        radius: width / 2
        color: glyphSheet.tintColor(0.36, 0.28)
    }

    Rectangle {
        x: Math.round(12 * glyphSheet.k); y: glyphSheet.height - glyphSheet.footH
        width: glyphSheet.width - 2 * x; height: 1
        color: glyphSheet.tintColor(0.14, 0.10)
    }
    Row {
        x: Math.round(12 * glyphSheet.k)
        y: glyphSheet.height - glyphSheet.footH + Math.round(8 * glyphSheet.k)
        width: glyphSheet.width - 2 * x
        spacing: Math.round(8 * glyphSheet.k)
        readonly property real btnW: Math.floor((width - spacing) / 2)

        Rectangle {
            width: parent.btnW; height: Math.round(30 * glyphSheet.k)
            radius: Math.round(8 * glyphSheet.k)
            color: clrBtnMa.pressed ? glyphSheet.tintColor(0.24, 0.16)
                : (clrBtnMa.containsMouse && glyphSheet.hasCustom ? glyphSheet.tintColor(0.18, 0.12) : glyphSheet.tintColor(0.10, 0.06))
            Text {
                anchors.centerIn: parent
                text: I18n.tr("Clear")
                color: glyphSheet.hasCustom ? glyphSheet.fg : glyphSheet.fg2
                font.family: glyphSheet.fam
                font.pixelSize: Math.max(10, Math.round(13 * glyphSheet.k))
                font.weight: Font.Medium
            }
            MouseArea {
                id: clrBtnMa
                anchors.fill: parent; hoverEnabled: true
                enabled: glyphSheet.hasCustom
                onClicked: glyphSheet.clearAll()
            }
        }

        Rectangle {
            width: parent.btnW; height: Math.round(30 * glyphSheet.k)
            radius: Math.round(8 * glyphSheet.k)
            color: modeBtnMa.pressed ? glyphSheet.tintColor(0.24, 0.16)
                : (modeBtnMa.containsMouse ? glyphSheet.tintColor(0.18, 0.12) : glyphSheet.tintColor(0.12, 0.07))
            Row {
                anchors.centerIn: parent
                spacing: Math.round(6 * glyphSheet.k)
                DesktopGlyph {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.round(14 * glyphSheet.k); height: width
                    kind: glyphSheet.emojiMode ? "sparkle" : "smile"
                    color: glyphSheet.fg
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: glyphSheet.emojiMode ? I18n.tr("Symbols") : I18n.tr("Emoji")
                    color: glyphSheet.fg
                    font.family: glyphSheet.fam
                    font.pixelSize: Math.max(10, Math.round(13 * glyphSheet.k))
                    font.weight: Font.Medium
                }
            }
            MouseArea {
                id: modeBtnMa
                anchors.fill: parent; hoverEnabled: true
                onClicked: {
                    glyphSheet.emojiMode = !glyphSheet.emojiMode;
                    cfScroll.contentY = 0;
                }
            }
        }
    }
}
