// Behaviour smoke for the real LerpSettings/settings/PluginSettings.qml.
//
// The component is loaded by URL from the temp app copy, so the app file is
// exercised in place. FileView and Process are recording fakes; no plugin file
// is read, created or written. Assertions are path/watch, read precedence,
// queue/argv, rejection/unavailable rollback, load reconciliation and
// generation behavior.
import QtQuick
import Quickshell.Io
import B5Env
import "B5Assert.js" as B5

Item {
    id: smoke
    visible: false
    width: 1
    height: 1

    property int checks: 0
    property var failures: []
    property var steps: []
    property int stepIndex: 0
    property var pluginComponent: null
    property var storesById: ({})

    function check(condition, message) { B5.check(smoke, condition, message); }
    function eq(actual, expected, message) { B5.eq(smoke, actual, expected, message); }
    function argvEq(actual, expected, message) { B5.argv(smoke, actual, expected, message); }

    function step(fn) { steps.push(fn); }

    function make(pluginId, defaults, configHome) {
        var props = ({ pluginId: pluginId, defaults: defaults || ({}),
                       configHome: configHome === undefined ? B5Env.configHome : configHome });
        var store = pluginComponent.createObject(smoke, props);
        if (store === null) failures.push("could not create PluginSettings for " + pluginId);
        else {
            var next = Object.assign({}, storesById);
            next[pluginId] = store;
            storesById = next;
        }
        return store;
    }
    function viewFor(path) {
        var views = B5Files.views;
        for (var i = views.length - 1; i >= 0; i--)
            if (views[i].path === path) return views[i];
        return null;
    }
    function exactPlugin(id, key, value) {
        return ["qs", "-c", "Lerp", "ipc", "call", "plugins", "set", "--", id, key, String(value)];
    }
    function processFor(id) {
        var procs = B5Procs.processes;
        for (var i = procs.length - 1; i >= 0; i--) {
            var command = procs[i].command;
            if (command.length > 8 && command[5] === "plugins" && command[8] === id)
                return procs[i];
        }
        return null;
    }
    function cmdFor(id) {
        var proc = processFor(id);
        return proc === null ? [] : proc.command;
    }
    function startsFor(id) {
        var starts = B5Procs.starts;
        var count = 0;
        for (var i = 0; i < starts.length; i++) {
            var command = starts[i].command;
            if (command.length > 8 && command[5] === "plugins" && command[8] === id) count++;
        }
        return count;
    }
    function finishStore(store, code, out, order) {
        var proc = processFor(store.pluginId);
        return proc === null ? false : proc.finish(code, out, order);
    }
    function stopStore(store, out) {
        var proc = processFor(store.pluginId);
        return proc === null ? false : proc.stopWithoutExit(out);
    }
    function pendingCount(store) {
        return Object.keys(store.pending).length;
    }
    function sameArgv(actual, expected) {
        return JSON.stringify(actual) === JSON.stringify(expected);
    }
    function pushDrain(count) {
        for (var i = 0; i < count; i++) {
            step(function () {
                var procs = B5Procs.processes;
                for (var j = 0; j < procs.length; j++)
                    if (procs[j].running) procs[j].finish(0, "true");
            });
        }
    }
    function pushIdleCheck(label) {
        step(function () {
            var running = 0;
            var procs = B5Procs.processes;
            for (var i = 0; i < procs.length; i++)
                if (procs[i].running) running++;
            eq(running, 0, label + ": a writer process is still running");
        });
    }

    function buildSurface() {
        step(function () {
            var s = make("example.plugin", ({ a: 1 }));
            check(s !== null, "PluginSettings did not instantiate");
            if (s === null) return;
            var view = viewFor(s.path);
            eq(s.pluginId, "example.plugin", "pluginId is not stored");
            eq(s.configHome, B5Env.configHome, "configHome is not stored");
            eq(s.path, B5Env.configHome + "/lerp/plugins/example.plugin/config.json",
               "the watch path is not the exact composition");
            check(view !== null, "no FileView was created");
            if (view !== null) {
                eq(view.path, s.path, "the FileView path differs from the store path");
                eq(view.watchChanges, true, "the file watch is not on-change");
                eq(view.printErrors, false, "the file watch prints load errors");
            }
            eq(s.defaults, ({ a: 1 }), "defaults were not stored");
            eq(s.data, ({}), "data does not start empty");
            eq(s.pending, ({}), "pending does not start empty");
            eq(s.queue, [], "queue does not start empty");
            eq(s.active, false, "active does not start false");
            eq(s.activeItem, null, "activeItem does not start null");
            eq(s.activeRejected, false, "activeRejected does not start false");
            eq(s.error, "", "error does not start empty");
            eq(s.errorKind, "", "errorKind does not start empty");
            eq(s.generation, 0, "generation does not start 0");
            eq(s.get("a"), 1, "defaults are not the last read fallback");
            eq(s.get("missing"), undefined, "a missing key invented a value");
            eq(B5Files.writes, [], "creating the store wrote through the FileView");
        });
        step(function () {
            var emptyId = make("", ({}));
            eq(emptyId.path, B5Env.configHome + "/lerp/plugins//config.json",
               "the path composition changed for an empty id");
            var emptyIdView = B5Files.last();
            if (emptyIdView !== null) eq(emptyIdView.path, "", "an empty id still opened a watch");
            else failures.push("an empty id did not create a FileView");
            emptyId.set("k", 1);
            eq(emptyId.queue, [], "an empty plugin id queued a write");
            eq(startsFor(""), 0, "an empty plugin id started a process");
            var emptyHome = make("p", ({}), "");
            eq(emptyHome.path, "/lerp/plugins/p/config.json",
               "the path composition changed for an empty configHome");
            var emptyHomeView = B5Files.last();
            if (emptyHomeView !== null) eq(emptyHomeView.path, "", "an empty configHome still opened a watch");
            else failures.push("an empty configHome did not create a FileView");
            emptyHome.set("k", 1);
            argvEq(cmdFor("p"), exactPlugin("p", "k", 1),
                   "a set without a watch did not reach the shell with the id");
            finishStore(emptyHome, 0, "true");
        });
        pushDrain(3);
        pushIdleCheck("surface");
    }

    function buildReadPrecedence() {
        step(function () {
            var s = make("read.plugin", ({ a: 1, b: 2, c: 3, d: 9 }));
            var view = viewFor(s.path);
            view.load('{"b":20,"c":30}');
            eq(s.data, ({ b: 20, c: 30 }), "a load did not replace data");
            eq(s.get("a"), 1, "a missing data key did not fall back to defaults");
            eq(s.get("b"), 20, "data did not beat defaults");
            eq(s.get("d"), 9, "defaults are not merged or fall back");
            s.pending = ({ c: 99 });
            eq(s.get("c"), 99, "pending did not beat data");
            s.pending = ({});
            eq(s.get("c"), 30, "clearing pending did not reveal data");
            eq(s.get("z"), undefined, "a missing key invented a value");
        });
        step(function () {
            var s = make("reconcile.plugin", ({ a: 0, b: 0, c: 0, f: 0, gone: 0 }));
            var view = viewFor(s.path);
            view.load('{"seed":1}');
            s.set("a", 1);
            s.set("b", 2);
            s.set("c", "3");
            s.set("f", false);
            s.set("gone", 9);
            var generation = s.generation;
            var queued = s.queue.length;
            view.load('{"a":1,"b":99,"c":3,"d":4,"f":0}');
            eq(s.data, ({ a: 1, b: 99, c: 3, d: 4, f: 0 }), "a load did not replace data wholesale");
            checkout(s, "a", undefined, "a strictly equal pending value was not reconciled");
            eq(s.get("a"), 1, "a reconciled value did not fall through to data");
            checkout(s, "b", 2, "a pending value was removed for a different disk value");
            checkout(s, "c", "3", "a type-mismatched pending value was removed");
            checkout(s, "f", false, "a false/0 mismatch was treated as equal");
            checkout(s, "gone", 9, "a pending key absent from disk was removed");
            eq(s.get("d"), 4, "a loaded value is not readable");
            eq(s.data.d, 4, "data is not the loaded object");
            eq(s.queue.length, queued, "a load changed the write queue");
            eq(s.generation, generation + 1, "a successful object load did not bump generation once");
        });
        pushDrain(8);
        pushIdleCheck("read precedence");
    }

    function checkout(store, key, expected, message) {
        var value = store.pending[key];
        eq(value, expected, message + " (" + key + ")");
    }

    function buildLoads() {
        step(function () {
            var s = make("loads.plugin", ({ fallback: 7 }));
            var view = viewFor(s.path);
            view.load('{"a":1,"b":2}');
            eq(s.data, ({ a: 1, b: 2 }), "the first load was not stored");
            view.load('{"a":3}');
            eq(s.data, ({ a: 3 }), "data was merged instead of replaced");
            eq(s.get("b"), undefined, "a key removed from disk survived in data");
            eq(s.get("fallback"), 7, "defaults were ignored after a load");
            eq(s.data.fallback, undefined, "defaults were merged into data");
            var before = s.generation;
            view.load('null');
            view.load('[]');
            view.load('4');
            view.load('"text"');
            view.load('true');
            eq(s.data, ({ a: 3 }), "a non-object load changed data");
            eq(s.generation, before, "a non-object load bumped generation");
            before = s.generation;
            view.load('{not json');
            eq(s.data, ({ a: 3 }), "invalid JSON changed data");
            eq(s.generation, before + 1, "invalid JSON did not bump generation");
            before = s.generation;
            view.fail();
            eq(s.data, ({ a: 3 }), "a load failure changed data");
            eq(s.generation, before + 1, "a load failure did not bump generation");
            before = s.generation;
            var reloads = view.reloads;
            view.change('{"a":9}');
            eq(view.reloads, reloads + 1, "fileChanged did not reload the watch");
            eq(s.data, ({ a: 9 }), "a fileChanged load did not update data");
            eq(s.generation, before + 1, "a fileChanged load did not bump generation once");
        });
        step(function () {
            var s = make("recover.plugin", ({}));
            var view = viewFor(s.path);
            view.load('{"a":1}');
            view.failReload = true;
            var before = s.generation;
            view.change('{"a":2}');
            eq(s.data, ({ a: 1 }), "a failed reload changed data");
            eq(s.generation, before + 1, "a failed reload did not bump generation");
            view.load('{"a":2}');
            eq(s.data, ({ a: 2 }), "a load after a failure did not recover");
        });
        pushDrain(3);
        pushIdleCheck("loads");
    }

    function buildQueue() {
        step(function () {
            var s = make("queue.plugin", ({}));
            s.set("a", 1);
            eq(s.active, true, "the first set did not become active");
            check(s.activeItem !== null, "activeItem is null while a write is in flight");
            eq(s.queue, [], "the in-flight item is also in the queue");
            eq(s.pending, ({ a: 1 }), "an accepted set did not record a pending value");
            eq(s.generation, 1, "an optimistic set did not bump generation once");
            argvEq(cmdFor("queue.plugin"), exactPlugin("queue.plugin", "a", 1),
                   "the plugin set argv is wrong");
            eq(cmdFor("queue.plugin").length, 11, "plugins set must have 11 tokens");
            eq(cmdFor("queue.plugin")[6], "set", "the action word is not at index 6");
            eq(cmdFor("queue.plugin")[7], "--", "the option terminator is not at index 7");
            s.set("a", 2);
            s.set("b", 3);
            s.set("a", 4);
            eq(s.queue.length, 2, "same-key writes were not coalesced at the tail");
            eq(s.pending, ({ a: 4, b: 3 }), "the newest pending values are wrong");
            eq(s.generation, 4, "accepted edits did not bump generation");
        });
        step(function () {
            var s = storeFor("queue.plugin");
            eq(cmdFor(s.pluginId), exactPlugin("queue.plugin", "a", 1),
               "an older in-flight value was replaced");
            eq(viewFor(s.path).reloads, 0, "a plugin write reloaded the app FileView");
            finishStore(s, 0, "true");
        });
        step(function () {
            var s = storeFor("queue.plugin");
            eq(cmdFor(s.pluginId), exactPlugin("queue.plugin", "b", 3),
               "the b write did not follow the in-flight a1 write");
            eq(s.queue.length, 1, "the coalesced a4 write was lost");
            finishStore(s, 0, "true");
        });
        step(function () {
            var s = storeFor("queue.plugin");
            eq(cmdFor(s.pluginId), exactPlugin("queue.plugin", "a", 4),
               "the coalesced a4 write did not dispatch last");
            eq(s.queue, [], "the queue did not drain after the coalesced write");
            finishStore(s, 0, "true");
            eq(s.generation, 4, "a successful process changed generation");
        });
        step(function () {
            var s = make("hang.plugin", ({}));
            s.set("a", 1);
            s.set("b", 2);
            eq(startsFor(s.pluginId), 1, "a hung plugin write started a second process");
            eq(s.queue.length, 1, "a hung plugin write lost its queued item");
            eq(s.active, true, "a hung plugin write cleared active");
            eq(s.pending, ({ a: 1, b: 2 }), "a hung plugin write lost its optimistic values");
        });
        pushDrain(6);
        pushIdleCheck("queue");
    }

    function storeFor(id) {
        var store = storesById[id];
        return store === undefined ? null : store;
    }

    function buildStopWithoutExit() {
        step(function () {
            var s = make("stop-idle.plugin", ({}));
            s.set("a", 1);
            check(stopStore(s), "could not stop the plugin process without exited");
        });
        step(function () {
            var s = storeFor("stop-idle.plugin");
            eq(s.active, false, "a stop without exited left active true");
            eq(s.queue, [], "a stop without exited left a queued item");
            eq(startsFor(s.pluginId), 1, "a stop without exited started a second process");
        });
        step(function () {
            var s = make("stop-queued.plugin", ({}));
            s.set("a", 1);
            s.set("b", 2);
            check(stopStore(s), "could not stop the queued plugin process without exited");
        });
        step(function () {
            var s = storeFor("stop-queued.plugin");
            var sent = startsFor(s.pluginId) === 2
                    && sameArgv(cmdFor(s.pluginId), exactPlugin(s.pluginId, "b", 2))
                    && s.queue.length === 0;
            var unavailable = s.errorKind === "unavailable"
                    && s.queue.length === 0 && pendingCount(s) === 0 && !s.active;
            check(sent || unavailable,
                  "a stop without exited stalled the latest queued setting");
            if (sent) check(s.active, "the replacement write did not become active");
            else check(!s.active, "an unavailable stop left active true");
        });
        step(function () {
            var s = make("stop-refused.plugin", ({}));
            s.set("a", 1);
            s.set("b", 2);
            check(stopStore(s, "false"), "could not stop the refused plugin process without exited");
        });
        step(function () {
            var s = storeFor("stop-refused.plugin");
            var sent = startsFor(s.pluginId) === 2
                    && sameArgv(cmdFor(s.pluginId), exactPlugin(s.pluginId, "b", 2))
                    && s.queue.length === 0;
            var unavailable = s.errorKind === "unavailable"
                    && s.queue.length === 0 && pendingCount(s) === 0 && !s.active;
            check(sent || unavailable,
                  "a refusing stop without exited stalled the latest queued setting");
            if (sent) check(s.active, "the replacement after a refusal did not become active");
            else check(!s.active, "an unavailable refusal stop left active true");
        });
        pushDrain(10);
        pushIdleCheck("stop without exit");
    }

    function buildGuards() {
        step(function () {
            var s = make("guard.plugin", ({}));
            var generation = s.generation;
            s.set("", 1);
            s.set("key", null);
            s.set("key", undefined);
            eq(s.queue, [], "a guarded set queued an item");
            eq(s.pending, ({}), "a guarded set recorded a pending value");
            eq(s.generation, generation, "a guarded set bumped generation");
            eq(startsFor(s.pluginId), 0, "a guarded set started a process");
            var empty = make("", ({}));
            empty.set("key", 1);
            eq(empty.queue, [], "an empty plugin id queued a write");
            eq(empty.generation, 0, "an empty plugin id bumped generation");
        });
        step(function () {
            var s = make("stringify.plugin", ({}));
            s.set("yes", true);
            argvEq(cmdFor(s.pluginId), exactPlugin("stringify.plugin", "yes", "true"),
                   "true did not stringify to true");
            finishStore(s, 0, "true");
        });
        step(function () {
            var s = storeFor("stringify.plugin");
            s.set("no", false);
            argvEq(cmdFor(s.pluginId), exactPlugin("stringify.plugin", "no", "false"),
                   "false did not stringify to false");
            finishStore(s, 0, "true");
        });
        step(function () {
            var s = storeFor("stringify.plugin");
            s.set("zero", 0);
            argvEq(cmdFor(s.pluginId), exactPlugin("stringify.plugin", "zero", "0"),
                   "0 did not stringify to 0");
            finishStore(s, 0, "true");
        });
        step(function () {
            var s = storeFor("stringify.plugin");
            s.set("float", 1.5);
            argvEq(cmdFor(s.pluginId), exactPlugin("stringify.plugin", "float", "1.5"),
                   "1.5 did not stringify to 1.5");
            finishStore(s, 0, "true");
        });
        step(function () {
            var s = storeFor("stringify.plugin");
            s.set("empty", "");
            argvEq(cmdFor(s.pluginId), exactPlugin("stringify.plugin", "empty", ""),
                   "the empty string did not stay one empty token");
            finishStore(s, 0, "true");
        });
        step(function () {
            var s = storeFor("stringify.plugin");
            s.set("space", "a b");
            argvEq(cmdFor(s.pluginId), exactPlugin("stringify.plugin", "space", "a b"),
                   "a string with a space was split");
            check(cmdFor(s.pluginId)[10] === "a b", "the string value is not one argv token");
            finishStore(s, 0, "true");
        });
        step(function () {
            var s = make("com.example.demo", ({}));
            s.set("enabled", true);
            eq(cmdFor(s.pluginId)[8], "com.example.demo",
               "the descriptor id was rewritten before the IPC call");
            argvEq(cmdFor(s.pluginId),
                   exactPlugin("com.example.demo", "enabled", true),
                   "a custom plugin id did not pass through unchanged");
            finishStore(s, 0, "true");
        });
        pushDrain(12);
        pushIdleCheck("guards");
    }

    function buildNoCap() {
        step(function () {
            var s = make("nocap.plugin", ({}));
            s.set("k0", 0);
            for (var i = 1; i <= 100; i++) s.set("k" + i, i);
            eq(s.queue.length, 100, "the plugin queue was capped");
            eq(startsFor(s.pluginId), 1, "more than one plugin write was in flight");
            finishStore(s, 0, "true");
        });
        pushDrain(115);
        step(function () {
            var s = storeFor("nocap.plugin");
            eq(processFor(s.pluginId).invocations.length, 101, "the uncapped queue lost a command");
            if (processFor(s.pluginId).invocations.length === 101) {
                argvEq(processFor(s.pluginId).invocations[1], exactPlugin("nocap.plugin", "k1", 1),
                       "the second distinct key did not follow the in-flight write");
                argvEq(processFor(s.pluginId).invocations[100], exactPlugin("nocap.plugin", "k100", 100),
                       "the newest distinct key was lost");
            }
            eq(s.queue, [], "the uncapped queue did not drain");
        });
        pushIdleCheck("no cap");
    }

    function buildRejection() {
        step(function () {
            var s = make("reject.plugin", ({ a: 9 }));
            s.set("a", 1);
            var generation = s.generation;
            finishStore(s, 0, "false");
            eq(s.errorKind, "rejected", "false did not become rejected");
            check(s.error !== "", "rejection left no error text");
            eq(s.activeRejected, true, "the per-item refusal flag was not set");
            eq(s.active, false, "a finished refusal stayed active");
            eq(s.pending, ({}), "a rejected unchanged pending value was not removed");
            eq(s.generation, generation + 1, "rejection removal did not bump generation once");
            eq(s.get("a"), 9, "a rejected value did not fall back to defaults");
            s.set("b", 2);
            eq(s.error, "", "a new set did not clear the rejection text");
            eq(s.errorKind, "", "a new set did not clear the rejection kind");
            eq(s.activeRejected, false, "the refusal flag was not reset for the next item");
            finishStore(s, 0, "true");
            eq(s.errorKind, "", "a success introduced an error kind");
        });
        step(function () {
            var s = make("supersede.plugin", ({ a: 9 }));
            s.set("a", 1);
            s.set("a", 2);
            var generation = s.generation;
            finishStore(s, 0, "false");
            eq(s.errorKind, "rejected", "the superseded rejection was not recorded");
            eq(s.pending.a, 2, "a newer pending value was dropped by an older rejection");
            eq(s.generation, generation, "a rejection of a superseded value bumped generation");
        });
        step(function () {
            var s = storeFor("supersede.plugin");
            eq(cmdFor(s.pluginId), exactPlugin("supersede.plugin", "a", 2),
               "the newer pending value did not follow the rejection");
            finishStore(s, 0, "true");
            eq(s.pending.a, 2, "a successful send removed the optimistic value without a load");
            eq(s.errorKind, "rejected", "a later success cleared the older error kind");
            check(s.error !== "", "a later success cleared the error text");
        });
        step(function () {
            var s = make("continue.plugin", ({ a: 9, b: 9 }));
            s.set("a", 1);
            s.set("b", 2);
            finishStore(s, 0, "false");
            eq(s.errorKind, "rejected", "the first queued rejection was not recorded");
            eq(s.queue.length, 1, "a rejected item cleared the rest of the queue");
            eq(s.pending.a, undefined, "the rejected key stayed pending");
            eq(s.pending.b, 2, "an unrelated pending key was cleared");
        });
        step(function () {
            var s = storeFor("continue.plugin");
            eq(cmdFor(s.pluginId), exactPlugin("continue.plugin", "b", 2),
               "the queue did not continue after a rejection");
            finishStore(s, 0, "true");
            eq(s.errorKind, "rejected", "a later success cleared the rejection kind");
        });
        pushDrain(8);
        pushIdleCheck("rejection");
    }

    function buildUnavailable() {
        step(function () {
            var s = make("unavailable.plugin", ({ a: 9, b: 8 }));
            s.set("a", 1);
            s.set("b", 2);
            var generation = s.generation;
            finishStore(s, 1, "");
            eq(s.errorKind, "unavailable", "a nonzero exit did not become unavailable");
            check(s.error !== "", "unavailable left no error text");
            eq(s.queue, [], "unavailable did not clear the queue");
            eq(s.pending, ({}), "unavailable did not clear pending values");
            eq(s.generation, generation + 1, "unavailable did not bump generation once");
            eq(s.get("a"), 9, "unavailable did not fall back to data/defaults");
            eq(s.get("b"), 8, "unavailable left a pending value visible");
            s.set("c", 3);
            eq(s.error, "", "a new set did not clear the unavailable error");
            eq(s.errorKind, "", "a new set did not clear the unavailable kind");
            finishStore(s, 0, "true");
        });
        step(function () {
            var s = make("order.plugin", ({ a: 9, b: 9 }));
            s.set("a", 1);
            finishStore(s, 1, "false");
            eq(s.errorKind, "rejected", "stream-first false + nonzero did not end rejected");
        });
        step(function () {
            var s = storeFor("order.plugin");
            s.set("b", 1);
            finishStore(s, 1, "false", "exit-first");
            eq(s.errorKind, "rejected", "exit-first false + nonzero did not end rejected");
            check(s.error !== "", "exit-first false + nonzero left no error");
        });
        pushDrain(6);
        pushIdleCheck("unavailable");
    }

    function buildGeneration() {
        step(function () {
            var s = make("gen.plugin", ({ a: 9 }));
            var view = viewFor(s.path);
            eq(s.generation, 0, "generation does not start at 0");
            s.set("a", 1);
            eq(s.generation, 1, "an optimistic set did not bump generation");
            var before = s.generation;
            finishStore(s, 0, "true");
            eq(s.generation, before, "a process success bumped generation");
            view.load('{"a":1}');
            eq(s.generation, before + 1, "an object load did not bump generation");
            eq(s.pending, ({}), "a matching load did not reconcile pending");
            before = s.generation;
            view.load('[]');
            eq(s.generation, before, "an ignored non-object load bumped generation");
            view.load('{bad');
            eq(s.generation, before + 1, "invalid JSON did not bump generation");
            before = s.generation;
            view.fail();
            eq(s.generation, before + 1, "a load failure did not bump generation");
            before = s.generation;
            s.set("b", 2);
            eq(s.generation, before + 1, "a second optimistic set did not bump generation");
        });
        step(function () {
            var s = make("gen-reject.plugin", ({}));
            s.set("a", 1);
            finishStore(s, 0, "false");
            eq(s.pending, ({}), "the generation rejection fixture kept its pending value");
        });
        step(function () {
            var s = make("gen-unavailable.plugin", ({}));
            s.set("a", 1);
            finishStore(s, 1, "");
            eq(s.pending, ({}), "the generation unavailable fixture kept its pending value");
        });
        pushDrain(6);
        pushIdleCheck("generation");
    }

    function buildIndependence() {
        step(function () {
            var one = make("one.plugin", ({}));
            var two = make("two.plugin", ({}));
            one.set("a", 1);
            two.set("a", 2);
            check(one.active && two.active, "two instances did not both start a write");
            eq(one.queue, [], "one instance queued into another instance");
            eq(two.queue, [], "one instance queued into another instance");
            check(one.errorKind === "" && two.errorKind === "", "error state was shared");
            finishStore(one, 0, "false");
            eq(one.errorKind, "rejected", "one instance did not record its rejection");
            eq(two.errorKind, "", "one instance's rejection leaked into the other");
            finishStore(two, 0, "true");
        });
        step(function () {
            var first = make("same.plugin", ({}));
            var second = make("same.plugin", ({}));
            var startsBefore = B5Procs.starts.length;
            first.set("a", 1);
            eq(second.queue, [], "two instances with the same id shared a queue");
            eq(second.pending, ({}), "two instances with the same id shared pending state");
            eq(B5Procs.starts.length, startsBefore + 1,
               "the second same-id instance started a process");
            finishStore(first, 0, "true");
            eq(second.generation, 0, "the second instance's generation was changed");
        });
        pushDrain(6);
        pushIdleCheck("independence");
    }

    function buildOwnership() {
        step(function () {
            eq(B5Files.writes, [], "a PluginSettings instance wrote through its FileView");
            var views = B5Files.views;
            for (var i = 0; i < views.length; i++)
                eq(views[i].writes, [], "FileView " + i + " received a write");
            var s = make("owner.plugin", ({}));
            var view = viewFor(s.path);
            eq(view.path, s.configHome + "/lerp/plugins/" + s.pluginId + "/config.json",
               "the app and shell path compositions differ");
            eq(view.watchChanges, true, "the app does not watch on-change");
            eq(view.printErrors, false, "the app asks FileView to print errors");
        });
        pushDrain(3);
        pushIdleCheck("ownership");
    }

    function build() {
        buildSurface();
        buildReadPrecedence();
        buildLoads();
        buildQueue();
        buildStopWithoutExit();
        buildGuards();
        buildNoCap();
        buildRejection();
        buildUnavailable();
        buildGeneration();
        buildIndependence();
        buildOwnership();
    }

    function finishRun() {
        if (failures.length > 0) {
            console.error("settings-plugin: FAIL " + failures.length + " of " + checks + " checks");
            for (var i = 0; i < failures.length; i++)
                console.error("settings-plugin: " + failures[i]);
            Qt.exit(1);
            return;
        }
        console.log("settings-plugin: " + checks + " behaviour checks");
        Qt.exit(0);
    }

    function runStep() {
        if (failures.length > 0) {
            finishRun();
            return;
        }
        if (stepIndex >= steps.length) {
            finishRun();
            return;
        }
        var fn = steps[stepIndex++];
        try {
            fn();
        } catch (e) {
            failures.push("exception in step " + stepIndex + ": " + e);
        }
        if (failures.length > 0) {
            finishRun();
            return;
        }
        stepTimer.restart();
    }

    Timer {
        id: stepTimer
        interval: 1
        repeat: false
        onTriggered: smoke.runStep()
    }

    Component.onCompleted: {
        try {
            pluginComponent = Qt.createComponent("../app/settings/PluginSettings.qml");
            if (pluginComponent.status !== Component.Ready) {
                console.error("settings-plugin: component: " + pluginComponent.errorString());
                Qt.exit(2);
                return;
            }
            build();
            stepTimer.start();
        } catch (e) {
            console.error("settings-plugin: exception: " + e);
            Qt.exit(2);
        }
    }
}
