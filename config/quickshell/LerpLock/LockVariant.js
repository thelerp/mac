.pragma library

var fallbackId = "mac";

function resolve(requested) {
    var raw = requested == null ? "" : String(requested).trim();
    var id = raw === "lerp" || raw === "mac" ? raw : fallbackId;
    return {
        requestedId: id,
        packId: fallbackId,
        pending: id === "lerp",
        name: id === "lerp" ? "Lerp" : "Mac"
    };
}

function token(tokens, key, fallback) {
    if (!tokens || typeof tokens !== "object" || key == null) return fallback;
    if (!Object.prototype.hasOwnProperty.call(tokens, key)) return fallback;
    var value = tokens[key];
    return value == null ? fallback : value;
}
