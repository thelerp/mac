import QtQuick
import Quickshell
import Quickshell.Io
import LerpCore
import LerpFiles
import ".."
import "DesktopFormat.js" as DesktopFormat

Scope {
    id: ops

    required property var app
    required property var desktopFiles

    // Shared thumbnail worker keeps full-res image decoding off the QML thread.
    property var thumbs: ({})
    property int thumbRevision: 0
    property int thumbRequest: -1
    property var info: ({})
    property var appIconNames: ({})

    readonly property bool picking: folderPicker.running

    signal linkFinished(int code)
    signal pathPicked(string path)

    function requestThumbs(list) {
        var paths = [];
        for (var i = 0; i < list.length; i++)
            if (list[i] && list[i].kind === "Image" && !ops.thumbs[list[i].path]) paths.push(list[i].path);
        if (paths.length === 0) return;
        Thumbnails.cancel(ops.thumbRequest);
        ops.thumbRequest = Thumbnails.request(paths);
    }

    Connections {
        target: Thumbnails
        function onThumbnailReady(src, thumb) {
            var t = ops.thumbs;
            t[src] = Paths.fileUrl(thumb);
            ops.thumbs = t;
            ops.thumbRevision++;
        }
    }

    function loadInfo(it) {
        if (!it || !it.path) { info = ({}); return; }
        info = PathInfo.stat(it.path);
    }

    function linkFolder(path) {
        var ok = desktopFiles.linkFolder(String(path || ""));
        ops.linkFinished(ok ? 0 : 1);
    }

    FolderPicker {
        id: folderPicker
        onPicked: p => ops.pathPicked(p)
    }

    function pickFolder() { folderPicker.pick(); }

    function iconSourceFor(m) {
        if (m.kind === "Image") { ops.thumbRevision; return ops.thumbs[m.path] || ""; }
        if (m.isDir) {
            var c = app.folderColors[m.path];
            var gi = app.glyphIcon(c, app.folderGlyphs[m.path]);
            if (gi !== "") return gi;
            return app.folderBaseIcon(c, app.iconSize);
        }
        if (m.isApp) return appIcon(m.path);
        return Icons.src("text-x-generic", app.iconSize);
    }

    function appIcon(path) {
        var name = appIconNames[path];
        if (name === undefined) {
            name = desktopFiles.desktopIcon(path);
            if (name !== "") {
                var names = DesktopFormat.cloneObj(appIconNames);
                names[path] = name;
                appIconNames = names;
            }
        }
        return Icons.src(name === "" || name === undefined ? "application-x-executable" : name, app.iconSize);
    }

    function openItem(it) {
        if (it.isApp) {
            if (desktopFiles.launchDesktopFile(it.path)) return;
        }
        DesktopToolsService.openPath(it.path);
    }

    function newFolder() { desktopFiles.newFolder(); }
    function combine(aPath, bPath) { desktopFiles.combine(aPath, bPath); }
    function moveInto(srcPath, folderPath) { moveMany([srcPath], folderPath); }
    function moveMany(paths, folderPath) { desktopFiles.moveInto(paths, folderPath); }
    function trash(path) { trashMany([path]); }
    function renameItem(path, newName) { desktopFiles.rename(path, newName); }

    function trashMany(paths) {
        Trash.trash(paths);
        app.clearSelection();
        desktopFiles.refresh();
    }

    Process {
        id: fileOpProc
        onExited: ops.desktopFiles.refresh()
    }

    function runFileOp(script, extraArgs) {
        fileOpProc.running = false;
        fileOpProc.command = ["sh", "-c", script, "sh", app.dir].concat(extraArgs);
        fileOpProc.running = true;
    }

    function compressItems(sel) {
        if (!sel || sel.length === 0) return;
        var base = sel.length === 1 ? sel[0].name : "Archive";
        var names = sel.map(function (it) { return it.name; });
        var script = "d=\"$1\"; base=\"$2\"; shift 2; cd -- \"$d\" || exit 1; "
            + "if command -v zip >/dev/null 2>&1; then "
            + "  out=\"$base.zip\"; i=2; while [ -e \"$out\" ]; do out=\"$base $i.zip\"; i=$((i+1)); done; "
            + "  zip -qr -- \"$out\" \"$@\"; "
            + "else "
            + "  out=\"$base.tar.gz\"; i=2; while [ -e \"$out\" ]; do out=\"$base $i.tar.gz\"; i=$((i+1)); done; "
            + "  tar -czf \"$out\" -- \"$@\"; "
            + "fi";
        runFileOp(script, [base].concat(names));
    }

    function duplicateItems(sel) {
        if (!sel || sel.length === 0) return;
        desktopFiles.duplicate(sel.map(function (it) { return it.path; }));
    }

    function makeAliases(sel) {
        if (!sel || sel.length === 0) return;
        desktopFiles.makeAliases(sel.map(function (it) { return it.path; }));
    }

    function copyItems(sel) {
        if (!sel || sel.length === 0) return;
        var paths = sel.map(function (it) { return it.path; }).join("\n");
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "sh", paths]);
    }

    function shareItems(sel) {
        if (!sel || sel.length === 0) return;
        copyItems(sel);
        var label = sel.length === 1 ? sel[0].name : (sel.length + " " + I18n.tr("items"));
        NotificationService.post(I18n.tr("Share"), I18n.tr("Copied") + " \"" + label + "\" " + I18n.tr("to clipboard."));
    }
}
