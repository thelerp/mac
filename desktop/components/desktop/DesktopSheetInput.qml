import QtQuick

Rectangle {
    id: box
    property real k: 1
    property bool darkMode: true
    property color accent: "#0A84FF"
    property string fam: "Open Runde"
    property alias text: inp.text
    property string placeholder: ""
    property color placeholderColor: Qt.rgba(1, 1, 1, 0.56)

    signal accepted()
    signal escapePressed()
    signal edited()

    function focusInput(selectAllText: bool): void {
        inp.forceActiveFocus();
        if (selectAllText) inp.selectAll();
    }

    height: Math.round(36 * k)
    radius: Math.round(11 * k)
    color: darkMode ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.07)

    TextInput {
        id: inp
        anchors.fill: parent
        anchors.leftMargin: Math.round(12 * box.k)
        anchors.rightMargin: Math.round(12 * box.k)
        verticalAlignment: TextInput.AlignVCenter
        color: box.darkMode ? "white" : "#1d1d1f"
        selectionColor: box.accent
        font.family: box.fam
        font.pixelSize: Math.max(10, Math.round(14 * box.k))
        selectByMouse: true
        clip: true
        onAccepted: box.accepted()
        onTextChanged: box.edited()
        Keys.onEscapePressed: box.escapePressed()

        Text {
            visible: box.placeholder !== "" && inp.text === ""
            anchors.verticalCenter: parent.verticalCenter
            text: box.placeholder
            color: box.placeholderColor
            font: inp.font
        }
    }
}
