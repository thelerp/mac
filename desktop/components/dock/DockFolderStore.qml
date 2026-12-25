import QtQuick
import Quickshell
import Lerp.Files
import ".."

Scope {
    id: folders

    required property var host

    property string stackPath: ""
    property var stackFiles: []
    property var pinnedPathInfo: ({})

    function loadStack(path: string): void {
        if (!path) return;
        stackPath = path;
        stackFiles = PathInfo.listStack(path, 12);
    }

    function pinFolder(p: string): void {
        p = String(p || "").replace(/^~(?=\/)/, Quickshell.env("HOME"));
        if (p !== "" && host.pinnedFolders.indexOf(p) < 0)
            host.pinnedFolders = host.pinnedFolders.concat([p]);
    }

    function unpinFolder(p: string): void {
        if (!p) return;
        var clean = String(p).replace(/\/+$/, "") || "/", arr = Array.isArray(host.pinnedFolders) ? host.pinnedFolders : [], out = [];
        for (var i = 0; i < arr.length; i++) {
            var c = String(arr[i]).replace(/\/+$/, "") || "/";
            if (c !== clean && arr[i] !== p) out.push(arr[i]);
        }
        host.pinnedFolders = out;
        host.rebuild();
    }

    function openPinnedFile(p: string): void {
        if (p) Quickshell.execDetached(["xdg-open", String(p)]);
    }

    function typeIcon(icon: string, generic: string): string { return icon || generic || "text-x-generic"; }

    function probePinnedPaths(): void {
        var info = ({});
        var folders = host.pinnedFolders;
        for (var i = 0; i < folders.length; i++)
            info[folders[i]] = host.describePath(folders[i]);
        pinnedPathInfo = info;
    }

    function probeDragUrls(urls: var): void {
        var m = ({});
        for (var k in pinnedPathInfo) m[k] = pinnedPathInfo[k];
        for (var i = 0; i < urls.length; i++) {
            var p = host.urlToPath(urls[i]);
            if (p !== "") m[p] = host.describePath(p);
        }
        pinnedPathInfo = m;
    }

    function applyThumbnailReady(path: string, thumb: string): void {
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

    function pickFolderToPin(cb: var): void { folderPick.pick(cb); }
}
