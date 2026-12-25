pragma ComponentBehavior: Bound
import QtQuick
import UI

Item {
    id: area

    required property var host
    required property var panel
    required property var barPal

    z: 12
    width: 364
    readonly property real targetY: panel.toastPopBottom > 0 ? panel.toastPopBottom + 12 : (panel.barH !== undefined ? panel.barH : host.barH) + 8
    x: panel.width - width - 10
    y: targetY
    height: stackCol.height
    visible: panel.toastsShown && host.notificationsEnabled

    Behavior on y {
        NumberAnimation {
            duration: 770
            easing.type: Easing.OutQuint
        }
    }

    Column {
        id: stackCol
        width: area.width
        spacing: 10

        move: Transition {
            NumberAnimation {
                properties: "y"
                duration: 770
                easing.type: Easing.OutQuint
            }
        }

        Repeater {
            model: area.panel.toastScreen ? area.host.notifToasts : null

            delegate: Item {
                id: toast

                required property int nid
                required property string app
                required property string summary
                required property string body
                required property string icon
                required property int urgency
                required property real time
                required property int timeout

                property real t: 0
                readonly property real tc: Math.max(0, Math.min(1, t))
                property bool leaving: false
                property bool merged: false
                readonly property int lifeMs: timeout > 0 ? timeout : (urgency === 2 ? 10000 : 6000)

                width: area.width
                height: bodyItem.height
                visible: !merged

                Component.onCompleted: t = 1

                Behavior on t {
                    NumberAnimation {
                        duration: 770
                        easing.type: toast.leaving ? Easing.OutCubic : Easing.OutQuint
                    }
                }

                function dismiss() {
                    if (leaving || merged)
                        return;
                    leaving = true;
                    t = 0;
                    removeTimer.start();
                }

                HoverHandler {
                    id: hoverHandler
                }

                Timer {
                    id: lifeTimer
                    interval: toast.lifeMs
                    running: area.visible && !toast.leaving && !toast.merged && !hoverHandler.hovered
                    repeat: false
                    onTriggered: toast.dismiss()
                }

                Timer {
                    id: removeTimer
                    interval: 790
                    repeat: false
                    onTriggered: area.host.notifToastRemove(toast.nid)
                }

                Timer {
                    id: mergeRemoveTimer
                    interval: 30
                    repeat: false
                    onTriggered: area.host.notifToastRemove(toast.nid)
                }

                Connections {
                    target: area.host
                    function onNotifOpenChanged() {
                        if (!area.host.notifOpen || toast.leaving || toast.merged)
                            return;
                        if (!area.visible || !slab.visible || toast.tc < 0.5)
                            return;
                        var pt = slab.mapToItem(area.panel, 0, 0);
                        var src = area.host.notifMergeFrom || ({});
                        var m = {};
                        var keys = Object.keys(src);
                        for (var i = 0; i < keys.length; i++) {
                            var k = keys[i];
                            m[k] = src[k];
                        }
                        m[toast.nid] = {
                            x: pt.x,
                            y: pt.y,
                            w: slab.width
                        };
                        area.host.notifSetMergeFrom(m);
                        toast.merged = true;
                        lifeTimer.stop();
                        mergeRemoveTimer.start();
                    }
                }

                Item {
                    id: slab
                    anchors.right: parent.right
                    y: 0
                    width: Math.max(1, Math.round(parent.width * toast.tc))
                    height: bodyItem.height
                    opacity: toast.tc
                    readonly property real cornerR: Math.min(18, width * 0.5, height * 0.5)

                    LGlass {
                        anchors.fill: parent
                        dark: area.host.effDark
                        cornerR: slab.cornerR
                        tint: area.host.glassOpacity
                    }

                    MenuBorder {
                        anchors.fill: parent
                        amount: 0.5
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            area.host.notifActivate(toast.nid);
                            toast.dismiss();
                        }
                    }

                    // Keep clipping off once settled so the (-6, -6) close button remains clickable.
                    Item {
                        anchors.fill: parent
                        clip: toast.tc < 0.99

                        NotifBody {
                            id: bodyItem
                            anchors.right: parent.right
                            width: toast.width
                            t: area.barPal
                            app: toast.app
                            summary: toast.summary
                            body: toast.body
                            icon: toast.icon
                            urgency: toast.urgency
                            stamp: toast.time
                            nowMs: area.host.currentDate.getTime()
                            showClose: hoverHandler.hovered
                            onCloseClicked: toast.dismiss()
                        }
                    }
                }
            }
        }
    }
}
