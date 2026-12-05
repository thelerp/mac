#!/bin/sh
# Offline test for lerp-plugin clone/restore and install-time validation.
# Everything lives under a temporary HOME / XDG_CONFIG_HOME / LERP_DIR; the
# real ~/.config/lerp is never touched and no network or qs is used.
set -eu
cd "$(dirname "$0")/.."

repo=$(CDPATH='' cd -- "../../.." 2>/dev/null && pwd || true)
lerp_dir=${repo:+$repo/../lerp}
if [ -n "${LERP_DIR:-}" ] && [ ! -d "$LERP_DIR/plugins/builtin" ] && [ ! -f "$LERP_DIR/shell.qml" ]; then
  lerp_dir=$LERP_DIR
fi
dev=${LERP_DEV:-}
if [ -z "$dev" ] && command -v lerp-dev >/dev/null 2>&1; then
  dev=$(command -v lerp-dev)
fi
if [ -z "$dev" ] && [ -n "$repo" ] && [ -x "$repo/build/tools/lerp-dev" ]; then
  dev=$repo/build/tools/lerp-dev
fi
if [ -z "$dev" ] && [ -n "$lerp_dir" ] && [ -x "$lerp_dir/build/tools/lerp-dev" ]; then
  dev=$lerp_dir/build/tools/lerp-dev
fi
if [ -z "$dev" ] || [ ! -x "$dev" ]; then
  echo "SKIP: plugin-cli: lerp-dev not found (set LERP_DEV or LERP_DIR)"
  exit 0
fi
export LERP_DEV="$dev"

tmp=$(mktemp -d "${TMPDIR:-/tmp}/lerp-plugin-cli.XXXXXX")
trap 'rm -rf "$tmp"' EXIT INT TERM

export HOME="$tmp/home"
export XDG_CONFIG_HOME="$tmp/config"
export XDG_CACHE_HOME="$tmp/cache"
export LERP_DIR="$tmp/shell"
export USER=tester
export LERP_PLUGIN_ALLOW_LOCAL=1

mkdir -p "$HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$tmp/bin" \
         "$LERP_DIR/plugins/builtin"

# A fake Quickshell that implements the config IPC against the temporary file.
# The CLI must never write config.json itself; this stands in for the running
# shell's single writer while keeping the test offline.
cat >"$tmp/bin/qs" <<'SH'
#!/bin/sh
[ "${1:-}" = "-c" ] && [ "${2:-}" = "Lerp" ] && shift 2
[ "${1:-}" = "ipc" ] || exit 1
case "${2:-}" in
    show) exit 0 ;;
    call) ;;
    *) exit 1 ;;
esac
target=${3:-}; fn=${4:-}; shift 4
cfg="${XDG_CONFIG_HOME}/lerp/config.json"
case "$target:$fn" in
    config:getSection)
        if [ -f "$cfg" ]; then jq -c --arg s "$1" '.[$s] // {}' "$cfg"; else echo '{}'; fi
        ;;
    config:patch)
        mkdir -p "$(dirname "$cfg")"
        [ -f "$cfg" ] || echo '{}' >"$cfg"
        tmp=$(mktemp "$(dirname "$cfg")/.config.XXXXXX")
        jq --arg s "$1" --argjson patch "$2" '.[$s] = ((.[$s] // {}) + $patch)' "$cfg" >"$tmp" \
            && mv "$tmp" "$cfg"
        ;;
    *) exit 1 ;;
esac
SH
chmod +x "$tmp/bin/qs"
export PATH="$tmp/bin:$PATH"

core_dir=${LERP_CORE_DIR:-${repo:+$repo/../core}}
cli="$core_dir/bin/lerp-plugin"
config="$XDG_CONFIG_HOME/lerp/config.json"
plugins="$XDG_CONFIG_HOME/lerp/plugins"

