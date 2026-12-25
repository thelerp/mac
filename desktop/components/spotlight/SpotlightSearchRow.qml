pragma ComponentBehavior: Bound
import QtQuick
import UI
import Lerp.Core
import Lerp.System
import ".."

Item {
    id: spRow

    required property var host
    required property var panel
    required property var barPal
    required property var glassCtx
    required property int homeW
    required property real restPillW
    required property int navGap
    required property int navPitch
    required property bool joined
    required property bool splitMorphActive
    required property real splitT
    required property var metaState
    required property bool showMetaGlass
    required property real resultsOpacity

    readonly property string inputText: spInput.text
    readonly property bool analyticalMetaAvailable: !spRow.glassCtx.solid && GlassPolicy.nativeLiquid && metaPillBd.available && metaPillBd.blendSupported
    readonly property bool analyticalMetaActive: spRow.showMetaGlass && spRow.analyticalMetaAvailable && (1 - spRow.resultsOpacity) > 0.01

    function setInputText(t) { spInput.text = t; }
    function clearInput() { spInput.text = ""; }
    function focusInput() { spInput.forceActiveFocus(); }

    width: homeW
    height: 58
    opacity: !panel.spFull ? 1 : 0
    visible: opacity > 0.001
    Behavior on opacity { NumberAnimation { duration: spRow.host.reduceMotion ? 0 : Theme.fast; easing.type: Easing.OutCubic } }

    Timer { id: spHoverClear; interval: 350; onTriggered: spRow.panel.spHoverLabel = "" }

    // Analytical v2 metaball BackdropShapes (zero JFA passes, exact smooth-union SDF in compositor).
    BackdropShape {
        id: metaPillBd
        x: 0
        y: 0
        width: spRow.metaState.pillW
        height: spRow.height
        radius: spRow.height / 2
        order: 0
        variant: (spRow.glassCtx && spRow.glassCtx.variant) ? spRow.glassCtx.variant : "default"
        blendPrimaryK: spRow.analyticalMetaActive ? spRow.metaState.kPill : 0
        blendGroupK: spRow.analyticalMetaActive ? spRow.metaState.kBtn : 0
        active: spRow.analyticalMetaActive
        opacity: Math.max(0, 1 - spRow.resultsOpacity)
    }

    Repeater {
        model: 4
        delegate: BackdropShape {
            required property int index
            readonly property real r: spRow.metaState.rad[index]
            x: spRow.metaState.cx[index] - r
            y: spRow.height * 0.5 - r
            width: r * 2
            height: r * 2
            radius: r
            order: index + 1
            variant: (spRow.glassCtx && spRow.glassCtx.variant) ? spRow.glassCtx.variant : "default"
            active: spRow.analyticalMetaActive
            opacity: Math.max(0, 1 - spRow.resultsOpacity)
        }
    }

    Loader {
        id: spMetaLoader
        z: 0
        anchors.fill: parent
        active: spRow.showMetaGlass && !spRow.analyticalMetaAvailable
        sourceComponent: Component {
            Item {
                id: spMetaLayer
                anchors.fill: parent
                opacity: Math.max(0, 1 - spRow.resultsOpacity)
                readonly property color fillCol: spRow.glassCtx.solid
                    ? (spRow.glassCtx.dark ? "#1b1b1d" : "#f3f3f5")
                    : GlassPolicy.paneColor(spRow.glassCtx.dark, spRow.glassCtx.tint)
                readonly property color borderCol: (spRow.glassCtx.solid || GlassPolicy.nativeLiquid)
                    ? "transparent"
                    : (spRow.glassCtx.dark ? Qt.rgba(0, 0, 0, 0.45) : Qt.rgba(0, 0, 0, 0.12))
                readonly property vector2d btn0: Qt.vector2d(spRow.metaState.cx[0], spRow.metaState.rad[0])
                readonly property vector2d btn1: Qt.vector2d(spRow.metaState.cx[1], spRow.metaState.rad[1])
                readonly property vector2d btn2: Qt.vector2d(spRow.metaState.cx[2], spRow.metaState.rad[2])
                readonly property vector2d btn3: Qt.vector2d(spRow.metaState.cx[3], spRow.metaState.rad[3])

                ShaderEffect {
                    x: -4; y: -4
                    width: spRow.width + 8
                    height: spRow.height + 8
                    fragmentShader: Qt.resolvedUrl("../../spotlightmeta.frag.qsb")
                    property vector2d itemSize: Qt.vector2d(width, height)
                    property vector2d rowSize: Qt.vector2d(spRow.width, spRow.height)
                    property real pad: 4
                    property real pillW: spRow.metaState.pillW
                    property real cornerR: spRow.height / 2
                    property real kPill: spRow.metaState.kPill
                    property real kBtn: spRow.metaState.kBtn
                    property vector2d btn0: spMetaLayer.btn0
                    property vector2d btn1: spMetaLayer.btn1
                    property vector2d btn2: spMetaLayer.btn2
                    property vector2d btn3: spMetaLayer.btn3
                    property vector4d fillRgba: Qt.vector4d(spMetaLayer.fillCol.r, spMetaLayer.fillCol.g, spMetaLayer.fillCol.b, spMetaLayer.fillCol.a)
                    property vector4d borderRgba: Qt.vector4d(spMetaLayer.borderCol.r, spMetaLayer.borderCol.g, spMetaLayer.borderCol.b, spMetaLayer.borderCol.a)
                }
            }
        }
    }

    Item {
        id: spPill
        z: 1
        x: 0
        width: spRow.joined ? spRow.homeW : (spRow.splitMorphActive ? spRow.metaState.pillW : spRow.restPillW)
        Behavior on width { enabled: !spRow.splitMorphActive; NumberAnimation { duration: spRow.host.reduceMotion ? 0 : 200; easing.type: Easing.OutCubic } }
        height: spRow.height
        GGlass {
            visible: !spRow.showMetaGlass; anchors.fill: parent; gx: spRow.glassCtx; cornerR: spRow.height / 2
            opacity: spRow.joined ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: spRow.host.reduceMotion ? 0 : 160; easing.type: Easing.OutCubic } }
        }
        MenuBorder {
            visible: !spRow.showMetaGlass && !Theme.glassCompositorRim; amount: 0.3; anchors.fill: parent; cornerR: spRow.height / 2; dark: spRow.host.panelDarkMode; tint: spRow.host.menuBorderColor
            opacity: spRow.joined ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: spRow.host.reduceMotion ? 0 : 160; easing.type: Easing.OutCubic } }
        }
        BarGlyph {
            x: 20; anchors.verticalCenter: parent.verticalCenter
            width: 20; height: 20
            kind: "search"; color: spRow.barPal.fg2
        }
        MorphText {
            x: spInput.x + 2
            width: spInput.width
            anchors.verticalCenter: parent.verticalCenter
            visible: spInput.text === ""
            animateWidth: false
            duration: 460
            blurMax: 48
            text: spRow.panel.spHoverLabel !== "" ? spRow.panel.spHoverLabel : I18n.tr("Spotlight Search")
            color: spRow.barPal.fg2
            font.family: spRow.host.fontForWeight(Font.Normal, spRow.barPal.fam); font.pixelSize: 19
            elide: Text.ElideRight
        }
        TextInput {
            id: spInput
            x: 52
            width: Math.max(40, parent.width - 52 - 46)
            anchors.verticalCenter: parent.verticalCenter
            clip: true
            color: spRow.barPal.fg
            selectionColor: spRow.host.accent
            selectedTextColor: "white"
            font.family: spRow.host.fontForWeight(Font.Normal, spRow.barPal.fam); font.pixelSize: 19
            horizontalAlignment: /[\u0590-\u08ff]/.test(text) ? Text.AlignRight : Text.AlignLeft
            onTextChanged: {
                if (spRow.panel.spFull) return;
                spRow.panel.spSetQuery(text);
                if (/^(file|find)\s+/i.test(text) && text.replace(/^(file|find)\s+/i, "").trim() === "")
                    spRow.host.loadRecents();
            }
            Keys.onPressed: event => spRow.panel.spKey(event)
        }
        ClearButton {
            id: spClear
            anchors.right: parent.right; anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            shown: spInput.text !== "" && !spRow.panel.spFull
            popScale: true
            darkMode: spRow.host.panelDarkMode
            reduceMotion: spRow.host.reduceMotion
            fgColor: spRow.barPal.fg2
            onTriggered: { spInput.text = ""; spInput.forceActiveFocus(); }
        }
    }

    Repeater {
        model: [
            { k: "appstore", id: "apps", label: I18n.tr("Apps") },
            { k: "folder", id: "files", label: I18n.tr("Files") },
            { k: "layers", id: "actions", label: I18n.tr("Actions") },
            { k: "clipboard", id: "clip", label: I18n.tr("Clipboard") }
        ]
        delegate: CCBtn {
            id: navBtn
            required property var modelData
            required property int index
            z: 1
            t: spRow.barPal; gx: spRow.glassCtx
            d: spRow.height
            x: spRow.splitMorphActive ? (spRow.metaState.cx[index] - width / 2) : (spRow.restPillW + spRow.navGap + index * spRow.navPitch)
            y: 0
            hideGlass: spRow.showMetaGlass
            iconOpacity: spRow.splitMorphActive ? spRow.metaState.iconA[index] : 1
            iconBlur: spRow.splitMorphActive ? spRow.metaState.iconBlur[index] : 0
            iconScale: spRow.splitMorphActive ? spRow.metaState.iconScale[index] : 1
            matchMenuBorder: true
            opacity: spRow.joined ? 0 : 1
            enabled: !spRow.joined && (!spRow.splitMorphActive || spRow.splitT > 0.35)
            Behavior on opacity {
                enabled: !spRow.splitMorphActive
                NumberAnimation { duration: spRow.host.reduceMotion ? 0 : Theme.fast; easing.type: Easing.OutCubic }
            }
            bounce: true
            kind: modelData.k
            on: modelData.id === "files" ? (spRow.panel.spMode === "home" && /^(file|find)\s/i.test(spRow.panel.spQuery)) : spRow.panel.spMode === modelData.id
            HoverHandler {
                onHoveredChanged: {
                    if (hovered) {
                        if (!spRow.splitMorphActive || spRow.splitT > 0.45) {
                            spHoverClear.stop();
                            spRow.panel.spHoverLabel = navBtn.modelData.label;
                        }
                    } else if (spRow.panel.spHoverLabel === navBtn.modelData.label) {
                        spHoverClear.restart();
                    }
                }
            }
            onClicked: {
                if (modelData.id === "files") {
                    if (spRow.panel.spMode !== "home") spRow.panel.spSetMode("home");
                    spInput.text = /^(file|find)\s/i.test(spInput.text) ? "" : "file ";
                    spInput.cursorPosition = spInput.text.length;
                    spInput.forceActiveFocus();
                } else {
                    spRow.panel.spSetMode(spRow.panel.spMode === modelData.id ? "home" : modelData.id);
                }
            }
        }
    }
}
