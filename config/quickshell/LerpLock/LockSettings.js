.pragma library

function lines(text) {
    return (text === undefined || text === null ? "" : String(text)).split("\n");
}

function field(list, i) {
    return (list[i] || "").trim();
}

function jsonObject(s) {
    var v;
    try {
        v = JSON.parse(s);
    } catch (e) {
        return {};
    }
    return v !== null && typeof v === "object" && !Array.isArray(v) ? v : {};
}

// parseInt reads a decimal prefix: "50%" is 50, "45.9" is 45.
function wifiLevel(s) {
    var n = parseInt(s, 10);
    if (!(n >= 0)) return -1;
    if (n === 0) return 0;
    if (n <= 33) return 1;
    if (n <= 66) return 2;
    return 3;
}

function parseWallpaper(text) {
    var l = lines(text);
    return { wallpaper: l[0] || "", video: l[1] || "" };
}

function parseSettings(text) {
    var l = lines(text);
    var lang = field(l, 8);
    var manualRaw = parseFloat(field(l, 13));
    return {
        userName: field(l, 0),
        avatar: l[1] || "",
        wifiLevel: wifiLevel(field(l, 2)),
        ethernet: field(l, 3) === "eth",
        mediaSlot: field(l, 4) === "bottom" ? "bottom" : "top",
        sounds: field(l, 5) === "snd",
        artBg: field(l, 6) !== "false",
        use24h: field(l, 7) !== "false",
        uiLanguage: lang === "auto" || lang === "null" ? "" : lang,
        clockCfg: jsonObject(field(l, 9)),
        variant: field(l, 10) || "mac",
        tokens: jsonObject(field(l, 11)),
        uiScaleAuto: field(l, 12) !== "false",
        uiScaleManual: (isFinite(manualRaw) && manualRaw > 0) ? manualRaw : 1.0,
        lockShowMedia: field(l, 14) !== "false",
        lockAllowControls: field(l, 15) === "true"
    };
}
