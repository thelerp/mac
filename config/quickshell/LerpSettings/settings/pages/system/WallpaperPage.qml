import QtQuick
import Quickshell
import Quickshell.Io
import UI
import "../.."
import LerpCore
import LerpCore.I18n
import LerpFiles

PageBase {
    id: page
    title: I18n.tr("Wallpaper")
    description: I18n.tr("Dynamic light/dark wallpapers, your photos, animated wallpapers and solid colours.")

    readonly property var settings: page.ctx ? page.ctx.settings : null
    property int fitMode: 0         // 0 fill, 1 fit, 2 stretch, 3 centre, 4 tile
    property bool showAllDynamic: false
    property bool showAllPhotos: false
    property bool showAllAnimated: false
    property string activeSolidColor: ""
    property string solidStatus: ""

    readonly property var fitLabels: [
        I18n.tr("Fill Screen"),
        I18n.tr("Fit to Screen"),
        I18n.tr("Stretch to Fill Screen"),
        I18n.tr("Centre"),
        I18n.tr("Tile")
    ]
    readonly property var fitResizeArgs: ["crop", "fit", "stretch", "no", "no"]

    readonly property var files: page.ctx && page.ctx.bar ? page.ctx.bar.wpFiles : []
    readonly property string curVideo: page.ctx && page.ctx.bar && page.ctx.bar.wallpaperVideo ? String(page.ctx.bar.wallpaperVideo) : ""
    readonly property string curStill: {
        if (page.ctx && page.ctx.bar && (page.ctx.bar.wallpaperPath || "") !== "")
            return page.ctx.bar.wallpaperPath;
        return page.ctx && page.ctx.dock ? (page.ctx.dock.wallpaperPath || "") : "";
    }
    readonly property string curPath: curVideo !== "" ? curVideo : curStill
    readonly property bool hasPair: !!(page.ctx && page.ctx.bar && page.ctx.bar.wpHasPair) || page.activePair !== null

    readonly property var grouped: {
        var list = page.files || [];
        var buckets = ({});
        var order = [];
        for (var i = 0; i < list.length; i++) {
            var item = list[i];
            if (!item || item.video) continue;
            var p = String(item.path || "");
            var slash = p.lastIndexOf("/");
            var dir = p.slice(0, slash + 1);
            var base = p.slice(slash + 1);
            var m = /^(.*)[-_ ](light|dark|day|night)(\.[^.\/]+)$/i.exec(base);
            if (!m) continue;
            var stem = m[1].trim();
            if (stem === "") continue;
            var label = m[2].toLowerCase();
            var key = (dir + stem).toLowerCase();
            if (!buckets[key]) {
                buckets[key] = { name: stem, light: "", dark: "", fav: false };
                order.push(key);
            }
            if (label === "light" || label === "day") {
                if (buckets[key].light === "") buckets[key].light = p;
            } else if (buckets[key].dark === "") {
                buckets[key].dark = p;
            }
            if (item.fav) buckets[key].fav = true;
        }
        var pairs = [];
        var pairedMap = ({});
        for (var j = 0; j < order.length; j++) {
            var b = buckets[order[j]];
            if (b.light !== "" && b.dark !== "") {
                pairs.push(b);
                pairedMap[b.light] = true;
                pairedMap[b.dark] = true;
            }
        }
        var photos = [];
        var videos = [];
        for (var k = 0; k < list.length; k++) {
            var entry = list[k];
            if (!entry) continue;
            if (entry.video) videos.push(entry);
            else if (!pairedMap[entry.path]) photos.push(entry);
        }
        return { pairs: pairs, photos: photos, videos: videos };
    }

    readonly property var dynamicPairs: page.grouped.pairs
    readonly property var photoFiles: page.grouped.photos
    readonly property var videoFiles: page.grouped.videos
    readonly property var activePair: {
        if (page.curVideo !== "") return null;
        var pairs = page.dynamicPairs;
        for (var i = 0; i < pairs.length; i++) {
            if (pairs[i].light === page.curStill || pairs[i].dark === page.curStill)
                return pairs[i];
        }
        return null;
    }
    readonly property var shownDynamic: page.showAllDynamic ? page.dynamicPairs : page.dynamicPairs.slice(0, 4)
    readonly property var photoTiles: {
        var out = [{ isAdd: true, path: "", name: "", fav: false, video: false }];
        var list = page.showAllPhotos ? page.photoFiles : page.photoFiles.slice(0, 7);
        for (var i = 0; i < list.length; i++) out.push(list[i]);
        return out;
    }
    readonly property var shownVideos: page.showAllAnimated ? page.videoFiles : page.videoFiles.slice(0, 4)

    property bool scanning: false
    function refreshWallpapers() {
        if (!page.ctx || !page.ctx.bar) return;
        page.scanning = true;
        scanSettle.restart();
        page.ctx.bar.wpRefresh();
    }
    function pickPhoto() {
        if (!page.ctx || addPhotoProc.running) return;
        var dest = page.ctx.bar && page.ctx.bar.wpDirEff ? String(page.ctx.bar.wpDirEff) : "";
        if (dest === "") return;
        page.ctx.pickFile(I18n.tr("Add Wallpaper"), {
            zenity: "Images | *.png *.jpg *.jpeg *.webp *.bmp *.gif",
            kdialog: "*.png *.jpg *.jpeg *.webp *.bmp *.gif",
            startDir: Paths.home + "/Pictures"
        }, function(filePath, err) {
            if (err === "nopicker") {
                Quickshell.execDetached(["xdg-open", dest]);
                return;
            }
            if (filePath === "") return;
            addPhotoProc.command = ["sh", "-c",
                'dest="$1"; f="$2"; mkdir -p "$dest"; [ -f "$f" ] || exit 0; '
                + 'target="$dest/$(basename "$f")"; [ "$f" != "$target" ] && cp -f "$f" "$target"; '
                + 'printf "%s\\n" "$target"',
                "_", dest, filePath];
            addPhotoProc.running = true;
        }, page);
    }
    function applyFitMode(idx) {
        page.fitMode = idx;
        if (page.curStill === "" || page.curVideo !== "") return;
        var resize = page.fitResizeArgs[idx] || "crop";
        fitProc.command = ["sh", "-c",
            "p=\"$1\"; r=\"$2\"; "
            + "if command -v awww >/dev/null 2>&1 && awww query >/dev/null 2>&1; then "
            + "  awww img \"$p\" --resize \"$r\" --transition-type fade --transition-duration 0.4; "
            + "elif command -v swww >/dev/null 2>&1 && swww query >/dev/null 2>&1; then "
            + "  swww img \"$p\" --resize \"$r\" --transition-type fade --transition-duration 0.4; "
            + "fi", "sh", page.curStill, resize];
        fitProc.running = true;
    }
    function applySolidColor(hex) {
        var clean = String(hex || "").replace(/^#/, "").toLowerCase();
        if (!/^[0-9a-f]{6}$/.test(clean)) return;
        page.activeSolidColor = "#" + clean;
        page.solidStatus = "";
        var outPath = PathInfo.writeSolidColorPng(clean);
        if (outPath !== "") {
            if (page.ctx && page.ctx.bar) {
                page.ctx.bar.wpApply(outPath);
                page.solidStatus = I18n.tr("Applied solid wallpaper.");
            }
        } else {
            page.solidStatus = I18n.tr("Could not generate solid colour image.");
        }
    }
    function nameOf(p) {
        var n = p.substring(p.lastIndexOf("/") + 1);
        var k = n.lastIndexOf(".");
        return k > 0 ? n.substring(0, k) : n;
    }
    function currentTitle() {
        if (page.activePair) return page.activePair.name;
        if (page.curPath !== "") return page.nameOf(page.curPath);
        return I18n.tr("No wallpaper");
    }
    function pairSubtitle() {
        var a = page.ctx && page.ctx.bar ? page.ctx.bar.wallpaperAppearance : "auto";
        if (a === "auto") return I18n.tr("Follows Light / Dark Mode");
        if (a === "dynamic") return I18n.tr("Light by day, dark at night");
        if (a === "light") return I18n.tr("Always the light version");
        return I18n.tr("Always the dark version");
    }

    Timer {
        id: scanSettle
        interval: 2500
        repeat: false
        onTriggered: page.scanning = false
    }
    Process { id: fitProc }
    Process {
        id: addPhotoProc
        stdout: StdioCollector {
            onStreamFinished: {
                var added = text.trim();
                if (added !== "" && page.ctx && page.ctx.bar) {
                    page.refreshWallpapers();
                    page.ctx.bar.wpApply(added);
                }
            }
        }
    }

    Component.onCompleted: page.refreshWallpapers()
    onFilesChanged: if (page.files.length > 0) page.scanning = false

    Item {
        width: parent.width
        height: Math.max(curBox.height, rightPanel.height) + 4

        Rectangle {
            id: curBox
            x: 0; y: 2
            width: 170; height: 106
            radius: 10
            color: Theme.colors.ctrl

            RoundedPreviewMask {
                anchors.fill: parent
                radius: 10
                textureScale: 3
                borderColor: Theme.colors.cardBorder

                Rectangle {
                    anchors.fill: parent
                    color: page.activeSolidColor !== "" && page.curPath === "" ? page.activeSolidColor : Theme.colors.surfaceHigh
                }
                Image {
                    anchors.fill: parent
                    source: page.curStill !== "" ? Paths.fileUrl(page.curStill) : ""
                    sourceSize: Qt.size(Math.ceil(width * 3), Math.ceil(height * 3))
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true; mipmap: true; smooth: true
                }
            }
            Label {
                anchors.centerIn: parent
                width: implicitWidth
                visible: page.curVideo !== ""
                text: I18n.tr("Animated wallpaper")
                color: Theme.colors.text2
                font.pixelSize: Theme.type.small
                topPadding: 0; leftPadding: 0
            }
            Label {
                anchors.centerIn: parent
                width: implicitWidth
                visible: page.curPath === "" && page.activeSolidColor === ""
                text: I18n.tr("No wallpaper")
                color: Theme.colors.text2
                font.pixelSize: Theme.type.small
                topPadding: 0; leftPadding: 0
            }
        }

        Column {
            id: rightPanel
            x: curBox.width + 14
            y: 2
            width: Math.max(0, parent.width - x)
            spacing: 10

            Card {
                width: parent.width

                Field {
                    title: page.currentTitle()
                    subtitle: page.curVideo !== "" ? I18n.tr("Animated wallpaper")
                            : (page.hasPair ? page.pairSubtitle() : "")
                    SPopUp {
                        visible: page.hasPair
                        model: [I18n.tr("Automatic"), I18n.tr("Light"), I18n.tr("Dark"), I18n.tr("Dynamic")]
                        current: Math.max(0, ["auto", "light", "dark", "dynamic"].indexOf(page.ctx && page.ctx.bar ? page.ctx.bar.wallpaperAppearance : "auto"))
                        onPicked: i => {
                            if (!page.ctx || !page.ctx.bar) return;
                            var mode = ["auto", "light", "dark", "dynamic"][i];
                            page.ctx.bar.wpSetAppearance(mode);
                        }
                    }
                    SPopUp {
                        visible: !page.hasPair
                        enabled: page.curVideo === ""
                        model: page.fitLabels
                        current: page.fitMode
                        onPicked: i => page.applyFitMode(i)
                    }
                }
            }

            Row {
                anchors.right: parent.right
                spacing: 8

                Button {
                    text: I18n.tr("Open Folder\u2026")
                    onClicked: Quickshell.execDetached(["xdg-open", page.ctx && page.ctx.bar ? page.ctx.bar.wpDirEff : ""])
                }
                Button {
                    text: I18n.tr("Clock Appearance\u2026")
                    onClicked: if (page.ctx) page.ctx.push("lockscreen")
                }
            }
        }
    }

    Divider { width: parent.width }

    Item {
        width: parent.width
        height: 24

        Label {
            header: true
            width: Math.max(0, parent.width - dynAction.width - 12)
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.tr("Dynamic Wallpapers")
            topPadding: 0
        }
        Link {
            id: dynAction
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: page.dynamicPairs.length > 4
            text: page.showAllDynamic ? I18n.tr("Show Less") : (I18n.tr("Show All") + " (" + page.dynamicPairs.length + ")")
            onClicked: page.showAllDynamic = !page.showAllDynamic
        }
    }

    GridView {
        id: dynGrid
        width: parent.width
        cellWidth: Math.floor((width - 4) / 4)
        cellHeight: Math.round(cellWidth * 0.625) + 32
        height: contentHeight
        visible: page.shownDynamic.length > 0
        interactive: false
        clip: true
        model: page.shownDynamic

        delegate: ImageTile {
            id: dt
            required property var modelData
            width: dynGrid.cellWidth
            height: dynGrid.cellHeight
            source: "file://" + modelData.light
            splitSource: "file://" + modelData.dark
            label: modelData.name
            selected: page.curVideo === "" && (page.curStill === modelData.light || page.curStill === modelData.dark)
            onClicked: if (page.ctx && page.ctx.bar) page.ctx.bar.wpApplyPair(modelData.light, modelData.dark)

            Rectangle {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.margins: 6
                width: 18
                height: 18
                radius: 9
                color: Qt.rgba(0, 0, 0, 0.48)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.28)

                Rectangle {
                    anchors.centerIn: parent
                    width: 10
                    height: 10
                    radius: 5
                    color: "transparent"
                    border.width: 1.5
                    border.color: Theme.colors.selectedText

                    Item {
                        x: 5; y: 0
                        width: 5; height: 10
                        clip: true
                        Rectangle {
                            x: -5; y: 0
                            width: 10; height: 10
                            radius: 5
                            color: Theme.colors.selectedText
                        }
                    }
                }
            }
        }
    }

    Card {
        visible: page.dynamicPairs.length === 0
        StatusRow {
            busy: page.scanning
            title: page.scanning ? I18n.tr("Scanning wallpapers\u2026") : I18n.tr("No light/dark wallpaper pairs yet")
            subtitle: page.scanning ? "" : I18n.tr("Add Name-light.png and Name-dark.png to your wallpaper folder for automatic Light / Dark switching.")
        }
    }

    Item {
        width: parent.width
        height: 24

        Label {
            header: true
            width: Math.max(0, parent.width - photoActions.width - 12)
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.tr("Your Photos")
            topPadding: 0
        }
        Row {
            id: photoActions
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            Link {
                anchors.verticalCenter: parent.verticalCenter
                visible: page.photoFiles.length > 7
                text: page.showAllPhotos ? I18n.tr("Show Less") : (I18n.tr("Show All") + " (" + page.photoFiles.length + ")")
                onClicked: page.showAllPhotos = !page.showAllPhotos
            }
            Link {
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr("Refresh")
                onClicked: page.refreshWallpapers()
            }
        }
    }

    GridView {
        id: wpFlow
        width: parent.width
        cellWidth: Math.floor((width - 4) / 4)
        cellHeight: Math.round(cellWidth * 0.625) + 32
        height: Math.min(contentHeight, cellHeight * 4)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: page.photoTiles

        LiquidScrollBar {
            flick: wpFlow
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
            compact: true
            alwaysVisible: false
            dark: Theme.dark
            z: 20
        }

        delegate: ImageTile {
            id: wt
            required property var modelData
            readonly property bool isAddTile: !!modelData.isAdd
            width: wpFlow.cellWidth
            height: wpFlow.cellHeight
            source: isAddTile ? "" : ("file://" + modelData.path)
            label: isAddTile ? " " : modelData.name
            description: isAddTile ? I18n.tr("Add Photo") : modelData.name
            selected: !isAddTile && page.curVideo === "" && page.curStill === modelData.path
            onClicked: {
                if (isAddTile) page.pickPhoto();
                else if (page.ctx && page.ctx.bar) page.ctx.bar.wpApply(modelData.path);
            }

            Column {
                anchors.centerIn: parent
                visible: wt.isAddTile
                spacing: 6

                Canvas {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 28; height: 22
                    property color ink: Theme.colors.text2
                    onInkChanged: requestPaint()
                    onPaint: {
                        var c = getContext("2d");
                        c.reset();
                        c.strokeStyle = ink;
                        c.fillStyle = ink;
                        c.lineWidth = 1.5;
                        c.lineJoin = "round";
                        c.lineCap = "round";
                        c.beginPath();
                        c.moveTo(18, 3);
                        c.lineTo(5, 3);
                        c.quadraticCurveTo(2, 3, 2, 6);
                        c.lineTo(2, 17);
                        c.quadraticCurveTo(2, 20, 5, 20);
                        c.lineTo(21, 20);
                        c.quadraticCurveTo(24, 20, 24, 17);
                        c.lineTo(24, 10);
                        c.stroke();
                        c.beginPath();
                        c.arc(8, 8.5, 1.6, 0, Math.PI * 2);
                        c.fill();
                        c.beginPath();
                        c.moveTo(4.5, 17.5);
                        c.lineTo(10, 12);
                        c.lineTo(13.5, 15.5);
                        c.lineTo(17, 11.5);
                        c.lineTo(21.5, 17.5);
                        c.closePath();
                        c.fill();
                        c.beginPath();
                        c.moveTo(23, 1.5); c.lineTo(23, 7.5);
                        c.moveTo(20, 4.5); c.lineTo(26, 4.5);
                        c.stroke();
                    }
                }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: implicitWidth
                    text: I18n.tr("Add Photo\u2026")
                    color: Theme.colors.text2
                    font.pixelSize: Theme.type.footnote
                    topPadding: 0; leftPadding: 0
                }
            }

            IconButton {
                anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 4
                size: "small"
                tip: modelData.fav ? I18n.tr("Remove from favourites") : I18n.tr("Favourite")
                visible: !wt.isAddTile && (modelData.fav || wt.hovered)
                onClicked: if (page.ctx && page.ctx.bar) page.ctx.bar.wpToggleFav(modelData.path)
                Label {
                    width: implicitWidth
                    text: modelData.fav ? "\u2605" : "\u2606"
                    color: modelData.fav ? Theme.colors.warn : Theme.colors.selectedText
                    font.pixelSize: 16
                    topPadding: 0; leftPadding: 0
                }
            }
        }
    }

    Item {
        width: parent.width
        height: 24
        visible: page.videoFiles.length > 0

        Label {
            header: true
            width: Math.max(0, parent.width - animAction.width - 12)
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.tr("Animated")
            topPadding: 0
        }
        Link {
            id: animAction
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: page.videoFiles.length > 4
            text: page.showAllAnimated ? I18n.tr("Show Less") : (I18n.tr("Show All") + " (" + page.videoFiles.length + ")")
            onClicked: page.showAllAnimated = !page.showAllAnimated
        }
    }

    GridView {
        id: animGrid
        width: parent.width
        cellWidth: Math.floor((width - 4) / 4)
        cellHeight: Math.round(cellWidth * 0.625) + 32
        height: contentHeight
        visible: page.shownVideos.length > 0
        interactive: false
        clip: true
        model: page.shownVideos

        delegate: ImageTile {
            id: vt
            required property var modelData
            width: animGrid.cellWidth
            height: animGrid.cellHeight
            source: ""
            label: modelData.name
            selected: page.curVideo === modelData.path
            onClicked: if (page.ctx && page.ctx.bar) page.ctx.bar.wpApply(modelData.path)

            Label {
                anchors.centerIn: parent
                width: implicitWidth
                text: I18n.tr("Video")
                color: Theme.colors.text2
                font.pixelSize: Theme.type.small
                topPadding: 0; leftPadding: 0
            }

            Rectangle {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.margins: 6
                width: 18
                height: 14
                radius: 3
                color: Qt.rgba(1, 1, 1, 0.85)

                Label {
                    anchors.centerIn: parent
                    width: implicitWidth
                    text: "\u25B6"
                    color: Theme.colors.card
                    font.pixelSize: 8
                    topPadding: 0; leftPadding: 0
                }
            }
        }
    }

    Section {
        title: I18n.tr("Colours")

        Field {
            title: I18n.tr("Solid colour")
            subtitle: page.solidStatus !== "" ? page.solidStatus : I18n.tr("Solid desktop background")
            ColorSwatches {
                colors: page.settings ? page.settings.glassTintChoices : []
                current: page.activeSolidColor
                style: "ring"
                onPicked: c => page.applySolidColor(c)
            }
        }
    }
}
