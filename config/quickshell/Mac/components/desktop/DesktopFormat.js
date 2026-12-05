.pragma library

// [backTop, backBottom, frontTop, frontBottom, badgeTint]
var FOLDER_PALETTE = {
    blue:   ["#63C2F7", "#3CA4EA", "#58BCF4", "#3296E0", "#165C92"],
    red:    ["#FF7A73", "#EE4B42", "#FF6860", "#DE3830", "#7E1712"],
    orange: ["#FFBA5A", "#F78A1E", "#FFAC3E", "#E6740D", "#7D3B04"],
    yellow: ["#FFE266", "#F2BE18", "#FFD942", "#E2AB08", "#7A5902"],
    green:  ["#6EE482", "#34C254", "#59DC72", "#24AD43", "#115C22"],
    purple: ["#CF85F7", "#A350E0", "#C572F4", "#8F3DD1", "#4C1978"],
    gray:   ["#B8BDC4", "#8B919A", "#AEB3BA", "#787E87", "#3D4148"],
    pink:   ["#FF85B0", "#EF4782", "#FF6D9E", "#DF316E", "#7E143B"],
    teal:   ["#72DFEE", "#2EB7CE", "#5AD5E7", "#1EA2BA", "#0F5564"],
    indigo: ["#9290F7", "#5C5AE0", "#807EF4", "#4A48CC", "#252473"],
    mint:   ["#8CF0CF", "#43CEA4", "#74E9C2", "#2FB88E", "#135F48"],
    cyan:   ["#8CE0FF", "#38B6F0", "#74D7FF", "#23A1DF", "#10557A"],
    brown:  ["#CCA882", "#9E7852", "#BF9A72", "#8A6542", "#4C341E"]
};

var FOLDER_SWATCHES = [
    { name: "red",    label: "Red",    color: "#FF453A" },
    { name: "orange", label: "Orange", color: "#FF9F0A" },
    { name: "yellow", label: "Yellow", color: "#FFD60A" },
    { name: "green",  label: "Green",  color: "#30D158" },
    { name: "blue",   label: "Blue",   color: "#0A84FF" },
    { name: "purple", label: "Purple", color: "#BF5AF2" },
    { name: "gray",   label: "Gray",   color: "#8E8E93" }
];

var EXTRA_FOLDER_SWATCHES = [
    { name: "pink",   label: "Pink",   color: "#FF375F" },
    { name: "teal",   label: "Teal",   color: "#40C8E0" },
    { name: "indigo", label: "Indigo", color: "#5E5CE6" },
    { name: "mint",   label: "Mint",   color: "#63E6BE" },
    { name: "cyan",   label: "Cyan",   color: "#64D2FF" },
    { name: "brown",  label: "Brown",  color: "#AC8E68" }
];

var SYMBOL_SECTIONS = [
    { title: "Essentials", items: ["star", "heart", "home", "user", "folder", "doc", "inbox", "calendar", "clock", "lock", "key", "gear"] },
    { title: "Creative & Tech", items: ["code", "terminal", "globe", "briefcase", "camera", "video", "music", "headphones", "gamepad", "book", "sparkle", "bolt"] },
    { title: "Animals & Nature", items: ["sun", "sunrise", "moon", "cloud", "flame", "leaf", "droplet", "snowflake", "compass", "paw", "rocket", "plane"] },
    { title: "More", items: ["trophy", "gift", "tag", "eye", "archive", "link"] }
];

var EMOJI_SECTIONS = [
    { title: "Smileys & Symbols", items: ["\uD83E\uDD13", "\uD83D\uDE0E", "\uD83D\uDE00", "\uD83E\uDD73", "\uD83E\uDD29", "\uD83D\uDD25", "\uD83D\uDCA1", "\u2728", "\u2764\uFE0F", "\u2B50", "\uD83C\uDFAF", "\u26A1"] },
    { title: "Work & Tech", items: ["\uD83D\uDCBB", "\uD83D\uDCF1", "\uD83D\uDCC1", "\uD83D\uDCDD", "\uD83D\uDCDA", "\uD83C\uDFA8", "\uD83C\uDFB5", "\uD83C\uDFAE", "\uD83D\uDCF7", "\uD83C\uDFAC", "\uD83D\uDD12", "\uD83D\uDD11"] },
    { title: "Animals & Nature", items: ["\uD83C\uDF0D", "\u2600\uFE0F", "\uD83C\uDF19", "\uD83C\uDF08", "\uD83C\uDF3F", "\uD83C\uDF38", "\uD83C\uDF0A", "\u2744\uFE0F", "\uD83D\uDE80", "\u2708\uFE0F", "\uD83C\uDFE0", "\uD83D\uDC3E"] },
    { title: "Objects", items: ["\uD83C\uDF81", "\uD83C\uDFC6", "\uD83D\uDC8E", "\u2615", "\uD83C\uDF55", "\uD83C\uDFA7", "\uD83D\uDEE0\uFE0F", "\uD83D\uDCE6", "\uD83D\uDCBC", "\uD83E\uDDEA", "\uD83E\uDDED", "\uD83D\uDCCC"] }
];

