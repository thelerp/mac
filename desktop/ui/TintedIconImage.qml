pragma ComponentBehavior: Bound

import QtQuick

Image {
    id: root

    property bool tintEnabled: true
    property real tintPressed: 0.0
    property size fixedTextureSize: Qt.size(0, 0)

    readonly property bool _tintActive: tintEnabled && Theme.iconStyle === "tinted" && String(Theme.iconTintShaderUrl) !== ""

    fillMode: Image.PreserveAspectFit
    smooth: true
    layer.enabled: _tintActive
    layer.smooth: true
    layer.textureSize: fixedTextureSize
    layer.effect: _tintActive ? tintShaderComp : null

    Component {
        id: tintShaderComp
        ShaderEffect {
            property color tintColor: Theme.accent
            property real darkTheme: Theme.dark ? 1.0 : 0.0
            property real pressed: root.tintPressed
            fragmentShader: Theme.iconTintShaderUrl
        }
    }
}
