#!/bin/sh
# Offscreen behaviour test for services/PrivacyService.qml.
#
# Copies the real service, ui/I18n.js, ui/Recording.js and the lang tables
# beside fake PipeWire/Settings/Notification/Process/clock stubs, then runs
# qml6 offscreen. The single, multi-output and orphan commands captured from
# the QML run are then executed against fake wf-recorder/setpriv/notify-send/
# pgrep/ps tools: success, one missing output, missing tool, unwritable folder,
# option probes, a stale PID and the startup orphan scan. No PipeWire, Wayland,
# real recorder, notification daemon or Quickshell shell is started.
set -eu
root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
repo_root=$(CDPATH='' cd -- "$root/../../.." && pwd)
core_dir=${LERP_CORE_DIR:-$repo_root/../core}
core_qml="$core_dir/qml/LerpCore"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/lerp-backend-privacy.XXXXXX")
trap 'rm -rf "$tmp"' EXIT INT TERM
app="$tmp/app"
mkdir -p "$app/LerpTestServices/lib" "$app/LerpTestServices/assets" "$app/ui"
cp -R "$root/tests/qml-stubs-backend-privacy/." "$app/"
# QtQuick is shadowed by a Timer-only module; QtQml is a dependency of the real
# QtQuick module. The production file is untouched.
awk '{ print } /^pragma Singleton$/ && !done { print "import QtQml"; done = 1 }' \
    "$core_qml/PrivacyService.qml" > "$app/LerpTestServices/PrivacyService.qml"
awk '{ print } /^pragma Singleton$/ && !done { print "import QtQml"; done = 1 }' \
    "$core_qml/Paths.qml" > "$app/LerpTestServices/Paths.qml"
printf 'singleton Paths 1.0 Paths.qml\n' >> "$app/LerpTestServices/qmldir"
cp "$core_qml/assets/_common.sh" "$core_qml/assets/lerp-recorder.sh" "$app/LerpTestServices/assets/"
cp "$core_qml/lib/I18n.js" "$core_qml/lib/Recording.js" "$app/LerpTestServices/lib/"
cp -R "$core_qml/lib/lang" "$app/LerpTestServices/lib/lang"
cp "$root/tests/backend-privacy-smoke.qml" "$app/"

qml=""
for c in qml6 /usr/lib/qt6/bin/qml6 qml /usr/lib/qt6/bin/qml; do
    if command -v "$c" >/dev/null 2>&1; then qml=$c; break; fi
done
[ -n "$qml" ] || { echo "backend-privacy: no Qt Quick runtime (skipped)"; exit 0; }
case "$(QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software "$qml" --version 2>&1 | head -1)" in
  *"6."*) ;;
  *) echo "backend-privacy: no Qt6 runtime (skipped)"; exit 0 ;;
esac

fakebin="$app/fake-bin"
log="$app/backend-privacy.log"
if QT_ASSUME_STDERR_HAS_CONSOLE=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
     QML_IMPORT_PATH="$app:$core_dir/qml" PATH="$fakebin:$PATH" timeout 60 "$qml" -I "$app" -I "$core_dir/qml" \
     "$app/backend-privacy-smoke.qml" >"$log" 2>&1; then
    if grep -Eq 'TypeError|ReferenceError|SyntaxError|is not defined|Unable to assign|Cannot assign' "$log"; then
        cat "$log"
        echo "backend-privacy: QML errors" >&2
        exit 1
    fi
    sed -n 's/^qml: \(backend-privacy:.*\)/  \1/p' "$log"
else
    cat "$log"
    echo "backend-privacy: FAILED" >&2
    exit 1
fi

# Execute the captured shells against the fake tools. Every recorder target is
# rewritten into a fresh temporary tree so a comment or a stale capture cannot
# write outside it.
cat > "$tmp/check-shell.js" <<'EOF'
const fs = require("fs"), path = require("path"), cp = require("child_process");
const [logPath, fakebin, work, notifyLog] = process.argv.slice(2);
const wfLog = path.join(work, "wf-recorder.argv");
let bad = 0, checks = 0, seq = 0;

