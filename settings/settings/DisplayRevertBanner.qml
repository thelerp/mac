import QtQuick
import UI
import Lerp.Core.I18n

StatusRow {
    id: banner

    property var dock: null

    width: parent ? parent.width : 0
    variant: "accent"
    title: I18n.tr("Keep these display settings? Reverting in ") + (dock && dock.revertLeft !== undefined ? dock.revertLeft : 0) + " s."

    Row {
        spacing: 8
        Button { text: I18n.tr("Revert"); onClicked: if (banner.dock && typeof banner.dock.revertMode === "function") banner.dock.revertMode() }
        Button { text: I18n.tr("Keep Changes"); onClicked: if (banner.dock && typeof banner.dock.keepMode === "function") banner.dock.keepMode() }
    }
}
