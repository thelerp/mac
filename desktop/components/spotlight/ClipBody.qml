pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import UI
import Lerp.Core
import ".."

ModeBody {
    id: clipBody

    required property var host
    required property var panel
    required property var barPal
    required property string clipFilter
    required property Item dragRoot
    required property Item cardBounds

    signal filterSelected(string filterId)
    signal dragStarted(var entry)
    signal dragMoved(real px, real py)
    signal dragDropped(bool outside)

    modeId: "clip"
    currentMode: panel.spMode
    reduceMotion: host.reduceMotion

    function filterLabel(id) {
        return ({
            text: I18n.tr("Text"), url: I18n.tr("Links"),
            image: I18n.tr("Images"), color: I18n.tr("Colors")
        })[id] || I18n.tr("All");
    }

    function scrollToSelected() {
        if (filteredItems.length > 0)
            clipListView.positionViewAtIndex(Math.min(panel.spSel, filteredItems.length - 1), ListView.Contain);
    }

    readonly property var rawItems: active ? panel.spResults : []
    readonly property var filteredItems: clipFilter === "all"
        ? rawItems
        : rawItems.filter(r => r && r.kind === clipFilter)
    readonly property int rowH: 54
    readonly property int shown: Math.min(filteredItems.length, 7)
    readonly property string emptyTitle: host.clipState === "missing" ? "Clipboard history isn't set up"
        : (!host.clipHistory ? "Clipboard history is off"
        : (host.clipLoading && host.clipEntries.length === 0 ? "Loading\u2026"
        : ((panel.spQuery.trim() !== "" || clipFilter !== "all") ? "No Results" : "Nothing copied yet")))
    readonly property string emptySub: host.clipState === "missing" ? "Install cliphist and wl-clipboard, then open this tab again"
        : (!host.clipHistory ? "Turn it on in System Settings \u2192 Menu Bar"
        : (panel.spQuery.trim() === "" && clipFilter === "all" && !host.clipLoading ? "Copy some text or an image and it will show up here" : ""))
    readonly property real preferredHeight: 48 + 44 + (filteredItems.length > 0 ? shown * rowH + 14 : 130)

    Row {
        x: 16; y: 10
        spacing: 8
        Repeater {
            model: ["all", "text", "url", "image", "color"]
            delegate: FilterPill {
                required property string modelData
                label: clipBody.filterLabel(modelData)
                active: clipBody.clipFilter === modelData
                darkMode: clipBody.host.panelDarkMode
                reduceMotion: clipBody.host.reduceMotion
                fgColor: clipBody.barPal.fg
                fontFamily: clipBody.host.fontForWeight(active ? Font.Medium : Font.Normal, clipBody.barPal.fam)
                onTriggered: clipBody.filterSelected(modelData)
            }
        }
    }

    Rectangle {
        x: 16; y: 44
        width: parent.width - 32; height: 1
        color: clipBody.barPal.sep
    }

    ListView {
        id: clipListView
        x: 10; y: 48
        width: parent.width - 20
        height: Math.max(0, parent.height - 56)
        visible: clipBody.filteredItems.length > 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: clipBody.filteredItems
        delegate: Item {
            id: cr
            required property var modelData
            required property int index
            readonly property bool sel: index === Math.min(clipBody.panel.spSel, clipBody.filteredItems.length - 1)
            width: ListView.view.width
            height: clipBody.rowH

            Rectangle {
                anchors.fill: parent
                anchors.topMargin: 2; anchors.bottomMargin: 2
                radius: 12
                color: clipBody.host.accent
                opacity: cr.sel ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: clipBody.host.reduceMotion ? 0 : Theme.fast } }
            }
            Item {
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                width: 34; height: 34
                Rectangle {
                    visible: cr.modelData.kind === "text" || cr.modelData.kind === "url"
                    anchors.fill: parent
                    radius: 9
                    color: cr.sel ? Qt.rgba(1, 1, 1, 0.22) : (clipBody.host.panelDarkMode ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.06))
                    BarGlyph {
                        anchors.centerIn: parent
                        width: 18; height: 18
                        kind: cr.modelData.kind === "url" ? "link" : "doc"
                        color: cr.sel ? "white" : clipBody.barPal.fg2
                    }
                }
                Rectangle {
                    visible: cr.modelData.kind === "color"
                    anchors.fill: parent
                    radius: 9
                    color: cr.modelData.kind === "color" ? cr.modelData.color : "transparent"
                    border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.25)
                }
                Item {
                    visible: cr.modelData.kind === "image"
                    anchors.fill: parent
                    Rectangle { anchors.fill: parent; radius: 9; color: clipBody.host.panelDarkMode ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.06) }
                    Image {
                        anchors.fill: parent
                        source: cr.modelData.kind === "image" ? cr.modelData.thumb : ""
                        sourceSize: Qt.size(72, 72)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        layer.enabled: cr.modelData.kind === "image"
                        layer.effect: MultiEffect {
                            maskEnabled: true
                            maskSource: thMask
                            maskThresholdMin: 0.5
                            maskSpreadAtMin: 1.0
                        }
                    }
                    Item {
                        id: thMask
                        anchors.fill: parent
                        visible: false
                        layer.enabled: true
                        Rectangle { anchors.fill: parent; radius: 9; color: "black" }
                    }
                }
            }
            Text {
                x: 58; y: 8
                width: parent.width - 58 - (cr.sel ? clipHintChip.width + 24 : 18)
                elide: Text.ElideRight
                text: cr.modelData ? cr.modelData.title : ""
                color: cr.sel ? "white" : clipBody.barPal.fg
                font.family: clipBody.host.fontForWeight(Font.Medium, clipBody.barPal.fam); font.pixelSize: 14; font.weight: Font.Medium
            }
            Text {
                x: 58; y: 29
                width: parent.width - 58 - (cr.sel ? clipHintChip.width + 24 : 18)
                elide: Text.ElideRight
                text: cr.modelData ? cr.modelData.sub : ""
                color: cr.sel ? Qt.rgba(1, 1, 1, 0.80) : clipBody.barPal.fg3
                font.family: clipBody.host.fontForWeight(Font.Normal, clipBody.barPal.fam); font.pixelSize: 12
            }
            KeyHintChip {
                id: clipHintChip
                visible: cr.sel
                anchors.right: parent.right; anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                inverted: true
                darkMode: clipBody.host.panelDarkMode
                fgColor: clipBody.barPal.fg2
                fontFamily: clipBody.host.fontForWeight(Font.Normal, clipBody.barPal.fam)
                label: clipBody.host.clipAutoPaste ? I18n.tr("\u21B5 Paste") : I18n.tr("\u21B5 Copy")
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                property point press: Qt.point(0, 0)
                property bool dragged: false
                onEntered: { if (clipBody.panel.spSel !== cr.index) { clipBody.panel.spHover = true; clipBody.panel.spSel = cr.index; } }
                onPressed: mouse => { press = mapToItem(clipBody.dragRoot, mouse.x, mouse.y); dragged = false; }
                onPositionChanged: mouse => {
                    if (!pressed) return;
                    const p = mapToItem(clipBody.dragRoot, mouse.x, mouse.y);
                    if (!dragged && Math.abs(p.x - press.x) + Math.abs(p.y - press.y) > 14) { dragged = true; clipBody.dragStarted(cr.modelData); }
                    if (dragged) clipBody.dragMoved(p.x, p.y);
                }
                onReleased: mouse => {
                    if (!dragged) return;
                    const p = mapToItem(clipBody.dragRoot, mouse.x, mouse.y);
                    const b = clipBody.cardBounds;
                    const out = p.x < b.x || p.x > b.x + b.width || p.y < b.y || p.y > b.y + b.height;
                    clipBody.dragDropped(out);
                }
                onCanceled: {
                    if (!dragged) return;
                    dragged = false;
                    clipBody.dragDropped(false);
                }
                onClicked: if (!dragged) {
                    clipBody.panel.pop = "";
                    if (cr.modelData && cr.modelData.run) cr.modelData.run();
                }
            }
        }
    }

    Column {
        visible: clipBody.filteredItems.length === 0
        x: 20; y: 48
        width: parent.width - 40
        height: 120
        spacing: 6
        topPadding: 34
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: clipBody.emptyTitle
            color: clipBody.barPal.fg
            font.family: clipBody.host.fontForWeight(Font.Medium, clipBody.barPal.fam); font.pixelSize: 15; font.weight: Font.Medium
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: clipBody.emptySub
            color: clipBody.barPal.fg2
            font.family: clipBody.host.fontForWeight(Font.Normal, clipBody.barPal.fam); font.pixelSize: 12
        }
    }
}
