.pragma library

// Row-level settings index; pages bind row highlight to routeProps.focus.
var rows = [
    // Network / Wi-Fi
    { id: "wifi.toggle", title: "Wi-Fi", subtitle: "Turn wireless networking on or off", route: "wifi", focus: "wifi.toggle", keywords: "wireless radio network on off" },
    { id: "wifi.current", title: "Current network", subtitle: "SSID, signal and connection details", route: "wifi", focus: "wifi.current", keywords: "connected ssid signal details ip address dns router" },
    { id: "wifi.scan", title: "Scan for networks", subtitle: "Refresh the nearby network list", route: "wifi", focus: "wifi.scan", keywords: "wireless scan join connect nearby" },
    { id: "wifi.join", title: "Join a network", subtitle: "Connect to a new wireless network", route: "wifi", focus: "wifi.scan", keywords: "wireless join connect password" },
    { id: "network.ethernet", title: "Ethernet", subtitle: "Wired devices and addresses", route: "network", focus: "network.ethernet", keywords: "wired cable lan ip address" },
    { id: "network.firewall", title: "Firewall", subtitle: "Block or allow incoming connections", route: "firewall", keywords: "firewall ufw firewalld incoming connections security" },
    { id: "network.vpn", title: "VPN and WireGuard", subtitle: "Connect or disconnect VPN profiles", route: "vpn", focus: "network.vpn", keywords: "vpn wireguard tailscale tunnel profile" },

    // Bluetooth
    { id: "bluetooth.toggle", title: "Bluetooth", subtitle: "Turn the adapter on or off", route: "bluetooth", keywords: "wireless radio devices on off" },
    { id: "bluetooth.devices", title: "Paired devices", subtitle: "Connect, disconnect or forget", route: "bluetooth", focus: "bluetooth.devices", keywords: "pair headphones mouse keyboard gamepad" },
    { id: "bluetooth.scan", title: "Pair a device", subtitle: "Scan for nearby Bluetooth devices", route: "bluetooth", focus: "bluetooth.scan", keywords: "pair scan nearby discover" },

    // Sound
    { id: "sound.volume", title: "Output volume", subtitle: "System playback level", route: "sound", focus: "sound.volume", keywords: "audio speaker volume louder quieter" },
    { id: "sound.mute", title: "Mute", subtitle: "Silence system output", route: "sound", focus: "sound.mute", keywords: "audio mute silence speaker" },
    { id: "sound.output", title: "Output device", subtitle: "Speakers, headphones and HDMI", route: "sound", focus: "sound.output", keywords: "audio sink speakers headphones hdmi" },
    { id: "sound.input", title: "Input volume", subtitle: "Microphone level and mute", route: "sound", focus: "sound.input", keywords: "audio microphone mic input record" },
    { id: "sound.inputdevice", title: "Input device", subtitle: "Choose the microphone", route: "sound", focus: "sound.input", keywords: "audio microphone mic source" },
    { id: "sound.apps", title: "Application volume", subtitle: "Per-app playback levels", route: "sound", focus: "sound.apps", keywords: "audio apps mixer volume stream" },
    { id: "sound.ui", title: "Interface sounds", subtitle: "Play user-interface sound effects", route: "sound", focus: "sound.ui", keywords: "audio effects ui clicks" },
    { id: "sound.recordaudio", title: "Record audio", subtitle: "Capture the default audio source with screen recordings", route: "menubar", keywords: "screen recording audio wf-recorder microphone system sound" },

    // Displays
    { id: "displays.brightness", title: "Brightness", subtitle: "Screen brightness", route: "displays", focus: "displays.brightness", keywords: "display backlight dim screen" },
    { id: "displays.night", title: "Night Shift", subtitle: "Warmer colours to reduce blue light", route: "displays", focus: "displays.night", keywords: "night light blue light warm color temperature" },
    { id: "displays.temperature", title: "Night Shift temperature", subtitle: "How warm the night filter is", route: "displays", focus: "displays.temperature", keywords: "night light warm temperature kelvin" },
    { id: "displays.primary", title: "Main display", subtitle: "Where the Dock and widgets live", route: "displays", focus: "displays.primary", keywords: "primary monitor dock widgets" },
    { id: "displays.resolution", title: "Resolution", subtitle: "Per-display output mode", route: "displays", focus: "displays.monitors", keywords: "monitor mode 1080p 1440p 4k resolution" },
    { id: "displays.refresh", title: "Refresh rate", subtitle: "Per-display Hz", route: "displays", focus: "displays.monitors", keywords: "monitor hz 60 120 144 refresh" },
    { id: "displays.scale", title: "Scale", subtitle: "Per-display scaling", route: "displays", focus: "displays.monitors", keywords: "monitor scale hidpi fractional" },
    { id: "displays.position", title: "Display position", subtitle: "Place a display left/right/above/below the main one", route: "displays", focus: "displays.monitors", keywords: "monitor arrangement position left right above below multi monitor" },
    { id: "displays.dock", title: "Dock on this display", subtitle: "Per-monitor Dock size, hiding and previews", route: "displays", focus: "displays.monitors", keywords: "dock monitor display icon size magnification spacing auto hide labels previews indicators" },

    // Appearance
    { id: "appearance.mode", title: "Appearance", subtitle: "Light, Dark or Auto", route: "appearance", keywords: "theme dark light auto mode" },
    { id: "appearance.contrast", title: "High contrast", subtitle: "Stronger borders and text", route: "appearance", keywords: "accessibility contrast borders" },
    { id: "appearance.accent", title: "Accent colour", subtitle: "Selection and highlight colour", route: "appearance", keywords: "accent color highlight tint" },
    { id: "appearance.blur", title: "Blur", subtitle: "Transparency and backdrop blur", route: "appearance", keywords: "blur transparency glass" },
    { id: "appearance.blurtype", title: "Blur type", subtitle: "Liquid Glass or Frost", route: "appearance", keywords: "glass liquid frost blur material" },
    { id: "appearance.bluramount", title: "Blur amount", subtitle: "Backdrop blur radius", route: "appearance", keywords: "blur radius strength" },
    { id: "appearance.buttons", title: "Window buttons", subtitle: "Liquid or flat traffic lights", route: "appearance", keywords: "traffic lights window buttons liquid flat close minimize zoom" },
    { id: "appearance.iconstyle", title: "Icon & widget style", subtitle: "Default, Dark or Auto icon tiles", route: "appearance", keywords: "icon style dark tiles widgets" },
    { id: "appearance.font", title: "Font", subtitle: "Interface typeface", route: "appearance", keywords: "font typeface typography" },

    // Wallpaper
    { id: "wallpaper.picture", title: "Wallpaper", subtitle: "Desktop picture or video", route: "wallpaper", keywords: "background image picture photo" },
    { id: "wallpaper.video", title: "Animated wallpaper", subtitle: "Video or live wallpaper", route: "wallpaper", keywords: "video animated live motion wallpaper" },
    { id: "wallpaper.appearance", title: "Wallpaper appearance", subtitle: "Light/dark wallpaper pairing", route: "wallpaper", keywords: "auto light dark wallpaper pair" },

    // Power
    { id: "battery.profile", title: "Energy mode", subtitle: "Power profile", route: "battery", keywords: "power saver balanced performance profile" },
    { id: "battery.gaming", title: "Game Mode", subtitle: "Disable effects for games", route: "battery", keywords: "gaming game performance fullscreen" },
    { id: "battery.gamingauto", title: "Automatic Game Mode", subtitle: "Enable for fullscreen games", route: "battery", keywords: "gaming game fullscreen automatic" },

    // General hub
    { id: "general.storage", title: "Storage", subtitle: "Disk usage and free space", route: "storage", keywords: "storage disk space usage free drive" },
    { id: "general.datetime", title: "Date & Time", subtitle: "Time zone, NTP and clock format", route: "datetime", keywords: "date time zone ntp clock automatic" },
    { id: "general.loginitems", title: "Login Items & Extensions", subtitle: "Apps that open at login", route: "login-items", keywords: "login items autostart startup background" },
    { id: "general.sharing", title: "Sharing", subtitle: "Computer name and remote login", route: "sharing", keywords: "sharing hostname computer name ssh remote login" },

    // Accessibility
    { id: "a11y.zoom", title: "Zoom", subtitle: "Magnify the screen around the pointer", route: "a11y-zoom", keywords: "accessibility zoom magnify screen" },
    { id: "a11y.display", title: "Display accessibility", subtitle: "Contrast, invert colours and pointer size", route: "a11y-display", keywords: "accessibility invert contrast transparency cursor pointer" },
    { id: "a11y.motion", title: "Reduce motion", subtitle: "Reduce animations and motion", route: "a11y-motion", keywords: "accessibility reduce motion animation" },
    { id: "a11y.speech", title: "Read & Speak", subtitle: "Screen reader and spoken content", route: "a11y-speech", keywords: "accessibility screen reader orca speech voice" },
    { id: "a11y.keyboard", title: "Keyboard accessibility", subtitle: "Sticky keys, slow keys and navigation", route: "a11y-keyboard", keywords: "accessibility sticky slow keys keyboard navigation" },
    { id: "a11y.pointer", title: "Pointer Control", subtitle: "Double-click speed and mouse keys", route: "a11y-pointer", keywords: "accessibility pointer mouse keys double click" },
    { id: "a11y.audio", title: "Mono audio", subtitle: "Play stereo audio as mono and visual alerts", route: "a11y-audio", keywords: "accessibility mono audio flash screen hearing" },
    { id: "a11y.shortcut", title: "Accessibility Shortcut", subtitle: "Quick toggle features", route: "a11y-shortcut", keywords: "accessibility shortcut toggle" },

    // Spotlight
    { id: "spotlight.results", title: "Spotlight search results", subtitle: "Apps, files, folders and clipboard", route: "spotlight", keywords: "spotlight search launcher results apps files clipboard" },

    // Desktop / Dock / menu bar
    { id: "desktop.language", title: "Language & Region", subtitle: "Interface language and locale", route: "language", keywords: "language locale region translation" },
    { id: "desktop.dock", title: "Show the Dock", subtitle: "Enable or disable the Dock", route: "dock", keywords: "dock enable show hide" },
    { id: "desktop.centerwindows", title: "Center new windows", subtitle: "Open new floating windows in the middle of the screen", route: "dock", keywords: "window windows placement center centre new float floating open smart" },
    { id: "desktop.menubar", title: "Show the menu bar", subtitle: "Enable or disable the top panel", route: "menubar", keywords: "menu bar panel enable show hide" },
    { id: "desktop.locktime", title: "Lock after", subtitle: "Idle lock timeout", route: "lockscreen", keywords: "idle lock timeout screen" },
    { id: "desktop.blank", title: "Blank display after", subtitle: "Idle display timeout", route: "lockscreen", keywords: "idle blank display screen timeout" },
    { id: "desktop.suspend", title: "Suspend after", subtitle: "Idle suspend timeout", route: "lockscreen", keywords: "idle suspend sleep timeout" },
    { id: "dock.size", title: "Dock size", subtitle: "Icon size", route: "dock-appearance", keywords: "dock icon size large small" },
    { id: "dock.magnification", title: "Dock magnification", subtitle: "Enlarge icons under the pointer", route: "dock-appearance", keywords: "dock magnification zoom hover" },
    { id: "dock.spacing", title: "Dock spacing", subtitle: "Gap between icons", route: "dock-appearance", keywords: "dock icon spacing gap" },
    { id: "dock.radius", title: "Dock corner radius", subtitle: "Dock shape", route: "dock-appearance", keywords: "dock corner radius round" },
    { id: "dock.tint", title: "Dock icon tint", subtitle: "Recolour Dock icons", route: "dock-appearance", keywords: "dock icon tint color" },
    { id: "dock.autohide", title: "Automatically hide the Dock", subtitle: "Auto-hide behaviour", route: "dock-behavior", keywords: "dock autohide hide show delay" },
    { id: "dock.labels", title: "Dock labels", subtitle: "App names on hover", route: "dock-behavior", keywords: "dock labels names" },
    { id: "dock.previews", title: "Window previews", subtitle: "Live previews in the Dock", route: "dock-behavior", keywords: "dock preview thumbnail capture" },
    { id: "dock.indicators", title: "Open-app indicators", subtitle: "Dots under running apps", route: "dock-behavior", keywords: "dock indicator running apps" },
    { id: "dock.trash", title: "Trash in the Dock", subtitle: "Show the Trash", route: "dock-behavior", keywords: "dock trash delete" },
    { id: "dock.monitor", title: "Dock monitor", subtitle: "Which display hosts the Dock", route: "dock-behavior", keywords: "dock monitor display primary" },
    { id: "menubar.size", title: "Menu bar size", subtitle: "Bar and widget scale", route: "menubar", keywords: "menu bar height size scale" },
    { id: "menubar.scale", title: "UI scale", subtitle: "Scale the whole shell", route: "a11y-display", keywords: "ui scale hidpi zoom" },
    { id: "menubar.logo", title: "Menu bar logo", subtitle: "Arch, Lerp or a custom image", route: "menubar", keywords: "menu bar logo lerp arch image" },
    { id: "menubar.24h", title: "24-hour clock", subtitle: "Clock format", route: "menubar", keywords: "clock time 24 hour format" },
    { id: "menubar.date", title: "Show date", subtitle: "Date next to the clock", route: "menubar", keywords: "clock date day" },
    { id: "menubar.seconds", title: "Show seconds", subtitle: "Seconds in the clock", route: "menubar", keywords: "clock seconds time" },
    { id: "menubar.monday", title: "Week starts on Monday", subtitle: "Calendar week order", route: "menubar", keywords: "calendar week monday sunday" },
    { id: "menubar.battery", title: "Battery percentage", subtitle: "Show the percentage", route: "menubar", keywords: "battery percentage status" },
    { id: "menubar.tray", title: "System tray", subtitle: "Tray icons in the menu bar", route: "menubar", keywords: "tray icons status" },
    { id: "menubar.widgets", title: "Menu bar items", subtitle: "Choose bar widgets", route: "menubar", keywords: "menu bar widgets items volume wifi bluetooth" },
    { id: "menubar.clipboard", title: "Clipboard history", subtitle: "Keep copied items", route: "menubar", keywords: "clipboard history copy paste cliphist" },
    { id: "menubar.screenshots", title: "Screenshots", subtitle: "Save location, clipboard and notifications", route: "menubar", keywords: "screenshot save folder clipboard notification" },
    { id: "controlcenter.modules", title: "Control Center modules", subtitle: "Tiles and controls", route: "controlcenter", keywords: "control center tiles modules" },

    // Notifications / focus
    { id: "notifications.banners", title: "Notification banners", subtitle: "Show popups", route: "notifications", keywords: "notifications banners popups alerts" },
    { id: "notifications.sound", title: "Notification sound", subtitle: "Play a sound for notifications", route: "notifications", keywords: "notifications sound audio" },
    { id: "notifications.screenshots", title: "Screenshot notifications", subtitle: "Notify after a screenshot", route: "notifications", keywords: "screenshot notification" },
    { id: "focus.dnd", title: "Do Not Disturb", subtitle: "Silence notification banners", route: "focus", keywords: "do not disturb dnd focus silence" },
    { id: "focus.keepawake", title: "Keep awake", subtitle: "Prevent idle sleep", route: "focus", keywords: "keep awake caffeine sleep idle" },

    // Keyboard / input
    { id: "keyboard.repeat", title: "Key repeat", subtitle: "Repeat rate and delay", route: "keyboard", keywords: "keyboard repeat rate delay typing" },
    { id: "keyboard.layout", title: "Keyboard layout", subtitle: "Layouts and switching", route: "keyboard", keywords: "keyboard layout language input" },
    { id: "mouse.speed", title: "Pointer speed", subtitle: "Mouse sensitivity", route: "mouse", keywords: "mouse pointer speed sensitivity" },
    { id: "mouse.natural", title: "Natural scrolling", subtitle: "Mouse scroll direction", route: "mouse", keywords: "mouse scroll natural direction" },
    { id: "trackpad.tap", title: "Tap to click", subtitle: "Trackpad tap gesture", route: "trackpad", keywords: "trackpad tap click touchpad" },
    { id: "trackpad.natural", title: "Trackpad natural scrolling", subtitle: "Scroll direction", route: "trackpad", keywords: "trackpad scroll natural direction" },
    { id: "trackpad.scroll", title: "Trackpad scroll speed", subtitle: "Scroll multiplier", route: "trackpad", keywords: "trackpad scroll speed touchpad" },

    // Security
    { id: "users.picture", title: "Account picture", subtitle: "Avatar and display name", route: "users", keywords: "account user avatar picture face name" },
    { id: "privacy.permissions", title: "Privacy & Security", subtitle: "App permissions, disk encryption and firewall", route: "privacy", keywords: "privacy permissions camera microphone location luks secure boot" },
    { id: "password.fingerprint", title: "Fingerprint & Password", subtitle: "Login password and enrolled fingerprints", route: "password", keywords: "password fingerprint fprintd login" },
    { id: "lock.clock", title: "Lock screen clock", subtitle: "Style, font and tint", route: "lockscreen", keywords: "lock screen clock style font" },
    { id: "lock.media", title: "Lock screen media", subtitle: "Album art and controls", route: "lockscreen", keywords: "lock screen media album art player" },
    { id: "lock.wallpaper", title: "Lock screen wallpaper", subtitle: "Background choice", route: "lockscreen", keywords: "lock screen wallpaper background" },

    // Apps / plugins / printers
    { id: "apps.pinned", title: "Dock applications", subtitle: "Pinned apps and folders", route: "apps", keywords: "dock apps pin unpin applications" },
    { id: "plugins.enable", title: "Plugins", subtitle: "Enable or disable plugins", route: "plugins", keywords: "plugins extensions enable disable" },
    { id: "plugins.capabilities", title: "Plugin capabilities", subtitle: "What a plugin may use", route: "plugins", keywords: "plugin capabilities permissions trust" },
    { id: "plugins.theme", title: "Plugin theme", subtitle: "Choose a shell theme", route: "plugins", keywords: "plugin theme accent appearance" },
    { id: "printers.queue", title: "Printers", subtitle: "Queues and CUPS setup", route: "printers", keywords: "printer printing queue cups paper" },
    { id: "printers.pause", title: "Pause or resume a printer", subtitle: "Queue state and pending jobs", route: "printers", keywords: "printer pause resume cancel jobs queue cups default" },
    { id: "network.vpnimport", title: "Import a VPN profile", subtitle: "WireGuard .conf or OpenVPN .ovpn", route: "vpn", focus: "network.vpn", keywords: "vpn wireguard openvpn import profile nmcli" },

    // About
    { id: "about.version", title: "Version", subtitle: "Shell and compositor versions", route: "about", keywords: "about version hyprland quickshell" },
    { id: "about.diagnostics", title: "Configuration diagnostics", subtitle: "Validation and migration notes", route: "diagnostics", keywords: "diagnostics config errors quarantine validation migration health" },
    { id: "about.config", title: "Configuration folder", subtitle: "Open the config directory", route: "about", keywords: "config folder open settings file" },
    { id: "about.update", title: "Software Update", subtitle: "Check for system and Lerp updates", route: "software-update", keywords: "update upgrade git pull pacman flatpak" },
    { id: "about.reset", title: "Transfer or Reset", subtitle: "Restore default settings", route: "reset", keywords: "reset defaults restore settings erase" }
];

// Empty query returns no rows so the sidebar keeps its normal hierarchy.
function search(query) {
    var q = String(query == null ? "" : query).trim().toLowerCase();
    if (q === "") return [];
    return rows.filter(r => (r.title + " " + r.subtitle + " " + r.keywords).toLowerCase().indexOf(q) >= 0);
}
