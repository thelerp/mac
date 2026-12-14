#!/bin/sh
# Offscreen behaviour test for lock/shell.qml.
#
# The real shell.qml runs beside stub Quickshell, Quickshell.Wayland,
# Quickshell.Io, Quickshell.Services.Pam, Quickshell.Hyprland and LockScreen
# modules (desktop/tests/qml-stubs-lock-core). The driver runs
# one scenario per qml6 process. Probe and sentinel commands are recorded, not
# run by QML. The recorded sentinel, media slot and runtime boot commands are
# replayed with sh in a temporary HOME, so their file effects are real.
# No compositor, PAM, qs, hyprctl, watchdog or lock screen is started.
set -eu
root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
lock=$root/lock
tests=$root/desktop/tests
stubs=$tests/qml-stubs-lock-core
driver=$tests/lock-core-driver.qml

qml=""
for c in qml6 /usr/lib/qt6/bin/qml6 qml /usr/lib/qt6/bin/qml; do
    if command -v "$c" >/dev/null 2>&1; then qml=$c; break; fi
done
[ -n "$qml" ] || { echo "lock-core: no Qt Quick runtime (skipped)"; exit 0; }
case "$(QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software "$qml" --version 2>&1 | head -1)" in
    *"6."*) ;;
    *) echo "lock-core: no Qt6 runtime (skipped)"; exit 0 ;;
esac
command -v node >/dev/null 2>&1 || { echo "lock-core: no node (skipped)"; exit 0; }

tmp=$(mktemp -d "${TMPDIR:-/tmp}/lerp-lock-core.XXXXXX")
trap 'rm -rf "$tmp"' EXIT INT TERM
HOME=$tmp/home
export HOME
mkdir -p "$HOME"
unset XDG_RUNTIME_DIR XDG_STATE_HOME XDG_CONFIG_HOME XDG_DATA_HOME
uid=$(id -u)

app=$tmp/app
mkdir -p "$app/testlib" "$app/Look"
ln -s "$root/surface" "$app/Look/Surface"
cp "$lock/shell.qml" "$lock/LockState.js" "$lock/LockSettings.js" "$lock/LockVariant.js" "$lock/LockAppearance.qml" "$app/"
cp -R "$stubs/." "$app/"
cp "$driver" "$app/lock-core-driver.qml"
# The stubs do not model Wayland attached properties or the grouped anchors of
# PanelWindow, so the copy renames them. The real shell.qml is otherwise used.
sed -i \
    -e 's/WlrLayershell\.layer:/wlrLayer:/' \
    -e 's/WlrLayershell\.namespace:/wlrNamespace:/' \
    -e 's/WlrLayershell\.keyboardFocus:/wlrKeyboardFocus:/' \
    -e '/^ *anchors\.\(top\|bottom\|left\|right\): true$/d' \
    "$app/shell.qml"

replay=$tmp/replay.js
cat >"$replay" <<'EOF'
const fs = require('fs');
const cp = require('child_process');
const [log, mode, arg] = process.argv.slice(2);
const calls = [];
for (const line of fs.readFileSync(log, 'utf8').split('\n')) {
  const m = /LOCKTEST (process|detached) (\[.*\])\s*$/.exec(line);
  if (m) calls.push({ kind: m[1], argv: JSON.parse(m[2]) });
}
const env = { PATH: process.env.PATH };
const run = argv => cp.spawnSync(argv[0], argv.slice(1), { env, encoding: 'utf8' });
if (mode === 'boot') {
  const call = calls.find(c => c.argv[3] === 'lerp-lock-boot');
  if (!call) { console.log('no boot call'); process.exit(1); }
  const argv = call.argv.slice();
  if (arg) argv[5] = arg;
  const r = run(argv);
  process.stdout.write(r.stdout);
  process.stderr.write(r.stderr);
  process.exit(r.status === 0 ? 0 : 1);
}
if (mode === 'settings') {
  const call = calls.find(c => c.argv[3] === 'lerp-lock-settings');
  if (!call) { console.log('no settings call'); process.exit(1); }
  const argv = call.argv.slice();
  if (arg) argv[4] = arg;
  argv[5] = '';
  argv[6] = '1';
  const r = run(argv);
  process.stdout.write(r.stdout);
  process.stderr.write(r.stderr);
  process.exit(r.status === 0 ? 0 : 1);
}
for (const c of calls.filter(c => (c.kind === 'detached' || c.kind === 'process') && c.argv[3] === mode)) {
  const r = run(c.argv);
  console.log('replay-status ' + r.status + ' ' + c.argv[5]);
}
EOF

