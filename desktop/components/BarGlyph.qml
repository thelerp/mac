import QtQuick
import Lerp.System

BarGlyphItem {
    id: root

    width: 18
    height: 18

    property var warnedKinds: []

    onKindChanged: {
        if (kind !== "" && !knownKind && warnedKinds.indexOf(kind) < 0) {
            warnedKinds.push(kind);
            console.warn("[bar-glyph] unknown kind:", kind);
        }
    }
}
