import QtQuick
import UI
import "../.."
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Motion")
    description: I18n.tr("Reduce motion and animation.")
    helpLabel: I18n.tr("Motion help")
    helpUrl: "https://wiki.archlinux.org/title/Accessibility"

    readonly property var settings: page.ctx ? page.ctx.settings : null
    readonly property bool reduceMotion: page.settings && page.settings.bar ? page.settings.bar.reduceMotion === true : false
    readonly property bool autoPlayAnimated: page.settings && page.settings.glass ? page.settings.glass.liveWallpaper === true : false

    property bool nonBlinkingCursor: false

    GSettingsHelper {
        id: gs
        onStatusLoaded: kv => {
            if ("cursor_blink" in kv) page.nonBlinkingCursor = kv.cursor_blink !== "1";
        }
    }

    Card {
        Field {
            title: I18n.tr("Reduce motion")
            Toggle {
                label: I18n.tr("Reduce motion")
                checked: page.reduceMotion
                onToggled: v => {
                    if (page.ctx) page.ctx.setBar("reduceMotion", v);
                    gs.set("org.gnome.desktop.a11y.interface", "reduced-motion", v ? "reduce" : "no-preference");
                    gs.set("org.gnome.desktop.interface", "enable-animations", v ? "false" : "true");
                }
            }
        }
        Field {
            title: I18n.tr("Auto-play animated images")
            Toggle {
                label: I18n.tr("Auto-play animated images")
                checked: page.autoPlayAnimated
                onToggled: v => { if (page.settings) page.settings.set("glass", "liveWallpaper", v); }
            }
        }
        Field {
            title: I18n.tr("Prefer non-blinking cursor")
            subtitle: !gs.available && gs.checked
                      ? I18n.tr("Requires GSettings (org.gnome.desktop.interface).")
                      : ""
            Toggle {
                label: I18n.tr("Prefer non-blinking cursor")
                enabled: gs.available
                checked: page.nonBlinkingCursor
                onToggled: v => {
                    page.nonBlinkingCursor = v;
                    gs.set("org.gnome.desktop.interface", "cursor-blink", v ? "false" : "true");
                }
            }
        }
    }
}