F_ENV=""
F_SCREENS=""
F_FOCUSED=""
F_BOOT=""
F_PAM=""
F_CAPS=""
name=""
log=""
croot=""
status=0
failed=0
checks=0

# Sets the per-case runtime tree and the default fixture for a case.
begin() {
    name=$1
    log=$tmp/$1.log
    croot=$tmp/$1
    rundir=$croot/run
    rm -rf "$croot"
    mkdir -p "$rundir"
    chmod 700 "$rundir"
    F_ENV="{ HOME: \"$HOME\" }"
    F_SCREENS='[{ name: "DP-1" }]'
    F_FOCUSED='"DP-1"'
    F_BOOT="\"$rundir\\n0\\n\""
    F_PAM='{ start: true, result: "success" }'
    F_CAPS=false
}

fail() {
    echo "lock-core: $name: $1" >&2
    failed=1
}

write_fixture() {
    cat >"$app/testlib/Fixture.js" <<EOF
var fixture = {
    scenario: "$1",
    env: $F_ENV,
    screens: $F_SCREENS,
    focused: $F_FOCUSED,
    pam: $F_PAM,
    out: {
        "lerp-lock-boot": $F_BOOT,
        "lerp-lock-wallpaper": "/w.png\n/w.mp4\n",
        "lerp-lock-settings": 'Test User\n/nonexistent/face\n80\neth\nbottom\nsnd\ntrue\nfalse\nde\n{"f":"rounded"}\nlerp\n{"fontFamily":"Open Runde"}\non',
        "lerp-lock-caps": "$F_CAPS"
    }
};
EOF
}

# Runs the driver scenario $1 and checks the log for QML errors and check failures.
# $2 is "end" when the driver must reach its last step, or "quit" when the shell
# must quit by itself first.
go() {
    write_fixture "$1"
    status=0
    env -i HOME="$HOME" PATH="$PATH" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
        QT_ASSUME_STDERR_HAS_CONSOLE=1 QML_IMPORT_PATH="$app" \
        timeout 60 "$qml" -I "$app" "$app/lock-core-driver.qml" >"$log" 2>&1 || status=$?
    if grep -Eq 'TypeError|ReferenceError|SyntaxError|is not defined|Unable to assign|Unable to create|Cannot assign|Cannot read property|Invalid attached|Binding loop|Cannot anchor|Unknown property' "$log"; then
        cat "$log" >&2
        fail "QML errors"
        return 0
    fi
    if grep -q 'LOCKTEST FAIL' "$log"; then
        grep 'LOCKTEST FAIL' "$log" >&2
        fail "check failures"
    fi
    if [ "$status" -ne 0 ]; then
        cat "$log" >&2
        fail "qml6 exited with $status"
    fi
    grep -q 'LOCKTEST done' "$log" || fail "no completion line"
    if [ "${2:-end}" = end ]; then
        grep -q 'LOCKTEST reached end' "$log" || fail "the shell quit before the last step"
    fi
    passes=$(sed -n 's/.*LOCKTEST summary pass=\([0-9]*\) fail=.*/\1/p' "$log")
    checks=$((checks + ${passes:-0}))
    return 0
}

expect_log() {
    if ! grep -qF -- "$1" "$log"; then
        fail "missing log line: $1"
    fi
}

no_log() {
    if grep -qF -- "$1" "$log"; then
        fail "unexpected log line: $1"
    fi
}