# Removal accepts broken plugin directories, but never a path outside the
# plugin root or a symlink to a directory owned by the user.
mkdir -p "$plugins" "$tmp/keep/.git" "$tmp/outside/.git"
ln -s "$tmp/outside" "$plugins/link.plugin"
if "$cli" remove "$tmp/keep" >/dev/null 2>&1; then
  echo "absolute plugin removal was accepted" >&2; exit 1
fi
if "$cli" remove ../../../keep >/dev/null 2>&1; then
  echo "parent traversal in plugin removal was accepted" >&2; exit 1
fi
if "$cli" remove link.plugin >/dev/null 2>&1; then
  echo "symlink plugin removal was accepted" >&2; exit 1
fi
[ -d "$tmp/keep/.git" ] && [ -d "$tmp/outside/.git" ] || {
  echo "plugin removal touched a directory outside the plugin root" >&2; exit 1
}

# A failed update may roll back with git reset; never discard local edits.
# The clone tracks a remote whose branch has moved on in another file, so an
# update that skipped the dirty guard would pull successfully instead of
# failing for lack of a remote.
dirty_origin="$tmp/origin-dirty.git"
git init -q --bare "$dirty_origin"
dirty_seed="$tmp/seed-dirty"
mkdir -p "$dirty_seed"
git -C "$dirty_seed" init -q
git -C "$dirty_seed" config user.name Test
git -C "$dirty_seed" config user.email test@example.invalid
printf '%s\n' '{"id":"test.dirty"}' > "$dirty_seed/manifest.json"
git -C "$dirty_seed" add manifest.json
git -C "$dirty_seed" commit -qm initial
git -C "$dirty_seed" push -q "$dirty_origin" HEAD:refs/heads/main
dirty="$plugins/test.dirty"
git clone -q -b main "$dirty_origin" "$dirty"
git -C "$dirty" config user.name Test
git -C "$dirty" config user.email test@example.invalid
printf '%s\n' 'newer upstream file' > "$dirty_seed/NEWS.md"
git -C "$dirty_seed" add NEWS.md
git -C "$dirty_seed" commit -qm newer
git -C "$dirty_seed" push -q "$dirty_origin" HEAD:refs/heads/main
dirty_head=$(git -C "$dirty" rev-parse HEAD)
[ "$dirty_head" != "$(git -C "$dirty_origin" rev-parse refs/heads/main)" ] || {
  echo "dirty fixture has no newer upstream commit" >&2; exit 1
}
printf '%s\n' '{"id":"test.dirty","local":true}' > "$dirty/manifest.json"
if "$cli" update test.dirty >"$tmp/dirty.log" 2>&1; then
  echo "dirty plugin update was accepted" >&2; exit 1
fi
grep -q 'test.dirty: update skipped (working tree is dirty or unreadable)' "$tmp/dirty.log" || {
  echo "dirty plugin update gave no dirty diagnostic:" >&2
  cat "$tmp/dirty.log" >&2
  exit 1
}
grep -q '"local":true' "$dirty/manifest.json" || {
  echo "plugin update discarded a local edit" >&2; exit 1
}
[ "$(git -C "$dirty" rev-parse HEAD)" = "$dirty_head" ] || {
  echo "dirty plugin update moved HEAD" >&2; exit 1
}
[ ! -e "$dirty/NEWS.md" ] || {
  echo "dirty plugin update pulled over a local edit" >&2; exit 1
}
rm -rf "$dirty" "$dirty_seed" "$dirty_origin"

fail() {
  echo "$1" >&2
  shift
  if [ "$#" -gt 0 ]; then
    cat "$1" >&2
  fi
  exit 1
}

# --- a temporary built-in plugin -------------------------------------------

builtin="$LERP_DIR/plugins/builtin/lerp.clock"
mkdir -p "$builtin"
cat >"$builtin/manifest.json" <<'JSON'
{
  "schemaVersion": 1,
  "apiVersion": 1,
  "id": "lerp.clock",
  "name": "Clock",
  "version": "1.0.0",
  "kinds": ["bar-widget"],
  "entryPoints": { "barWidget": "BarWidget.qml" }
}
JSON
cat >"$builtin/BarWidget.qml" <<'QML'
import QtQuick
Item { }
QML

