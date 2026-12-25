import QtQuick
import Quickshell
import Quickshell.Io
import Lerp.Core
import Lerp.Files
import ".."

Scope {
    id: ops

    required property var app
    required property DesktopFiles desktopFiles

    readonly property int appIconSize: app ? Number(app.iconSize) : 64
    readonly property string appDir: app ? String(app.dir) : ""

    // Shared thumbnail worker keeps full-res image decoding off the QML thread.
    property var thumbs: ({})
    property int thumbRevision: 0
    property int thumbRequest: -1
    property var info: ({})
    property var appIconNames: ({})

    readonly property bool picking: folderPicker.running

    signal linkFinished(int code)
    signal pathPicked(string path)

    function requestThumbs(list: list<var>): void {
        var paths = [];
        for (var i = 0; i < list.length; i++) {
            var it = list[i];
            if (it && it.kind === "Image") {
                var p = String(it.path);
                if (!ops.thumbs[p]) paths.push(p);
            }
        }
        if (paths.length === 0) return;
        Thumbnails.cancel(ops.thumbRequest);
        ops.thumbRequest = Thumbnails.request(paths);
    }

    Connections {
        target: Thumbnails
        function onThumbnailReady(src: string, thumb: string): void {
            var t = ops.thumbs;
            t[src] = Paths.fileUrl(thumb);
            ops.thumbs = t;
            ops.thumbRevision++;
        }
    }

    function loadInfo(it: var): void {
        var p = it ? it.path : "";
        if (!p) { info = ({}); return; }
        info = PathInfo.stat(String(p));
    }

    function linkFolder(path: string): void {
        var ok = desktopFiles.linkFolder(String(path || ""));
        ops.linkFinished(ok ? 0 : 1);
    }

    FolderPicker {
        id: folderPicker
        onPicked: p => ops.pathPicked(p)
    }

    function pickFolder(): void { folderPicker.pick(); }

    function iconSourceFor(m: var): string {
        var path = String(m.path);
        if (m.kind === "Image") { void ops.thumbRevision; return String(ops.thumbs[path] || ""); }
        if (m.isDir) {
            var c = app.folderColors[path];
            var gi = app.glyphIcon(c, app.folderGlyphs[path]);
            if (gi !== "") return String(gi);
            return String(app.folderBaseIcon(c, appIconSize));
        }
        if (m.isApp) return appIcon(path);
        return Icons.src("text-x-generic", appIconSize);
    }

    function appIcon(path: string): string {
        var name = appIconNames[path];
        if (name === undefined) {
            name = desktopFiles.desktopIcon(path);
            // Mutate in place to avoid triggering a binding loop on DesktopIcon.source.
            if (name !== "") appIconNames[path] = name;
        }
        return Icons.src(name === "" || name === undefined ? "application-x-executable" : String(name), appIconSize);
    }

    function openItem(it: var): void {
        var path = String(it.path);
        if (it.isApp) {
            if (desktopFiles.launchDesktopFile(path)) return;
        }
        DesktopToolsService.openPath(path);
    }

    function newFolder(): void { desktopFiles.newFolder(); }
    function combine(aPath: string, bPath: string): void { desktopFiles.combine(aPath, bPath); }
    function moveInto(srcPath: string, folderPath: string): void { moveMany([srcPath], folderPath); }
    function moveMany(paths: list<string>, folderPath: string): void { desktopFiles.moveInto(paths, folderPath); }
    function trash(path: string): void { trashMany([path]); }
    function renameItem(path: string, newName: string): void { desktopFiles.rename(path, newName); }

    function trashMany(paths: list<string>): void {
        Trash.trash(paths);
        app.clearSelection();
        desktopFiles.refresh();
    }

    Process {
        id: fileOpProc
        onExited: ops.desktopFiles.refresh()
    }

    function runFileOp(script: string, extraArgs: list<string>): void {
        fileOpProc.running = false;
        var cmd = ["sh", "-c", script, "sh", appDir];
        for (var i = 0; i < extraArgs.length; i++) cmd.push(extraArgs[i]);
        fileOpProc.command = cmd;
        fileOpProc.running = true;
    }

    function compressItems(sel: list<var>): void {
        if (!sel || sel.length === 0) return;
        var base = sel.length === 1 ? String(sel[0].name) : "Archive";
        var args = [base];
        for (var i = 0; i < sel.length; i++) args.push(String(sel[i].name));
        var script = "d=\"$1\"; base=\"$2\"; shift 2; cd -- \"$d\" || exit 1; "
            + "if command -v zip >/dev/null 2>&1; then "
            + "  out=\"$base.zip\"; i=2; while [ -e \"$out\" ]; do out=\"$base $i.zip\"; i=$((i+1)); done; "
            + "  zip -qr -- \"$out\" \"$@\"; "
            + "else "
            + "  out=\"$base.tar.gz\"; i=2; while [ -e \"$out\" ]; do out=\"$base $i.tar.gz\"; i=$((i+1)); done; "
            + "  tar --force-local -czf \"./$out\" -- \"$@\"; "
            + "fi";
        runFileOp(script, args);
    }

    function duplicateItems(sel: list<var>): void {
        if (!sel || sel.length === 0) return;
        var paths = [];
        for (var i = 0; i < sel.length; i++) paths.push(String(sel[i].path));
        desktopFiles.duplicate(paths);
    }

    function makeAliases(sel: list<var>): void {
        if (!sel || sel.length === 0) return;
        var paths = [];
        for (var i = 0; i < sel.length; i++) paths.push(String(sel[i].path));
        desktopFiles.makeAliases(paths);
    }

    function copyItems(sel: list<var>): void {
        if (!sel || sel.length === 0) return;
        var paths = [];
        for (var i = 0; i < sel.length; i++) paths.push(String(sel[i].path));
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "sh", paths.join("\n")]);
    }

    function shareItems(sel: list<var>): void {
        if (!sel || sel.length === 0) return;
        copyItems(sel);
        var label = sel.length === 1 ? String(sel[0].name) : (sel.length + " " + I18n.tr("items"));
        NotificationService.post(I18n.tr("Share"), I18n.tr("Copied") + " \"" + label + "\" " + I18n.tr("to clipboard."));
    }
}
