import QtQuick

Image {
    id: root

    property bool tintEnabled: true
    property real tintPressed: 0.0

    fillMode: Image.PreserveAspectFit
    smooth: true
    layer.enabled: tintEnabled && Theme.iconStyle === "tinted" && String(Theme.iconTintShaderUrl) !== ""
    layer.smooth: true
    layer.effect: ShaderEffect {
        property color tintColor: Theme.accent
        property real darkTheme: Theme.dark ? 1.0 : 0.0
        property real pressed: root.tintPressed
        fragmentShader: Theme.iconTintShaderUrl
    }
}