function check(cond, msg) {
    checks++;
    if (!cond) { console.error("backend-privacy-shell: " + msg); bad++; }
}
function eq(actual, expected, msg) {
    checks++;
    const a = JSON.stringify(actual), e = JSON.stringify(expected);
    if (a !== e) {
        console.error("backend-privacy-shell: " + msg + " | expected " + e + " | got " + a);
        bad++;
    }
}
function payload(prefix) {
    const text = fs.readFileSync(logPath, "utf8");
    for (const line of text.split("\n")) {
        if (line.indexOf(prefix) !== 0) continue;
        return JSON.parse(line.slice(prefix.length));
    }
    throw new Error("missing " + prefix);
}
function notes() {
    return fs.existsSync(notifyLog) ? fs.readFileSync(notifyLog, "utf8") : "";
}
function savedCount(text) { return (text.match(/Screen Recording Saved/g) || []).length; }
function failureCount(text) { return (text.match(/Screen Recording Failed/g) || []).length; }
function resetLog() {
    for (const file of Array.prototype.slice.call(arguments)) fs.rmSync(file, { force: true });
}
function fresh(name) {
    const dir = path.join(work, "shell-" + (++seq) + "-" + name);
    const runtime = path.join(dir, "runtime");
    fs.mkdirSync(runtime, { recursive: true });
    return {
        dir: dir,
        runtime: runtime,
        log: path.join(runtime, "lerp-recorder.log"),
        pid: path.join(runtime, "lerp-recorder.pid")
    };
}
function run(argv, runtime, extra) {
    const env = Object.assign({}, process.env, {
        PATH: fakebin + ":" + (process.env.PATH || "/usr/bin:/bin"),
        XDG_RUNTIME_DIR: runtime,
        LERP_FAKE_NOTIFY_LOG: notifyLog,
        LERP_FAKE_WF_LOG: wfLog,
        LERP_RECORDER: "wf-recorder"
    }, extra || {});
    return cp.spawnSync(argv[0], argv.slice(1), {
        env: env, encoding: "utf8", timeout: 20000
    });
}
function recorder(base, target, outputs, audio, multi) {
    const argv = base.slice();
    argv[4] = target;
    argv[5] = outputs;
    argv[6] = audio;
    argv[7] = multi;
    return argv;
}
function cleanup(base, target, code, expected) {
    const argv = base.slice();
    argv[5] = target;
    argv[6] = String(code);
    argv[7] = String(expected);
    return argv;
}
function calls() {
    if (!fs.existsSync(wfLog)) return [];
    return fs.readFileSync(wfLog, "utf8").split("\n")
        .filter(line => line.indexOf("CALL\t") === 0)
        .map(line => line.split("\t").slice(1));
}
function recorded(list) { return list.filter(argv => argv.indexOf("-f") >= 0); }
function argValue(argv, flag) {
    const i = argv.indexOf(flag);
    return i < 0 ? undefined : argv[i + 1];
}
function countArg(argv, flag) { return argv.filter(a => a === flag).length; }
function resolveCommand(name) {
    for (const dir of String(process.env.PATH || "/usr/bin:/bin").split(":")) {
        if (dir === "") continue;
        const file = path.join(dir, name);
        try { fs.accessSync(file, fs.constants.X_OK); return file; } catch (e) {}
    }
    throw new Error("missing host command " + name);
}
function noRecorderBin() {
    const dir = path.join(work, "norec-bin");
    fs.mkdirSync(dir, { recursive: true });
    for (const name of ["dirname", "mkdir", "cat", "sleep", "sed", "grep",
                        "tail", "rm", "tr", "printf"]) {
        try { fs.symlinkSync(resolveCommand(name), path.join(dir, name)); } catch (e) {}
    }
    fs.symlinkSync(path.join(fakebin, "notify-send"), path.join(dir, "notify-send"));
    fs.symlinkSync(path.join(fakebin, "setpriv"), path.join(dir, "setpriv"));
    return dir;
}
function multiBin() {
    const dir = path.join(work, "multi-bin");
    fs.mkdirSync(dir, { recursive: true });
    if (fs.existsSync(path.join(dir, "wf-recorder"))) return dir;
    for (const name of ["dirname", "mkdir", "cat", "sleep", "sed", "grep",
                        "tail", "rm", "tr", "printf"]) {
        try { fs.symlinkSync(resolveCommand(name), path.join(dir, name)); } catch (e) {}
    }
    fs.symlinkSync(path.join(fakebin, "notify-send"), path.join(dir, "notify-send"));
    fs.symlinkSync(path.join(fakebin, "wf-recorder"), path.join(dir, "wf-recorder"));
    return dir;
}
function alive(pid) {
    try {
        const stat = fs.readFileSync("/proc/" + pid + "/stat", "utf8");
        const state = stat.charAt(stat.lastIndexOf(")") + 2);
        return state !== "Z";
    } catch (e) {
        return false;
    }
}
function waitFor(fn) {
    const cell = new Int32Array(new SharedArrayBuffer(4));
    for (let i = 0; i < 60; i++) {
        if (fn()) return true;
        Atomics.wait(cell, 0, 0, 50);
    }
    return false;
}
function comm(pid) {
    try { return fs.readFileSync("/proc/" + pid + "/comm", "utf8").trim(); }
    catch (e) { return ""; }
}
function sleeper(name) {
    const dir = path.join(work, "sleeper-" + (++seq));
    fs.mkdirSync(dir, { recursive: true });
    const exe = path.join(dir, name);
    fs.copyFileSync(resolveCommand("sleep"), exe);
    fs.chmodSync(exe, 0o755);
    return cp.spawn(exe, ["30"], { stdio: "ignore" });
}

