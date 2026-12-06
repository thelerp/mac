#!/bin/sh
set -eu

dry_run=0
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run)
      dry_run=1
      ;;
    *)
      printf 'Usage: %s [--dry-run]\n' "$0" >&2
      exit 2
      ;;
  esac
  shift
done

state_home="${XDG_STATE_HOME:-$HOME/.local/state}"
log_dir="$state_home/lerp"
log_file="$log_dir/recovery.log"

log() {
  ts=$(date '+%Y-%m-%dT%H:%M:%S%z')
  line="$ts $*"
  printf '%s\n' "$line"
  if [ "$dry_run" -eq 0 ]; then
    mkdir -p "$log_dir"
    printf '%s\n' "$line" >> "$log_file"
  fi
}

if ! command -v hyprctl >/dev/null 2>&1; then
  log "error: hyprctl not found in PATH"
  exit 1
fi

pid=$(pgrep -x Hyprland 2>/dev/null | head -n 1 || true)
if [ -z "$pid" ]; then
  log "Hyprland is not running"
  exit 0
fi

args=$(ps -o args= -p "$pid" 2>/dev/null || true)
case " $args " in
  *" --safe-mode "*)
    ;;
  *)
    log "Hyprland (pid $pid) is not in --safe-mode; nothing to do"
    exit 0
    ;;
esac

rt="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"

if [ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
  newest_sock=$(ls -1t "$rt"/hypr/*/.socket.sock 2>/dev/null | head -n 1 || true)
  if [ -n "$newest_sock" ] && [ -e "$newest_sock" ]; then
    HYPRLAND_INSTANCE_SIGNATURE=$(basename "$(dirname "$newest_sock")")
    export HYPRLAND_INSTANCE_SIGNATURE
  fi
fi

if [ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
  log "error: could not locate a running Hyprland instance signature"
  exit 1
fi

inst_dir="$rt/hypr/$HYPRLAND_INSTANCE_SIGNATURE"
if [ ! -d "$inst_dir" ]; then
  log "error: Hyprland runtime directory not found: $inst_dir"
  exit 1
fi

recovery="$inst_dir/recoverycfg.lua"
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
target_cfg="$config_home/hypr/hyprland.lua"

if [ "$dry_run" -eq 1 ]; then
  log "dry-run: would write $recovery and run: hyprctl reload config-only"
  exit 0
fi

if [ ! -f "$target_cfg" ]; then
  log "error: target config not found at $target_cfg"
  exit 1
fi

data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
plugin_so="$data_home/hyprdecor/hyprdecor.so"

if ! hyprctl plugin list 2>/dev/null | grep -Fq "Plugin windows"; then
  if [ -f "$plugin_so" ]; then
    log "loading plugin $plugin_so"
    hyprctl plugin load "$plugin_so" >/dev/null 2>&1 || log "warning: could not load $plugin_so"
  else
    log "warning: plugin not found at $plugin_so"
  fi
fi

if ! hyprctl eval 'hl.config({ misc = { disable_autoreload = true } })' >/dev/null 2>&1; then
  log "warning: failed to disable autoreload via hyprctl eval"
fi

backup="$recovery.lerp-backup"
if [ -e "$recovery" ] && [ ! -e "$backup" ]; then
  cp -p "$recovery" "$backup"
  log "backed up $recovery to $backup"
fi

tmp_recovery="${recovery}.tmp.$$"
cat > "$tmp_recovery" <<'EOF'
local xdg = os.getenv("XDG_CONFIG_HOME")
local base = (xdg and xdg ~= "") and xdg or (os.getenv("HOME") .. "/.config")
local orig_load = hl and hl.plugin and hl.plugin.load
if orig_load then
  hl.plugin.load = function() end
end
local ok, err = pcall(dofile, base .. "/hypr/hyprland.lua")
if orig_load then
  hl.plugin.load = orig_load
end
if not ok then
  error(err)
end
EOF
mv -f "$tmp_recovery" "$recovery"

log "write $recovery and run: hyprctl reload config-only"
hyprctl reload config-only >/dev/null

sleep 1
if ! kill -0 "$pid" 2>/dev/null; then
  log "error: Hyprland (pid $pid) exited after reload"
  exit 1
fi

bin_home="${XDG_BIN_HOME:-$HOME/.local/bin}"
lerp_start="$bin_home/lerp-start"
if ! pgrep -f '(qs|quickshell).* -c Lerp([[:space:]]|$)' >/dev/null 2>&1; then
  if [ -x "$lerp_start" ]; then
    log "starting $lerp_start"
    nohup "$lerp_start" >/dev/null 2>&1 </dev/null &
  else
    log "warning: $lerp_start not found or not executable"
  fi
fi

log "recovery complete"
