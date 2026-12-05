import QtQuick
import UI
import LerpCore.I18n

Card {
    id: form

    required property var backend
    property string helperText: ""
    property string capsTitle: I18n.tr("Caps Lock key")
    property bool applyImmediately: false

    Item {
        visible: form.helperText !== ""
        width: parent.width
        height: visible ? modHelp.implicitHeight + 20 : 0
        Label {
            id: modHelp
            x: 12
            y: 10
            width: parent.width - 24
            text: form.helperText
            secondary: true
            font.pixelSize: Theme.type.footnote
            wrapMode: Text.WordWrap
            leftPadding: 0
            topPadding: 0
        }
    }

    Field {
        title: form.capsTitle
        SPopUp {
            model: form.backend.capsLabels
            current: form.backend.editCapsIdx
            onActivated: i => {
                form.backend.editCapsIdx = i;
                if (form.applyImmediately) form.backend.applyModifiers();
            }
        }
    }

    Field {
        title: I18n.tr("Compose key")
        SPopUp {
            model: form.backend.composeLabels
            current: form.backend.editComposeIdx
            onActivated: i => {
                form.backend.editComposeIdx = i;
                if (form.applyImmediately) form.backend.applyModifiers();
            }
        }
    }

    Field {
        title: I18n.tr("Switch input source")
        SPopUp {
            model: form.backend.grpLabels
            current: form.backend.editGrpIdx
            onActivated: i => {
                form.backend.editGrpIdx = i;
                if (form.applyImmediately) form.backend.applyModifiers();
            }
        }
    }
}
