.pragma library

// Data-only route hierarchy for Settings; SettingsRouter.qml handles loading.
// Routes have either a component URL or group: true with children (hubs at >= 4 children).

var sectionOrder = [
    { id: "network",  title: "Network" },
    { id: "system",   title: "System" },
    { id: "alerts",   title: "Notifications" },
    { id: "security", title: "Security" },
    { id: "input",    title: "Input" },
    { id: "plugins",  title: "Plugins" }
];

var routes = [
    // Network
    {
        id: "wifi", title: "Wi-Fi", section: "network", parent: "", scope: "core",
        group: false, component: "pages/network/WifiPage.qml",
        glyph: "", wg: "wifi", c1: "#3D9BFF", c2: "#0A6CFF",
        keywords: "wireless network internet ssid join",
        description: "Join wireless networks and inspect the current connection.",
    },
    {
        id: "wifi-details", title: "Wi-Fi Details", section: "network", parent: "wifi", scope: "core",
        group: false, component: "pages/network/WifiDetailsPage.qml",
        hidden: true,
        glyph: "", wg: "wifi", c1: "#3D9BFF", c2: "#0A6CFF",
        keywords: "wifi ip address dns router gateway security auto connect forget",
        description: "Address, DNS, security and saved-network options.",
    },
    {
        id: "bluetooth", title: "Bluetooth", section: "network", parent: "", scope: "core",
        group: false, component: "pages/bluetooth/BluetoothPage.qml",
        glyph: "", wg: "bluetooth", c1: "#3D9BFF", c2: "#0A6CFF",
        keywords: "devices pair headphones mouse keyboard",
        description: "Pair headphones, mice, keyboards and other devices.",
    },
    {
        id: "bt-device", title: "Bluetooth Device", section: "network", parent: "bluetooth", scope: "core",
        group: false, component: "pages/bluetooth/BluetoothDevicePage.qml",
        hidden: true,
        glyph: "", wg: "bluetooth", c1: "#3D9BFF", c2: "#0A6CFF",
        keywords: "bluetooth device address battery pair forget connect",
        description: "Connection state, address and pairing options.",
    },
    {
        id: "network", title: "Network", section: "network", parent: "", scope: "core",
        group: false, component: "pages/network/WiredVpnPage.qml",
        glyph: "", wg: "globe", c1: "#3D9BFF", c2: "#0A6CFF",
        keywords: "ethernet wired ip address firewall services thunderbolt connection",
        description: "Wired connections, the firewall and other network services.",
    },
    {
        id: "firewall", title: "Firewall", section: "network", parent: "network", scope: "core",
        group: false, component: "pages/network/FirewallPage.qml",
        hidden: true,
        glyph: "", wg: "globe", c1: "#3D9BFF", c2: "#0A6CFF",
        keywords: "firewall ufw firewalld incoming connections block",
        description: "Incoming connections and the system firewall.",
    },
    {
        id: "vpn", title: "VPN", section: "network", parent: "", scope: "core",
        group: false, component: "pages/network/VpnPage.qml",
        glyph: "", wg: "vpn", c1: "#3D9BFF", c2: "#0A6CFF",
        keywords: "vpn wireguard openvpn tailscale tunnel profile",
        description: "VPN configurations and their connection state.",
    },
    {
        id: "battery", title: "Battery", section: "network", parent: "", scope: "core",
        group: false, component: "pages/system/BatteryPage.qml",
        glyph: "", wg: "battery", c1: "#4CD964", c2: "#28A745",
        keywords: "power energy charge level health low power mode profile performance game mode gaming fullscreen",
        description: "Charge level, battery health and power modes.",
    },

    // System
    {
        id: "general", title: "General", section: "system", parent: "", scope: "core",
        group: true, component: "",
        glyph: "", wg: "gear", c1: "#8E8E93", c2: "#636366",
        keywords: "general about software update storage date time language region login items sharing reset",
        description: "Manage your overall setup and preferences, such as software updates, device language, sharing and more.",
    },
    {
        id: "about", title: "About", section: "system", parent: "general", scope: "core",
        group: false, component: "pages/about/AboutPage.qml",
        cluster: 0,
        glyph: "", wg: "laptop", c1: "#8E8E93", c2: "#636366",
        keywords: "version hardware memory processor graphics disk lerp credits",
        description: "Name, hardware and software versions.",
    },
    {
        id: "software-update", title: "Software Update", section: "system", parent: "general", scope: "core",
        group: false, component: "pages/system/SoftwareUpdatePage.qml",
        cluster: 0,
        glyph: "", wg: "update", c1: "#8E8E93", c2: "#636366",
        keywords: "update upgrade packages pacman flatpak lerp checkout automatic",
        description: "Keep the system and Lerp up to date.",
    },
    {
        id: "storage", title: "Storage", section: "system", parent: "general", scope: "core",
        group: false, component: "pages/system/StoragePage.qml",
        cluster: 0,
        glyph: "", wg: "storage", c1: "#8E8E93", c2: "#636366",
        keywords: "disk space storage free used drive partitions",
        description: "Disk usage and free space.",
    },
    {
        id: "datetime", title: "Date & Time", section: "system", parent: "general", scope: "core",
        group: false, component: "pages/system/DateTimePage.qml",
        cluster: 1,
        glyph: "", wg: "calendar", c1: "#3D9BFF", c2: "#0A6CFF",
        keywords: "date time zone clock ntp automatic 24 hour",
        description: "Time zone, network time and clock format.",
    },
    {
        id: "language", title: "Language & Region", section: "system", parent: "general", scope: "core",
        group: false, component: "pages/system/GeneralPage.qml",
        cluster: 1,
        glyph: "", wg: "globe", c1: "#3D9BFF", c2: "#0A6CFF",
        keywords: "language region locale format translation",
        description: "Interface language and region formats.",
    },
    {
        id: "login-items", title: "Login Items & Extensions", section: "system", parent: "general", scope: "core",
        group: false, component: "pages/system/LoginItemsPage.qml",
        cluster: 1,
        glyph: "", wg: "list", c1: "#8E8E93", c2: "#636366",
        keywords: "login items autostart startup background apps extensions",
        description: "Apps that open when you log in.",
    },
    {
        id: "sharing", title: "Sharing", section: "system", parent: "general", scope: "core",
        group: false, component: "pages/system/SharingPage.qml",
        cluster: 1,
        glyph: "", wg: "share", c1: "#8E8E93", c2: "#636366",
        keywords: "sharing hostname computer name remote login ssh file sharing",
        description: "Computer name and the services this computer shares.",
    },
    {
        id: "reset", title: "Transfer or Reset", section: "system", parent: "general", scope: "core",
        group: false, component: "pages/system/ResetPage.qml",
        cluster: 2,
        glyph: "", wg: "reset", c1: "#8E8E93", c2: "#636366",
        keywords: "reset defaults erase restore settings",
        description: "Restore Lerp's settings to their defaults.",
    },
    {
        id: "diagnostics", title: "Configuration Health", section: "system", parent: "about", scope: "core",
        group: false, component: "pages/system/DiagnosticsPage.qml",
        hidden: true,
        glyph: "about", wg: "about", c1: "#8E8E93", c2: "#636366",
        keywords: "diagnostics config validation quarantine errors health",
        description: "Validation and migration notes from the settings store.",
    },
    {
        id: "accessibility", title: "Accessibility", section: "system", parent: "", scope: "core",
        group: true, component: "",
        glyph: "", wg: "accessibility", c1: "#3D9BFF", c2: "#0A6CFF",
        keywords: "accessibility vision zoom contrast motion pointer hearing",
        description: "Personalise the computer in ways that work best for you with accessibility features for vision, hearing, motor and more.",
    },
    {
        id: "a11y-zoom", title: "Zoom", section: "system", parent: "accessibility", scope: "core",
        group: false, component: "pages/accessibility/ZoomPage.qml",
        cluster: "Vision",
        glyph: "", wg: "zoom", c1: "#3D9BFF", c2: "#0A6CFF",
        keywords: "zoom magnify magnifier screen enlarge",
        description: "Magnify the screen around the pointer.",
    },
    {
        id: "a11y-display", title: "Display", section: "system", parent: "accessibility", scope: "core",
        group: false, component: "pages/accessibility/DisplayPage.qml",
        cluster: "Vision",
        glyph: "", wg: "monitor", c1: "#3D9BFF", c2: "#0A6CFF",
        keywords: "invert colours contrast transparency cursor size text size",
        description: "Contrast, colours, transparency and pointer size.",
    },
    {
        id: "a11y-motion", title: "Motion", section: "system", parent: "accessibility", scope: "core",
        group: false, component: "pages/accessibility/MotionPage.qml",
        cluster: "Vision",
        glyph: "", wg: "motion", c1: "#3D9BFF", c2: "#0A6CFF",
        keywords: "reduce motion animation",
        description: "Reduce motion and animation.",
    },
    {
        id: "a11y-speech", title: "Read & Speak", section: "system", parent: "accessibility", scope: "core",
        group: false, component: "pages/accessibility/SpeechPage.qml",
        cluster: "Vision",
        glyph: "", wg: "speech", c1: "#3D9BFF", c2: "#0A6CFF",
        keywords: "screen reader orca speech speak voice",
        description: "Screen reader and spoken content.",
    },
    {
        id: "a11y-keyboard", title: "Keyboard", section: "system", parent: "accessibility", scope: "core",
        group: false, component: "pages/accessibility/KeyboardAccessPage.qml",
        cluster: "Physical and Motor",
        glyph: "", wg: "keyboard", c1: "#3D9BFF", c2: "#0A6CFF",
        keywords: "sticky keys slow keys keyboard navigation focus",
        description: "Keyboard navigation and typing aids.",
    },
    {
        id: "a11y-pointer", title: "Pointer Control", section: "system", parent: "accessibility", scope: "core",
        group: false, component: "pages/accessibility/PointerPage.qml",
        cluster: "Physical and Motor",
        glyph: "", wg: "pointer", c1: "#3D9BFF", c2: "#0A6CFF",
        keywords: "pointer cursor double click speed mouse keys",
        description: "Pointer and double-click behaviour.",
    },
    {
        id: "a11y-audio", title: "Audio", section: "system", parent: "accessibility", scope: "core",
        group: false, component: "pages/accessibility/AudioPage.qml",
        cluster: "Hearing",
        glyph: "", wg: "ear", c1: "#3D9BFF", c2: "#0A6CFF",
        keywords: "mono audio flash screen alert hearing balance",
        description: "Mono audio and visual alerts.",
    },
    {
        id: "a11y-shortcut", title: "Shortcut", section: "system", parent: "accessibility", scope: "core",
        group: false, component: "pages/accessibility/ShortcutPage.qml",
        cluster: "General",
        glyph: "", wg: "accessibility", c1: "#3D9BFF", c2: "#0A6CFF",
        keywords: "accessibility shortcut quick toggle",
        description: "Quickly turn accessibility features on or off.",
    },
    {
        id: "appearance", title: "Appearance", section: "system", parent: "", scope: "shell",
        group: false, component: "pages/system/AppearancePage.qml",
        glyph: "appearance", wg: "", c1: "#3A3A3C", c2: "#1C1C1E",
        keywords: "theme dark light auto mode accent color glass liquid icon widget style blur font",
        description: "Theme, accent colour, glass material and fonts.",
    },
    {
        id: "dock", title: "Desktop & Dock", section: "system", parent: "", scope: "shell",
        group: false, component: "pages/desktop/DockPage.qml",
        glyph: "dock", wg: "", c1: "#3A3A3C", c2: "#1C1C1E",
        keywords: "dock size icon magnification position minimise animation hide auto labels indicators desktop widgets windows tiling hot corners",
        description: "The Dock, desktop items, widgets and window behaviour.",
    },
    {
        id: "dock-appearance", title: "Dock Appearance", section: "system", parent: "dock", scope: "shell",
        group: false, component: "pages/desktop/DockAppearancePage.qml",
        hidden: true,
        glyph: "dock", wg: "", c1: "#3A3A3C", c2: "#1C1C1E",
        keywords: "dock preview size magnification position background appearance tint spacing radius",
        description: "Dock preview, size and visual appearance.",
    },
    {
        id: "dock-behavior", title: "Dock Behaviour", section: "system", parent: "dock", scope: "shell",
        group: false, component: "pages/desktop/DockBehaviorPage.qml",
        hidden: true,
        glyph: "behavior", wg: "", c1: "#8E8E93", c2: "#636366",
        keywords: "dock hide show delay monitor labels thumbnails indicators bounce trash",
        description: "Auto-hide, monitor, labels and indicator behaviour.",
    },
    {
        id: "apps", title: "Dock Apps", section: "system", parent: "dock", scope: "shell",
        group: false, component: "pages/apps/ApplicationsPage.qml",
        hidden: true,
        glyph: "apps", wg: "", c1: "#FF9F0A", c2: "#FF7A00",
        keywords: "pinned apps keep remove reset dock",
        description: "Applications kept in the Dock.",
    },
    {
        id: "displays", title: "Displays", section: "system", parent: "", scope: "core",
        group: false, component: "pages/display/DisplaysPage.qml",
        glyph: "", wg: "sun", c1: "#3D9BFF", c2: "#0A6CFF",
        keywords: "brightness night shift monitor resolution refresh scale",
        description: "Resolution, refresh rate, scaling and Night Shift.",
    },
    {
        id: "display-monitor", title: "Display", section: "system", parent: "displays", scope: "core",
        group: false, component: "pages/display/MonitorPage.qml",
        hidden: true,
        glyph: "", wg: "sun", c1: "#3D9BFF", c2: "#0A6CFF",
        keywords: "monitor display resolution refresh scale rotation position primary",
        description: "Resolution, refresh rate and output details.",
    },
    {
        id: "menubar", title: "Menu Bar", section: "system", parent: "", scope: "shell",
        group: false, component: "pages/desktop/MenuBarPage.qml",
        glyph: "behavior", wg: "", c1: "#8E8E93", c2: "#636366",
        keywords: "menu bar panel height clock date seconds 24 hour battery tray controls hide background",
        description: "Menu bar appearance, clock and controls.",
    },
    {
        id: "controlcenter", title: "Control Centre", section: "system", parent: "menubar", scope: "shell",
        group: false, component: "pages/desktop/ControlCenterPage.qml",
        hidden: true,
        glyph: "", wg: "cc", c1: "#8E8E93", c2: "#636366",
        keywords: "control centre modules tiles controls",
        description: "Control Centre modules and tiles.",
    },
    {
        id: "spotlight", title: "Spotlight", section: "system", parent: "", scope: "shell",
        group: false, component: "pages/system/SpotlightPage.qml",
        glyph: "", wg: "search", c1: "#8E8E93", c2: "#636366",
        keywords: "spotlight search launcher results apps files calculator web history",
        description: "What Spotlight searches and shows.",
    },
    {
        id: "wallpaper", title: "Wallpaper", section: "system", parent: "", scope: "core",
        group: false, component: "pages/system/WallpaperPage.qml",
        glyph: "", wg: "flower", c1: "#5AC8FA", c2: "#007AFF",
        keywords: "wallpaper background picture image video animated live dynamic",
        description: "Desktop pictures and animated wallpapers.",
    },

    // Notifications, sound and focus
    {
        id: "notifications", title: "Notifications", section: "alerts", parent: "", scope: "core",
        group: false, component: "pages/notifications/NotificationsPage.qml",
        glyph: "", wg: "bell", c1: "#FF5E57", c2: "#E8342A",
        keywords: "alerts banners popups previews screenshot",
        description: "Notification banners, previews and alerts.",
    },
    {
        id: "sound", title: "Sound", section: "alerts", parent: "", scope: "core",
        group: false, component: "pages/sound/SoundPage.qml",
        glyph: "", wg: "speaker", c1: "#FF5E7E", c2: "#E8344F",
        keywords: "volume output input microphone speakers headphones alert sound effects balance",
        description: "Output, input, alert sounds and per-app volume.",
    },
    {
        id: "focus", title: "Focus", section: "alerts", parent: "", scope: "core",
        group: false, component: "pages/notifications/FocusPage.qml",
        glyph: "", wg: "moon", c1: "#7D7AFF", c2: "#5856D6",
        keywords: "do not disturb focus keep awake sleep",
        description: "Do Not Disturb and keep-awake behaviour.",
    },

    // Security
    {
        id: "lockscreen", title: "Lock Screen", section: "security", parent: "", scope: "core",
        group: false, component: "pages/security/LockScreenPage.qml",
        glyph: "", wg: "lockscreen", c1: "#3A3A3C", c2: "#1C1C1E",
        keywords: "lock screen display off inactive password idle suspend clock media",
        description: "When the screen locks or turns off, and what the lock screen shows.",
    },
    {
        id: "privacy", title: "Privacy & Security", section: "security", parent: "", scope: "core",
        group: false, component: "pages/security/PrivacyPage.qml",
        glyph: "", wg: "hand", c1: "#3D9BFF", c2: "#0A6CFF",
        keywords: "privacy security location camera microphone screen recording permissions",
        description: "App permissions and security settings.",
    },
    {
        id: "password", title: "Fingerprint & Password", section: "security", parent: "", scope: "core",
        group: false, component: "pages/security/PasswordPage.qml",
        glyph: "", wg: "fingerprint", c1: "#FF5E7E", c2: "#E8344F",
        keywords: "password fingerprint fprintd change login",
        description: "Login password and fingerprints.",
    },
    {
        id: "users", title: "Users & Groups", section: "security", parent: "", scope: "core",
        group: false, component: "pages/security/UsersPage.qml",
        glyph: "", wg: "users", c1: "#3D9BFF", c2: "#0A6CFF",
        keywords: "account user name picture avatar groups admin",
        description: "Accounts on this computer.",
    },

    // Input
    {
        id: "keyboard", title: "Keyboard", section: "input", parent: "", scope: "core",
        group: false, component: "pages/input/KeyboardPage.qml",
        glyph: "", wg: "keyboard", c1: "#8E8E93", c2: "#636366",
        keywords: "repeat rate delay layout input sources shortcuts typing brightness",
        description: "Key repeat, input sources and shortcuts.",
    },
    {
        id: "mouse", title: "Mouse", section: "input", parent: "", scope: "core",
        group: false, component: "pages/input/MousePage.qml",
        glyph: "", wg: "mouse", c1: "#8E8E93", c2: "#636366",
        keywords: "tracking speed scroll natural secondary click",
        description: "Pointer speed and scrolling.",
    },
    {
        id: "trackpad", title: "Trackpad", section: "input", parent: "", scope: "core",
        group: false, component: "pages/input/TrackpadPage.qml",
        glyph: "", wg: "trackpad", c1: "#8E8E93", c2: "#636366",
        keywords: "tap click natural scroll touchpad gestures tracking speed",
        description: "Tap to click, scrolling and gestures.",
    },
    {
        id: "printers", title: "Printers & Scanners", section: "input", parent: "", scope: "core",
        group: false, component: "pages/printers/PrintersPage.qml",
        glyph: "", wg: "printer", c1: "#8E8E93", c2: "#636366",
        keywords: "printing cups queue printer paper scanner",
        description: "Printers, queues and paper size.",
    },

    // Plugins
    {
        id: "plugins", title: "Plugins", section: "plugins", parent: "", scope: "core",
        group: false, component: "pages/apps/PluginsPage.qml",
        glyph: "apps", wg: "", c1: "#8E8E93", c2: "#636366",
        keywords: "plugins extensions widgets marketplace",
        description: "Enable plugins, inspect capabilities and choose a theme.",
    }
];