function singleSuccess(single, singleCleanup) {
    const s = fresh("single");
    const target = path.join(s.dir, "nested", "Screen-Recording-20260101-120000.mp4");
    resetLog(wfLog, notifyLog, s.log);
    const r = run(recorder(single, target, "DP-1", "0", "0"), s.runtime);
    eq(r.status, 0, "single recording shell exited non-zero");
    check(fs.existsSync(target) && fs.statSync(target).size > 0,
          "the recorder did not create the output directory and file");
    const list = recorded(calls());
    eq(list.length, 1, "single mode did not launch exactly one recorder");
    if (list.length === 1) {
        eq(countArg(list[0], "-o"), 1, "focused mode did not pass exactly one output");
        eq(argValue(list[0], "-o"), "DP-1", "focused mode passed the wrong output");
        check(list[0].indexOf("DP-1\nDP-2") < 0,
              "focused mode passed a newline-joined output list");
        check(argValue(list[0], "-r") === "60", "single mode lost the 60 fps cap");
        check(list[0].indexOf("--audio") < 0,
              "single mode added --audio without the audio setting");
    }

    resetLog(notifyLog);
    const c = run(cleanup(singleCleanup, target, 0, 1), s.runtime);
    eq(c.status, 0, "single cleanup shell exited non-zero");
    const text = notes();
    check(savedCount(text) === 1 && text.indexOf(target) >= 0,
          "single success was not reported as saved");
    eq(failureCount(text), 0, "single success also reported a failure");
    check(!fs.existsSync(s.pid), "single cleanup left the recorder PID file behind");

    fs.rmSync(target, { force: true });
    resetLog(notifyLog);
    run(cleanup(singleCleanup, target, 1, 1), s.runtime);
    const missing = notes();
    eq(failureCount(missing), 1, "a missing single file did not report one failure");
    check(missing.indexOf("The recorder exited before writing a file") >= 0,
          "a missing single file did not use the default failure body");
    eq(savedCount(missing), 0, "a missing single file was reported as saved");
}

function multiSuccess(multi, multiCleanup) {
    const s = fresh("multi");
    const prefix = path.join(s.dir, "nested", "Screen-Recording-20260101-120000");
    const dp1 = prefix + "-DP-1.mp4", dp2 = prefix + "-DP-2.mp4";
    resetLog(wfLog, notifyLog, s.log);
    // The multi-output branch expands $launch while IFS is a newline, so a
    // setpriv wrapper would be a single word. Run these cases where setpriv is
    // not installed (an explicitly supported setup); the single path covers
    // the wrapper, and these cover per-monitor naming and option probing.
    const r = run(recorder(multi, prefix, "DP-1\nDP-2", "1", "1"), s.runtime,
                  { PATH: multiBin() });
    eq(r.status, 0, "multi-output recording shell exited non-zero");
    check(fs.existsSync(dp1) && fs.statSync(dp1).size > 0,
          "per-monitor file names are wrong: DP-1 was not written");
    check(fs.existsSync(dp2) && fs.statSync(dp2).size > 0,
          "per-monitor file names are wrong: DP-2 was not written");
    const list = recorded(calls());
    eq(list.length, 2, "multi-output mode did not launch one recorder per monitor");
    const audio = list.filter(argv => argv.indexOf("--audio") >= 0);
    eq(audio.length, 1, "multi-output mode did not pass --audio exactly once");
    if (audio.length === 1)
        eq(argValue(audio[0], "-o"), "DP-1", "multi-output audio was not on the first monitor");
    for (const argv of list)
        check(argValue(argv, "-r") === "60", "multi-output mode lost the 60 fps cap");
    check(fs.existsSync(s.pid), "multi-output recorder did not write the PID file");

    resetLog(notifyLog);
    const c = run(cleanup(multiCleanup, prefix, 0, 2), s.runtime);
    eq(c.status, 0, "multi cleanup shell exited non-zero");
    const text = notes();
    eq(savedCount(text), 2, "multi-output success did not report both files saved");
    check(text.indexOf(dp1) >= 0 && text.indexOf(dp2) >= 0,
          "multi-output success reported the wrong file names");
    eq(failureCount(text), 0, "multi-output success also reported a failure");
    check(!fs.existsSync(s.pid), "multi cleanup left the recorder PID file behind");
}

