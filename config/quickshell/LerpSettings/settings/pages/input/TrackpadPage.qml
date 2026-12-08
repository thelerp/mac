import QtQuick
import UI
import "../.."
import LerpCore
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Trackpad")
    description: I18n.tr("Tap to click, scrolling, dragging and unified multi-touch gestures.")
    helpLabel: I18n.tr("Trackpad Help")
    helpUrl: "https://wiki.hypr.land/Configuring/Variables/#touchpad"
    footerRight: [
        Button {
            text: I18n.tr("Set Up Bluetooth Trackpad\u2026")
            onClicked: if (page.ctx) page.ctx.push("bluetooth")
        }
    ]

    property int activeTab: 0
    property string previewHint: "spaces"

    readonly property var bar: page.ctx ? page.ctx.bar : null
    readonly property bool clickfinger: bar && bar.tpClickfinger !== undefined ? bar.tpClickfinger !== false : true
    readonly property bool tapToClick: bar && bar.tpTap !== undefined ? bar.tpTap !== false : true
    readonly property bool tapAndDrag: bar && bar.tpTapAndDrag !== undefined ? bar.tpTapAndDrag !== false : true
    readonly property int dragLock: bar && bar.tpDragLock !== undefined ? Number(bar.tpDragLock) : 0
    readonly property bool threeFingerDrag: bar && bar.tpThreeFingerDrag === true
    readonly property bool disableOnMouse: bar && bar.tpDisableOnMouse === true
    readonly property bool naturalScroll: bar && bar.tpNatural !== undefined ? bar.tpNatural !== false : true
    readonly property real scrollSpeed: bar && bar.tpScroll !== undefined ? Number(bar.tpScroll) : 0.7
    readonly property bool dwt: bar && bar.tpDwt !== undefined ? bar.tpDwt !== false : true
    readonly property int swipeDistance: bar && bar.tpSwipeDistance !== undefined ? Number(bar.tpSwipeDistance) : 700
    readonly property bool swipeInvert: bar && bar.tpSwipeInvert === true
    readonly property string threeFingerTap: bar && bar.tpThreeFingerTap ? String(bar.tpThreeFingerTap) : "middle"

    readonly property bool gSpaces: bar && bar.tpGestureSpaces !== undefined ? bar.tpGestureSpaces !== false : true
    readonly property bool gMission: bar && bar.tpGestureMissionControl !== undefined ? bar.tpGestureMissionControl !== false : true
    readonly property bool gExpose: bar && bar.tpGestureAppExpose !== undefined ? bar.tpGestureAppExpose !== false : true
    readonly property bool gSwitcher: bar && bar.tpGestureSwitcher !== undefined ? bar.tpGestureSwitcher !== false : true
    readonly property bool gVolume: bar && bar.tpGestureVolume !== undefined ? bar.tpGestureVolume !== false : true
    readonly property bool gAppsGrid: bar && bar.tpGestureAppsGrid !== undefined ? bar.tpGestureAppsGrid !== false : true
    readonly property bool gShowDesktop: bar && bar.tpGestureShowDesktop !== undefined ? bar.tpGestureShowDesktop !== false : true
    readonly property bool gNotif: bar && bar.tpGestureNotifications !== undefined ? bar.tpGestureNotifications !== false : true

    // 0: Off | 1: Without Drag Lock | 2: With Drag Lock | 3: Three-Finger Drag
    readonly property int dragStyleIndex: threeFingerDrag ? 3 : (!tapAndDrag ? 0 : (dragLock > 0 ? 2 : 1))
    readonly property int threeTapIndex: threeFingerTap === "spotlight" ? 1 : (threeFingerTap === "off" ? 2 : 0)
    readonly property string coreFingersLabel: threeFingerDrag ? I18n.tr("four fingers") : I18n.tr("three fingers")

    function setDragStyle(idx) {
        if (!page.ctx) return;
        page.ctx.setInput("tpThreeFingerDrag", idx === 3);
        page.ctx.setInput("tpTapAndDrag", idx !== 0);
        page.ctx.setInput("tpDragLock", idx === 2 ? 1 : 0);
    }

    function setThreeFingerTap(idx) {
        if (!page.ctx) return;
        page.ctx.setInput("tpThreeFingerTap", idx === 1 ? "spotlight" : (idx === 2 ? "off" : "middle"));
    }

    TrackpadPreview {
        width: parent.width
        tab: page.activeTab
        gestureHint: page.activeTab === 2 ? page.previewHint : ""
        coreFingers: page.threeFingerDrag ? 4 : 3
    }

    Segmented {
        anchors.horizontalCenter: parent.horizontalCenter
        segWidth: Math.max(96, Math.floor((parent.width - 6) / 3))
        label: I18n.tr("Trackpad sections")
        model: [I18n.tr("Point & Click"), I18n.tr("Scroll & Zoom"), I18n.tr("More Gestures")]
        current: page.activeTab
        onPicked: i => page.activeTab = i
    }

    Card {
        visible: page.activeTab === 0

        Field {
            title: I18n.tr("Tracking speed")
            Slider {
                label: I18n.tr("Tracking speed")
                resetValue: 0
                leftLabel: I18n.tr("Slow")
                rightLabel: I18n.tr("Fast")
                from: -1
                to: 1
                value: page.bar && page.bar.mouseSens !== undefined ? page.bar.mouseSens : 0
                onMoved: v => { if (page.ctx) page.ctx.setInput("mouseSens", v); }
            }
        }
        Field {
            title: I18n.tr("Secondary click")
            SPopUp {
                label: I18n.tr("Secondary click")
                model: [I18n.tr("Click or Tap with Two Fingers"), I18n.tr("Click in Bottom Right Corner")]
                current: page.clickfinger ? 0 : 1
                onActivated: i => { if (page.ctx) page.ctx.setInput("tpClickfinger", i === 0); }
            }
        }
        Field {
            title: I18n.tr("Tap to click")
            subtitle: I18n.tr("Tap with one finger")
            Toggle {
                checked: page.tapToClick
                onToggled: v => { if (page.ctx) page.ctx.setInput("tpTap", v); }
            }
        }
        Field {
            title: I18n.tr("Dragging style")
            subtitle: page.threeFingerDrag
                ? I18n.tr("Drag with three fingers; core swipes shift to four fingers")
                : I18n.tr("Double-tap and hold to drag items")
            SPopUp {
                label: I18n.tr("Dragging style")
                model: [
                    I18n.tr("Off"),
                    I18n.tr("Without Drag Lock"),
                    I18n.tr("With Drag Lock"),
                    I18n.tr("Three-Finger Drag")
                ]
                current: page.dragStyleIndex
                onActivated: i => page.setDragStyle(i)
            }
        }
        Field {
            title: I18n.tr("Three-finger tap")
            subtitle: I18n.tr("Action when tapping with three fingers")
            SPopUp {
                label: I18n.tr("Three-finger tap")
                model: [I18n.tr("Middle Click"), I18n.tr("Open Spotlight"), I18n.tr("Off")]
                current: page.threeTapIndex
                onActivated: i => page.setThreeFingerTap(i)
            }
        }
        Field {
            title: I18n.tr("Ignore trackpad when mouse is present")
            subtitle: I18n.tr("Disable built-in touchpad while an external mouse is connected")
            Toggle {
                checked: page.disableOnMouse
                onToggled: v => { if (page.ctx) page.ctx.setInput("tpDisableOnMouse", v); }
            }
        }
    }

    Card {
        visible: page.activeTab === 1

        Field {
            title: I18n.tr("Natural scrolling")
            subtitle: I18n.tr("Content tracks finger movement")
            Toggle {
                checked: page.naturalScroll
                onToggled: v => { if (page.ctx) page.ctx.setInput("tpNatural", v); }
            }
        }
        Field {
            title: I18n.tr("Scrolling speed")
            Slider {
                label: I18n.tr("Scrolling speed")
                resetValue: 0.7
                leftLabel: I18n.tr("Slow")
                rightLabel: I18n.tr("Fast")
                from: 0.2
                to: 2
                value: page.scrollSpeed
                onMoved: v => { if (page.ctx) page.ctx.setInput("tpScroll", v); }
            }
        }
        Field {
            title: I18n.tr("Ignore trackpad while typing")
            subtitle: I18n.tr("Disable touchpad input while typing")
            Toggle {
                checked: page.dwt
                onToggled: v => { if (page.ctx) page.ctx.setInput("tpDwt", v); }
            }
        }
        Field {
            title: I18n.tr("Pinch to zoom & rotate")
            subtitle: I18n.tr("Two-finger pinch, rotate, and back/forward pass directly to apps")
            Label {
                text: I18n.tr("Native")
                color: Theme.colors.textDim
            }
        }
    }

    Card {
        visible: page.activeTab === 2

        Field {
            visible: page.threeFingerDrag
            title: I18n.tr("Three-Finger Drag is active")
            subtitle: I18n.tr("Spaces, Mission Control and App Expos\u00e9 automatically use four fingers.")
        }
        Field {
            title: I18n.tr("Swipe between Spaces")
            subtitle: I18n.tr("Swipe left or right with ") + page.coreFingersLabel
            Toggle {
                checked: page.gSpaces
                onToggled: v => { page.previewHint = "spaces"; if (page.ctx) page.ctx.setInput("tpGestureSpaces", v); }
            }
        }
        Field {
            title: I18n.tr("Mission Control")
            subtitle: I18n.tr("Swipe up with ") + page.coreFingersLabel
            Toggle {
                checked: page.gMission
                onToggled: v => { page.previewHint = "mission"; if (page.ctx) page.ctx.setInput("tpGestureMissionControl", v); }
            }
        }
        Field {
            title: I18n.tr("App Expos\u00e9")
            subtitle: I18n.tr("Swipe down with ") + page.coreFingersLabel
            Toggle {
                checked: page.gExpose
                onToggled: v => { page.previewHint = "expose"; if (page.ctx) page.ctx.setInput("tpGestureAppExpose", v); }
            }
        }
        Field {
            title: I18n.tr("Switch windows")
            subtitle: page.threeFingerDrag
                ? I18n.tr("Paused while Three-Finger Drag uses four-finger swipes")
                : I18n.tr("Swipe left or right with four fingers to scrub apps")
            Toggle {
                enabled: !page.threeFingerDrag
                checked: page.gSwitcher
                onToggled: v => { page.previewHint = "switcher"; if (page.ctx) page.ctx.setInput("tpGestureSwitcher", v); }
            }
        }
        Field {
            title: I18n.tr("Volume scrub")
            subtitle: page.threeFingerDrag
                ? I18n.tr("Paused while Three-Finger Drag uses four-finger swipes")
                : I18n.tr("Swipe up or down with four fingers to adjust volume")
            Toggle {
                enabled: !page.threeFingerDrag
                checked: page.gVolume
                onToggled: v => { page.previewHint = "volume"; if (page.ctx) page.ctx.setInput("tpGestureVolume", v); }
            }
        }
        Field {
            title: I18n.tr("Apps grid (Launchpad)")
            subtitle: I18n.tr("Pinch closed with thumb and three fingers")
            Toggle {
                checked: page.gAppsGrid
                onToggled: v => { page.previewHint = "apps"; if (page.ctx) page.ctx.setInput("tpGestureAppsGrid", v); }
            }
        }
        Field {
            title: I18n.tr("Show Desktop")
            subtitle: I18n.tr("Spread thumb and three fingers apart")
            Toggle {
                checked: page.gShowDesktop
                onToggled: v => { page.previewHint = "desktop"; if (page.ctx) page.ctx.setInput("tpGestureShowDesktop", v); }
            }
        }
        Field {
            title: I18n.tr("Notification Center")
            subtitle: I18n.tr("Tap with four fingers")
            Toggle {
                checked: page.gNotif
                onToggled: v => { page.previewHint = "notif"; if (page.ctx) page.ctx.setInput("tpGestureNotifications", v); }
            }
        }
        Field {
            title: I18n.tr("Reverse Space swipe direction")
            subtitle: I18n.tr("Invert horizontal swipe direction between Spaces")
            Toggle {
                checked: page.swipeInvert
                onToggled: v => { if (page.ctx) page.ctx.setInput("tpSwipeInvert", v); }
            }
        }
        Field {
            title: I18n.tr("Swipe travel distance")
            subtitle: I18n.tr("Distance required to switch Spaces")
            Slider {
                label: I18n.tr("Swipe travel distance")
                resetValue: 700
                leftLabel: I18n.tr("Short")
                rightLabel: I18n.tr("Long")
                from: 250
                to: 1100
                stepSize: 50
                value: page.swipeDistance
                onMoved: v => { if (page.ctx) page.ctx.setInput("tpSwipeDistance", Math.round(v)); }
            }
        }
    }
}
