pragma ComponentBehavior: Bound
import QtQuick
import UI
import Lerp.Core
import Lerp.System
import ".."
import "../ControlCenterLayout.js" as CCLayout

Item {
    id: gallery

    required property var catalog
    required property var inPlanMap
    required property string demiFont
    property var dragRoot: null
    property string draggingId: ""

    signal controlAdded(string controlId)
    signal dragStarted(var item, real sx, real sy)
    signal dragMoved(real sx, real sy)
    signal dragEnded(string controlId, real sx, real sy)
    signal dragCanceled
    signal resetClicked
    signal doneClicked

    property string selectedCategory: "all"
    property string query: ""

    readonly property int sidebarW: 226
    readonly property int footerH: 52
    readonly property real cornerR: 22
    readonly property bool blurActive: !Theme.reduceTransparency && GlassPolicy.nativeMaterial

    function clearSearch() {
        searchField.clear();
        query = "";
    }

    readonly property var activeCategories: {
        var catList = gallery.catalog || [];
        var present = {};
        for (var i = 0; i < catList.length; i++) {
            var c = catList[i].category || "connectivity";
            present[c] = true;
        }
        var out = [];
        for (var j = 0; j < CCLayout.categories.length; j++) {
            var meta = CCLayout.categories[j];
            if (meta.id === "all" || present[meta.id]) out.push(meta);
        }
        return out;
    }

    readonly property var sections: {
        var catList = gallery.catalog || [];
        var q = String(gallery.query || "").trim().toLowerCase();
        var filtered = [];
        for (var i = 0; i < catList.length; i++) {
            var item = catList[i];
            if (q !== "") {
                var lbl = String(item.label || item.id || "").toLowerCase();
                var cid = String(item.category || "").toLowerCase();
                if (lbl.indexOf(q) < 0 && cid.indexOf(q) < 0) continue;
            } else if (gallery.selectedCategory !== "all") {
                if ((item.category || "connectivity") !== gallery.selectedCategory) continue;
            }
            filtered.push(item);
        }
        if (q !== "") {
            return filtered.length > 0
                ? [{ id: "search", label: I18n.tr("Search Results"), items: filtered }]
                : [];
        }
        var groups = {};
        for (var k = 0; k < filtered.length; k++) {
            var c = filtered[k].category || "connectivity";
            if (!groups[c]) groups[c] = [];
            groups[c].push(filtered[k]);
        }
        var out = [];
        for (var m = 0; m < CCLayout.categories.length; m++) {
            var meta = CCLayout.categories[m];
            if (meta.id === "all") continue;
            if (groups[meta.id] && groups[meta.id].length > 0) {
                out.push({ id: meta.id, label: I18n.tr(meta.label), items: groups[meta.id] });
            }
        }
        return out;
    }

    GlassDropShadow {
        visible: gallery.width > 1 && gallery.height > 1
        targetWidth: gallery.width
        targetHeight: gallery.height
        radius: gallery.cornerR
        spread: 26
        offsetY: 8
        shadowAlpha: Theme.dark ? 0.32 : 0.16
    }

    // Dedicated lerp-blur-v1 Dual-Kawase backdrop for the Controls Gallery window.
    BackdropShape {
        anchors.fill: parent
        radius: gallery.cornerR
        variant: "kawase"
        active: gallery.blurActive
    }

    // Left sidebar: brighter frosted Kawase pane with SearchField + NavRow + Glyph.
    Item {
        id: sidebar
        x: 0
        y: 0
        width: gallery.sidebarW
        height: parent.height

        Rectangle {
            anchors.fill: parent
            topLeftRadius: gallery.cornerR
            bottomLeftRadius: gallery.cornerR
            topRightRadius: 0
            bottomRightRadius: 0
            color: gallery.blurActive
                ? (Theme.dark ? Qt.rgba(0.16, 0.16, 0.18, 0.62) : Qt.rgba(0.99, 0.98, 0.97, 0.64))
                : (Theme.dark ? "#232325" : "#F3F3F5")
        }

        Divider {
            anchors.right: parent.right
            y: 0
            width: 1
            height: parent.height
        }

        SearchField {
            id: searchField
            x: 12
            y: 14
            width: parent.width - 24
            placeholder: I18n.tr("Search Controls")
            onTextChanged: gallery.query = text
        }

        ScrollArea {
            id: navScroll
            x: 7
            y: 52
            width: parent.width - 15
            height: parent.height - y - 10
            showScrollBar: false
            feather: false

            Column {
                id: navCol
                x: 3
                width: parent.width - 6
                topPadding: 4
                bottomPadding: 8
                spacing: 2

                Repeater {
                    model: gallery.activeCategories

                    NavRow {
                        id: catNav
                        required property var modelData
                        width: navCol.width
                        selected: gallery.query === "" && gallery.selectedCategory === modelData.id
                        active: true
                        label: I18n.tr(modelData.label)
                        onClicked: {
                            gallery.clearSearch();
                            gallery.selectedCategory = modelData.id;
                        }

                        Item {
                            width: 24
                            height: 24

                            WGlyph {
                                visible: catNav.modelData.id === "all"
                                anchors.centerIn: parent
                                width: 17
                                height: 17
                                kind: "cc"
                                color: catNav.selected ? Theme.colors.selectedText : Theme.colors.text
                            }

                            Glyph {
                                visible: catNav.modelData.id !== "all"
                                anchors.centerIn: parent
                                width: 22
                                height: 22
                                wg: catNav.modelData.glyph || "cc"
                                c1: catNav.modelData.c1 || Theme.glyph.c1
                                c2: catNav.modelData.c2 || Theme.glyph.c2
                            }
                        }
                    }
                }
            }
        }
    }

    // Right pane: frosted Kawase surface with control preview tiles (no nested BackdropShape).
    Item {
        id: mainPane
        x: gallery.sidebarW
        y: 0
        width: parent.width - gallery.sidebarW
        height: parent.height

        Rectangle {
            anchors.fill: parent
            topLeftRadius: 0
            bottomLeftRadius: 0
            topRightRadius: gallery.cornerR
            bottomRightRadius: gallery.cornerR
            color: gallery.blurActive
                ? (Theme.dark ? Qt.rgba(0.11, 0.11, 0.13, 0.56) : Qt.rgba(0.99, 0.98, 0.97, 0.48))
                : (Theme.dark ? "#1b1b1b" : "#FFFFFF")
        }

        ScrollArea {
            id: bodyScroll
            x: 0
            y: 0
            width: parent.width
            height: parent.height - gallery.footerH
            interactive: gallery.draggingId === ""
            feather: false
            scrollBarMaterial: "liquid"

            Column {
                id: bodyCol
                x: 24
                y: 18
                width: Math.max(0, bodyScroll.width - 48)
                bottomPadding: 24
                spacing: 20

                // Introductory banner shown when viewing all categories.
                Item {
                    visible: gallery.query === "" && gallery.selectedCategory === "all"
                    width: parent.width
                    height: heroCol.implicitHeight + 28

                    Rectangle {
                        anchors.fill: parent
                        radius: 16
                        color: Theme.dark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.05)
                    }

                    Column {
                        id: heroCol
                        x: 18
                        y: 14
                        width: parent.width - 36
                        spacing: 4

                        Text {
                            width: parent.width
                            text: I18n.tr("Customise Control Centre")
                            color: Theme.colors.text
                            font.family: Theme.fontForWeight(Font.DemiBold)
                            font.pixelSize: Theme.type.title
                            font.weight: Font.DemiBold
                        }

                        Text {
                            width: parent.width
                            text: I18n.tr("Resize and rearrange controls to customise what matters most to you. Drag any control into Control Centre or click + to add.")
                            color: Theme.colors.text2
                            font.family: Theme.fontForWeight(Font.Normal)
                            font.pixelSize: Theme.type.footnote
                            wrapMode: Text.WordWrap
                        }
                    }
                }

                StatusRow {
                    visible: gallery.sections.length === 0
                    width: parent.width
                    title: I18n.tr("No Matching Controls")
                    subtitle: I18n.tr("Try searching with a different control or category name.")
                }

                Repeater {
                    model: gallery.sections

                    Column {
                        id: secBlock
                        required property var modelData
                        required property int index
                        width: bodyCol.width
                        spacing: 14

                        Divider {
                            visible: secBlock.index > 0
                            width: parent.width
                        }

                        Text {
                            text: secBlock.modelData.label
                            color: Theme.colors.text2
                            font.family: Theme.fontForWeight(Font.Medium)
                            font.pixelSize: Theme.type.footnote
                            font.weight: Font.Medium
                        }

                        Flow {
                            width: parent.width
                            spacing: 20

                            Repeater {
                                model: secBlock.modelData.items

                                Item {
                                    id: itemWrap
                                    required property var modelData
                                    readonly property bool added: !!(gallery.inPlanMap && gallery.inPlanMap[modelData.id])
                                    readonly property bool beingDragged: gallery.draggingId === modelData.id
                                    readonly property int defW: modelData.w || 1
                                    readonly property int defH: modelData.h || 1
                                    readonly property bool isSlider: modelData.id === "display" || modelData.id === "sound" || modelData.kind === "slider"
                                    readonly property real tileW: isSlider ? 248 : (defW >= 2 ? 140 : 64)
                                    readonly property real tileH: defH >= 2 ? 132 : 64
                                    readonly property real tileR: isSlider ? 26 : (defH >= 2 ? 26 : 32)

                                    width: Math.max(tileW, 78)
                                    height: tileH + 34

                                    Item {
                                        id: previewTile
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        y: 4
                                        width: itemWrap.tileW
                                        height: itemWrap.tileH
                                        opacity: itemWrap.beingDragged ? 0.35 : (itemWrap.added ? 0.62 : 1.0)
                                        scale: prevMa.pressed && !itemWrap.beingDragged && !itemWrap.added ? 0.96 : 1.0

                                        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                                        Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }

                                        CCPreviewTile {
                                            anchors.fill: parent
                                            item: itemWrap.modelData
                                            demiFont: gallery.demiFont
                                            cornerRadius: itemWrap.tileR
                                            interactiveLight: !itemWrap.added && !itemWrap.beingDragged
                                            pointerActive: prevMa.containsMouse && !itemWrap.added
                                            pointerPos: Qt.point(prevMa.mouseX, prevMa.mouseY)
                                            hoverFactor: prevMa.containsMouse && !itemWrap.added ? 1.0 : 0.0
                                            pressFactor: prevMa.pressed && !itemWrap.added ? 1.0 : 0.0
                                        }

                                        // Green hover "+" badge.
                                        Rectangle {
                                            visible: !itemWrap.added && !itemWrap.beingDragged
                                            z: 6
                                            x: -4
                                            y: -4
                                            width: 24
                                            height: 24
                                            radius: 12
                                            color: "#30D158"
                                            border.width: 1
                                            border.color: Qt.rgba(1, 1, 1, 0.30)
                                            opacity: prevMa.containsMouse ? 1.0 : 0.0
                                            scale: prevMa.containsMouse ? 1.0 : 0.72
                                            Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                                            Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
                                            Rectangle { anchors.centerIn: parent; width: 10; height: 2; radius: 1; color: "#FFFFFF" }
                                            Rectangle { anchors.centerIn: parent; width: 2; height: 10; radius: 1; color: "#FFFFFF" }
                                        }

                                        // Subtle checkmark badge when already placed in Control Centre.
                                        Rectangle {
                                            visible: itemWrap.added
                                            z: 6
                                            x: -4
                                            y: -4
                                            width: 22
                                            height: 22
                                            radius: 11
                                            color: Theme.dark ? Qt.rgba(0.22, 0.25, 0.29, 0.94) : Qt.rgba(0.86, 0.88, 0.90, 0.96)
                                            border.width: 0.9
                                            border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.14)
                                            WGlyph {
                                                anchors.centerIn: parent
                                                width: 11
                                                height: 11
                                                kind: "check"
                                                color: Theme.colors.text
                                            }
                                        }

                                        MouseArea {
                                            id: prevMa
                                            anchors.fill: parent
                                            anchors.margins: -4
                                            z: 8
                                            hoverEnabled: true
                                            preventStealing: true
                                            cursorShape: itemWrap.added
                                                ? Qt.ArrowCursor
                                                : (itemWrap.beingDragged ? Qt.ClosedHandCursor : Qt.OpenHandCursor)

                                            property real pressX: 0
                                            property real pressY: 0
                                            property bool dragged: false

                                            onPressed: function (mouse) {
                                                if (itemWrap.added) return;
                                                var ref = gallery.dragRoot || gallery;
                                                var pt = mapToItem(ref, mouse.x, mouse.y);
                                                pressX = pt.x;
                                                pressY = pt.y;
                                                dragged = false;
                                            }
                                            onPositionChanged: function (mouse) {
                                                if (!pressed || itemWrap.added) return;
                                                var ref = gallery.dragRoot || gallery;
                                                var pt = mapToItem(ref, mouse.x, mouse.y);
                                                var dx = pt.x - pressX;
                                                var dy = pt.y - pressY;
                                                if (!dragged && (dx * dx + dy * dy) > 36) {
                                                    dragged = true;
                                                    gallery.dragStarted(itemWrap.modelData, pt.x, pt.y);
                                                } else if (dragged) {
                                                    gallery.dragMoved(pt.x, pt.y);
                                                }
                                            }
                                            onReleased: function (mouse) {
                                                if (itemWrap.added) return;
                                                var ref = gallery.dragRoot || gallery;
                                                var pt = mapToItem(ref, mouse.x, mouse.y);
                                                var wasDragged = dragged;
                                                dragged = false;
                                                if (wasDragged) gallery.dragEnded(itemWrap.modelData.id, pt.x, pt.y);
                                                else gallery.controlAdded(itemWrap.modelData.id);
                                            }
                                            onCanceled: {
                                                var wasDragged = dragged;
                                                dragged = false;
                                                if (wasDragged) gallery.dragCanceled();
                                            }
                                        }
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        y: itemWrap.tileH + 10
                                        width: parent.width + 6
                                        horizontalAlignment: Text.AlignHCenter
                                        text: itemWrap.modelData.label || itemWrap.modelData.id
                                        color: Theme.colors.text
                                        opacity: itemWrap.added ? 0.62 : 0.92
                                        font.family: Theme.fontForWeight(Font.Medium)
                                        font.pixelSize: Theme.type.footnote
                                        font.weight: Font.Medium
                                        wrapMode: Text.WordWrap
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Bottom footer bar with native UI Divider & Button controls.
        Item {
            id: footer
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: gallery.footerH

            Divider {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
            }

            Text {
                x: 20
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, footerBtns.x - 32)
                text: I18n.tr("Drag a control to place it in Control Centre...")
                color: Theme.colors.text
                opacity: 0.82
                font.family: Theme.fontForWeight(Font.Normal)
                font.pixelSize: Theme.type.footnote
                elide: Text.ElideRight
            }

            Row {
                id: footerBtns
                anchors.right: parent.right
                anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.space.sm

                Button {
                    variant: "secondary"
                    size: "regular"
                    text: I18n.tr("Reset")
                    onClicked: gallery.resetClicked()
                }

                Button {
                    variant: "primary"
                    size: "regular"
                    text: I18n.tr("Done")
                    onClicked: gallery.doneClicked()
                }
            }
        }
    }

    // Outer window hairline border.
    Rectangle {
        z: 12
        anchors.fill: parent
        radius: gallery.cornerR
        color: "transparent"
        border.width: 1
        border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.55)
    }
}