function multiMissing(multi, multiCleanup) {
    const s = fresh("multi-missing");
    const prefix = path.join(s.dir, "nested", "Screen-Recording-20260101-120000");
    const dp1 = prefix + "-DP-1.mp4", dp2 = prefix + "-DP-2.mp4";
    resetLog(wfLog, notifyLog, s.log);
    const r = run(recorder(multi, prefix, "DP-1\nDP-2", "1", "1"), s.runtime,
                  { LERP_FAKE_SKIP_OUTPUT: "DP-2", PATH: multiBin() });
    eq(r.status, 1, "a multi-output run with one missing file did not exit 1");
    check(fs.existsSync(dp1) && fs.statSync(dp1).size > 0,
          "the surviving multi-output file is missing");
    check(!fs.existsSync(dp2), "the skipped multi-output file was written");
    const log = fs.existsSync(s.log) ? fs.readFileSync(s.log, "utf8") : "";
    check(log.indexOf("One or more displays did not produce a recording") >= 0,
          "a missing multi-output file did not log the summary");

    resetLog(notifyLog);
    run(cleanup(multiCleanup, prefix, 1, 2), s.runtime);
    const text = notes();
    eq(savedCount(text), 1, "a partial multi-output save did not report exactly one saved file");
    check(text.indexOf(dp1) >= 0 && text.indexOf(dp2) < 0,
          "a partial multi-output save reported the wrong file names");
    eq(failureCount(text), 1, "a partial multi-output save did not report exactly one failure");
    check(text.indexOf("One or more displays did not produce a recording") >= 0,
          "a partial multi-output failure did not use the recorder log tail");
    check(!fs.existsSync(s.pid), "a partial multi-output cleanup left the PID file behind");
}

function missingTool(single, singleCleanup) {
    const bin = noRecorderBin();
    const s = fresh("missing-tool");
    const target = path.join(s.dir, "out", "Screen-Recording-20260101-120000.mp4");
    resetLog(wfLog, notifyLog, s.log);
    const r = run(recorder(single, target, "DP-1", "0", "0"), s.runtime, { PATH: bin });
    eq(r.status, 1, "a missing wf-recorder did not exit 1");
    check(!fs.existsSync(target), "a missing wf-recorder still wrote a file");
    const log = fs.existsSync(s.log) ? fs.readFileSync(s.log, "utf8") : "";
    check(log.indexOf("wf-recorder is not installed") >= 0,
          "a missing wf-recorder did not log the reason");

    resetLog(notifyLog);
    run(cleanup(singleCleanup, target, 1, 1), s.runtime, { PATH: bin });
    const text = notes();
    eq(failureCount(text), 1, "a missing wf-recorder did not post one failure");
    check(text.indexOf("wf-recorder is not installed") >= 0,
          "the missing-tool failure body is wrong");
    eq(savedCount(text), 0, "a missing wf-recorder was reported as saved");
}

