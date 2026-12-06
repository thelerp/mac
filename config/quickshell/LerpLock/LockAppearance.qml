import QtQuick
import "LockVariant.js" as LockVariant

// The lock's view of the shared appearance variant. The id comes from
// config.json (appearance.variant), the token data from the Mac pack that
// Lerp reuses until its design lands. The lock never writes either file.
QtObject {
    id: root

    property string requestedId: LockVariant.fallbackId
    property var tokens: ({})

    readonly property string fontFamily: root.token("fontFamily", "Open Runde")
    readonly property var chrome: root.token("chrome", ({}))

    function token(key, fallback) {
        return LockVariant.token(root.tokens, key, fallback);
    }
}