# Replays the sentinel commands and checks the file they leave: present (regular,
# mode 600), absent, or none (no sentinel command was ever issued).
expect_sentinel() {
    count=$(grep -cF '"lerp-lock-sentinel"' "$log" || true)
    if [ "$1" = none ]; then
        [ "$count" -eq 0 ] || fail "sentinel commands issued: $count"
        return 0
    fi
    [ "$count" -ge 1 ] || fail "no sentinel command"
    replays=$(node "$replay" "$log" lerp-lock-sentinel)
    if printf '%s\n' "$replays" | grep -qv '^replay-status 0 '; then
        printf '%s\n' "$replays" >&2
        fail "sentinel command failed"
    fi
    file=$rundir/lerp-lock/locked
    case $1 in
    present)
        if [ ! -f "$file" ] || [ -L "$file" ]; then fail "sentinel missing"; fi
        mode=$(stat -c %a "$file" 2>/dev/null || echo none)
        [ "$mode" = 600 ] || fail "sentinel mode is $mode, want 600"
        ;;
    absent)
        [ ! -e "$file" ] && [ ! -L "$file" ] || fail "sentinel still present"
        ;;
    esac
}

# ── lock lifecycle and PAM ─────────────────────────────────────────────────
begin lock-unlock
go lock-unlock quit
expect_sentinel absent

begin pam-failed
F_PAM='{ start: true, result: "failed" }'
go pam-failed
expect_sentinel present

begin pam-maxtries
F_PAM='{ start: true, result: "maxtries" }'
go pam-maxtries
expect_sentinel present

begin pam-error
F_PAM='{ start: true, result: "error" }'
go pam-error
expect_sentinel present

begin pam-start-fails
F_PAM='{ start: false, result: "success" }'
go pam-start-fails
expect_sentinel present

begin empty-password
F_PAM='{ start: true, prompts: [{ message: "Password: ", responseRequired: true, responseVisible: false }], result: "success" }'
go empty-password
expect_sentinel present

begin empty-submit-passwordless
F_PAM='{ start: true, prompts: [{ message: "Place your finger on the reader", responseRequired: false }], result: "success" }'
go empty-submit-passwordless
expect_sentinel present

begin pam-2fa
F_PAM='{ start: true, prompts: [{ message: "Password: ", responseRequired: true, responseVisible: false }, { message: "Verification code: ", responseRequired: true, responseVisible: true }], result: "success" }'
go pam-2fa
expect_sentinel present

begin pam-2fa-failed
F_PAM='{ start: true, prompts: [{ message: "Password: ", responseRequired: true, responseVisible: false }, { message: "Verification code: ", responseRequired: true, responseVisible: true }], result: "failed" }'
go pam-2fa-failed
expect_sentinel present

# ── D1: no false busy ──────────────────────────────────────────────────────
begin denied-grace
go denied-grace
expect_log '[lock] session lock not granted: ready for retry'
expect_sentinel absent

begin secure-early
go secure-early
expect_sentinel present

begin lost-lock
go lost-lock quit
expect_log '[lock] lost the session lock: quitting'
expect_sentinel present

begin regrant
go regrant
expect_sentinel present

# ── D2: preview and daemon only in debug mode ─────────────────────────────
begin daemon-debug
F_ENV="{ HOME: \"$HOME\", LERP_LOCK_DEBUG: \"1\", LERP_LOCK_DAEMON: \"1\" }"
go daemon-debug
expect_sentinel present

begin daemon-alone
F_ENV="{ HOME: \"$HOME\", LERP_LOCK_DAEMON: \"1\" }"
go daemon-alone
expect_log '[lock] ignoring LERP_LOCK_DAEMON: LERP_LOCK_DEBUG is not 1'
expect_sentinel present

begin preview-debug
F_ENV="{ HOME: \"$HOME\", LERP_LOCK_DEBUG: \"1\", LERP_LOCK_PREVIEW: \"1\", LERP_LOCK_PREVIEW_KB: \"1\", LERP_LOCK_TEST_MORPH: \"1\", LERP_LOCK_CLOCK: '{\"f\":\"serif\"}', LERP_LOCK_NP: \"lyrics\", LERP_LOCK_ART: \"1\" }"
F_SCREENS='[{ name: "DP-1" }, { name: "DP-2" }]'
F_FOCUSED='"DP-2"'
go preview-debug quit
no_log 'ignoring'
expect_sentinel none

begin preview-refused
F_ENV="{ HOME: \"$HOME\", LERP_LOCK_DEBUG: \"1\", LERP_LOCK_PREVIEW: \"1\" }"
F_BOOT="\"$croot/run\\n1\\n\""
go preview-refused
expect_log '[lock] preview refused: a lock is already owed'
expect_sentinel present