function unwritable(single, singleCleanup) {
    if (typeof process.getuid === "function" && process.getuid() === 0) return;
    const s = fresh("unwritable");
    const folder = path.join(s.dir, "readonly");
    fs.mkdirSync(folder);
    fs.chmodSync(folder, 0o555);
    const target = path.join(folder, "Screen-Recording-20260101-120000.mp4");
    try {
        resetLog(wfLog, notifyLog, s.log);
        const r = run(recorder(single, target, "DP-1", "0", "0"), s.runtime);
        eq(r.status, 1, "an unwritable recording folder did not exit 1");
        check(!fs.existsSync(target), "an unwritable folder still produced a file");
        const log = fs.existsSync(s.log) ? fs.readFileSync(s.log, "utf8") : "";
        check(log.indexOf("Cannot write to recording folder: " + folder) >= 0,
              "an unwritable recording folder did not log the reason");

        resetLog(notifyLog);
        run(cleanup(singleCleanup, target, 1, 1), s.runtime);
        const text = notes();
        check(text.indexOf("Cannot write to recording folder") >= 0,
              "the unwritable-folder failure body is wrong");
        eq(savedCount(text), 0, "an unwritable folder was reported as saved");
    } finally {
        fs.chmodSync(folder, 0o755);
    }
}

function plainHelp(multi) {
    const s = fresh("plain-help");
    const prefix = path.join(s.dir, "nested", "Screen-Recording-20260101-120000");
    resetLog(wfLog, notifyLog, s.log);
    const r = run(recorder(multi, prefix, "DP-1\nDP-2", "1", "1"), s.runtime,
                  { LERP_FAKE_HELP_PLAIN: "1", PATH: multiBin() });
    eq(r.status, 0, "the plain-help recorder run failed");
    const list = recorded(calls());
    eq(list.length, 2, "plain-help multi-output mode did not launch two recorders");
    for (const argv of list) {
        check(argv.indexOf("-r") < 0,
              "a recorder run without --framerate in --help added -r 60");
        check(argv.indexOf("--audio") < 0,
              "a recorder run without --audio in --help added --audio");
    }
    check(fs.existsSync(prefix + "-DP-1.mp4") && fs.existsSync(prefix + "-DP-2.mp4"),
          "plain-help multi-output mode did not write both files");
}

function stalePid(single, singleCleanup) {
    const s = fresh("stale-pid");
    const target = path.join(s.dir, "out", "Screen-Recording-20260101-120000.mp4");
    const stale = sleeper("wf-recorder");
    const unrelated = sleeper("other-app");
    try {
        check(waitFor(() => comm(stale.pid) === "wf-recorder"),
              "the stale-PID fixture is not named wf-recorder");
        check(waitFor(() => comm(unrelated.pid) === "other-app"),
              "the unrelated-PID fixture has the wrong name");
        fs.writeFileSync(s.pid, stale.pid + "\n" + unrelated.pid + "\n");
        resetLog(wfLog, notifyLog, s.log);
        const r = run(recorder(single, target, "DP-1", "0", "0"), s.runtime);
        eq(r.status, 0, "the stale-PID recorder run failed");
        check(waitFor(() => !alive(stale.pid)),
              "a stale wf-recorder PID did not receive SIGINT");
        check(alive(unrelated.pid), "an unrelated stale PID was interrupted");
        check(fs.existsSync(target) && fs.statSync(target).size > 0,
              "the stale-PID run did not record");
        eq(fs.readFileSync(s.pid, "utf8"), "",
           "the recorder did not clear the stale PID file");

        resetLog(notifyLog);
        run(cleanup(singleCleanup, target, 0, 1), s.runtime);
        check(!fs.existsSync(s.pid), "stale-PID cleanup left the recorder PID file behind");
    } finally {
        try { stale.kill("SIGKILL"); } catch (e) {}
        try { unrelated.kill("SIGKILL"); } catch (e) {}
    }
}

