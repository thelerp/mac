#!/bin/sh
# usage: shell-helpers.test.sh ROOT   (ROOT = Lerp dir or copy with bin/ assets/ tools/). Offline.
R=${1:-$(cd "$(dirname "$0")/.." && pwd)}
repo=$(CDPATH='' cd -- "$R/.." 2>/dev/null && pwd || true)
core_dir=${LERP_CORE_DIR:-${repo:+$repo/../lerp/core}}
BIN_DIR=$R/bin
[ -d "$BIN_DIR" ] || BIN_DIR=$core_dir/bin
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
bad=0; t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
ck() { if [ "$1" = ok ]; then :; else echo "FAIL $2"; bad=1; fi; }
if [ -n "$dev" ] && [ -x "$dev" ]; then
  # lerp-plugin: non-string entry point must not traceback
  mkdir "$t/p"; cat >"$t/p/manifest.json" <<J
{"schemaVersion":1,"apiVersion":1,"id":"org.example.x","name":"X","version":"1.0.0","kinds":["bar-widget"],"entryPoints":{"barWidget":5}}
J
  out=$(LERP_DEV="$dev" "$BIN_DIR/lerp-plugin" validate "$t/p" 2>&1); case $out in *Traceback*) ck no "plugin non-string entry";; esac
  # missing --expect-id value
  out=$(HOME=$t XDG_CONFIG_HOME=$t/c LERP_DEV="$dev" "$BIN_DIR/lerp-plugin" add x --yes --expect-id 2>&1); case $out in *"needs an id"*) ;; *) ck no "trailing --expect-id not rejected";; esac
  # catalog numeric revision
  cat >"$t/i.json" <<J
{"schemaVersion":1,"plugins":[{"id":"org.example.x","name":"X","version":"1.0.0","apiVersion":1,"repo":"r","description":"d","tags":[],"revision":5}]}
J
  out=$(LERP_CATALOG_URL=$t/i.json XDG_CACHE_HOME=$t/ca XDG_CONFIG_HOME=$t/c LERP_PLUGIN="$BIN_DIR/lerp-plugin" LERP_DEV="$dev" "$R/tools/lerp-catalog" install org.example.x --dry-run 2>&1); case $out in *Traceback*) ck no "catalog numeric revision traceback";; esac
else
  echo "SKIP: shell-helpers: lerp-dev not found (set LERP_DEV or LERP_DIR)"
fi
# help leaks / internal foo
for s in lerp-monitor lerp-workspace; do bash "$BIN_DIR/$s" --help | grep -q 'set -euo\|usage() {' && ck no "$s --help leaks"; done
mkdir "$t/b"; printf '#!/bin/sh\necho "{}"\n' >"$t/b/hyprctl"; chmod +x "$t/b/hyprctl"
out=$(PATH=$t/b:$PATH bash "$BIN_DIR/lerp-monitor" internal foo 2>&1); case $out in *"on, off or toggle"*) ;; *) ck no "internal foo not rejected";; esac
# workspace cycle: floating <-> dwindle <-> scrolling for next and back, numeric ids only
cat >"$t/b/hyprctl" <<'H'
#!/bin/sh
case $1 in
  activeworkspace) printf '{"id":"%s","tiledLayout":"%s"}\n' "$WS_ID" "$WS_LAYOUT" | sed 's/"id":"\([0-9]*\)"/"id":\1/' ;;
  eval) echo "$2" >>"$WS_LOG" ;;
esac
H
chmod +x "$t/b/hyprctl"
for d in next back; do
  for l in floating dwindle scrolling; do
    : >"$t/ws.log"
    case "$d:$l" in
      next:floating)  w=dwindle ;;
      next:dwindle)   w=scrolling ;;
      next:scrolling) w=floating ;;
      back:floating)  w=scrolling ;;
      back:scrolling) w=dwindle ;;
      back:dwindle)   w=floating ;;
    esac
    out=$(PATH=$t/b:$PATH WS_ID=3 WS_LAYOUT=$l WS_LOG=$t/ws.log bash "$BIN_DIR/lerp-workspace" cycle "$d" 2>&1)
    [ "$out" = "$w" ] || ck no "cycle $d from $l printed '$out', want $w"
    grep -q "workspace = \"3\", layout = \"$w\"" "$t/ws.log" || ck no "cycle $d from $l did not apply $w"
  done
done
: >"$t/ws.log"
PATH=$t/b:$PATH WS_ID=special:x WS_LAYOUT=dwindle WS_LOG=$t/ws.log bash "$BIN_DIR/lerp-workspace" cycle >/dev/null 2>&1 && ck no "cycle on a special workspace succeeded"
[ -s "$t/ws.log" ] && ck no "cycle on a special workspace applied a rule"
PATH=$t/b:$PATH WS_ID=3 WS_LAYOUT=dwindle WS_LOG=$t/ws.log bash "$BIN_DIR/lerp-workspace" cycle sideways >/dev/null 2>&1 && ck no "cycle accepted a bad direction"
# share: failing wl-copy leaves nothing and says why; invalid dir aborts
mkdir "$t/s" "$t/rt"; printf '#!/bin/sh\nexit 1\n' >"$t/s/wl-copy"; printf '#!/bin/sh\nfor a; do l=$a; done\nprintf x >"$l"\n' >"$t/s/grim"; chmod +x "$t/s/"*
printf 'x' >"$t/f"
msg=$(PATH=$t/s:$PATH XDG_RUNTIME_DIR=$t/rt LERP_SHARE_NOTIFY=0 bash "$BIN_DIR/lerp-share" file "$t/f" 2>&1); rc=$?
if [ $rc -eq 0 ]; then ck no "file share exited 0 on wl-copy failure"; else case $msg in *wl-copy*) ;; *) ck no "no wl-copy message";; esac; fi
[ -z "$(ls "$t/rt")" ] || ck no "temp left after wl-copy failure"
PATH=$t/s:$PATH XDG_RUNTIME_DIR=$t/rt LERP_SHARE_NOTIFY=0 bash "$BIN_DIR/lerp-share" screenshot screen >/dev/null 2>&1; rc=$?
[ $rc -ne 0 ] || ck no "screenshot exited 0 on wl-copy failure"
[ -z "$(ls "$t/rt")" ] || ck no "png left after wl-copy failure"
printf '#!/bin/sh\ncat >/dev/null\n' >"$t/s/wl-copy"
PATH=$t/s:$PATH XDG_RUNTIME_DIR=$t/rt LERP_SHARE_NOTIFY=0 LERP_SCREENSHOT_DIR=rel bash "$BIN_DIR/lerp-share" screenshot screen >/dev/null 2>&1 && ck no "invalid LERP_SCREENSHOT_DIR continued"
[ $bad = 0 ] && echo "shell-helpers: ok"; exit $bad