function matchesSection(route, section) {
    return !section || route.section === section;
}

// Default startup route (matches LERP_SETTINGS_PANE default in shell.qml).
function home() {
    return find("general");
}

// Flat sidebar items: real pages and hubs (>= 4 children), excluding hidden detail routes.
function navigation(section) {
    var hubs = {};
    for (var h = 0; h < routes.length; h++) {
        if (isHub(routes[h].id)) hubs[routes[h].id] = true;
    }
    return routes.filter(r => {
        if (r.hidden === true || !matchesSection(r, section)) return false;
        if (r.group === true) return !!hubs[r.id];
        return !(r.parent !== "" && hubs[r.parent]);
    });
}

// Resolve a group or alias to its navigable destination.
function landing(id) {
    var r = find(id);
    if (!r) return "";
    if (!r.group || isHub(r.id)) return r.id;
    var kids = children(r.id);
    var leaf = kids.find(k => k.group !== true && k.hidden !== true);
    if (leaf) return leaf.id;
    for (var i = 0; i < kids.length; i++) {
        if (kids[i].group === true) {
            var nested = landing(kids[i].id);
            if (nested !== "") return nested;
        }
    }
    return "";
}

function sections() {
    return sectionOrder.slice();
}

function children(id) {
    return routes.filter(r => r.parent === id);
}

// Groups with at least 4 visible children become hub pages; smaller groups flatten into the sidebar.
function isHub(id) {
    var r = find(id);
    if (!r || r.group !== true) return false;
    return children(id).filter(k => k.group !== true && k.hidden !== true).length >= 4;
}

function find(id) {
    return routes.find(r => r.id === id) || null;
}

function sourceFor(route) {
    if (!route) return "";
    if (route.component !== "") return route.component;
    if (route.group && children(route.id).length > 0) return "GroupPage.qml";
    return "";
}

// Page-level search; empty query returns [].
function search(query) {
    var q = String(query == null ? "" : query).trim().toLowerCase();
    if (q === "") return [];
    return routes.filter(r => {
        if (r.hidden === true || (r.group === true && !isHub(r.id))) return false;
        var parent = r.parent !== "" ? find(r.parent) : null;
        var hay = (r.title + " " + r.keywords + " " + (r.description || "") +
                   " " + (parent ? parent.title : "")).toLowerCase();
        return hay.indexOf(q) >= 0;
    });
}
