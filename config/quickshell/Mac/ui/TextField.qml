import QtQuick

Item {
    id: root

    property string text: ""
    property string placeholder: ""
    property bool readOnly: false
    property int horizontalAlignment: TextInput.AlignLeft
    property string description: ""
    property int echoMode: TextInput.Normal
    property string passwordCharacter: "\u2022"
    property bool consumeEscape: false

    readonly property bool focused: input.activeFocus

    signal accepted()
    signal editingFinished()
    signal escapePressed()

    function focusInput() {
        input.forceActiveFocus();
    }

    implicitWidth: 180
    implicitHeight: Theme.size.regular
    width: implicitWidth
    height: implicitHeight

    Accessible.role: Accessible.EditableText
    Accessible.name: placeholder || "Text"
    Accessible.description: description
    Accessible.editable: !readOnly
    Accessible.readOnly: readOnly
    Accessible.passwordEdit: echoMode === TextInput.Password
    Accessible.focusable: enabled
    Accessible.focused: focused
    Accessible.onPressAction: input.forceActiveFocus()

    // User edits break the binding; later programmatic writes are mirrored here.
    onTextChanged: {
        if (!input)
            return;
        if (input.text !== text) {
            input.text = text;
            input.cursorPosition = input.text.length;
            input.deselect();
        }
    }

    Rectangle {
        id: background
        anchors.fill: parent
        radius: Theme.control.radius
        color: Theme.colors.field
        border.width: 1
        border.color: input.activeFocus ? Theme.accent : Theme.colors.sep
        antialiasing: true
    }

    TextInput {
        id: input
        x: 9
        y: 0
        width: Math.max(0, root.width - 18)
        height: root.height
        text: root.text
        readOnly: root.readOnly
        echoMode: root.echoMode
        passwordCharacter: root.passwordCharacter
        horizontalAlignment: root.horizontalAlignment
        verticalAlignment: TextInput.AlignVCenter
        wrapMode: TextInput.NoWrap
        selectByMouse: true
        activeFocusOnTab: !root.readOnly
        clip: true
        color: Theme.colors.text
        selectionColor: Theme.accent
        selectedTextColor: Theme.colors.onAccent
        font.pixelSize: Theme.type.body
        font.weight: Font.Normal
        font.family: Theme.fontForWeight(Font.Normal)
        Accessible.ignored: true

        onTextEdited: root.text = text
        onAccepted: {
            root.accepted();
            root.editingFinished();
        }
        onActiveFocusChanged: if (!activeFocus) root.editingFinished()
        Keys.onEscapePressed: function(event) {
            event.accepted = root.consumeEscape;
            root.escapePressed();
        }
    }

    Text {
        x: 9
        anchors.verticalCenter: parent.verticalCenter
        visible: root.text.length === 0 && !input.activeFocus
        text: root.placeholder
        color: Theme.colors.text3
        font.pixelSize: Theme.type.body
        font.weight: Font.Normal
        font.family: Theme.fontForWeight(Font.Normal)
        wrapMode: Text.NoWrap
        Accessible.ignored: true
    }
}
