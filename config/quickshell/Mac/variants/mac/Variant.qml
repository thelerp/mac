// Mac presentation pack.
import QtQuick
import Quickshell.Io
import "../MacSurfaces.js" as MacSurfaces

QtObject {
    id: root

    readonly property string id: "mac"
    readonly property string name: "Mac"
    readonly property bool designPending: false

    property var loadedTokens: ({})
    readonly property var tokens: root.loadedTokens
    property FileView tokenFile: FileView {
        path: decodeURIComponent(String(Qt.resolvedUrl("tokens.json")).replace(/^file:\/\//, ""))
        printErrors: false
        onLoaded: {
            try { var o = JSON.parse(text()); if (o && typeof o === "object") root.loadedTokens = o; } catch (e) {}
        }
    }

    readonly property var chrome: root.tokens.chrome || ({})
    readonly property var defaults: root.tokens.defaults || ({})
    readonly property var surfaces: MacSurfaces.resolve(Qt.resolvedUrl("../.."))
}
