// Offscreen behaviour smoke for services/GlassPolicy.qml.
//
// Run by backend-glass-policy.test.sh with a temporary import path:
//   Quickshell / Quickshell.Hyprland   recording dispatch + rawEvent
//   LerpSystem                         recording getoption request
//   LerpTestServices                   writable Settings, Paths
//   LerpGlassPolicy                    copied real GlassPolicy.qml singleton
//
// Assertions are on live values, derived numbers, the exact 11-key native
// table and the decoration:blur Lua expression. No compositor, socket, shell,
// Settings store or Wayland session is used.
import QtQuick
import Quickshell.Hyprland
import LerpSystem
import LerpTestServices 1.0

Item {
    id: host
    visible: false

    property var failures: []
    property int checks: 0

    function check(condition, message) {
        checks++;
        if (!condition) failures.push(message);
    }

    function show(value) {
        try { return JSON.stringify(value); }
        catch (e) { return String(value); }
    }

    function eq(actual, expected, message) {
        checks++;
        if (actual !== expected)
            failures.push(message + " | expected " + show(expected) + " | got " + show(actual));
    }

    function jeq(actual, expected, message) {
        eq(JSON.stringify(actual), JSON.stringify(expected), message);
    }

    function close(actual, expected, message) {
        checks++;
        if (Math.abs(actual - expected) > 0.000001)
            failures.push(message + " | expected " + expected + " | got " + actual);
    }

    // QML colors are stored with reduced channel precision; keep a separate
    // tolerance for pane/shape components while numeric contract checks stay
    // at 1e-6.
    function colour(actual, expected, message) {
        checks++;
        if (Math.abs(actual - expected) > 0.0001)
            failures.push(message + " | expected " + expected + " | got " + actual);
    }

    function glassWith(extra) {
        var g = {};
        for (var k in Settings.defaults) g[k] = Settings.defaults[k];
        if (extra) for (var e in extra) g[e] = extra[e];
        return g;
    }

    function barWith(extra) {
        var b = {};
        for (var k in Settings.defaultBar) b[k] = Settings.defaultBar[k];
        if (extra) for (var e in extra) b[e] = extra[e];
        return b;
    }

    function setSupported(value) {
        GlassPolicy.nativeLiquidSupported = value;
    }

    function resetLogs() {
        Hyprland.reset();
        HyprlandRequest.calls = [];
    }

    function materialLog() {
        var out = [];
        for (var i = 0; i < Hyprland.dispatches.length; i++)
            if (Hyprland.dispatches[i].indexOf("lerp_liquid") >= 0)
                out.push(Hyprland.dispatches[i]);
        return out;
    }

    function blurLog() {
        var out = [];
        for (var i = 0; i < Hyprland.dispatches.length; i++)
            if (Hyprland.dispatches[i].indexOf("decoration = { blur") >= 0)
                out.push(Hyprland.dispatches[i]);
        return out;
    }

    function lastOf(list) {
        return list.length > 0 ? list[list.length - 1] : "";
    }

    function unquote(text) {
        if (text.length >= 2 && text.charAt(0) === '"' && text.charAt(text.length - 1) === '"')
            return text.slice(1, text.length - 1);
        return text;
    }

    function number(text) {
        return parseFloat(text);
    }

    function parseMaterial(expression) {
        var marker = "lerp_liquid = {";
        var at = expression.indexOf(marker);
        if (at < 0) throw new Error("not a native material dispatch: " + expression);
        var body = expression.slice(at + marker.length);
        var end = body.indexOf("}");
        if (end < 0) throw new Error("unterminated native material dispatch: " + expression);
        body = body.slice(0, end).trim();
        var parts = body.split(", ");
        var out = {};
        for (var i = 0; i < parts.length; i++) {
            var split = parts[i].indexOf(" = ");
            if (split < 0) throw new Error("bad native material pair: " + parts[i]);
            out[parts[i].slice(0, split)] = parts[i].slice(split + 3);
        }
        return out;
    }

    function parseBlur(expression) {
        var m = /size = (-?[0-9.]+), passes = (-?[0-9.]+)/.exec(expression);
        if (!m) throw new Error("not a window blur dispatch: " + expression);
        return [number(m[1]), number(m[2])];
    }

    function assertMaterialKeys(values, label) {
        var expected = ["enabled", "strength", "rim", "thickness",
                        "blur", "tint", "tint_color", "shape_color",
                        "saturation", "grain", "dark"];
        var keys = [];
        for (var k in values) keys.push(k);
        eq(keys.length, expected.length, label + " must send exactly " + expected.length + " keys");
        for (var i = 0; i < expected.length; i++)
            check(Object.prototype.hasOwnProperty.call(values, expected[i]),
                  label + " is missing key " + expected[i]);
        for (var j = 0; j < keys.length; j++)
            check(expected.indexOf(keys[j]) >= 0, label + " sent unexpected key " + keys[j]);
    }

    function materialValues() {
        return parseMaterial(lastOf(materialLog()));
    }

    function initialSurface() {
        Settings.writes = [];
        HyprlandRequest.reset();
        Hyprland.reset();

        var gp = GlassPolicy;
        HyprlandRequest.flush();
        gp.flushCompositor();
        eq(gp.shaderReady, false, "shaderReady must start false");
        eq(String(gp.shaderUrl), "", "shaderUrl must start empty");
        eq(gp.gaming, false, "gaming must start false");
        eq(gp.nativeLiquidSupported, false, "native support must start false");

        check(HyprlandRequest.calls.length === 1,
              "completion must detect the native option exactly once");
        jeq(HyprlandRequest.calls[0],
            [Hyprland.requestSocketPath, "getoption decoration:lerp_liquid:enabled"],
            "the getoption probe changed");
        check(blurLog().length >= 1, "completion must push the window blur");
        jeq(parseBlur(lastOf(blurLog())), [2, 2],
            "the default unsupported window blur must be size 2 / passes 2");
        eq(materialLog().length, 0, "an unsupported completion must not push the material");

        eq(gp.mode, "liquid", "default mode");
        eq(gp.solid, false, "default solid");
        eq(gp.blurOn, true, "default blurOn");
        close(gp.opacity, 0.42, "default opacity");
        close(gp.liquid, 1.0, "default liquid");
        close(gp.rim, 0.45, "default rim");
        close(gp.grain, 0.015, "default grain");
        close(gp.blur, 5, "default blur");
        close(gp.glassBlurPx, 7, "default glassBlurPx");
        close(gp.glassBlurAmount, 0.109375, "default glassBlurAmount");
        eq(gp.enabled, false, "enabled must require a ready shader");
        eq(gp.liveWindows, true, "liveWindows must default on");
        eq(gp.nativeLiquid, false, "nativeLiquid must need support");
        eq(gp.nativeMaterial, false, "nativeMaterial must need support");
        close(gp.paneFloor, 0.24, "paneFloor");
        close(gp.windowBlur, 40, "windowBlur default");
        close(gp.hyprBlurAmount, 5, "unsupported hyprBlurAmount must follow blur");
        eq(gp.hyprBlurPasses, 2, "default hyprBlurPasses");
        eq(gp.hyprBlurSize, 2, "default hyprBlurSize");
        close(gp.nativeThickness, 38.4, "default nativeThickness");
        close(gp.nativeSaturation, 1.0, "unsupported liquid uses frost nativeSaturation");
        close(gp.nativeTint, 0.42, "nativeTint");
        eq(gp.tintColor, "auto", "default tintColor");
        eq(gp.nativeTintColor, "rgba(f7f7f9ff)", "default light auto tint");
        close(gp.nativeBlurPx, 7, "nativeBlurPx matches glassBlurPx");
        close(gp.nativeGrain, 0.003, "nativeGrain");
        eq(gp.nativeDark, false, "default nativeDark");
        eq(gp.defaults, Settings.defaults, "defaults must come from Settings.defaultGlass()");
        eq(gp.cfg, Settings.glass, "cfg must expose the live glass section");
        eq(Settings.writes.length, 0, "GlassPolicy wrote Settings");
    }

    function modeTable() {
        var gp = GlassPolicy;
        Settings.apply(null, barWith({}));
        eq(gp.mode, "none", "a missing glass section must be none");
        eq(gp.solid, true, "a missing glass section must be solid");
        eq(gp.cfg, Settings.defaults, "cfg must fall back to defaults");
        close(gp.opacity, 0.42, "missing-section opacity fallback");

        Settings.apply({}, barWith({}));
        eq(gp.mode, "liquid", "an empty glass section is liquid, not missing");

        Settings.apply({ enabled: false }, barWith({}));
        eq(gp.mode, "none", "enabled false must be none");
        Settings.apply({ enabled: true, blurEnabled: false }, barWith({}));
        eq(gp.mode, "none", "blurEnabled false must be none");
        Settings.apply({ enabled: true, reduceTransparency: true }, barWith({}));
        eq(gp.mode, "frost", "reduceTransparency must be frost");
        Settings.apply({ enabled: true, style: "liquid" }, barWith({ profile: "lite" }));
        eq(gp.mode, "frost", "the lite bar profile must be frost");
        Settings.apply({ enabled: true, style: "frost" }, barWith({}));
        eq(gp.mode, "frost", "glass.style frost must be frost");
        Settings.apply({ enabled: true, style: "liquid" }, barWith({}));
        eq(gp.mode, "liquid", "glass.style liquid must be liquid");
        Settings.apply({ enabled: true }, barWith({}));
        eq(gp.mode, "liquid", "a missing style must be liquid");
        Settings.apply({ enabled: true, style: "weird" }, barWith({}));
        eq(gp.mode, "liquid", "an unknown style must be liquid");
        Settings.apply({ enabled: true, style: "liquid" }, barWith({ profile: undefined }));
        eq(gp.mode, "liquid", "a missing profile must behave as full");

        eq(gp.solid, false, "solid must be exactly none");
        eq(gp.blurOn, true, "blurOn must be true for liquid");
    }

    function generation() {
        var gp = GlassPolicy;
        Settings.apply({ enabled: true, style: "liquid" }, barWith({}));
        eq(gp.mode, "liquid", "generation setup");
        Settings.setGlass("style", "frost");
        eq(gp.mode, "frost", "a glass write did not re-evaluate mode");
        Settings.setBar("profile", "lite");
        eq(gp.mode, "frost", "a bar profile write did not re-evaluate mode");
        Settings.setBar("profile", "full");
        Settings.setGlass("style", "liquid");
        eq(gp.mode, "liquid", "returning to liquid did not re-evaluate mode");
        Settings.setGlass("blurEnabled", false);
        eq(gp.mode, "none", "blurEnabled false after a generation bump must be none");
        Settings.setGlass("blurEnabled", true);
        eq(gp.mode, "liquid", "blurEnabled true after a generation bump must be liquid");
    }

    function fallbacks() {
        var gp = GlassPolicy;
        Settings.apply({ enabled: true }, barWith({}));
        close(gp.opacity, 0.42, "opacity default");
        close(gp.rim, 0.45, "rim default");
        close(gp.grain, 0.015, "grain default");
        close(gp.liquid, 1.0, "liquid default");
        close(gp.blur, 5, "blur default");
        close(gp.windowBlur, 40, "windowBlur default");

        var savedDefaults = Settings.defaults;
        var sparseDefaults = {};
        for (var d in savedDefaults)
            if (d !== "windowBlur") sparseDefaults[d] = savedDefaults[d];
        Settings.defaults = sparseDefaults;
        Settings.apply({ enabled: true }, barWith({}));
        close(gp.windowBlur, 40, "windowBlur must have a last-resort 40");
        Settings.defaults = savedDefaults;
        Settings.apply({ enabled: true }, barWith({}));
        close(gp.windowBlur, 40, "windowBlur default after restoring defaults");

        Settings.apply({ enabled: true, opacity: 0, rim: 0, grain: 0,
                         liquid: 0, blur: 0, windowBlur: 0 }, barWith({}));
        close(gp.opacity, 0, "explicit opacity 0 lost");
        close(gp.rim, 0, "explicit rim 0 lost");
        close(gp.grain, 0, "explicit grain 0 lost");
        close(gp.liquid, 0, "explicit liquid 0 lost");
        close(gp.blur, 0, "explicit blur 0 lost");
        close(gp.windowBlur, 0, "explicit windowBlur 0 lost");
        close(gp.glassBlurPx, 0, "blur 0 must yield glassBlurPx 0");
        close(gp.glassBlurAmount, 0, "blur 0 must yield amount 0");
        close(gp.nativeThickness, 0, "liquid 0 must yield thickness 0");
        close(gp.nativeBlurPx, 0, "blur 0 must yield nativeBlurPx 0");

        Settings.apply({ enabled: true, opacity: null, rim: null, grain: null,
                         liquid: null, blur: null, windowBlur: null }, barWith({}));
        eq(gp.cfg.opacity, null, "explicit null must stay null in cfg");
        close(gp.opacity, 0, "explicit null opacity must not use the default");
        close(gp.rim, 0, "explicit null rim must not use the default");
        close(gp.grain, 0, "explicit null grain must not use the default");
        close(gp.liquid, 0, "explicit null liquid must not use the default");
        close(gp.blur, 0, "explicit null blur must not use the default");
        close(gp.windowBlur, 0, "explicit null windowBlur must not use the default");

        Settings.apply({ enabled: true, blurEnabled: null, liveWindows: null }, barWith({}));
        eq(gp.mode, "liquid", "null blurEnabled must not disable glass");
        eq(gp.blurOn, true, "null blurEnabled must keep blur on");
        eq(gp.liveWindows, true, "null liveWindows must keep capture on");
        Settings.apply({ enabled: true, blurEnabled: 0, liveWindows: 0 }, barWith({}));
        eq(gp.blurOn, true, "zero blurEnabled must keep blur on");
        eq(gp.liveWindows, true, "zero liveWindows must keep capture on");
        Settings.apply({ enabled: true, blurEnabled: false }, barWith({}));
        eq(gp.mode, "none", "literal false blurEnabled must be none");
        eq(gp.blurOn, false, "literal false blurEnabled must disable blur");
        eq(gp.liveWindows, false, "literal false blurEnabled must disable capture");
        Settings.apply({ enabled: true, liveWindows: false }, barWith({}));
        eq(gp.liveWindows, false, "literal false liveWindows must disable capture");

        Settings.apply({ enabled: true, tintColor: null }, barWith({}));
        eq(gp.tintColor, "auto", "null tintColor must be auto");
        Settings.apply({ enabled: true, tintColor: 5 }, barWith({}));
        eq(gp.tintColor, "auto", "numeric tintColor must be auto");
        Settings.apply({ enabled: true, tintColor: "#AABBCC" }, barWith({}));
        eq(gp.tintColor, "#AABBCC", "a string tintColor must pass through");
    }

    function gates() {
        var gp = GlassPolicy;
        Settings.apply({ enabled: false }, barWith({}));
        eq(gp.solid, true, "none is solid");
        eq(gp.blurOn, false, "none has blur off");
        eq(gp.liquid, 0, "none has liquid 0");
        eq(gp.liveWindows, false, "none has no live windows");
        eq(gp.nativeLiquid, false, "none has no native liquid");
        eq(gp.nativeMaterial, false, "none has no native material");
        eq(gp.enabled, false, "none is disabled");

        Settings.apply({ enabled: true, style: "frost" }, barWith({}));
        eq(gp.solid, false, "frost is not solid");
        eq(gp.blurOn, true, "frost blurs");
        eq(gp.liquid, 0, "frost exposes liquid 0");
        eq(gp.liveWindows, false, "frost has no live windows");
        eq(gp.nativeLiquid, false, "frost has no native liquid");
        eq(gp.nativeMaterial, false, "unsupported frost has no native material");

        Settings.apply({ enabled: true, style: "liquid" }, barWith({}));
        eq(gp.liveWindows, true, "liquid enables live windows");
        eq(gp.nativeLiquid, false, "unsupported liquid has no native liquid");

        setSupported(true);
        Settings.apply({ enabled: true, style: "liquid" }, barWith({}));
        eq(gp.nativeLiquid, true, "supported liquid must be native");
        eq(gp.nativeMaterial, true, "supported liquid must use the material");
        eq(gp.enabled, false, "native liquid still needs a ready shader");
        gp.shaderReady = true;
        eq(gp.enabled, true, "a ready shader must enable supported liquid");
        eq(gp.liveWindows, true, "supported liquid keeps live windows");
        gp.gaming = true;
        eq(gp.nativeLiquid, false, "gaming must disable native liquid");
        eq(gp.nativeMaterial, true, "gaming keeps the material when blur is on");
        eq(gp.enabled, false, "gaming must disable shell glass");
        eq(gp.liveWindows, true, "liveWindows is not gaming-gated by the policy");
        gp.gaming = false;

        Settings.apply({ enabled: true, style: "frost" }, barWith({}));
        eq(gp.nativeLiquid, false, "frost is not native liquid");
        eq(gp.nativeMaterial, true, "supported frost uses the material");
        gp.gaming = true;
        eq(gp.nativeMaterial, true, "gaming frost keeps the material");
        eq(gp.enabled, false, "gaming frost is disabled");
        gp.gaming = false;

        Settings.apply({ enabled: false }, barWith({}));
        eq(gp.nativeMaterial, false, "none disables the material even when supported");
        gp.shaderReady = true;
        eq(gp.enabled, false, "none is disabled even with a ready shader");
        Settings.apply({ enabled: true, style: "frost" }, barWith({}));
        eq(gp.enabled, true, "frost is enabled with a ready shader");
        gp.shaderReady = false;
        setSupported(false);
        Settings.apply({ enabled: true, style: "liquid" }, barWith({}));
        eq(gp.nativeLiquid, false, "unsupported liquid has no native liquid");
        eq(gp.nativeMaterial, false, "unsupported has no native material");
        gp.shaderReady = true;
        eq(gp.enabled, true, "enabled must not require native support");
        gp.shaderReady = false;
    }

    function themeBlur() {
        var gp = GlassPolicy;
        setSupported(false);
        var cases = [
            [0, 0, 0],
            [5, 7, 0.109375],
            [19.9, 27.86, 0.4353125],
            [20, 28, 0.4375],
            [40, 56, 0.875],
            [80, 100, 1]
        ];
        for (var i = 0; i < cases.length; i++) {
            Settings.apply({ enabled: true, style: "liquid", blur: cases[i][0] }, barWith({}));
            close(gp.glassBlurPx, cases[i][1], "glassBlurPx at blur " + cases[i][0]);
            close(gp.glassBlurAmount, cases[i][2], "glassBlurAmount at blur " + cases[i][0]);
        }
        Settings.apply({ enabled: false, blur: 80 }, barWith({}));
        close(gp.glassBlurPx, 100, "glassBlurPx must not be gated by blurOn");
        close(gp.glassBlurAmount, 0, "glassBlurAmount must be 0 when blur is off");
        Settings.apply({ enabled: true, style: "liquid", blur: 100 }, barWith({}));
        close(gp.glassBlurAmount, 1, "glassBlurAmount must clamp at 1");
    }

    function paneColour() {
        var gp = GlassPolicy;
        setSupported(false);
        Settings.apply({ enabled: true, style: "frost" }, barWith({}));
        close(gp.paneFloor, 0.24, "paneFloor");
        check(gp.paneFloor > 0.21, "paneFloor must exceed the highest ignore_alpha");
        var c = gp.paneColor(true, 0);
        colour(c.r, 0.10, "dark pane red");
        colour(c.g, 0.10, "dark pane green");
        colour(c.b, 0.11, "dark pane blue");
        colour(c.a, 0.24, "dark pane alpha floor at tint 0");
        c = gp.paneColor(true, 0.24);
        colour(c.a, 0.24, "dark pane alpha at tint 0.24");
        c = gp.paneColor(true, 0.42);
        colour(c.a, 0.42, "dark pane alpha at tint 0.42");
        c = gp.paneColor(true, 1);
        colour(c.a, 1, "dark pane alpha at tint 1");
        c = gp.paneColor(false, 0);
        colour(c.r, 1, "light pane red");
        colour(c.g, 1, "light pane green");
        colour(c.b, 1, "light pane blue");
        colour(c.a, 0.24, "light pane alpha floor at tint 0");
        c = gp.paneColor(false, 0.24);
        colour(c.a, 0.24, "light pane alpha at tint 0.24");
        c = gp.paneColor(false, 0.42);
        colour(c.a, 0.24, "light pane tint 0.42 applies 0.55 before the floor");
        c = gp.paneColor(false, 1);
        colour(c.a, 0.55, "light pane alpha at tint 1");

        setSupported(true);
        Settings.apply({ enabled: true, style: "liquid" }, barWith({}));
        eq(gp.nativeLiquid, true, "native pane setup");
        var shape = gp.shapeColor;
        c = gp.paneColor(true, 0.1);
        colour(c.r, shape.r, "native pane must use shapeColor red");
        colour(c.g, shape.g, "native pane must use shapeColor green");
        colour(c.b, shape.b, "native pane must use shapeColor blue");
        colour(c.a, shape.a, "native pane must use shapeColor alpha");
        c = gp.paneColor(false, 1);
        colour(c.a, shape.a, "native pane must ignore light tint");

        colour(shape.r, 128 / 255, "shapeColor red");
        colour(shape.g, 128 / 255, "shapeColor green");
        colour(shape.b, 128 / 255, "shapeColor blue");
        colour(shape.a, 61 / 255, "shapeColor alpha");
        eq(gp.shapeColorHypr, "rgba(8080803d)", "shapeColorHypr");
        var m = /^rgba\(([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})\)$/.exec(gp.shapeColorHypr);
        check(m !== null, "shapeColorHypr is not an 8-bit rgba string");
        if (m) {
            eq(parseInt(m[1], 16), Math.round(shape.r * 255), "shapeColorHypr red");
            eq(parseInt(m[2], 16), Math.round(shape.g * 255), "shapeColorHypr green");
            eq(parseInt(m[3], 16), Math.round(shape.b * 255), "shapeColorHypr blue");
            eq(parseInt(m[4], 16), Math.round(shape.a * 255), "shapeColorHypr alpha");
        }
        var ignores = [0.21, 0.12, 0.10, 0.09, 0.06, 0.05];
        for (var i = 0; i < ignores.length; i++)
            check(shape.a > ignores[i], "shape alpha must exceed ignore_alpha " + ignores[i]);
        check(shape.a < gp.paneFloor, "shape alpha must stay below paneFloor");

        gp.gaming = true;
        eq(gp.nativeLiquid, false, "gaming must drop native liquid panes");
        eq(gp.nativeMaterial, true, "gaming keeps the native material");
        c = gp.paneColor(true, 0.42);
        colour(c.a, 61 / 255, "nativeMaterial dark panes keep shapeColor");
        c = gp.paneColor(false, 0.42);
        colour(c.a, 61 / 255, "nativeMaterial light panes keep shapeColor");
        gp.gaming = false;
    }

    function nativeConstants() {
        var gp = GlassPolicy;
        setSupported(true);
        gp.gaming = false;
        Settings.apply(glassWith({ style: "liquid", liquid: 0.5, opacity: 0.42,
                                   grain: 0.015, blur: 5 }), barWith({}));
        close(gp.nativeThickness, 19.2, "nativeThickness at liquid 0.5");
        Settings.setGlass("liquid", 1);
        close(gp.nativeThickness, 38.4, "nativeThickness at liquid 1");
        Settings.setGlass("liquid", 2.5);
        close(gp.nativeThickness, 64, "nativeThickness must cap at 64 at liquid 2.5");
        Settings.setGlass("liquid", 3);
        close(gp.nativeThickness, 64, "nativeThickness must cap at 64");
        close(gp.nativeSaturation, 1.25, "nativeSaturation");
        close(gp.nativeTint, gp.opacity, "nativeTint must equal opacity");
        close(gp.nativeGrain, gp.grain * 0.2, "nativeGrain must be 0.2 * grain");
        Settings.setGlass("opacity", 0.7);
        close(gp.nativeTint, 0.7, "nativeTint must follow opacity");
        Settings.setGlass("grain", 0);
        close(gp.nativeGrain, 0, "nativeGrain must preserve grain 0");

        Settings.apply(glassWith({ style: "liquid", blur: 0 }), barWith({}));
        close(gp.nativeBlurPx, 0, "native liquid blur 0 must stay 0");
        Settings.setGlass("blur", 5);
        close(gp.nativeBlurPx, 7, "native liquid blur 5");
        Settings.setGlass("blur", 80);
        close(gp.nativeBlurPx, 100, "native liquid blur 80 must cap at 100");

        Settings.apply(glassWith({ style: "frost", blur: 0, liquid: 2 }), barWith({}));
        close(gp.nativeThickness, 0, "frost thickness must be 0");
        close(gp.nativeBlurPx, 0, "native frost blur 0 must stay 0");
        Settings.setGlass("blur", 5);
        close(gp.nativeBlurPx, 7, "native frost blur 5");
        Settings.setGlass("blur", 80);
        close(gp.nativeBlurPx, 100, "native frost blur 80 must cap at 100");

        setSupported(false);
        Settings.apply(glassWith({ style: "liquid", blur: 5 }), barWith({}));
        close(gp.nativeBlurPx, 7, "unsupported liquid shares the same blur scale");
    }

    function tintColours() {
        var gp = GlassPolicy;
        setSupported(true);
        gp.gaming = false;
        Settings.apply(glassWith({ tintColor: "auto" }), barWith({ darkMode: false }));
        eq(gp.tintColor, "auto", "auto tint setting");
        eq(gp.nativeTintColor, "rgba(f7f7f9ff)", "auto light tint colour");
        eq(gp.nativeDark, false, "auto light nativeDark");
        Settings.setBar("darkMode", true);
        eq(gp.nativeTintColor, "rgba(17171aff)", "auto dark tint colour");
        eq(gp.nativeDark, true, "auto dark nativeDark");

        Settings.apply(glassWith({ tintColor: "#AABBCC" }), barWith({ darkMode: true }));
        eq(gp.tintColor, "#AABBCC", "explicit tint string");
        eq(gp.nativeTintColor, "rgba(aabbccff)", "explicit tint must lower-case the hex");
        eq(gp.nativeDark, true, "explicit tint keeps nativeDark true");
        Settings.setBar("darkMode", false);
        eq(gp.nativeTintColor, "rgba(aabbccff)", "explicit tint must ignore dark mode");
        eq(gp.nativeDark, false, "explicit tint keeps nativeDark false");

        var invalid = ["#abc", "#aabbccdd", "red", ""];
        for (var i = 0; i < invalid.length; i++) {
            Settings.apply(glassWith({ tintColor: invalid[i] }), barWith({ darkMode: false }));
            eq(gp.nativeTintColor, "rgba(f7f7f9ff)",
               "tint " + invalid[i] + " must fall back to auto light");
            Settings.setBar("darkMode", true);
            eq(gp.nativeTintColor, "rgba(17171aff)",
               "tint " + invalid[i] + " must fall back to auto dark");
        }
        Settings.apply(glassWith({ tintColor: null }), barWith({ darkMode: false }));
        eq(gp.tintColor, "auto", "null tint must be auto");
        eq(gp.nativeTintColor, "rgba(f7f7f9ff)", "null tint must use auto light");

        Settings.apply(glassWith({}), barWith({ darkMode: true }));
        eq(gp.nativeDark, true, "strict nativeDark true");
        Settings.setBar("darkMode", "true");
        eq(gp.nativeDark, false, "string true must not be nativeDark");
        Settings.setBar("darkMode", 1);
        eq(gp.nativeDark, false, "numeric 1 must not be nativeDark");
        Settings.apply(glassWith({}), ({ profile: "full" }));
        eq(gp.nativeDark, false, "a missing darkMode must be light");
    }

    function nativeDispatch() {
        var gp = GlassPolicy;
        setSupported(true);
        gp.gaming = false;
        Settings.apply(glassWith({ style: "liquid", opacity: 0.42, rim: 0.45,
                                   grain: 0.015, liquid: 1, blur: 5,
                                   tintColor: "auto" }), barWith({ darkMode: false }));
        resetLogs();
        gp.applyNativeLiquid();
        var v = materialValues();
        assertMaterialKeys(v, "native liquid");
        eq(v.enabled, "true", "native liquid enabled");
        eq(v.strength, "1", "native liquid strength");
        close(number(v.rim), 0.45, "native liquid rim");
        close(number(v.thickness), 38.4, "native liquid thickness");
        close(number(v.blur), 7, "native liquid blur");
        close(number(v.tint), 0.42, "native liquid tint");
        eq(unquote(v.tint_color), "rgba(f7f7f9ff)", "native liquid tint_color");
        eq(unquote(v.shape_color), "rgba(8080803d)", "native liquid shape_color");
        close(number(v.saturation), 1.25, "native liquid saturation");
        close(number(v.grain), 0.003, "native liquid grain");
        eq(v.dark, "false", "native liquid dark");

        Settings.apply(glassWith({ style: "liquid", tintColor: "auto" }),
                       barWith({ darkMode: true }));
        resetLogs();
        gp.applyNativeLiquid();
        v = materialValues();
        assertMaterialKeys(v, "native dark material");
        eq(v.dark, "true", "native liquid dark mode boolean");
        eq(unquote(v.tint_color), "rgba(17171aff)", "native liquid dark tint colour");

        Settings.apply(glassWith({ style: "liquid", tintColor: "#AABBCC" }),
                       barWith({ darkMode: true }));
        resetLogs();
        gp.applyNativeLiquid();
        v = materialValues();
        assertMaterialKeys(v, "explicit tint material");
        eq(v.dark, "true", "explicit tint keeps the dark boolean");
        eq(unquote(v.tint_color), "rgba(aabbccff)", "explicit tint reaches the compositor");

        Settings.apply(glassWith({ style: "frost" }), barWith({}));
        resetLogs();
        gp.applyNativeLiquid();
        v = materialValues();
        assertMaterialKeys(v, "native frost");
        eq(v.enabled, "true", "frost material must be enabled when blur is on");
        eq(v.strength, "0", "frost material strength");
        close(number(v.thickness), 0, "frost material thickness");
        close(number(v.blur), 7, "frost material blur");
        close(number(v.tint), 0.42, "frost material tint");

        Settings.apply({ enabled: false }, barWith({}));
        resetLogs();
        gp.applyNativeLiquid();
        v = materialValues();
        assertMaterialKeys(v, "none material");
        eq(v.enabled, "false", "none material must be disabled");
        eq(v.strength, "0", "none material strength");

        Settings.apply(glassWith({ style: "liquid" }), barWith({}));
        gp.gaming = true;
        resetLogs();
        gp.applyNativeLiquid();
        v = materialValues();
        assertMaterialKeys(v, "gaming material");
        eq(v.enabled, "true", "gaming keeps the material enabled");
        eq(v.strength, "0", "gaming material strength");
        eq(gp.nativeLiquid, false, "gaming is not native liquid");
        eq(gp.nativeMaterial, true, "gaming keeps nativeMaterial when blur is on");
        gp.gaming = false;

        Settings.apply(glassWith({ style: "liquid", rim: 2.5 }), barWith({}));
        resetLogs();
        gp.applyNativeLiquid();
        close(number(materialValues().rim), 2, "dispatch rim must clamp high at 2");
        close(gp.rim, 2.5, "the public rim must not be clamped");
        Settings.setGlass("rim", -1);
        resetLogs();
        gp.applyNativeLiquid();
        close(number(materialValues().rim), 0, "dispatch rim must clamp low at 0");

        setSupported(false);
        resetLogs();
        gp.applyNativeLiquid();
        eq(materialLog().length, 0, "unsupported applyNativeLiquid must be a no-op");
    }

    function windowBlur() {
        var gp = GlassPolicy;
        setSupported(true);
        var cases = [
            [0, 1, 1],
            [5, 2, 2],
            [19.9, 2, 8],
            [20, 3, 4],
            [40, 3, 8],
            [80, 3, 16]
        ];
        for (var i = 0; i < cases.length; i++) {
            Settings.apply(glassWith({ windowBlur: cases[i][0], blur: 70 }), barWith({}));
            close(gp.hyprBlurAmount, cases[i][0], "hyprBlurAmount supported at " + cases[i][0]);
            eq(gp.hyprBlurPasses, cases[i][1], "hyprBlurPasses at " + cases[i][0]);
            eq(gp.hyprBlurSize, cases[i][2], "hyprBlurSize at " + cases[i][0]);
            resetLogs();
            gp.applyHyprBlur();
            jeq(parseBlur(lastOf(blurLog())), [cases[i][2], cases[i][1]],
                "window blur dispatch at " + cases[i][0]);
            eq(lastOf(blurLog()),
               "function() hl.config({ decoration = { blur = { size = " + cases[i][2]
               + ", passes = " + cases[i][1] + " } } }) end",
               "window blur Lua text at " + cases[i][0]);
        }

        Settings.apply(glassWith({ windowBlur: -5 }), barWith({}));
        close(gp.hyprBlurAmount, -5, "negative windowBlur amount");
        eq(gp.hyprBlurPasses, 1, "a non-positive amount must be passes 1");
        eq(gp.hyprBlurSize, 1, "a non-positive amount must be size 1");

        setSupported(false);
        Settings.apply(glassWith({ blur: 40, windowBlur: 5 }), barWith({}));
        close(gp.hyprBlurAmount, 40, "unsupported amount must follow blur");
        eq(gp.hyprBlurPasses, 3, "unsupported blur 40 passes");
        eq(gp.hyprBlurSize, 8, "unsupported blur 40 size");
        resetLogs();
        gp.applyHyprBlur();
        jeq(parseBlur(lastOf(blurLog())), [8, 3], "unsupported blur 40 dispatch");
        Settings.apply(glassWith({ blur: 5, windowBlur: 80 }), barWith({}));
        close(gp.hyprBlurAmount, 5, "unsupported amount must ignore windowBlur");
        eq(gp.hyprBlurPasses, 2, "unsupported blur 5 passes");
        eq(gp.hyprBlurSize, 2, "unsupported blur 5 size");

        setSupported(true);
        Settings.apply({ enabled: false, style: "frost", windowBlur: 20 }, barWith({}));
        close(gp.hyprBlurAmount, 20, "supported windowBlur applies even with glass off");
        eq(gp.hyprBlurPasses, 3, "supported off blur passes");
        eq(gp.hyprBlurSize, 4, "supported off blur size");

        Settings.apply(glassWith({ windowBlur: 5 }), barWith({}));
        gp.flushCompositor();
        resetLogs();
        Settings.setGlass("windowBlur", 20);
        gp.flushCompositor();
        check(blurLog().length >= 1, "a windowBlur change did not push window blur");
        jeq(parseBlur(lastOf(blurLog())), [4, 3],
            "the automatic windowBlur push must use the new size/passes");
    }

    function detection() {
        var gp = GlassPolicy;
        HyprlandRequest.calls = [];
        HyprlandRequest.throwNext = false;
        HyprlandRequest.reply = "bool: true";
        gp.detectNativeLiquid();
        HyprlandRequest.flush();
        eq(gp.nativeLiquidSupported, true, "bool: true must be supported");
        jeq(HyprlandRequest.calls[0],
            [Hyprland.requestSocketPath, "getoption decoration:lerp_liquid:enabled"],
            "detection command");
        HyprlandRequest.reply = "bool: false";
        gp.detectNativeLiquid();
        HyprlandRequest.flush();
        eq(gp.nativeLiquidSupported, true, "bool: false still means the option exists");
        HyprlandRequest.reply = "unknown option";
        gp.detectNativeLiquid();
        HyprlandRequest.flush();
        eq(gp.nativeLiquidSupported, false, "a reply without bool: is unsupported");
        HyprlandRequest.throwNext = true;
        gp.detectNativeLiquid();
        HyprlandRequest.flush();
        eq(gp.nativeLiquidSupported, false, "a failing request must be unsupported");
        var detectCalls = HyprlandRequest.calls.filter(function (c) {
            return c[1] === "getoption decoration:lerp_liquid:enabled";
        });
        eq(detectCalls.length, 4, "detection request count");
    }

    function lifecycle() {
        var gp = GlassPolicy;
        setSupported(true);
        gp.gaming = false;
        Settings.apply(glassWith({ style: "liquid" }), barWith({}));
        gp.flushCompositor();
        resetLogs();
        gp.shaderReady = true;
        gp.shaderUrl = "file:///tmp/lerp-backend-glass-policy.frag";
        gp.flushCompositor();
        eq(Hyprland.dispatches.length, 0, "shader inputs must not dispatch");
        eq(HyprlandRequest.calls.length, 0, "shader inputs must not detect");
        eq(gp.enabled, true, "a ready shader must enable glass");

        resetLogs();
        var blurBefore = blurLog().length;
        Settings.generation++;
        gp.flushCompositor();
        eq(HyprlandRequest.calls.length, 0, "a generation bump must not detect");
        eq(blurLog().length, blurBefore, "a generation bump must not push window blur");
        eq(materialLog().length, 0, "an unrelated generation bump must not re-push the material");

        var keys = [["opacity", 0.5], ["rim", 0.6], ["grain", 0.02],
                    ["blur", 10], ["liquid", 1.2], ["tintColor", "#112233"]];
        for (var i = 0; i < keys.length; i++) {
            resetLogs();
            Settings.setGlass(keys[i][0], keys[i][1]);
            gp.flushCompositor();
            check(materialLog().length >= 1,
                  "changing " + keys[i][0] + " did not re-push the material");
        }

        Settings.apply(glassWith({ tintColor: "#AABBCC" }), barWith({ darkMode: false }));
        gp.flushCompositor();
        resetLogs();
        Settings.bar = barWith({ darkMode: true });
        gp.flushCompositor();
        eq(gp.nativeDark, true, "explicit tint dark switch updated nativeDark");
        eq(gp.nativeTintColor, "rgba(aabbccff)", "explicit tint dark switch kept the colour");
        check(materialLog().length >= 1,
              "explicit tint dark switch did not re-push the material");

        Settings.apply(glassWith({ tintColor: "auto" }), barWith({ darkMode: false }));
        gp.flushCompositor();
        resetLogs();
        Settings.bar = barWith({ darkMode: true });
        gp.flushCompositor();
        eq(gp.nativeTintColor, "rgba(17171aff)", "auto tint dark switch updated the colour");
        check(materialLog().length >= 1,
              "auto tint dark switch did not re-push the material");

        setSupported(true);
        Settings.apply(glassWith({ style: "liquid", windowBlur: 40 }), barWith({}));
        gp.flushCompositor();
        resetLogs();
        HyprlandRequest.reply = "bool: true";
        Hyprland.rawEvent({ name: "configreloaded" });
        HyprlandRequest.flush();
        gp.flushCompositor();
        var reloadDetect = HyprlandRequest.calls.filter(function (c) {
            return c[1] === "getoption decoration:lerp_liquid:enabled";
        });
        eq(reloadDetect.length, 1, "configreloaded must re-detect");
        check(blurLog().length >= 1, "configreloaded must re-push window blur");
        check(materialLog().length >= 1, "configreloaded must re-push the material");
        jeq(parseBlur(lastOf(blurLog())), [8, 3], "configreloaded window blur");

        resetLogs();
        Hyprland.rawEvent({ name: "workspace" });
        eq(HyprlandRequest.calls.length, 0, "an unrelated event must not detect");
        eq(Hyprland.dispatches.length, 0, "an unrelated event must not dispatch");
        eq(Settings.writes.length, 0, "GlassPolicy wrote Settings during the lifecycle");
    }

    function run() {
        initialSurface();
        modeTable();
        generation();
        fallbacks();
        gates();
        themeBlur();
        paneColour();
        nativeConstants();
        tintColours();
        nativeDispatch();
        windowBlur();
        detection();
        lifecycle();
    }

    function finish() {
        if (failures.length > 0) {
            console.error("backend-glass-policy: FAIL " + failures.length
                          + " of " + checks + " checks");
            for (var i = 0; i < failures.length; i++)
                console.error("backend-glass-policy: " + failures[i]);
            Qt.callLater(function () { Qt.exit(1); });
            return;
        }
        console.log("backend-glass-policy: " + checks + " behaviour checks");
        Qt.callLater(function () { Qt.exit(0); });
    }

    Component.onCompleted: {
        try {
            run();
        } catch (e) {
            console.error("backend-glass-policy: FAIL: " + e);
            Qt.callLater(function () { Qt.exit(1); });
            return;
        }
        finish();
    }
}
