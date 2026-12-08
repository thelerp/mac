import QtQuick
import UI
import "../.."
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Focus")
    description: I18n.tr("Do Not Disturb and keep-awake behaviour.")
    helpLabel: I18n.tr("Focus Help")

    readonly property bool dnd: page.ctx && page.ctx.bar ? page.ctx.bar.notifDnd === true : false
    readonly property bool keepAwake: page.ctx && page.ctx.bar ? page.ctx.bar.keepAwake === true : false

    Card {
        Field {
            title: I18n.tr("Do Not Disturb")
            subtitle: I18n.tr("Silences notification banners while active")
            leading: Glyph {
                width: 24; height: 24
                wg: "moon"
                c1: page.route ? page.route.c1 : Theme.accent
                c2: page.route ? page.route.c2 : Theme.accent
            }
            Row {
                spacing: 10
                Label {
                    width: implicitWidth
                    anchors.verticalCenter: parent.verticalCenter
                    text: page.dnd ? I18n.tr("On") : I18n.tr("Off")
                    color: Theme.colors.text2
                }
                Toggle {
                    anchors.verticalCenter: parent.verticalCenter
                    checked: page.dnd
                    onToggled: v => { if (page.ctx) page.ctx.setNotifications("notifDnd", v); }
                }
            }
        }
        Field {
            title: I18n.tr("Keep Awake")
            subtitle: I18n.tr("Stop the computer from going to sleep or locking")
            leading: Glyph {
                width: 24; height: 24
                wg: "coffee"
                c1: Theme.colors.warn
                c2: Theme.colors.warn
            }
            Row {
                spacing: 10
                Label {
                    width: implicitWidth
                    anchors.verticalCenter: parent.verticalCenter
                    text: page.keepAwake ? I18n.tr("On") : I18n.tr("Off")
                    color: Theme.colors.text2
                }
                Toggle {
                    anchors.verticalCenter: parent.verticalCenter
                    checked: page.keepAwake
                    onToggled: v => { if (page.ctx) page.ctx.setPower("keepAwake", v); }
                }
            }
        }
    }

    Card {
        Field {
            title: I18n.tr("Focus status")
            subtitle: page.dnd
                      ? I18n.tr("Notifications are currently silenced. Incoming alerts are still collected in Notification Centre.")
                      : I18n.tr("When Do Not Disturb is on, notification banners are silenced while alerts remain in Notification Centre.")
            Label {
                width: implicitWidth
                text: page.dnd ? I18n.tr("On") : I18n.tr("Off")
                color: Theme.colors.text2
            }
        }
        Field {
            title: I18n.tr("Notification settings")
            subtitle: I18n.tr("Manage sounds, screenshot alerts and per-application notifications")
            chevron: true
            onClicked: if (page.ctx) page.ctx.push("notifications")
        }
    }
}
