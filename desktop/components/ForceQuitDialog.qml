pragma ComponentBehavior: Bound
// Force Quit Applications manager and Unresponsive Application alert dialog.
import QtQuick
import Quickshell
import UI
import Lerp.Core
import Lerp.Core.I18n

Scope {
    id: root

    property int selectedPid: 0

    readonly property bool isAlert: ForceQuitService.mode === "alert"

    function syncSelectedPid() {
        var list = ForceQuitService.apps;
        if (!Array.isArray(list) || list.length === 0) {
            root.selectedPid = 0;
            return;
        }
        for (var i = 0; i < list.length; i++) {
            if (list[i].pid === root.selectedPid) return;
        }
        root.selectedPid = list[0].pid;
    }

    Component.onCompleted: syncSelectedPid()

    Connections {
        target: ForceQuitService
        function onAppsChanged() { root.syncSelectedPid(); }
    }

    SystemModal {
        open: ForceQuitService.open
        modalWidth: root.isAlert ? 312 : 420
        modalMaxHeight: 460
        contentHeight: root.isAlert ? alertCol.implicitHeight : mgrCol.implicitHeight
        accessibleName: root.isAlert ? I18n.tr("Application Not Responding") : I18n.tr("Force Quit Applications")
        acceptOnEnter: false
        onDismissed: ForceQuitService.close()

        // Mode A: Compact Unresponsive Application alert
        Column {
            id: alertCol
            visible: root.isAlert
            width: parent.width
            padding: 22
            spacing: 12

            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 56
                height: 56

                Icon {
                    anchors.centerIn: parent
                    width: 48
                    height: 48
                    source: Icons.resolve(ForceQuitService.alertTarget.appClass)
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    width: 20
                    height: 20
                    radius: 10
                    color: "#ff453a"
                    border.width: 2
                    border.color: Theme.dark ? "#1e1e22" : "#f5f5f7"

                    Text {
                        anchors.centerIn: parent
                        text: "!"
                        color: "#ffffff"
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }
                }
            }

            Label {
                title: true
                leftPadding: 0
                width: parent.width - 44
                horizontalAlignment: Text.AlignHCenter
                text: "“" + ForceQuitService.alertTarget.appClass + "” " + I18n.tr("is not responding")
            }

            Label {
                leftPadding: 0
                width: parent.width - 44
                horizontalAlignment: Text.AlignHCenter
                text: I18n.tr("You can keep waiting or force it to quit. Unsaved changes may be lost.")
            }

            Row {
                width: parent.width - 44
                spacing: 10
                topPadding: 6

                DialogButton {
                    width: (parent.width - 10) / 2
                    text: I18n.tr("Wait")
                    onClicked: ForceQuitService.close()
                }
                DialogButton {
                    width: (parent.width - 10) / 2
                    variant: "destructive"
                    text: I18n.tr("Force Quit")
                    onClicked: {
                        if (ForceQuitService.alertTarget.pid > 1)
                            ForceQuitService.forceQuitPid(ForceQuitService.alertTarget.pid, true);
                        else
                            ForceQuitService.close();
                    }
                }
            }
        }

        // Mode B: Force Quit Applications manager
        Column {
            id: mgrCol
            visible: !root.isAlert
            width: parent.width
            spacing: 0

            Column {
                width: parent.width
                padding: 18
                spacing: 2
                Label {
                    title: true
                    leftPadding: 0
                    text: I18n.tr("Force Quit Applications")
                }
                Label {
                    leftPadding: 0
                    text: I18n.tr("Select an unresponsive app and click Force Quit.")
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.dark ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(0, 0, 0, 0.08)
            }

            Flickable {
                width: parent.width
                height: Math.min(260, Math.max(120, appCol.implicitHeight + 16))
                clip: true
                contentHeight: appCol.implicitHeight + 16
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: appCol
                    x: 12
                    y: 8
                    width: parent.width - 24
                    spacing: 4

                    Repeater {
                        model: ForceQuitService.apps
                        delegate: Rectangle {
                            id: appRow
                            required property var modelData
                            readonly property bool selected: root.selectedPid === modelData.pid
                            width: appCol.width
                            height: 44
                            radius: 12
                            color: selected
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                                : (rowMa.containsMouse
                                    ? (Theme.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05))
                                    : "transparent")
                            border.width: selected ? 1.5 : 0
                            border.color: Theme.accent

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 10

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 26
                                    height: 26
                                    source: Icons.resolve(String(appRow.modelData.appClass || ""))
                                }

                                Column {
                                    width: parent.width - 110
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 1
                                    Row {
                                        spacing: 6
                                        Label {
                                            secondary: false
                                            leftPadding: 0
                                            width: Math.min(implicitWidth, 180)
                                            elide: Text.ElideRight
                                            font.weight: Font.Medium
                                            text: String(appRow.modelData.appClass || "")
                                        }
                                        Tag {
                                            visible: appRow.modelData.hung === true
                                            variant: "danger"
                                            text: I18n.tr("Not Responding")
                                        }
                                    }
                                    Label {
                                        leftPadding: 0
                                        font.pixelSize: Theme.type.small
                                        elide: Text.ElideRight
                                        width: parent.width
                                        text: String(appRow.modelData.title || "")
                                    }
                                }

                                Label {
                                    anchors.verticalCenter: parent.verticalCenter
                                    leftPadding: 0
                                    width: 64
                                    horizontalAlignment: Text.AlignRight
                                    font.pixelSize: Theme.type.small
                                    text: appRow.modelData.rssMb > 0 ? appRow.modelData.rssMb + " MB" : ""
                                }
                            }

                            MouseArea {
                                id: rowMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectedPid = appRow.modelData.pid
                            }
                        }
                    }

                    Label {
                        visible: ForceQuitService.apps.length === 0
                        width: appCol.width
                        leftPadding: 0
                        topPadding: 36
                        horizontalAlignment: Text.AlignHCenter
                        text: I18n.tr("No running applications")
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.dark ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(0, 0, 0, 0.08)
            }

            Item {
                width: parent.width
                height: 56

                DialogButton {
                    anchors.left: parent.left
                    anchors.leftMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    variant: "ghost"
                    text: I18n.tr("Refresh")
                    onClicked: ForceQuitService.refresh()
                }

                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    DialogButton {
                        text: I18n.tr("Close")
                        onClicked: ForceQuitService.close()
                    }
                    DialogButton {
                        variant: "destructive"
                        text: I18n.tr("Force Quit")
                        enabled: root.selectedPid > 1
                        onClicked: ForceQuitService.forceQuitPid(root.selectedPid, false)
                    }
                }
            }
        }
    }
}