begin env-ignored
F_ENV="{ HOME: \"$HOME\", LERP_LOCK_PREVIEW: \"1\", LERP_LOCK_DAEMON: \"1\", LERP_LOCK_PREVIEW_KB: \"1\", LERP_LOCK_ART: \"1\", LERP_LOCK_CLOCK: '{\"f\":\"serif\"}' }"
go env-ignored
expect_log '[lock] ignoring LERP_LOCK_PREVIEW: LERP_LOCK_DEBUG is not 1'
expect_log '[lock] ignoring LERP_LOCK_DAEMON: LERP_LOCK_DEBUG is not 1'
expect_log '[lock] ignoring LERP_LOCK_CLOCK: LERP_LOCK_DEBUG is not 1'
expect_sentinel present

# ── IPC-visible probes, caps lock, media slot and primary monitor ─────────
begin no-runtime-dir
F_BOOT='"\n0\n"'
go no-runtime-dir
expect_log '[lock] no safe runtime dir: crash recovery disabled'
expect_sentinel none

begin media-caps
F_CAPS=true
go media-caps
replays=$(node "$replay" "$log" lerp-lock-media-slot)
[ "$replays" = 'replay-status 0 top' ] || fail "media slot replay: $replays"
grep -q '"mediaSlot": "top"' "$HOME/.config/lerp/lock/settings.json" || fail "settings.json does not hold the media slot"
rm -rf "$HOME/.config/lerp"
expect_sentinel present

begin primary-focus
F_SCREENS='[{ name: "DP-1" }, { name: "DP-2" }]'
F_FOCUSED=null
go primary-focus
expect_sentinel present

begin primary-unplug
F_SCREENS='[{ name: "DP-1" }, { name: "DP-2" }]'
F_FOCUSED='"DP-2"'
go primary-unplug
expect_sentinel present

begin pam-timeout
F_PAM='{ start: true, result: "hang" }'
go pam-timeout
expect_sentinel present

# ── D3: runtime directory without a /tmp fallback ─────────────────────────
# Each boot run replaces /run/user with a test path, so the real one is never read.
d=$tmp/d3
mkdir -p "$d/run-user/$uid" "$d/home" "$d/home-b" "$d/home-c/.local/state" "$d/xdg777" "$d/xdg700"
chmod 700 "$d/run-user/$uid" "$d/xdg700"
chmod 777 "$d/xdg777" "$d/home-c/.local/state"
ln -s "$d/xdg700" "$d/xdglink"

# $1 case, $2 expected runtime dir ("" for none), $3 base override, $4 HOME, $5 extra env text.
boot_case() {
    begin "$1"
    F_ENV="{ HOME: \"$4\"$5 }"
    go boot-only
    got=$(node "$replay" "$log" boot "$3") || fail "boot resolver failed"
    first=$(printf '%s\n' "$got" | sed -n 1p)
    second=$(printf '%s\n' "$got" | sed -n 2p)
    [ "$first" = "$2" ] || fail "runtime dir is '$first', want '$2'"
    [ "$second" = 0 ] || fail "sentinel flag is '$second', want 0"
}

boot_case d3-base-user "$d/run-user/$uid" "$d/run-user" "$d/home" ""
boot_case d3-state-dir "$d/home-b/.local/state/lerp/run" "$d/none" "$d/home-b" ""
boot_case d3-world-writable-state "" "$d/none" "$d/home-c" ""
boot_case d3-xdg-world-writable "$d/run-user/$uid" "$d/run-user" "$d/home" ", XDG_RUNTIME_DIR: \"$d/xdg777\""
boot_case d3-xdg-chosen "$d/xdg700" "$d/run-user" "$d/home" ", XDG_RUNTIME_DIR: \"$d/xdg700\""
boot_case d3-xdg-relative "$d/run-user/$uid" "$d/run-user" "$d/home" ", XDG_RUNTIME_DIR: \"relative/dir\""
boot_case d3-xdg-symlink "$d/run-user/$uid" "$d/run-user" "$d/home" ", XDG_RUNTIME_DIR: \"$d/xdglink\""