# A required built-in row: the JSON list must expose the flag so the Settings
# page can keep it out of the Remove/Update actions.
required="$LERP_DIR/plugins/builtin/lerp.required"
mkdir -p "$required"
cat >"$required/manifest.json" <<'JSON'
{
  "schemaVersion": 1,
  "apiVersion": 1,
  "id": "lerp.required",
  "name": "Required",
  "version": "1.0.0",
  "kinds": ["bar-widget"],
  "entryPoints": { "barWidget": "BarWidget.qml" },
  "required": true
}
JSON
cp "$builtin/BarWidget.qml" "$required/BarWidget.qml"

# --- 1. clone disables the source, enables the clone, records provenance ---

# Seed the source's placement: the clone must keep it (moved to the clone id).
mkdir -p "$(dirname "$config")"
cat >"$config" <<'JSON'
{
  "_version": 1,
  "plugins": {
    "enabled": [],
    "disabled": [],
    "placements": [{ "id": "lerp.clock", "section": "left", "index": 4 }]
  }
}
JSON

"$cli" clone lerp.clock >"$tmp/clone.out" 2>&1 \
  || fail "clone failed:" "$tmp/clone.out"
grep -q 'cloned lerp.clock -> tester.clock' "$tmp/clone.out" \
  || fail "clone did not report the expected id:" "$tmp/clone.out"
clone_dir="$plugins/tester.clock"
[ -f "$clone_dir/manifest.json" ] || fail "clone folder was not created"
jq -e '.id == "tester.clock" and .clonedFrom == "lerp.clock"
       and .cloneRestoresSource == true and .defaultEnabled == true' \
    "$clone_dir/manifest.json" >/dev/null || fail "clone manifest changed"
jq -e '.plugins.enabled | index("tester.clock") != null' "$config" >/dev/null ||
    fail "clone was not enabled"
jq -e '.plugins.disabled | index("lerp.clock") != null' "$config" >/dev/null ||
    fail "clone did not disable the source"
jq -e '[.plugins.placements[] | select(.id == "tester.clock")]
       == [{"id": "tester.clock", "section": "left", "index": 4}]' "$config" >/dev/null ||
    fail "clone placement changed"

# --- 2. removing the clone re-enables the source ---------------------------

"$cli" remove tester.clock >"$tmp/remove.out" 2>&1 \
  || fail "remove failed:" "$tmp/remove.out"
grep -q 'restored lerp.clock' "$tmp/remove.out" \
  || fail "remove did not restore the source:" "$tmp/remove.out"
[ ! -e "$clone_dir" ] || fail "clone folder still exists after remove"
jq -e '(.plugins.disabled | index("lerp.clock") == null)
       and (.plugins.enabled | index("tester.clock") == null)' "$config" >/dev/null ||
    fail "remove did not restore the state"

# --- 2b. clone sanitises usernames that are not valid manifest segments ----

weather="$LERP_DIR/plugins/builtin/lerp.weather"
mkdir -p "$weather"
cat >"$weather/manifest.json" <<'JSON'
{
  "schemaVersion": 1,
  "apiVersion": 1,
  "id": "lerp.weather",
  "name": "Weather",
  "version": "1.0.0",
  "kinds": ["bar-widget"],
  "entryPoints": { "barWidget": "BarWidget.qml" }
}
JSON
cat >"$weather/BarWidget.qml" <<'QML'
import QtQuick
Item { }
QML
env USER='John_Doe' "$cli" clone lerp.weather >"$tmp/clone-user.out" 2>&1 \
  || fail "clone failed for an underscored username:" "$tmp/clone-user.out"
grep -q 'cloned lerp.weather -> john-doe.weather' "$tmp/clone-user.out" \
  || fail "clone did not sanitise the username prefix:" "$tmp/clone-user.out"