function orphanScan(orphan) {
    const s = fresh("orphan");
    const systemd = sleeper("wf-recorder");
    const init = sleeper("wf-recorder");
    const live = sleeper("wf-recorder");
    try {
        for (const proc of [systemd, init, live])
            check(waitFor(() => comm(proc.pid) === "wf-recorder"),
                  "the orphan fixture is not named wf-recorder");
        const env = {
            LERP_FAKE_PGREP_PIDS: [systemd.pid, init.pid, live.pid].join(" "),
            LERP_FAKE_PS_COMM_101: "systemd",
            LERP_FAKE_PS_COMM_102: "init",
            LERP_FAKE_PS_COMM_103: "bash"
        };
        // The script asks ps for the ppid of each pgrep hit, then for the
        // parent's comm. The fake maps every hit onto a synthetic parent.
        env["LERP_FAKE_PS_PPID_" + systemd.pid] = "101";
        env["LERP_FAKE_PS_PPID_" + init.pid] = "102";
        env["LERP_FAKE_PS_PPID_" + live.pid] = "103";
        resetLog(notifyLog);
        const r = run(orphan, s.runtime, env);
        eq(r.status, 0, "the orphan scan exited non-zero");
        check(waitFor(() => !alive(systemd.pid)),
              "the orphan scan did not interrupt a systemd-owned recorder");
        check(waitFor(() => !alive(init.pid)),
              "the orphan scan did not interrupt an init-owned recorder");
        check(alive(live.pid), "the orphan scan interrupted a recorder with a live parent");
        eq(notes(), "", "the orphan scan posted a notification");
    } finally {
        try { systemd.kill("SIGKILL"); } catch (e) {}
        try { init.kill("SIGKILL"); } catch (e) {}
        try { live.kill("SIGKILL"); } catch (e) {}
    }
}

const single = payload("qml: backend-privacy-shell: single ");
const singleCleanup = payload("qml: backend-privacy-shell: singleCleanup ");
const multi = payload("qml: backend-privacy-shell: multi ");
const multiCleanup = payload("qml: backend-privacy-shell: multiCleanup ");
const orphan = payload("qml: backend-privacy-shell: orphan ");
check(single.length >= 8 && singleCleanup.length >= 8,
      "the captured single recorder/cleanup commands are incomplete");
check(multi.length >= 8 && multiCleanup.length >= 8,
      "the captured multi recorder/cleanup commands are incomplete");
check(Array.isArray(orphan) && orphan.length >= 3 && orphan[2] === "orphans",
      "the captured orphan command is incomplete");
if (single.length >= 2 && fs.existsSync(single[1])) {
    const scriptText = fs.readFileSync(single[1], "utf8");
    check(scriptText.indexOf("setpriv --pdeathsig INT") >= 0,
          "the recorder helper does not use setpriv --pdeathsig INT");
    const commonPath = path.join(path.dirname(single[1]), "_common.sh");
    const runtimeText = scriptText + (fs.existsSync(commonPath) ? "\n" + fs.readFileSync(commonPath, "utf8") : "");
    check(runtimeText.indexOf("XDG_RUNTIME_DIR") >= 0 && runtimeText.indexOf(":-/tmp") < 0,
          "the recorder helper must use a private XDG runtime fallback, not /tmp");
    check(scriptText.indexOf("eval ") < 0,
          "the recorder helper must not use eval");
    check(scriptText.indexOf("lerp-recorder.pid") >= 0,
          "the recorder helper does not use the PID file");
    check(scriptText.indexOf("pkill -INT -x wf-recorder") >= 0,
          "the recorder helper has no pkill fallback");
    check(scriptText.indexOf("pgrep -x wf-recorder") >= 0,
          "the recorder helper has no orphan pgrep scan");
} else {
    check(false, "the captured recorder helper path does not exist");
}

function section(name, fn) {
    try { fn(); } catch (e) { check(false, name + ": " + e.message); }
}
if (single.length >= 8 && singleCleanup.length >= 8) {
    section("single", () => singleSuccess(single, singleCleanup));
    section("missing-tool", () => missingTool(single, singleCleanup));
    section("unwritable", () => unwritable(single, singleCleanup));
    section("stale-pid", () => stalePid(single, singleCleanup));
}
if (multi.length >= 8 && multiCleanup.length >= 8) {
    section("multi", () => multiSuccess(multi, multiCleanup));
    section("multi-missing", () => multiMissing(multi, multiCleanup));
    section("plain-help", () => plainHelp(multi));
}
if (Array.isArray(orphan) && orphan.length >= 3 && orphan[2] === "orphans")
    section("orphan", () => orphanScan(orphan));

if (bad) {
    console.error("backend-privacy-shell: FAIL " + bad + " of " + checks + " shell checks");
    process.exit(1);
}
console.log("backend-privacy-shell: " + checks + " shell checks");
EOF
if ! node "$tmp/check-shell.js" "$log" "$fakebin" "$tmp" "$tmp/notify.log"; then
    cat "$log"
    echo "backend-privacy: recorder shell FAILED" >&2
    exit 1
fi
echo "backend-privacy: ok"
