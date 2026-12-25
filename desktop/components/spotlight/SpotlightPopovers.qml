pragma ComponentBehavior: Bound
import QtQuick
import Lerp.Core

Item {
    id: popovers

    required property var host
    required property var panel
    required property var barPal
    required property var dock
    required property bool appsListView
    required property bool appsMenu
    required property var appsCtxEntry
    required property real appsCtxX
    required property real appsCtxY
    required property var clipFilteredItems

    signal dismissAll()
    signal appsListViewPicked(bool listView)
    signal appsCtxCleared()

    anchors.fill: parent
    z: 8

    MouseArea {
        anchors.fill: parent
        z: 8
        visible: popovers.appsMenu || popovers.appsCtxEntry !== null || popovers.panel.clipMenu
        onClicked: popovers.dismissAll()
    }

    OverlayPopover {
        visible: popovers.panel.spMode === "apps" && popovers.appsMenu
        darkMode: popovers.host.panelDarkMode
        x: parent.width - width - 12; y: 44
        width: 152; height: 92
        Text {
            x: 10; height: 20
            verticalAlignment: Text.AlignVCenter
            text: I18n.tr("View")
            color: popovers.barPal.fg3
            font.family: popovers.host.fontForWeight(Font.DemiBold, popovers.barPal.fam); font.pixelSize: 11; font.weight: Font.DemiBold
        }
        Repeater {
            model: [
                { list: false, label: I18n.tr("Grid") },
                { list: true, label: I18n.tr("List") }
            ]
            delegate: OverlayMenuItem {
                required property var modelData
                label: modelData.label
                checked: popovers.appsListView === modelData.list
                accentColor: popovers.host.accent
                fgColor: popovers.barPal.fg
                fontFamily: popovers.host.fontForWeight(Font.Normal, popovers.barPal.fam)
                onTriggered: popovers.appsListViewPicked(modelData.list)
            }
        }
    }

    OverlayPopover {
        id: appsCtxPop
        visible: popovers.panel.spMode === "apps" && popovers.appsCtxEntry !== null
        darkMode: popovers.host.panelDarkMode
        x: popovers.appsCtxX; y: popovers.appsCtxY
        width: 164; height: 68
        readonly property bool isPinned: {
            void (popovers.dock ? popovers.dock.pinned : null);
            return !!(popovers.appsCtxEntry && popovers.dock && popovers.dock.isPinned(popovers.appsCtxEntry.id));
        }
        Repeater {
            model: ["open", "pin"]
            delegate: OverlayMenuItem {
                required property string modelData
                height: 27
                textX: 10
                accentColor: popovers.host.accent
                fgColor: popovers.barPal.fg
                fontFamily: popovers.host.fontForWeight(Font.Normal, popovers.barPal.fam)
                label: modelData === "open" ? I18n.tr("Open")
                    : (appsCtxPop.isPinned ? I18n.tr("Remove from Dock") : I18n.tr("Pin to Dock"))
                onTriggered: {
                    const e = popovers.appsCtxEntry;
                    popovers.appsCtxCleared();
                    if (!e) return;
                    if (modelData === "open") { popovers.panel.pop = ""; popovers.host.launchApp(e); }
                    else if (popovers.dock) popovers.dock.togglePin(e);
                }
            }
        }
    }

    OverlayPopover {
        visible: popovers.panel.spMode === "clip" && popovers.panel.clipMenu
        darkMode: popovers.host.panelDarkMode
        x: parent.width - width - 12; y: 44
        width: 230; height: 3 * 34 + 12
        spacing: 0
        Repeater {
            model: ["auto", "del", "clear"]
            delegate: OverlayMenuItem {
                required property string modelData
                readonly property bool armedNow: modelData === "clear" && popovers.panel.armed === "clipclear"
                height: 34
                checkX: 10
                textX: 32
                checked: modelData === "auto" && popovers.host.clipAutoPaste
                destructive: modelData === "clear"
                armed: armedNow
                accentColor: popovers.host.accent
                fgColor: popovers.barPal.fg
                fontFamily: popovers.host.fontForWeight(Font.Normal, popovers.barPal.fam)
                label: modelData === "auto" ? I18n.tr("Paste Automatically")
                    : (modelData === "del" ? I18n.tr("Delete Selected")
                    : (armedNow ? I18n.tr("Click again to confirm") : I18n.tr("Clear History")))
                onTriggered: {
                    if (modelData === "auto") ClipboardService.setAutoPaste(!ClipboardService.clipAutoPaste);
                    else if (modelData === "del") {
                        const list = popovers.clipFilteredItems;
                        if (list.length > 0) popovers.host.clipDelete(list[Math.min(popovers.panel.spSel, list.length - 1)]);
                        popovers.panel.clipMenu = false;
                    } else {
                        if (popovers.panel.armed === "clipclear") { popovers.panel.armed = ""; popovers.host.clipClear(); popovers.panel.clipMenu = false; }
                        else popovers.panel.armed = "clipclear";
                    }
                }
            }
        }
    }
}
