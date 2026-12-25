pragma ComponentBehavior: Bound
import QtQuick
import UI
import Quickshell
import Quickshell.Wayland
import Lerp.Core

PanelWindow {
    id: win

    required property var host
    required property var panel
    required property var screenInfo
    required property var barPal

    readonly property real screenW: (screenInfo && screenInfo.width > 0) ? screenInfo.width : 1536
    readonly property real screenH: (screenInfo && screenInfo.height > 0) ? screenInfo.height : 864
    readonly property int modalW: Math.max(320, Math.min(980, Math.round(screenW - 120)))
    readonly property int modalH: Math.max(240, Math.min(640, Math.round(screenH - 160)))

    screen: screenInfo
    anchors {}
    implicitWidth: Math.min(Math.round(screenW), modalW + 64)
    implicitHeight: Math.min(Math.round(screenH), modalH + 64)
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    mask: Region { item: (win.host.wpOpen && win.panel.toastScreen) ? modal : null }
    visible: (host.wpOpen && panel.toastScreen) || modal.opacity > 0

    WlrLayershell.namespace: "lerp-wallpaper"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: (host.wpOpen && panel.toastScreen) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Item {
        id: root
        anchors.fill: parent
        focus: true

        function applySelected() {
            var list = win.host.wpShown;
            if (!list || list.length === 0) return;
            var entry = list[(grid.currentIndex >= 0 && grid.currentIndex < list.length) ? grid.currentIndex : 0];
            if (!entry || !entry.path) return;
            win.host.wpApply(entry.path);
            WallpaperService.wpOpen = false;
        }

        function toggleSelectedFav() {
            var list = win.host.wpShown;
            if (!list || grid.currentIndex < 0 || grid.currentIndex >= list.length) return;
            var entry = list[grid.currentIndex];
            if (entry && entry.path) win.host.wpToggleFav(entry.path);
        }

        Keys.onEscapePressed: event => {
            if (win.host.wpQuery !== "") WallpaperService.wpQuery = "";
            else WallpaperService.wpOpen = false;
            event.accepted = true;
        }

        function resetForOpen() {
            if (!win.host.wpOpen || !win.panel.toastScreen) return;
            WallpaperService.wpQuery = "";
            searchInput.text = "";
            grid.currentIndex = 0;
            grid.positionViewAtBeginning();
            grid.forceActiveFocus();
        }

        Component.onCompleted: {
            if (win.host.wpOpen && win.panel.toastScreen) Qt.callLater(resetForOpen);
        }

        Connections {
            target: WallpaperService
            function onWpOpenChanged() {
                if (win.host.wpOpen && win.panel.toastScreen) Qt.callLater(root.resetForOpen);
            }
            function onWpQueryChanged() {
                if (searchInput.text !== win.host.wpQuery) {
                    searchInput.text = win.host.wpQuery;
                    searchInput.cursorPosition = searchInput.text.length;
                }
                grid.currentIndex = 0; grid.positionViewAtBeginning();
            }
        }

        Item {
            id: modal
            width: win.modalW
            height: win.modalH
            anchors.centerIn: parent
            opacity: (win.host.wpOpen && win.panel.toastScreen) ? 1 : 0
            scale: (win.host.wpOpen && win.panel.toastScreen) ? 1.0 : 0.96

            readonly property color textCol: win.host.effDark ? "#f5f5f7" : "#18181b"
            readonly property color dimCol: win.host.effDark ? Qt.rgba(1, 1, 1, 0.58) : Qt.rgba(0, 0, 0, 0.55)
            readonly property color fieldBg: win.host.effDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.06)
            readonly property color fieldBorder: win.host.effDark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.12)
            readonly property color cardBorderCol: fieldBorder

            Behavior on opacity { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic } }

            LGlass {
                anchors.fill: parent
                dark: win.host.effDark
                cornerR: 28
                tint: win.host.glassOpacity
            }

            MenuBorder { anchors.fill: parent; z: 2; cornerR: 28; dark: win.host.effDark; tint: win.host.menuBorderColor }

            // Swallow clicks inside the modal so they do not hit the backdrop closer.
            MouseArea { anchors.fill: parent; z: 0; acceptedButtons: Qt.AllButtons; onPressed: mouse => mouse.accepted = true }

            Item {
                id: content
                anchors.fill: parent; z: 1

                Item {
                    id: headerRow
                    y: 14; height: 34
                    anchors { left: parent.left; right: parent.right; leftMargin: 18; rightMargin: 18 }

                    Text {
                        id: titleLabel
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                        text: I18n.tr("Wallpapers"); color: modal.textCol
                        font { family: Theme.fontForWeight(Font.DemiBold); pixelSize: 17; weight: Font.DemiBold }
                    }

                    Rectangle {
                        id: dirField
                        anchors { left: titleLabel.right; leftMargin: 14; right: chooseBtn.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        height: 28; radius: 8; color: modal.fieldBg
                        border { width: 1; color: dirInput.activeFocus ? win.barPal.accent : modal.fieldBorder }

                        MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: dirInput.forceActiveFocus() }

                        TextInput {
                            id: dirInput
                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                            verticalAlignment: TextInput.AlignVCenter; text: win.host.wpDirEff; color: modal.textCol
                            selectionColor: win.barPal.accent; selectedTextColor: Theme.readableOn(win.barPal.accent)
                            selectByMouse: true; clip: true; font { family: Theme.fontFamily; pixelSize: 12 }
                            onAccepted: { win.host.wpSetDir(text); grid.forceActiveFocus(); }
                            Keys.onEscapePressed: event => { dirInput.text = win.host.wpDirEff; grid.forceActiveFocus(); event.accepted = true; }
                            Connections { target: WallpaperService; function onWpDirEffChanged() { dirInput.text = win.host.wpDirEff; } }
                        }
                    }

                    Rectangle {
                        id: chooseBtn
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        height: 28; width: chooseLabel.implicitWidth + 24; radius: 8
                        border { width: 1; color: modal.fieldBorder }
                        color: chooseArea.pressed
                            ? (win.host.effDark ? Qt.rgba(1, 1, 1, 0.20) : Qt.rgba(0, 0, 0, 0.15))
                            : chooseArea.containsMouse
                            ? (win.host.effDark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.10))
                            : modal.fieldBg

                        Text {
                            id: chooseLabel
                            anchors.centerIn: parent; text: I18n.tr("Choose…"); color: modal.textCol
                            font { family: Theme.fontForWeight(Font.Medium); pixelSize: 12; weight: Font.Medium }
                        }

                        MouseArea { id: chooseArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.host.wpPickFolder() }
                    }
                }

                Item {
                    id: searchRow
                    y: 54; height: 28
                    anchors { left: parent.left; right: parent.right; leftMargin: 18; rightMargin: 18 }

                    Rectangle {
                        id: searchBox
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                        width: Math.min(300, Math.floor(parent.width * 0.42)); height: 28; radius: 8
                        color: modal.fieldBg; border { width: 1; color: searchInput.activeFocus ? win.barPal.accent : modal.fieldBorder }

                        MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: searchInput.forceActiveFocus() }

                        BarGlyph {
                            id: searchIcon
                            kind: "search"; x: 9; width: 14; height: 14; opacity: 0.72; anchors.verticalCenter: parent.verticalCenter
                            color: modal.dimCol
                        }

                        TextInput {
                            id: searchInput
                            anchors { left: searchIcon.right; leftMargin: 6; right: clearBtn.visible ? clearBtn.left : parent.right; rightMargin: clearBtn.visible ? 4 : 9 }
                            height: parent.height; verticalAlignment: TextInput.AlignVCenter; color: modal.textCol
                            selectionColor: win.barPal.accent; selectedTextColor: Theme.readableOn(win.barPal.accent)
                            selectByMouse: true; clip: true; font { family: Theme.fontFamily; pixelSize: 13 }
                            onTextEdited: WallpaperService.wpQuery = text
                            Keys.onDownPressed: event => { grid.forceActiveFocus(); event.accepted = true; }
                            Keys.onReturnPressed: event => { root.applySelected(); event.accepted = true; }
                            Keys.onEnterPressed: event => { root.applySelected(); event.accepted = true; }
                            Keys.onEscapePressed: event => {
                                if (win.host.wpQuery !== "" || searchInput.text !== "") { WallpaperService.wpQuery = ""; searchInput.text = ""; }
                                else WallpaperService.wpOpen = false;
                                event.accepted = true;
                            }
                        }

                        Text {
                            anchors { left: searchInput.left; right: searchInput.right; verticalCenter: parent.verticalCenter }
                            visible: searchInput.text === ""; text: I18n.tr("Search"); color: modal.dimCol; elide: Text.ElideRight
                            font { family: Theme.fontFamily; pixelSize: 13 }
                        }

                        Rectangle {
                            id: clearBtn
                            anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }
                            width: 18; height: 18; radius: 9; visible: win.host.wpQuery !== ""
                            color: clearArea.containsMouse ? (win.host.effDark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.16)) : (win.host.effDark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08))

                            Text { anchors.centerIn: parent; text: "×"; color: modal.textCol; font { pixelSize: 12; weight: Font.Medium } }

                            MouseArea {
                                id: clearArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { WallpaperService.wpQuery = ""; searchInput.text = ""; }
                            }
                        }
                    }

                    Text {
                        id: statusText
                        anchors { left: searchBox.right; leftMargin: 12; right: parent.right; verticalCenter: parent.verticalCenter }
                        horizontalAlignment: Text.AlignRight; elide: Text.ElideLeft
                        font { family: Theme.fontFamily; pixelSize: 12 }
                        color: win.host.wpStatus !== "" ? "#ff453a" : modal.dimCol
                        text: {
                            if (win.host.wpStatus !== "") return win.host.wpStatus;
                            var n = win.host.wpShown ? win.host.wpShown.length : 0;
                            var parts = [n + (n === 1 ? " image" : " images")];
                            if (win.host.wallpaperFavs && win.host.wallpaperFavs.length > 0) parts.push("★ first");
                            parts.push("Enter apply · Space ★ · / search");
                            return parts.join(" · ");
                        }
                    }
                }

                GridView {
                    id: grid
                    anchors { top: parent.top; topMargin: 94; left: parent.left; leftMargin: 13; right: parent.right; rightMargin: 20; bottom: parent.bottom; bottomMargin: 14 }

                    readonly property int cols: Math.max(2, Math.floor(width / 210))
                    cellWidth: Math.max(1, Math.floor(width / cols))
                    cellHeight: Math.round(cellWidth * 0.64)
                    model: win.host.wpShown
                    keyNavigationEnabled: true; highlightMoveDuration: 0; clip: true; boundsBehavior: Flickable.StopAtBounds

                    Keys.onReturnPressed: event => { root.applySelected(); event.accepted = true; }
                    Keys.onEnterPressed: event => { root.applySelected(); event.accepted = true; }
                    Keys.onSpacePressed: event => { root.toggleSelectedFav(); event.accepted = true; }
                    Keys.onPressed: event => {
                        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return;
                        if (event.text === "/") {
                            searchInput.forceActiveFocus(); event.accepted = true;
                        } else if (event.text && event.text.length === 1 && event.text.charCodeAt(0) > 32) {
                            searchInput.forceActiveFocus();
                            WallpaperService.wpQuery = String(win.host.wpQuery || "") + event.text;
                            event.accepted = true;
                        }
                    }

                    delegate: Item {
                        id: card
                        width: grid.cellWidth; height: grid.cellHeight

                        required property var modelData
                        required property int index

                        readonly property bool isSelected: GridView.isCurrentItem
                        readonly property bool hovered: cardArea.containsMouse
                        readonly property bool isCurrent: modelData.video
                            ? (win.host.wallpaperVideo === modelData.path)
                            : (win.host.wallpaperVideo === "" && win.host.wallpaperPath === modelData.path)

                        Item {
                            id: cardFrame
                            anchors { fill: parent; margins: 5 }

                            Item {
                                id: cardContent
                                anchors.fill: parent
                                layer.enabled: true
                                layer.smooth: true
                                layer.effect: ShaderEffect {
                                    property size size: Qt.size(cardContent.width, cardContent.height)
                                    property real radius: 12.0
                                    fragmentShader: Qt.resolvedUrl("../roundedclip.frag.qsb")
                                }

                                Rectangle { anchors.fill: parent; color: win.host.effDark ? "#1e1e22" : "#e4e4e7" }

                                Image {
                                    anchors.fill: parent
                                    source: Paths.fileUrl(card.modelData.video ? card.modelData.thumb : card.modelData.path)
                                    sourceSize.width: 420; fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false
                                }

                                Loader {
                                    anchors.fill: parent
                                    active: card.modelData.video && card.modelData.preview !== "" && (card.isSelected || card.hovered) && win.host.wpOpen
                                    sourceComponent: AnimatedImage {
                                        anchors.fill: parent; source: Paths.fileUrl(card.modelData.preview)
                                        fillMode: Image.PreserveAspectCrop; playing: true; asynchronous: true; cache: false
                                    }
                                }

                                Rectangle {
                                    visible: card.modelData.video; x: 8; y: 8; height: 20; width: videoBadgeText.implicitWidth + 14; radius: 10
                                    color: Qt.rgba(0, 0, 0, 0.62)
                                    Text {
                                        id: videoBadgeText; anchors.centerIn: parent; text: "▶  Animated"; color: "#ffffff"
                                        font { family: Theme.fontForWeight(Font.DemiBold); pixelSize: 10; weight: Font.DemiBold }
                                    }
                                }
                            }

                            Item {
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                height: 28
                                clip: true
                                opacity: (card.hovered || card.isSelected) ? 1 : 0
                                visible: opacity > 0.005
                                Behavior on opacity { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }

                                Rectangle {
                                    y: -12
                                    width: parent.width
                                    height: parent.height + 12
                                    radius: 12
                                    color: Qt.rgba(0, 0, 0, 0.68)
                                }

                                Text {
                                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                    verticalAlignment: Text.AlignVCenter; text: card.modelData.name || ""; color: "#ffffff"; elide: Text.ElideMiddle
                                    font { family: Theme.fontFamily; pixelSize: 11 }
                                }
                            }

                            MouseArea {
                                id: cardArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onEntered: { if (grid.currentIndex !== card.index) grid.currentIndex = card.index; }
                                onClicked: { win.host.wpApply(card.modelData.path); WallpaperService.wpOpen = false; }
                            }

                            Rectangle {
                                id: favBtn
                                anchors { top: parent.top; right: parent.right; margins: 8 }
                                width: 26; height: 26; radius: 13
                                color: favArea.containsMouse ? Qt.rgba(0, 0, 0, 0.72) : Qt.rgba(0, 0, 0, 0.48)
                                opacity: (card.modelData.fav || card.hovered || card.isSelected) ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }

                                Text { anchors.centerIn: parent; text: card.modelData.fav ? "★" : "☆"; color: card.modelData.fav ? "#ffd60a" : "#ffffff"; font.pixelSize: 14 }
                                MouseArea { id: favArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.host.wpToggleFav(card.modelData.path) }
                            }

                            Rectangle {
                                anchors.fill: parent; radius: 12; color: "transparent"
                                border.width: card.isSelected ? 3 : (card.isCurrent ? 2 : 1)
                                border.color: card.isSelected ? win.barPal.accent : (card.isCurrent ? "#ffffff" : modal.cardBorderCol)
                            }
                        }
                    }
                }

                LiquidScrollBar {
                    anchors { top: grid.top; bottom: grid.bottom; right: parent.right; rightMargin: 4 }
                    flick: grid
                    dark: win.host.effDark
                    alwaysVisible: true
                    compact: true
                }

                Item {
                    anchors.fill: grid; visible: !win.host.wpShown || win.host.wpShown.length === 0

                    Column {
                        anchors.centerIn: parent; spacing: 6; width: Math.min(parent.width - 40, 420)

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter; width: parent.width
                            horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; color: modal.textCol
                            text: win.host.wpQuery !== "" ? I18n.tr("No wallpapers match your search") : I18n.tr("No wallpapers found in this folder")
                            font { family: Theme.fontForWeight(Font.DemiBold); pixelSize: 15; weight: Font.DemiBold }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter; width: parent.width
                            horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; color: modal.dimCol
                            font { family: Theme.fontFamily; pixelSize: 12 }
                            text: win.host.wpQuery !== ""
                                ? I18n.tr("Try a different search term or press Esc to clear.")
                                : I18n.tr("Choose a folder with images or videos, or add files to ") + win.host.wpDirEff
                        }
                    }
                }
            }
        }
    }
}