[ -f "$plugins/john-doe.weather/manifest.json" ] \
  || fail "sanitised clone folder was not created"
jq -e '.id == "john-doe.weather"' "$plugins/john-doe.weather/manifest.json" >/dev/null ||
    fail "sanitised clone id changed"

# --- helpers for temp git plugins ------------------------------------------

make_repo() {
  dir=$1
  mkdir -p "$dir"
  git -C "$dir" init -q
  git -C "$dir" add -A
  git -C "$dir" -c user.name=local -c user.email=local@localhost \
      commit -qm init
}

good_manifest() {
  cat <<JSON
{
  "schemaVersion": 1,
  "apiVersion": 1,
  "id": "$1",
  "name": "Example",
  "version": "1.0.0",
  "kinds": ["bar-widget"],
  "entryPoints": { "barWidget": "Bar.qml" },
  "capabilities": ["network"]
}
JSON
}

# --- 3. add fails when an entry point is missing ---------------------------

missing_repo="$tmp/repo-missing"
mkdir -p "$missing_repo"
good_manifest org.example.missing >"$missing_repo/manifest.json"
make_repo "$missing_repo"
if "$cli" add "file://$missing_repo" --yes >"$tmp/missing.out" 2>&1; then
  fail "add accepted a plugin with a missing entry point:" "$tmp/missing.out"
fi
grep -q 'entry point not found' "$tmp/missing.out" \
  || fail "add did not name the missing entry point:" "$tmp/missing.out"
grep -q 'Requested capabilities: network' "$tmp/missing.out" \
  || fail "add did not name the requested capabilities:" "$tmp/missing.out"
[ ! -e "$plugins/org.example.missing" ] \
  || fail "a rejected plugin was moved into the user plugin root"
[ ! -e "$plugins/.staging" ] \
  || fail "a rejected plugin left its staging clone behind"

# --- 4. add fails when the plugin folder contains a symlink ----------------

symlink_repo="$tmp/repo-symlink"
mkdir -p "$symlink_repo"
good_manifest org.example.symlink >"$symlink_repo/manifest.json"
cat >"$symlink_repo/Bar.qml" <<'QML'
import QtQuick
Item { }
QML
ln -s /etc/passwd "$symlink_repo/escape"
make_repo "$symlink_repo"
if "$cli" add "file://$symlink_repo" --yes >"$tmp/symlink.out" 2>&1; then
  fail "add accepted a plugin containing a symlink:" "$tmp/symlink.out"
fi
grep -q 'symlink in plugin folder: escape' "$tmp/symlink.out" \
  || fail "add did not report the symlink:" "$tmp/symlink.out"
[ ! -e "$plugins/org.example.symlink" ] \
  || fail "a rejected plugin was moved into the user plugin root"

# --- 5. a good plugin installs, and a duplicate id is refused --------------

good_repo="$tmp/repo-good"
mkdir -p "$good_repo"
good_manifest org.example.good >"$good_repo/manifest.json"
cat >"$good_repo/Bar.qml" <<'QML'
import QtQuick
Item { }
QML
make_repo "$good_repo"
"$cli" add "file://$good_repo" --yes >"$tmp/good.out" 2>&1 \
  || fail "add rejected a valid plugin:" "$tmp/good.out"
[ -f "$plugins/org.example.good/manifest.json" ] \
  || fail "valid plugin was not installed"

# Every git install records the exact commit it landed on.
head=$(git -C "$good_repo" rev-parse HEAD)
[ "$(jq -r '.rev' "$plugins/org.example.good/.installed-rev.json")" = "$head" ] ||
    fail "installed revision pin changed"
jq -e '.url | startswith("file://")' "$plugins/org.example.good/.installed-rev.json" >/dev/null ||
    fail "installed URL pin changed"
