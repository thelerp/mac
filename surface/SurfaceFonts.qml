import QtQuick

Item {
    visible: false

    readonly property alias uiBoldFontLoader: boldFontLoader

    FontLoader {
        source: Qt.resolvedUrl("fonts/OpenRunde-Regular.otf")
    }

    FontLoader {
        id: boldFontLoader
        source: Qt.resolvedUrl("fonts/OpenRunde-Semibold.otf")
    }
}
