import QtQuick
import Quickshell
import LerpFiles
import ".."

Scope {
    id: folders

    required property var host

    property string stackPath: ""
    property var stackFiles: []
    property var pinnedPathInfo: ({})

    function loadStack(path) {
        if (!path) return;
        stackPath = path;
        stackFiles = PathInfo.listStack(path, 12);
    }

    function pinFolder(p) {
        p = String(p || "").replace(/^~(?=\/)/, Quickshell.env("HOME"));
        if (p !== "" && host.pinnedFolders.indexOf(p) < 0)
            host.pinnedFolders = host.pinnedFolders.concat([p]);
    }

    function unpinFolder(p) {
        if (!p) return;
        var clean = String(p).replace(/\/+$/, "") || "/", arr = Array.isArray(host.pinnedFolders) ? host.pinnedFolders : [], out = [];
        for (var i = 0; i < arr.length; i++) {
            var c = String(arr[i]).replace(/\/+$/, "") || "/";
            if (c !== clean && arr[i] !== p) out.push(arr[i]);
        }
        host.pinnedFolders = out;
        host.rebuild();
    }

    function openPinnedFile(p) {
        if (p) Quickshell.execDetached(["xdg-open", String(p)]);
    }

    function typeIcon(icon, generic) { return icon || generic || "text-x-generic"; }

    function probePinnedPaths() {
        var info = ({});
        for (var i = 0; i < host.pinnedFolders.length; i++)
            info[host.pinnedFolders[i]] = host.describePath(host.pinnedFolders[i]);
        pinnedPathInfo = info;
    }

    function probeDragUrls(urls) {
        var m = ({});
        for (var k in pinnedPathInfo) m[k] = pinnedPathInfo[k];
        for (var i = 0; i < urls.length; i++) {
            var p = host.urlToPath(urls[i]);
            if (p !== "") m[p] = host.describePath(p);
        }
        pinnedPathInfo = m;
    }

    function applyThumbnailReady(path, thumb) {
        if (!pinnedPathInfo[path]) return;
        var next = ({});
        for (var k in pinnedPathInfo) next[k] = pinnedPathInfo[k];
        next[path] = { kind: "f", icon: thumb };
        pinnedPathInfo = next;
        host.rebuild();
    }

    FolderPicker {
        id: folderPick
        onPicked: p => folders.pinFolder(p)
    }

    function pickFolderToPin(cb) { folderPick.pick(cb); }
}