"$cli" list --json >"$tmp/list-rev.json" 2>&1
grep -q '"rev"' "$tmp/list-rev.json" || fail "plugin list has no revision pin"
jq -e 'map(select(.id == "org.example.good"))[0].git == true' "$tmp/list-rev.json" >/dev/null ||
    fail "list git flag changed"
jq -e 'map(select(.id == "lerp.clock"))[0] | .git == false and .required == false' "$tmp/list-rev.json" >/dev/null ||
    fail "list built-in flags changed"
jq -e 'map(select(.id == "lerp.required"))[0].required == true' "$tmp/list-rev.json" >/dev/null ||
    fail "list required flag changed"

pinned_repo="$tmp/repo-pinned"
mkdir -p "$pinned_repo"
good_manifest org.example.pinned >"$pinned_repo/manifest.json"
cp "$good_repo/Bar.qml" "$pinned_repo/Bar.qml"
make_repo "$pinned_repo"
pinned_old=$(git -C "$pinned_repo" rev-parse HEAD)
printf '%s\n' 'newer default-branch tip' > "$pinned_repo/NEWS.md"
git -C "$pinned_repo" add NEWS.md
git -C "$pinned_repo" -c user.name=local -c user.email=local@localhost \
    commit -qm newer
[ "$(git -C "$pinned_repo" rev-parse HEAD)" != "$pinned_old" ] \
  || fail "pinned fixture did not gain a newer commit"
"$cli" add "file://$pinned_repo" --rev "$pinned_old" --yes >"$tmp/pinned.out" 2>&1 \
  || fail "add --rev rejected a valid commit:" "$tmp/pinned.out"
[ "$(jq -r '.rev' "$plugins/org.example.pinned/.installed-rev.json")" = "$pinned_old" ] ||
    fail "pinned revision was not recorded"
[ "$(git -C "$plugins/org.example.pinned" rev-parse HEAD)" = "$pinned_old" ] \
  || fail "add --rev did not check out the requested older commit"
[ ! -e "$plugins/org.example.pinned/NEWS.md" ] \
  || fail "add --rev installed the default-branch tip"

duplicate_repo="$tmp/repo-duplicate"
mkdir -p "$duplicate_repo"
good_manifest org.example.good >"$duplicate_repo/manifest.json"
cp "$good_repo/Bar.qml" "$duplicate_repo/Bar.qml"
make_repo "$duplicate_repo"
if "$cli" add "file://$duplicate_repo" --yes >"$tmp/duplicate.out" 2>&1; then
  fail "add accepted a duplicate plugin id:" "$tmp/duplicate.out"
fi
grep -q 'duplicate plugin id already installed: org.example.good' \
      "$tmp/duplicate.out" \
  || fail "add did not report the duplicate id:" "$tmp/duplicate.out"

# --expect-id pins the manifest id the catalog advertised: a mismatch exits 1
# and installs nothing; a match installs as usual.
expect_repo="$tmp/repo-expect"
mkdir -p "$expect_repo"
good_manifest org.example.expect >"$expect_repo/manifest.json"
cp "$good_repo/Bar.qml" "$expect_repo/Bar.qml"
make_repo "$expect_repo"
if "$cli" add "file://$expect_repo" --expect-id org.example.other --yes >"$tmp/expect.out" 2>&1; then
  fail "add accepted a manifest id that differs from --expect-id:" "$tmp/expect.out"
fi
grep -q 'does not match the expected id org.example.other; nothing installed' "$tmp/expect.out" \
  || fail "add did not explain the --expect-id mismatch:" "$tmp/expect.out"
[ ! -e "$plugins/org.example.expect" ] && [ ! -e "$plugins/org.example.other" ] \
  || fail "an --expect-id mismatch still installed a plugin"
[ ! -e "$plugins/.staging/clone" ] || fail "an --expect-id mismatch left its staging clone"
"$cli" add "file://$expect_repo" --expect-id org.example.expect --yes >"$tmp/expect-ok.out" 2>&1 \
  || fail "add rejected a matching --expect-id:" "$tmp/expect-ok.out"
