import QtQuick
import SettingsCore
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import "../app" as App

Item {
    id: host
    visible: false
    function check(value, message) { if (!value) throw new Error(message); }
    // Exercise the Pipewire/UPower stub surface the Sound and Battery pages use.
    PwObjectTracker { id: seededTracker }
    // AudioService/BarFacade bind the whole node model.
    PwObjectTracker { id: nodesTracker; objects: Pipewire.nodes.values }
    // SoundPage assigns the default source too, which is null in this stub.
    PwObjectTracker { id: sinkTracker; objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource] }

    Component.onCompleted: {
        // The stub's public properties must match SettingsCore's Q_PROPERTY
        // surface (settings-core/src/SettingsStore.h:34-48). Fixture-only
        // `_` members and generated change signals/functions are skipped.
        var declared = {
            appearance: "object", glass: "object", bar: "object", input: "object",
            power: "object", notifications: "object", spotlight: "object", system: "object",
            dock: "object", widgets: "object", tokens: "object", plugins: "object", titlebars: "object",
            configHome: "string", path: "string", ready: "boolean",
            generation: "number", schemaVersion: "number", diagnostics: "object"
        };
        var seen = [];
        for (var name in SettingsStore) {
            if (name === "objectName" || name.charAt(0) === "_" || /Changed$/.test(name)
                || typeof SettingsStore[name] === "function") continue;
            seen.push(name);
            check(Object.prototype.hasOwnProperty.call(declared, name),
                  "SettingsStore stub has a property missing from SettingsStore.h: " + name);
        }
        for (var expected in declared) {
            check(seen.indexOf(expected) >= 0,
                  "SettingsStore stub is missing header property: " + expected);
            check(typeof SettingsStore[expected] === declared[expected],
                  "SettingsStore stub has the wrong type for " + expected);
        }
        check(Array.isArray(SettingsStore.diagnostics),
              "SettingsStore stub diagnostics is not a QVariantList");
        // One store-change notification, as a load would produce.
        var changes = 0;
        SettingsStore.changed.connect(function () { changes++; });
        var before = SettingsStore.generation;
        SettingsStore.notifyChangedForTest();
        check(SettingsStore.generation === before + 1, "stub generation did not change");
        check(changes === 1, "stub did not emit one changed()");
        check(Pipewire.ready, "Pipewire stub is not ready");
        check(Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.name === "test-sink"
              && Pipewire.defaultAudioSink.description === "Test Sink"
              && Pipewire.defaultAudioSink.isSink && Pipewire.defaultAudioSink.audio
              && Pipewire.defaultAudioSink.audio.volume === 0.5,
              "Pipewire stub has no usable fake default sink");
        check(Pipewire.defaultAudioSource === null, "Pipewire stub should have no default source");
        check(Pipewire.nodes.values.length === 1
              && Pipewire.nodes.values[0] === Pipewire.defaultAudioSink,
              "Pipewire nodes do not contain the fake sink");
        check(Pipewire.links.values.length === 0 && Pipewire.linkGroups.values.length === 0,
              "Pipewire link models should stay empty");
        check(seededTracker.objects.length === 1 && seededTracker.objects[0] === Pipewire.defaultAudioSink,
              "PwObjectTracker did not seed the fake sink");
        check(nodesTracker.objects.length === 1 && nodesTracker.objects[0] === Pipewire.defaultAudioSink,
              "PwObjectTracker did not take Pipewire.nodes.values");
        check(sinkTracker.objects.length === 2 && sinkTracker.objects[0] === Pipewire.defaultAudioSink
              && sinkTracker.objects[1] === null,
              "PwObjectTracker did not take SoundPage's [sink, null source] assignment");
        Pipewire.preferredDefaultAudioSink = Pipewire.defaultAudioSink;
        check(Pipewire.preferredDefaultAudioSink === Pipewire.defaultAudioSink,
              "Pipewire preferred default sink is not writable");
        var dev = UPower.displayDevice;
        check(dev && dev.percentage === 0.55
              && dev.isPresent === true && dev.state === 1,
              "UPower stub has no present fake display device");
        var charging = dev && (dev.state === UPowerDeviceState.Charging
            || dev.state === UPowerDeviceState.FullyCharged);
        check(charging === true, "fake display device does not exercise BatteryPage's charging branch");
        check(UPowerDeviceState.Charging === 1 && UPowerDeviceState.FullyCharged === 4,
              "UPowerDeviceState constants do not match the real ordered enum");
        check(Array.isArray(UPower.devices.values) && UPower.devices.values.length === 0,
              "UPower devices stub should expose an empty values list");
        check(UPower.onBattery === false, "UPower onBattery should match the charging fake");

        var facade = App.SettingsFacade;
        check(facade.writer === undefined, "SettingsFacade should not own a subprocess writer");
        check(facade.set("bar", "showSeconds", true) === true, "set did not forward to SettingsStore");
        check(facade.patch("dock", { iconSize: 64 }) === true, "patch did not forward to SettingsStore");
        check(facade.patchBatch({ bar: { showDate: false }, dock: { margin: 8 } }) === true,
              "patchBatch did not forward to SettingsStore");
        check(facade.setForScreen("dock", "DP-1", "iconSize", 60) === true,
              "setForScreen did not forward to SettingsStore");
        check(facade.reset("dock") === true, "reset did not forward to SettingsStore");
        facade.flush();
        check(SettingsStore._calls.length === 6, "expected 6 forwarded SettingsStore calls");
        check(SettingsStore._calls[0][0] === "set" && SettingsStore._calls[0][2] === "showSeconds",
              "set call arguments mismatch");
        check(SettingsStore._calls[2][0] === "patchBatch", "patchBatch call missing");
        check(SettingsStore._calls[3][0] === "setForScreen" && SettingsStore._calls[3][2] === "DP-1",
              "setForScreen call arguments mismatch");
        check(SettingsStore._calls[5][0] === "flush", "flush call missing");
        check(facade.writeError === "", "successful writes set writeError");

        SettingsStore._writeOk = false;
        check(facade.set("bar", "showSeconds", false) === false, "failed write returned true");
        check(facade.writeError === "shell-unavailable", "failed write did not set writeError");
        SettingsStore._writeOk = true;
        check(facade.set("bar", "showSeconds", true) === true, "recovery write failed");
        check(facade.writeError === "", "recovery write did not clear writeError");

        console.log("settings-write: ok");
        Qt.quit();
    }
}