mode=$(stat -c %a "$d/home-b/.local/state/lerp/run")
[ "$mode" = 700 ] || fail "state run dir mode is $mode, want 700"
[ ! -e "$d/home-c/.local/state/lerp" ] || fail "world-writable state dir got a lerp subdirectory"

# The sentinel path: created 0600, refused over a directory, and an owned symlink is replaced.
begin sentinel-create
rundir=$d/s/run
F_BOOT="\"$rundir\\n0\\n\""
mkdir -p "$rundir"
chmod 700 "$rundir"
go boot-only
expect_sentinel present

begin sentinel-refused
rundir=$d/s2/run
F_BOOT="\"$rundir\\n0\\n\""
mkdir -p "$rundir/lerp-lock/locked"
chmod 700 "$rundir" "$rundir/lerp-lock"
go boot-only
replays=$(node "$replay" "$log" lerp-lock-sentinel)
if printf '%s\n' "$replays" | grep -q '^replay-status 0 '; then
    fail "sentinel was written over a directory"
fi

begin sentinel-symlink
rundir=$d/s3/run
F_BOOT="\"$rundir\\n0\\n\""
mkdir -p "$rundir/lerp-lock"
chmod 700 "$rundir" "$rundir/lerp-lock"
ln -s "$d/s3/target" "$rundir/lerp-lock/locked"
go boot-only
expect_sentinel present
[ ! -e "$d/s3/target" ] || fail "sentinel followed a symlink"

# Schema v1 config.power/config.system and compositor-authenticated startup without WAYLAND_DISPLAY.
begin compositor-auth
F_ENV="{ HOME: \"$HOME\", LERP_LOCK_COMPOSITOR_AUTH: \"1\", LERP_LOCK_DEBUG: \"1\", LERP_LOCK_PREVIEW: \"1\" }"
go boot-only
expect_sentinel present

if command -v jq >/dev/null 2>&1; then
    v1_cfg=$d/cfg-v1
    mkdir -p "$v1_cfg/lerp"
    cat >"$v1_cfg/lerp/config.json" <<'JSON'
{
  "_version": 1,
  "bar": { "use24h": false, "uiScaleAuto": true, "uiScaleManual": 1 },
  "power": {
    "lockArtBackground": false,
    "lockShowMedia": false,
    "lockAllowControls": true,
    "lockClockFont": "serif",
    "lockClockWeight": 400,
    "lockClockMaterial": "solid",
    "lockClockDate": "short",
    "lockClockIntensity": 0.25,
    "lockClockTint": "#112233"
  },
  "system": { "uiSounds": false, "language": "ru" },
  "appearance": { "variant": "mac" }
}
JSON
    out=$(node "$replay" "$log" settings "$v1_cfg") || fail "settingsScript (v1) failed"
    [ "$(printf '%s\n' "$out" | sed -n 6p)" = "-" ] || fail "settingsScript (v1) uiSounds wrong"
    [ "$(printf '%s\n' "$out" | sed -n 7p)" = "false" ] || fail "settingsScript (v1) lockArtBackground wrong"
    [ "$(printf '%s\n' "$out" | sed -n 8p)" = "false" ] || fail "settingsScript (v1) use24h wrong"
    [ "$(printf '%s\n' "$out" | sed -n 9p)" = "ru" ] || fail "settingsScript (v1) language wrong"
    ck=$(printf '%s\n' "$out" | sed -n 10p)
    printf '%s' "$ck" | jq -e '.f == "serif" and .w == 400 and .m == "solid" and .d == "short" and .i == 0.25 and .c == "#112233"' >/dev/null \
        || fail "settingsScript (v1) lockClock JSON wrong: $ck"
    [ "$(printf '%s\n' "$out" | sed -n 15p)" = "false" ] || fail "settingsScript (v1) lockShowMedia wrong"
    [ "$(printf '%s\n' "$out" | sed -n 16p)" = "true" ] || fail "settingsScript (v1) lockAllowControls wrong"
fi

if [ "$failed" -ne 0 ]; then
    echo "lock-core: FAILED" >&2
    exit 1
fi
echo "lock-core: ok ($checks checks)"