[ -f "$plugins/org.example.expect/manifest.json" ] || fail "a matching --expect-id did not install"
rm -rf "$plugins/org.example.expect"

# --- 6. validate accepts a good plugin and rejects the bad ones ------------

"$cli" validate "$good_repo" >"$tmp/validate.out" 2>&1 \
  || fail "validate rejected a good plugin:" "$tmp/validate.out"
grep -q '^ok: org.example.good 1.0.0' "$tmp/validate.out" \
  || fail "validate did not report the good plugin:" "$tmp/validate.out"
if "$cli" validate "$symlink_repo" >"$tmp/validate-bad.out" 2>&1; then
  fail "validate accepted a symlinked plugin:" "$tmp/validate-bad.out"
fi
grep -q 'symlink in plugin folder: escape' "$tmp/validate-bad.out" \
  || fail "validate did not report the symlink:" "$tmp/validate-bad.out"

# --- 6b. validate discovers built-ins from the checkout ---------------------
# When run as ./bin/lerp-plugin, the CLI must resolve plugins/builtin beside
# the executable even without LERP_DIR. Otherwise every built-in is rejected
# for using the reserved lerp. namespace.
checkout_builtin="$core_dir/qml/LerpCore/plugins/builtin/lerp.clock"
env -u LERP_DIR "$cli" validate "$checkout_builtin" >"$tmp/validate-builtin.out" 2>&1 \
  || fail "validate rejected a checkout built-in:" "$tmp/validate-builtin.out"
grep -q '^ok: lerp.clock 1.0.0' "$tmp/validate-builtin.out" \
  || fail "validate did not recognise the checkout built-in:" "$tmp/validate-builtin.out"
env -u LERP_DIR "$cli" doctor >"$tmp/doctor-checkout.out" 2>&1 \
  || fail "doctor failed without LERP_DIR:" "$tmp/doctor-checkout.out"
grep -q "^builtin: .*plugins/builtin" "$tmp/doctor-checkout.out" \
  || fail "doctor did not report the checkout built-in directory:" "$tmp/doctor-checkout.out"

# --- 7. IPC targets: reserved and duplicate names are rejected -------------

ipc_reserved="$plugins/org.example.ipc-reserved"
mkdir -p "$ipc_reserved"
cat >"$ipc_reserved/manifest.json" <<'JSON'
{
  "schemaVersion": 1,
  "apiVersion": 1,
  "id": "org.example.ipc-reserved",
  "name": "Reserved IPC",
  "version": "1.0.0",
  "kinds": ["ipc"],
  "entryPoints": { "ipc": "Ipc.qml" },
  "capabilities": ["ipc"]
}
JSON
cat >"$ipc_reserved/Ipc.qml" <<'QML'
import QtQuick
import Quickshell
import Quickshell.Io
QtObject {
    IpcHandler {
        target: "config"
        function ping(): string { return "pong" }
    }
}
QML
if "$cli" validate "$ipc_reserved" >"$tmp/ipc-reserved.out" 2>&1; then
  fail "validate accepted a reserved IPC target:" "$tmp/ipc-reserved.out"
fi
grep -q 'ipc target is reserved by the shell: config' "$tmp/ipc-reserved.out" \
  || fail "validate did not name the reserved IPC target:" "$tmp/ipc-reserved.out"

for pid in org.example.ipc-one org.example.ipc-two; do
  dir="$plugins/$pid"
  mkdir -p "$dir"
  cat >"$dir/manifest.json" <<JSON
{
  "schemaVersion": 1,
  "apiVersion": 1,
  "id": "$pid",
  "name": "IPC $pid",
  "version": "1.0.0",
  "kinds": ["ipc"],
  "entryPoints": { "ipc": "Ipc.qml" },
  "capabilities": ["ipc"]
}
JSON
  cat >"$dir/Ipc.qml" <<'QML'