function cloneObj(src) {
    var out = {};
    for (var k in src) out[k] = src[k];
    return out;
}

function itemDisplayName(it) {
    return it ? (it.isApp ? it.name.replace(/\.desktop$/i, "") : it.name) : "";
}

function dirCountText(f, tr) {
    var n = Number(f.extra);
    return n + " " + (n === 1 ? tr("item") : tr("items"));
}

function dirPaths(sel) {
    return sel.filter(function (s) { return s.isDir; }).map(function (s) { return s.path; });
}

function folderSwatchByName(name) {
    if (!name || name === "none") return null;
    var all = FOLDER_SWATCHES.concat(EXTRA_FOLDER_SWATCHES);
    for (var i = 0; i < all.length; i++) if (all[i].name === name) return all[i];
    return null;
}

function folderPackColor(c) {
    if (!c || c === "none" || c === "blue") return "default";
    return c === "gray" ? "grey" : c;
}

function folderSvg(c) {
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128"><defs>'
        + '<linearGradient id="back" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="' + c[0] + '"/><stop offset="1" stop-color="' + c[1] + '"/></linearGradient>'
        + '<linearGradient id="front" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="' + c[2] + '"/><stop offset="1" stop-color="' + c[3] + '"/></linearGradient></defs>'
        + '<path d="M10 34c0-5.5 4.5-10 10-10h26c3.2 0 6.2 1.5 8.1 4l4.8 6H108c5.5 0 10 4.5 10 10v14H10z" fill="url(#back)"/>'
        + '<rect x="16" y="38" width="96" height="14" rx="5" fill="#ffffff" opacity="0.88"/>'
        + '<path d="M10 46c0-4.4 3.6-8 8-8h92c4.4 0 8 3.6 8 8v54c0 5.5-4.5 10-10 10H20c-5.5 0-10-4.5-10-10z" fill="url(#front)"/>'
        + '<path d="M18 38h92c4.4 0 8 3.6 8 8v3H10v-3c0-4.4 3.6-8 8-8z" fill="#ffffff" opacity="0.22"/>'
        + '<path d="M10 99v1c0 5.5 4.5 10 10 10h88c5.5 0 10-4.5 10-10v-1c0 5-4.5 9-10 9H20c-5.5 0-10-4-10-9z" fill="#000000" opacity="0.16"/></svg>';
}

function humanSize(n) {
    if (isNaN(n)) return "\u2014";
    var u = ["bytes", "KB", "MB", "GB", "TB"], i = 0, v = n;
    while (v >= 1000 && i < u.length - 1) { v /= 1000; i++; }
    return (i === 0 ? String(n) : (v >= 100 ? v.toFixed(0) : v.toFixed(1))) + " " + u[i];
}

function fmtDate(sec) {
    if (!sec || sec <= 0 || isNaN(sec)) return "\u2014";
    return Qt.formatDateTime(new Date(sec * 1000), "ddd d MMM yyyy, HH:mm");
}

function kindOf(it, f, tr) {
    if (it.isApp) return tr("Application");
    if (it.isDir) return it.isLink ? tr("Folder link") : tr("Folder");
    var m = f && f.extra ? f.extra : "";
    var e = it.name.indexOf(".") > 0 ? it.name.split(".").pop().toUpperCase() : "";
    if (it.kind === "Image") return tr("Image") + (e ? " (" + e + ")" : "");
    if (m.indexOf("text/") === 0) return tr("Text document") + (e ? " (" + e + ")" : "");
    if (m.indexOf("video/") === 0) return tr("Video") + (e ? " (" + e + ")" : "");
    if (m.indexOf("audio/") === 0) return tr("Audio") + (e ? " (" + e + ")" : "");
    if (m === "application/pdf") return "PDF " + tr("document");
    return e ? e + " " + tr("file") : tr("Document");
}