import QtQuick
import Quickshell
import Quickshell.Io
QtObject {
    IpcHandler {
        target: "shared-cli-ipc"
        function ping(): string { return "pong" }
    }
}
QML
done
if "$cli" validate "$plugins/org.example.ipc-one" >"$tmp/ipc-dup.out" 2>&1; then
  fail "validate accepted a duplicate IPC target:" "$tmp/ipc-dup.out"
fi
grep -q 'ipc target is already used by org.example.ipc-two: shared-cli-ipc' \
      "$tmp/ipc-dup.out" \
  || fail "validate did not name the duplicate IPC owner:" "$tmp/ipc-dup.out"

"$cli" doctor >"$tmp/doctor-ipc.out" 2>&1 \
  || fail "doctor failed with IPC collisions:" "$tmp/doctor-ipc.out"
grep -q '^  ipc:     shared-cli-ipc' "$tmp/doctor-ipc.out" \
  || fail "doctor did not list plugin IPC targets:" "$tmp/doctor-ipc.out"
grep -q 'ipc collision: target shared-cli-ipc is also declared by' \
      "$tmp/doctor-ipc.out" \
  || fail "doctor did not report the IPC collision:" "$tmp/doctor-ipc.out"
grep -q 'ipc collision: target config is reserved by the shell' \
      "$tmp/doctor-ipc.out" \
  || fail "doctor did not report the reserved IPC target:" "$tmp/doctor-ipc.out"

rm -rf "$ipc_reserved" "$plugins/org.example.ipc-one" "$plugins/org.example.ipc-two"

# A non-string entry point is a validation error, not a traceback.
mkdir -p "$tmp/badep"
cat >"$tmp/badep/manifest.json" <<'JSON'
{"schemaVersion":1,"apiVersion":1,"id":"org.example.badep","name":"X","version":"1.0.0","kinds":["bar-widget"],"entryPoints":{"barWidget":5}}
JSON
if "$cli" validate "$tmp/badep" >"$tmp/badep.out" 2>&1; then
  echo "non-string entry point was accepted" >&2; exit 1
fi
if grep -q Traceback "$tmp/badep.out"; then
  echo "non-string entry point crashed validate:" >&2; cat "$tmp/badep.out" >&2; exit 1
fi
grep -q 'must be a string' "$tmp/badep.out" || {
  echo "non-string entry point was not reported:" >&2; cat "$tmp/badep.out" >&2; exit 1
}

# scan() still returns manifests that validate() rejected, so doctor must
# tolerate non-string id/kinds fields instead of tracebacking.
badtypes="$plugins/org.example.badtypes"
mkdir -p "$badtypes"
cat >"$badtypes/manifest.json" <<'JSON'
{"schemaVersion":1,"apiVersion":1,"id":["org.example.badtypes"],"name":"Bad types","version":"1.0.0","kinds":[5],"entryPoints":{}}
JSON
"$cli" doctor >"$tmp/doctor-badtypes.out" 2>&1 \
  || fail "doctor crashed on a manifest with non-string kinds/id:" "$tmp/doctor-badtypes.out"
if grep -q Traceback "$tmp/doctor-badtypes.out"; then
  fail "doctor tracebacked on a manifest with non-string kinds/id:" "$tmp/doctor-badtypes.out"
fi
grep -q 'org.example.badtypes' "$tmp/doctor-badtypes.out" \
  || fail "doctor did not list the malformed plugin row:" "$tmp/doctor-badtypes.out"
rm -rf "$badtypes"

# A manifest that parses to a non-object (array or string) is still an invalid
# row, not a traceback in doctor or list.
arrayplugin="$plugins/org.example.arraymanifest"
stringplugin="$plugins/org.example.stringmanifest"
mkdir -p "$arrayplugin" "$stringplugin"
printf '%s\n' '[1,2]' >"$arrayplugin/manifest.json"
printf '%s\n' '"org.example.stringmanifest"' >"$stringplugin/manifest.json"
"$cli" doctor >"$tmp/doctor-nondict.out" 2>&1 \
  || fail "doctor crashed on a non-object manifest:" "$tmp/doctor-nondict.out"
if grep -q Traceback "$tmp/doctor-nondict.out"; then
  fail "doctor tracebacked on a non-object manifest:" "$tmp/doctor-nondict.out"
fi
for name in org.example.arraymanifest org.example.stringmanifest; do
  grep -q "$name" "$tmp/doctor-nondict.out" \
    || fail "doctor did not list the $name row:" "$tmp/doctor-nondict.out"
done
grep -q 'error:   manifest is not an object' "$tmp/doctor-nondict.out" \
  || fail "doctor did not report the non-object manifest:" "$tmp/doctor-nondict.out"
"$cli" list --json >"$tmp/list-nondict.out" 2>&1 \
  || fail "list crashed on a non-object manifest:" "$tmp/list-nondict.out"
found=$(jq '[.[] | select(.id | endswith("org.example.arraymanifest")
                              or endswith("org.example.stringmanifest"))]' "$tmp/list-nondict.out")
[ "$(printf '%s' "$found" | jq 'length')" -eq 2 ] || fail "non-object rows are missing"
printf '%s' "$found" | jq -e 'all(.[]; (.error | contains("manifest is not an object")) and .enabled == false)' >/dev/null ||
    fail "non-object row details changed"

# disable/remove walk the same rows, and update keeps rows whose manifest is not
# an object; none may traceback on the malformed manifest.
"$cli" disable org.example.arraymanifest >"$tmp/disable-nondict.out" 2>&1 \
  || fail "disable crashed on a non-object manifest:" "$tmp/disable-nondict.out"
if grep -q Traceback "$tmp/disable-nondict.out"; then
  fail "disable tracebacked on a non-object manifest:" "$tmp/disable-nondict.out"
fi
"$cli" remove org.example.stringmanifest >"$tmp/remove-nondict.out" 2>&1 \
  || fail "remove crashed on a non-object manifest:" "$tmp/remove-nondict.out"
if grep -q Traceback "$tmp/remove-nondict.out"; then
  fail "remove tracebacked on a non-object manifest:" "$tmp/remove-nondict.out"
fi
grep -q 'moved to' "$tmp/remove-nondict.out" \
  || fail "remove did not move the non-object manifest plugin:" "$tmp/remove-nondict.out"
"$cli" list --json >"$tmp/removed-list.json" 2>&1 \
  || fail "list failed after a non-object manifest removal:" "$tmp/removed-list.json"
if grep -q 'org.example.stringmanifest' "$tmp/removed-list.json"; then
  fail "removed plugin still appears in list:" "$tmp/removed-list.json"
fi

malformed_git="$plugins/org.example.malformedgit"
mkdir -p "$malformed_git"
git -C "$malformed_git" init -q
git -C "$malformed_git" config user.name Test
git -C "$malformed_git" config user.email test@example.invalid
printf '%s\n' '[1,2]' >"$malformed_git/manifest.json"
git -C "$malformed_git" add manifest.json
git -C "$malformed_git" commit -qm initial
"$cli" update >"$tmp/update-nondict.out" 2>&1 || true
if grep -q Traceback "$tmp/update-nondict.out"; then
  fail "update tracebacked on a non-object manifest:" "$tmp/update-nondict.out"
fi
grep -q 'org.example.malformedgit: ' "$tmp/update-nondict.out" \
  || fail "update did not report the malformed git plugin:" "$tmp/update-nondict.out"
rm -rf "$malformed_git" "$arrayplugin" "$plugins"/.org.example.stringmanifest.removed-*

# add --expect-id: a trailing flag is rejected before any clone.
if "$cli" add ignored --yes --expect-id >"$tmp/exp1.out" 2>&1; then
  echo "trailing --expect-id was accepted" >&2; exit 1
fi
grep -q 'needs an id' "$tmp/exp1.out" || { echo "trailing --expect-id gave no message" >&2; exit 1; }

echo "plugin-cli: ok"
