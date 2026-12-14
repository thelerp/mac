#!/bin/sh
# shellcheck disable=SC2034
# Behavioural fake-binary harness for the Hyprland action helpers:
# lerp-share, lerp-window and lerp-workspace.
#
# Nothing here touches the live compositor, clipboard, notification daemon or
# screen. Every external tool resolves inside a private fixture bin directory;
# fake grim writes only into the private test tree (or a /tmp/lerp-* path for the
# XDG_RUNTIME_DIR-unset case).
#
# usage: hypr-helpers-actions.test.sh [LERP_ROOT]
#   default LERP_ROOT is the parent of this tests/ directory.
#   B4_STRICT=1 also fails the temp-file leaks that HEAD currently has but the
#   behaviour spec classifies as defects (the recommended rewrite target).
set -u
if [ -n "${1:-}" ]; then
  R=$1
else
  _shell_root=$(cd "$(dirname "$0")/.." && pwd)
  _repo_root=$(cd "$_shell_root/../../.." && pwd)
  _core_dir=${LERP_CORE_DIR:-$_repo_root/../core}
  if [ -d "$_core_dir/bin" ]; then R=$_core_dir; else R=$_shell_root; fi
fi
FIX=$(cd "$(dirname "$0")/hypr-helpers-actions-fixtures" && pwd)
. "$FIX/lib.sh"

b4_init

# The fake tools must exist and be executable before any case starts.
for t in hyprctl grim slurp wl-copy notify-send date; do
  [ -x "$FIX/bin/$t" ] || { printf 'b4 harness: missing fixture %s\n' "$FIX/bin/$t" >&2; exit 1; }
done

# ---------------------------------------------------------------------------
# A. Common CLI conventions, dependencies and missing-tool/missing-jq matrix
# ---------------------------------------------------------------------------

for h in lerp-share lerp-window lerp-workspace; do
  b4_case "$h usage"
  b4_run "$h"
  b4_rc_is 0 "no-argument usage"
  b4_stderr_empty "no-argument usage stderr"
  b4_contains "$(b4_out)" "$h" "usage names the command"
  b4_not_contains "$(b4_out)" "set -euo" "usage leaks shell source"
  b4_not_contains "$(b4_out)" "usage() {" "usage leaks shell source"
  cp "$B4_DIR/stdout" "$B4_DIR/usage"
  for arg in -h --help help; do
    b4_run "$h" "$arg"
    b4_rc_is 0 "$h $arg"
    cmp -s "$B4_DIR/stdout" "$B4_DIR/usage" || b4_fail "$h $arg differs from bare usage"
  done
  b4_no_unexpected "usage called hyprctl"
  b4_no_dispatch "usage dispatched"
  b4_eq "$(b4_wl_count)" 0 "usage wrote the clipboard"
  b4_log_is_empty grim "usage ran grim"
  b4_log_is_empty slurp "usage ran slurp"
  b4_eq "$(b4_notify_count)" 0 "usage notified"

  b4_run "$h" --help
  cp "$B4_DIR/stdout" "$B4_DIR/usage"
  b4_run "$h" definitely-not-a-command
  b4_rc_is 2 "$h unknown command"
  b4_stdout_empty "$h unknown command stdout"
  cmp -s "$B4_DIR/stderr" "$B4_DIR/usage" || b4_fail "$h unknown command did not print the same usage on stderr"
  b4_eq "$(b4_wl_count)" 0 "$h unknown command wrote the clipboard"
  b4_log_is_empty grim "$h unknown command ran grim"
done

# Options are only special in argv[1].
b4_case "options after the subcommand are ordinary arguments"
b4_run lerp-share screenshot --help
b4_rc_is 1 "share screenshot --help"
b4_stderr_prefix "lerp-share: " "share screenshot --help"
b4_log_is_empty slurp "share screenshot --help ran slurp"
b4_log_is_empty grim "share screenshot --help ran grim"
b4_eq "$(b4_wl_count)" 0 "share screenshot --help wrote the clipboard"
b4_rt_is_clean "share screenshot --help temp"

b4_active '{}'
b4_run lerp-window pop --help
b4_rc_is 1 "window pop --help"
b4_stderr_prefix "lerp-window: " "window pop --help"
b4_no_dispatch "window pop --help"

b4_workspace '{"id":1,"tiledLayout":"dwindle"}'
b4_run lerp-workspace cycle --help
b4_rc_is 1 "workspace cycle --help"
b4_stderr_prefix "lerp-workspace: " "workspace cycle --help"
b4_no_eval "workspace cycle --help"

# lerp-window: every subcommand needs hyprctl, before any other work.
for cmd in pop unpop minimize restore-minimized show-minimized tiled-fullscreen transparency close-all --state state; do
  b4_case "window missing hyprctl: $cmd"
  b4_hide hyprctl
  b4_run lerp-window "$cmd"
  b4_rc_is 1 "window $cmd without hyprctl"
  b4_stdout_empty "window $cmd without hyprctl stdout"
  b4_stderr_prefix "lerp-window: " "window $cmd without hyprctl"
  b4_contains "$(b4_err)" "hyprctl" "window $cmd missing-tool name"
  b4_no_dispatch "window $cmd without hyprctl"
done

for cmd in current list; do
  b4_case "workspace missing hyprctl: $cmd"
  b4_hide hyprctl
  b4_run lerp-workspace "$cmd"
  b4_rc_is 1 "workspace $cmd without hyprctl"
  b4_stdout_empty "workspace $cmd without hyprctl stdout"
  b4_stderr_prefix "lerp-workspace: " "workspace $cmd without hyprctl"
  b4_contains "$(b4_err)" "hyprctl" "workspace $cmd missing-tool name"
  b4_no_eval "workspace $cmd without hyprctl"
done

b4_case "workspace missing hyprctl: set"
b4_hide hyprctl
b4_run lerp-workspace set dwindle
b4_rc_is 1 "workspace set without hyprctl"
b4_stderr_prefix "lerp-workspace: " "workspace set without hyprctl"
b4_contains "$(b4_err)" "hyprctl" "workspace set missing-tool name"
b4_no_eval "workspace set without hyprctl"

b4_case "workspace missing hyprctl: cycle"
b4_hide hyprctl
b4_run lerp-workspace cycle
b4_rc_is 1 "workspace cycle without hyprctl"
b4_stderr_prefix "lerp-workspace: " "workspace cycle without hyprctl"
b4_contains "$(b4_err)" "hyprctl" "workspace cycle missing-tool name"
b4_no_eval "workspace cycle without hyprctl"

# lerp-share dependency checks.
b4_case "share screenshot missing grim"
b4_hide grim
b4_run lerp-share screenshot screen
b4_rc_is 1 "screenshot without grim"
b4_stderr_prefix "lerp-share: " "screenshot without grim"
b4_contains "$(b4_err)" "grim" "screenshot missing-tool name"
b4_log_is_empty slurp "screenshot without grim ran slurp"
b4_eq "$(b4_wl_count)" 0 "screenshot without grim wrote the clipboard"
b4_rt_is_clean "screenshot without grim temp"
b4_clear_logs
b4_run lerp-share screenshot
b4_rc_is 1 "default region without grim"
b4_contains "$(b4_err)" "grim" "default region checks grim first"
b4_log_is_empty slurp "default region without grim ran slurp"

b4_case "share screenshot region missing slurp (known HEAD leak)"
b4_hide slurp
b4_run lerp-share screenshot region
b4_rc_is 1 "region without slurp"
b4_stderr_prefix "lerp-share: " "region without slurp"
b4_contains "$(b4_err)" "slurp" "region missing-tool name"
b4_log_is_empty grim "region without slurp ran grim"
b4_eq "$(b4_wl_count)" 0 "region without slurp wrote the clipboard"
b4_rt_leak_ok "region without slurp temp"

b4_case "share screenshot window missing hyprctl (known HEAD leak)"
b4_hide hyprctl
b4_run lerp-share screenshot window
b4_rc_is 1 "window capture without hyprctl"
b4_stderr_prefix "lerp-share: " "window capture without hyprctl"
b4_contains "$(b4_err)" "hyprctl" "window capture missing-tool name"
b4_log_is_empty grim "window capture without hyprctl ran grim"
b4_eq "$(b4_wl_count)" 0 "window capture without hyprctl wrote the clipboard"
b4_rt_leak_ok "window capture without hyprctl temp"

b4_case "share screenshot missing wl-copy (known HEAD leak)"
b4_hide wl-copy
b4_run lerp-share screenshot screen
b4_rc_is 1 "screenshot without wl-copy"
b4_stderr_prefix "lerp-share: " "screenshot without wl-copy"
b4_contains "$(b4_err)" "wl-copy" "screenshot missing-tool name"
b4_nonempty "$(b4_grim_nf)" "screenshot without wl-copy never captured"
b4_rt_leak_ok "screenshot without wl-copy temp"

b4_case "share text missing wl-copy"
b4_hide wl-copy
printf 'hello' >"$B4_DIR/text-in"
B4_STDIN=$B4_DIR/text-in
b4_run lerp-share text
b4_rc_is 1 "text without wl-copy"
b4_stderr_prefix "lerp-share: " "text without wl-copy"
b4_contains "$(b4_err)" "wl-copy" "text missing-tool name"
b4_rt_is_clean "text without wl-copy temp"
b4_eq "$(b4_notify_count)" 0 "text without wl-copy notified"

b4_case "share file missing wl-copy"
b4_hide wl-copy
printf x >"$B4_DIR/work/one"
b4_run lerp-share file "$B4_DIR/work/one"
b4_rc_is 1 "file without wl-copy"
b4_stderr_prefix "lerp-share: " "file without wl-copy"
b4_contains "$(b4_err)" "wl-copy" "file missing-tool name"
b4_rt_is_clean "file without wl-copy temp"
b4_log_is_empty realpath "file without wl-copy resolved paths first"

b4_case "share notify-send is optional"
b4_hide notify-send
B4_NOTIFY=1
b4_run lerp-share screenshot screen
b4_rc_zero "screenshot without notify-send"
b4_eq "$(b4_wl_count)" 1 "screenshot without notify-send copied"
b4_rt_is_clean "screenshot without notify-send temp"
b4_eq "$(b4_notify_count)" 0 "absent notify-send recorded a call"

b4_case "share text missing jq is unaffected"
b4_hide jq
printf 'plain text\n' >"$B4_DIR/text-in"
B4_STDIN=$B4_DIR/text-in
b4_run lerp-share text
b4_rc_zero "text without jq"
b4_eq "$(b4_wl_count)" 1 "text without jq copied"
b4_wl_stdin_is 1 "$B4_DIR/text-in" "text without jq stdin"

b4_case "share file missing jq (known HEAD leak, unprefixed)"
b4_hide jq
printf x >"$B4_DIR/work/one"
b4_run lerp-share file "$B4_DIR/work/one"
b4_rc_nonzero "file without jq"
b4_stdout_empty "file without jq stdout"
b4_eq "$(b4_wl_count)" 0 "file without jq wrote the clipboard"
b4_nonempty "$(b4_err)" "file without jq diagnosed"
b4_rt_leak_ok "file without jq temp list"

b4_case "share file missing resolver (known HEAD leak)"
b4_hide realpath
b4_hide readlink
printf x >"$B4_DIR/work/one"
b4_run lerp-share file "$B4_DIR/work/one"
b4_rc_nonzero "file without resolver"
b4_stdout_empty "file without resolver stdout"
b4_eq "$(b4_wl_count)" 0 "file without resolver wrote the clipboard"
b4_rt_leak_ok "file without resolver temp list"

b4_case "share screenshot window missing jq"
b4_hide jq
b4_active '{"at":[1,2],"size":[3,4]}'
b4_run lerp-share screenshot window
b4_rc_is 1 "window capture without jq"
b4_contains "$(b4_err)" "lerp-share: " "window capture without jq diagnostic prefix"
b4_contains "$(b4_err)" "no focused window" "window capture without jq diagnostic"
b4_log_is_empty grim "window capture without jq ran grim"
b4_eq "$(b4_wl_count)" 0 "window capture without jq copied"
b4_rt_is_clean "window capture without jq temp"

b4_case "window helpers degrade the documented way without jq"
b4_hide jq
b4_run lerp-window pop
b4_rc_zero "pop without jq"
b4_no_dispatch "pop without jq"
b4_clear_logs
b4_run lerp-window unpop
b4_rc_zero "unpop without jq"
b4_no_dispatch "unpop without jq"
b4_clear_logs
b4_run lerp-window minimize
b4_rc_zero "minimize focused without jq"
b4_no_dispatch "minimize focused without jq"
b4_clear_logs
b4_run lerp-window minimize 0xabc
b4_rc_nonzero "minimize addressed without jq"
b4_no_dispatch "minimize addressed without jq"
b4_clear_logs
b4_run lerp-window restore-minimized
b4_rc_zero "restore-minimized without jq"
b4_no_dispatch "restore-minimized without jq"
b4_clear_logs
b4_run lerp-window show-minimized
b4_rc_zero "show-minimized without jq"
b4_no_dispatch "show-minimized without jq"
b4_clear_logs
b4_run lerp-window tiled-fullscreen
b4_rc_zero "tiled-fullscreen without jq"
b4_no_dispatch "tiled-fullscreen without jq"
b4_clear_logs
b4_run lerp-window transparency
b4_rc_zero "transparency without jq"
b4_no_dispatch "transparency without jq"
b4_clear_logs
b4_run lerp-window close-all
b4_rc_zero "close-all without jq"
b4_no_dispatch "close-all without jq"
b4_clear_logs
b4_run lerp-window --state
b4_rc_zero "--state without jq"
b4_stdout_empty "--state without jq stdout"

b4_case "workspace helpers missing jq"
b4_hide jq
b4_run lerp-workspace current
b4_rc_nonzero "current without jq"
b4_stdout_empty "current without jq stdout"
b4_clear_logs
b4_run lerp-workspace set dwindle
b4_rc_nonzero "set without jq"
b4_stdout_empty "set without jq stdout"
b4_no_eval "set without jq"
b4_clear_logs
b4_run lerp-workspace cycle
b4_rc_nonzero "cycle without jq"
b4_stdout_empty "cycle without jq stdout"
b4_no_eval "cycle without jq"
b4_clear_logs
b4_run lerp-workspace list
b4_rc_nonzero "list without jq"
b4_stdout_empty "list without jq stdout"

# ---------------------------------------------------------------------------
# B. lerp-share screenshots and clipboard payloads
# ---------------------------------------------------------------------------

b4_case "share screenshot region success argv and payload"
b4_run lerp-share screenshot region
b4_rc_zero "region copy"
b4_stdout_empty "region copy stdout"
b4_stderr_empty "region copy stderr"
b4_eq "$(wc -l <"$B4_DIR/slurp.log" | tr -d ' ')" 1 "slurp call count"
b4_empty "$(cat "$B4_DIR/slurp.log")" "slurp received arguments"
b4_eq "$(b4_grim_nf)" 3 "grim argc"
b4_eq "$(b4_grim_field 1)" "-g" "grim geometry flag"
b4_eq "$(b4_grim_field 2)" "100,200 300x400" "grim geometry"
tmp=$(b4_grim_target)
b4_under "$B4_DIR/rt" "$tmp" "grim temp path"
case "$tmp" in *.png) ;; *) b4_fail "grim temp is not a PNG path: $tmp" ;; esac
b4_absent "$tmp" "capture temp after copy"
b4_eq "$(b4_wl_count)" 1 "wl-copy call count"
b4_expect_wl_args 1 "region wl-copy argv" <<'EOF'
--type
image/png
EOF
b4_wl_stdin_is 1 "$B4_DIR/grim-payload" "region clipboard bytes"
b4_eq "$(b4_notify_count)" 0 "region notification disabled"
b4_rt_is_clean "region temp cleanup"
b4_home_is_empty "region HOME writes"
b4_log_is_empty hyprctl "region ran hyprctl"
b4_log_is_empty date "region ran date"
b4_log_is_empty mkdir "region ran mkdir"
b4_log_is_empty cp "region ran cp"
b4_eq "$(cat "$B4_DIR/env.log")" "||$B4_BIN" "fake tool environment isolation"
b4_no_unexpected "region unexpected hyprctl"

b4_case "share screenshot default mode is region"
b4_run lerp-share screenshot
b4_rc_zero "default screenshot"
b4_eq "$(b4_grim_nf)" 3 "default grim argc"
b4_eq "$(b4_grim_field 2)" "100,200 300x400" "default geometry"
b4_eq "$(b4_wl_count)" 1 "default screenshot copied"
b4_rt_is_clean "default screenshot temp"

b4_case "share screenshot region cancellation is a silent success"
b4_mode slurp-fail
b4_run lerp-share screenshot region
b4_rc_zero "slurp non-zero cancel"
b4_stdout_empty "slurp cancel stdout"
b4_stderr_empty "slurp cancel stderr"
b4_log_is_empty grim "slurp cancel ran grim"
b4_eq "$(b4_wl_count)" 0 "slurp cancel copied"
b4_eq "$(b4_notify_count)" 0 "slurp cancel notified"
b4_rt_is_clean "slurp cancel temp"
b4_clear_logs
b4_mode slurp-empty
b4_run lerp-share screenshot region
b4_rc_zero "slurp empty cancel"
b4_stdout_empty "slurp empty cancel stdout"
b4_log_is_empty grim "slurp empty cancel ran grim"
b4_eq "$(b4_wl_count)" 0 "slurp empty cancel copied"
b4_eq "$(b4_notify_count)" 0 "slurp empty cancel notified"
b4_rt_is_clean "slurp empty cancel temp"

b4_case "share screenshot ignores extra arguments"
b4_run lerp-share screenshot region ignored argument
b4_rc_zero "extra region args"
b4_eq "$(b4_grim_field 2)" "100,200 300x400" "extra region args geometry"
b4_eq "$(b4_wl_count)" 1 "extra region args copied"

b4_case "share screenshot rejects an unknown mode"
b4_run lerp-share screenshot bogus
b4_rc_is 1 "unknown screenshot mode"
b4_stderr_prefix "lerp-share: " "unknown screenshot mode"
b4_contains "$(b4_err)" "region" "unknown mode diagnostic"
b4_log_is_empty slurp "unknown mode ran slurp"
b4_log_is_empty grim "unknown mode ran grim"
b4_eq "$(b4_wl_count)" 0 "unknown mode copied"
b4_rt_is_clean "unknown mode temp"

b4_case "share screenshot grim failure"
b4_mode grim-fail
b4_run lerp-share screenshot region
b4_rc_is 1 "grim failure"
b4_contains "$(b4_err)" "lerp-share: " "grim failure diagnostic prefix"
b4_contains "$(b4_err)" "grim" "grim failure diagnostic"
b4_eq "$(b4_wl_count)" 0 "grim failure copied"
b4_rt_is_clean "grim failure temp"

b4_case "share screenshot rejects an empty capture"
b4_mode grim-empty
b4_run lerp-share screenshot screen
b4_rc_is 1 "empty capture"
b4_stderr_prefix "lerp-share: " "empty capture"
b4_contains "$(b4_err)" "empty" "empty capture diagnostic"
b4_eq "$(b4_wl_count)" 0 "empty capture copied"
b4_rt_is_clean "empty capture temp"

b4_case "share screenshot window geometry and payload"
b4_active '{"at":[10,20],"size":[800,600]}'
b4_run lerp-share screenshot window
b4_rc_zero "window capture"
b4_only_queries activewindow "window capture queries"
b4_eq "$(b4_grim_nf)" 3 "window grim argc"
b4_eq "$(b4_grim_field 1)" "-g" "window grim flag"
b4_eq "$(b4_grim_field 2)" "10,20 800x600" "window geometry"
tmp=$(b4_grim_target)
b4_absent "$tmp" "window temp after copy"
b4_eq "$(b4_wl_count)" 1 "window capture copied"
b4_wl_stdin_is 1 "$B4_DIR/grim-payload" "window clipboard bytes"
b4_rt_is_clean "window temp"
b4_log_is_empty slurp "window capture ran slurp"

b4_case "share screenshot window rejects bad active-window shapes"
for json in '{}' '{"at":[1]}' '{"at":"1,2","size":[2,3]}' '{"at":[1,2]}'; do
  b4_clear_logs
  b4_active "$json"
  b4_run lerp-share screenshot window
  b4_rc_is 1 "window shape $json"
  b4_contains "$(b4_err)" "lerp-share: " "window shape $json diagnostic prefix"
  b4_contains "$(b4_err)" "no focused window" "window shape $json diagnostic"
  b4_log_is_empty grim "window shape $json ran grim"
  b4_eq "$(b4_wl_count)" 0 "window shape $json copied"
  b4_rt_is_clean "window shape $json temp"
done

b4_case "share screenshot screen has no geometry argument"
b4_run lerp-share screenshot screen
b4_rc_zero "screen capture"
b4_eq "$(b4_grim_nf)" 1 "screen grim argc"
tmp=$(b4_grim_target)
b4_under "$B4_DIR/rt" "$tmp" "screen temp path"
b4_absent "$tmp" "screen temp after copy"
b4_eq "$(b4_wl_count)" 1 "screen capture copied"
b4_expect_wl_args 1 "screen wl-copy argv" <<'EOF'
--type
image/png
EOF
b4_wl_stdin_is 1 "$B4_DIR/grim-payload" "screen clipboard bytes"
b4_rt_is_clean "screen temp"
b4_log_is_empty slurp "screen capture ran slurp"
b4_log_is_empty hyprctl "screen capture ran hyprctl"
b4_log_is_empty date "screen capture ran date"

b4_case "share screenshot screen grim failure"
b4_mode grim-fail
b4_run lerp-share screenshot screen
b4_rc_is 1 "screen grim failure"
b4_contains "$(b4_err)" "lerp-share: " "screen grim failure diagnostic prefix"
b4_eq "$(b4_wl_count)" 0 "screen grim failure copied"
b4_rt_is_clean "screen grim failure temp"

b4_case "share save to an absolute directory"
B4_SCREENSHOT_DIR=$B4_DIR/shots
B4_NOTIFY=1
b4_run lerp-share screenshot screen
b4_rc_zero "save absolute"
b4_stderr_empty "save absolute stderr"
tmp=$(b4_grim_target)
shot=$(b4_one_shot "$B4_DIR/shots" "save absolute shot count")
want=$B4_DIR/shots/Screenshot-$B4_STAMP.png
b4_eq "$shot" "$want" "saved filename"
cmp -s "$shot" "$B4_DIR/grim-payload" || b4_fail "saved PNG differs from clipboard bytes"
b4_eq "$(b4_wl_count)" 1 "save absolute clipboard"
b4_wl_stdin_is 1 "$B4_DIR/grim-payload" "save absolute clipboard bytes"
b4_notify_is "Screenshot saved" "$want" "save notification argv"
b4_eq "$(cat "$B4_DIR/date.log")" "+%F_%H-%M-%S" "date format argv"
b4_eq "$(cut -f1 "$B4_DIR/mkdir.log")" "-p" "mkdir argv"
b4_eq "$(cut -f2 "$B4_DIR/mkdir.log")" "$B4_DIR/shots" "mkdir directory"
b4_eq "$(cut -f1 "$B4_DIR/cp.log")" "-f" "cp argv"
b4_eq "$(cut -f2 "$B4_DIR/cp.log")" "$tmp" "cp source"
b4_eq "$(cut -f3 "$B4_DIR/cp.log")" "$want" "cp target"
b4_absent "$tmp" "save temp cleanup"
b4_rt_is_clean "save temp cleanup"
b4_home_is_empty "save absolute wrote HOME"

b4_case "share save expands a bare tilde"
B4_SCREENSHOT_DIR='~'
b4_run lerp-share screenshot screen
b4_rc_zero "save tilde"
want=$B4_DIR/fakehome/Screenshot-$B4_STAMP.png
b4_exists "$want" "save tilde target"
b4_eq "$(b4_notify_count)" 0 "save tilde notify disabled"
b4_rt_is_clean "save tilde temp"

b4_case "share save expands a tilde subdirectory"
# shellcheck disable=SC2088
B4_SCREENSHOT_DIR='~/shots'
b4_run lerp-share screenshot screen
b4_rc_zero "save tilde subdir"
want=$B4_DIR/fakehome/shots/Screenshot-$B4_STAMP.png
b4_exists "$want" "save tilde subdir target"
b4_eq "$(b4_shot_count "$B4_DIR/fakehome/shots")" 1 "save tilde subdir count"
b4_rt_is_clean "save tilde subdir temp"

b4_case "share save accepts a trailing slash"
B4_SCREENSHOT_DIR=$B4_DIR/shots/
B4_NOTIFY=1
b4_run lerp-share screenshot screen
b4_rc_zero "save trailing slash"
b4_eq "$(b4_shot_count "$B4_DIR/shots")" 1 "save trailing slash count"
shot=$(find "$B4_DIR/shots" -type f -name 'Screenshot-*.png' | head -n 1)
b4_eq "$(basename "$shot")" "Screenshot-$B4_STAMP.png" "save trailing slash name"
b4_eq "$(b4_notify_summary)" "Screenshot saved" "save trailing slash notification"
b4_contains "$(b4_notify_body)" "Screenshot-$B4_STAMP.png" "save trailing slash body"
b4_rt_is_clean "save trailing slash temp"

b4_case "share save rejects a relative directory before the clipboard"
B4_SCREENSHOT_DIR=shots
b4_run lerp-share screenshot screen
b4_rc_is 1 "relative screenshot dir"
b4_stderr_prefix "lerp-share: " "relative screenshot dir"
b4_contains "$(b4_err)" "LERP_SCREENSHOT_DIR" "relative dir diagnostic"
b4_eq "$(b4_wl_count)" 0 "relative dir wrote the clipboard"
b4_nonempty "$(b4_grim_nf)" "relative dir never captured"
b4_absent "$B4_DIR/work/shots" "relative dir created a directory"
b4_rt_is_clean "relative dir temp"

b4_case "share save rejects a tilde-looking relative directory"
B4_SCREENSHOT_DIR='~someone'
b4_run lerp-share screenshot screen
b4_rc_is 1 "tilde-user screenshot dir"
b4_stderr_prefix "lerp-share: " "tilde-user screenshot dir"
b4_eq "$(b4_wl_count)" 0 "tilde-user dir wrote the clipboard"
b4_rt_is_clean "tilde-user dir temp"

b4_case "share save mkdir failure (known HEAD leak)"
printf x >"$B4_DIR/blocker"
B4_SCREENSHOT_DIR=$B4_DIR/blocker/sub
B4_NOTIFY=1
b4_run lerp-share screenshot screen
b4_rc_nonzero "mkdir failure"
b4_eq "$(b4_wl_count)" 1 "mkdir failure wrote the clipboard before failing"
b4_eq "$(b4_notify_count)" 0 "mkdir failure notified"
b4_absent "$B4_DIR/blocker/sub" "mkdir failure created the directory"
b4_rt_leak_ok "mkdir failure temp"

b4_case "share save cp failure (known HEAD leak)"
mkdir -p "$B4_DIR/shots"
chmod 500 "$B4_DIR/shots"
B4_SCREENSHOT_DIR=$B4_DIR/shots
B4_NOTIFY=1
b4_run lerp-share screenshot screen
b4_rc_nonzero "cp failure"
b4_eq "$(b4_wl_count)" 1 "cp failure wrote the clipboard before failing"
b4_eq "$(b4_notify_count)" 0 "cp failure notified"
b4_rt_leak_ok "cp failure temp"
chmod 700 "$B4_DIR/shots"

b4_case "share save overwrites the same-second filename"
B4_SCREENSHOT_DIR=$B4_DIR/shots
b4_payload first
b4_run lerp-share screenshot screen
b4_rc_zero "first same-second save"
b4_payload second
b4_run lerp-share screenshot screen
b4_rc_zero "second same-second save"
want=$B4_DIR/shots/Screenshot-$B4_STAMP.png
b4_eq "$(b4_shot_count "$B4_DIR/shots")" 1 "same-second file count"
printf 'second' >"$B4_DIR/second"
cmp -s "$want" "$B4_DIR/second" || b4_fail "same-second save did not overwrite"
b4_eq "$(wc -l <"$B4_DIR/date.log" | tr -d ' ')" 2 "same-second date calls"
b4_rt_is_clean "same-second temp"

b4_case "share notifications are enabled by any value other than 0"
B4_NOTIFY=1
b4_run lerp-share screenshot screen
b4_rc_zero "notify screenshot"
b4_notify_is "Screenshot copied" "Copied to the clipboard" "screenshot copied notification"
b4_clear_logs
printf 'text body' >"$B4_DIR/text-in"
B4_STDIN=$B4_DIR/text-in
b4_run lerp-share text
b4_rc_zero "notify text"
b4_notify_is "Copied" "Copied to the clipboard" "text copied notification"
b4_clear_logs
printf x >"$B4_DIR/work/one"
b4_run lerp-share file "$B4_DIR/work/one"
b4_rc_zero "notify file"
b4_notify_is "Copied" "Copied the file list to the clipboard" "file copied notification"

b4_case "share empty LERP_SHARE_NOTIFY still enables notifications"
B4_NOTIFY=
printf 'x' >"$B4_DIR/text-in"
B4_STDIN=$B4_DIR/text-in
b4_run lerp-share text
b4_rc_zero "empty notify value"
b4_eq "$(b4_notify_count)" 1 "empty notify value"

b4_case "share ignores a failing notify-send"
b4_mode notify-fail
B4_NOTIFY=1
b4_run lerp-share screenshot screen
b4_rc_zero "failing notify-send"
b4_eq "$(b4_wl_count)" 1 "failing notify-send still copied"
b4_eq "$(b4_notify_count)" 1 "failing notify-send was called"
b4_rt_is_clean "failing notify-send temp"

b4_case "share text copies exact bytes with no MIME type"
printf 'hello\nwörld\n' >"$B4_DIR/text-in"
B4_STDIN=$B4_DIR/text-in
b4_run lerp-share text
b4_rc_zero "text copy"
b4_stdout_empty "text copy stdout"
b4_stderr_empty "text copy stderr"
b4_eq "$(b4_wl_count)" 1 "text copy calls"
b4_expect_wl_args 1 "text wl-copy argv" <<'EOF'
EOF
b4_wl_stdin_is 1 "$B4_DIR/text-in" "text clipboard bytes"
b4_eq "$(b4_notify_count)" 0 "text notify disabled"
b4_rt_is_clean "text temp"

b4_case "share text copies empty stdin"
b4_run lerp-share text
b4_rc_zero "empty text copy"
b4_eq "$(b4_wl_count)" 1 "empty text calls"
b4_wl_stdin_empty 1 "empty text clipboard bytes"

b4_case "share text ignores extra arguments"
printf 'body' >"$B4_DIR/text-in"
B4_STDIN=$B4_DIR/text-in
b4_run lerp-share text extra args
b4_rc_zero "text extra args"
b4_wl_stdin_is 1 "$B4_DIR/text-in" "text extra args bytes"

b4_case "share text keeps wl-copy's own failure status and stderr"
b4_mode wl-fail
B4_NOTIFY=1
printf 'body' >"$B4_DIR/text-in"
B4_STDIN=$B4_DIR/text-in
b4_run lerp-share text
b4_rc_is 7 "text wl-copy failure status"
b4_expect_stderr "text wl-copy failure stderr" <<'EOF'
wl-copy: selection failed
EOF
b4_eq "$(b4_notify_count)" 0 "failed text copy notified"
b4_rt_is_clean "failed text copy temp"

b4_case "share file emits an absolute percent-encoded URI list"
printf x >"$B4_DIR/work/a b.txt"
b4_run lerp-share file "$B4_DIR/work/a b.txt"
b4_rc_zero "file copy with space"
b4_stdout_empty "file copy stdout"
b4_stderr_empty "file copy stderr"
b4_eq "$(b4_wl_count)" 1 "file copy calls"
b4_expect_wl_args 1 "file wl-copy argv" <<'EOF'
--type
text/uri-list
EOF
printf 'file://%s\n' "$B4_DIR/work/a%20b.txt" >"$B4_DIR/expected.uri"
b4_wl_stdin_is 1 "$B4_DIR/expected.uri" "file URI list"
b4_eq "$(cut -f1 "$B4_DIR/realpath.log")" "--" "realpath argv"
b4_eq "$(cut -f2 "$B4_DIR/realpath.log")" "$B4_DIR/work/a b.txt" "realpath path"
b4_eq "$(b4_notify_count)" 0 "file notify disabled"
b4_rt_is_clean "file copy temp"
b4_home_is_empty "file copy HOME writes"
b4_log_is_empty readlink "file copy fell back to readlink"

b4_case "share file preserves order, duplicates, symlinks and special bytes"
mkdir -p "$B4_DIR/work/dir"
printf x >"$B4_DIR/work/a b.txt"
printf x >"$B4_DIR/work/pct%.txt"
printf x >"$B4_DIR/work/héllo.txt"
printf x >"$B4_DIR/work/plain.txt"
ln -s "$B4_DIR/work/plain.txt" "$B4_DIR/work/link.txt"
b4_run lerp-share file "a b.txt" "$B4_DIR/work/pct%.txt" \
  "$B4_DIR/work/héllo.txt" link.txt dir "a b.txt"
b4_rc_zero "file multi"
b4_eq "$(b4_wl_count)" 1 "file multi calls"
b4_expect_wl_args 1 "file multi argv" <<'EOF'
--type
text/uri-list
EOF
{
  printf 'file://%s\n' "$B4_DIR/work/a%20b.txt"
  printf 'file://%s\n' "$B4_DIR/work/pct%25.txt"
  printf 'file://%s\n' "$B4_DIR/work/h%C3%A9llo.txt"
  printf 'file://%s\n' "$B4_DIR/work/plain.txt"
  printf 'file://%s\n' "$B4_DIR/work/dir"
  printf 'file://%s\n' "$B4_DIR/work/a%20b.txt"
} >"$B4_DIR/expected.uri"
b4_wl_stdin_is 1 "$B4_DIR/expected.uri" "file multi URI list"
b4_eq "$(wc -l <"$B4_DIR/expected.uri" | tr -d ' ')" 6 "file multi line count"
b4_eq "$(wc -l <"$B4_DIR/realpath.log" | tr -d ' ')" 6 "file multi resolver calls"
b4_eq "$(cut -f1 "$B4_DIR/realpath.log" | sort -u)" "--" "file multi resolver argv"
{
  printf '%s\n' "a b.txt" "$B4_DIR/work/pct%.txt" "$B4_DIR/work/héllo.txt" \
    "link.txt" "dir" "a b.txt"
} >"$B4_DIR/expected.resolve"
cut -f2 "$B4_DIR/realpath.log" >"$B4_DIR/got.resolve"
cmp -s "$B4_DIR/expected.resolve" "$B4_DIR/got.resolve" || b4_fail "file multi resolver path order"
b4_rt_is_clean "file multi temp"

b4_case "share file accepts relative paths and directories"
mkdir -p "$B4_DIR/work/dir"
printf x >"$B4_DIR/work/plain.txt"
b4_run lerp-share file plain.txt dir
b4_rc_zero "file relative"
printf 'file://%s\nfile://%s\n' "$B4_DIR/work/plain.txt" "$B4_DIR/work/dir" >"$B4_DIR/expected.uri"
b4_wl_stdin_is 1 "$B4_DIR/expected.uri" "file relative URIs"
b4_eq "$(cut -f2 "$B4_DIR/realpath.log" | head -n 1)" "plain.txt" "relative resolver argv"
b4_rt_is_clean "file relative temp"

b4_case "share file requires at least one path"
b4_run lerp-share file
b4_rc_is 1 "file without paths"
b4_stderr_prefix "lerp-share: " "file without paths"
b4_contains "$(b4_err)" "path" "file without paths diagnostic"
b4_eq "$(b4_wl_count)" 0 "file without paths wrote the clipboard"
b4_log_is_empty realpath "file without paths resolved"
b4_rt_is_clean "file without paths temp"

b4_case "share file aborts on a missing path before the clipboard"
printf x >"$B4_DIR/work/one"
b4_run lerp-share file "$B4_DIR/work/one" "$B4_DIR/work/missing"
b4_rc_is 1 "file missing path"
b4_stderr_prefix "lerp-share: " "file missing path"
b4_contains "$(b4_err)" "missing" "file missing path diagnostic"
b4_eq "$(b4_wl_count)" 0 "file missing path wrote the clipboard"
b4_log_is_empty realpath "file missing path resolved"
b4_rt_is_clean "file missing path temp"

b4_case "share file wl-copy failure removes the list"
b4_mode wl-fail
printf x >"$B4_DIR/work/one"
b4_run lerp-share file "$B4_DIR/work/one"
b4_rc_is 1 "file wl-copy failure"
b4_contains "$(b4_err)" "lerp-share: " "file wl-copy failure diagnostic prefix"
b4_contains "$(b4_err)" "wl-copy" "file wl-copy failure diagnostic"
b4_rt_is_clean "file wl-copy failure temp"
b4_eq "$(b4_notify_count)" 0 "file wl-copy failure notified"

b4_case "share ignores LERP_SCREENSHOT_DIR for text and file"
B4_SCREENSHOT_DIR=relative-is-ignored
printf 'body' >"$B4_DIR/text-in"
B4_STDIN=$B4_DIR/text-in
b4_run lerp-share text
b4_rc_zero "text ignores screenshot dir"
b4_clear_logs
printf x >"$B4_DIR/work/one"
b4_run lerp-share file "$B4_DIR/work/one"
b4_rc_zero "file ignores screenshot dir"

b4_case "share uses /tmp when XDG_RUNTIME_DIR is unset"
B4_RUNTIME_SET=0
b4_run lerp-share screenshot screen
b4_rc_zero "XDG unset screenshot"
tmp=$(b4_grim_target)
case "$tmp" in /tmp/lerp-*) ;; *) b4_fail "XDG unset temp path is not /tmp/lerp-*: $tmp" ;; esac
b4_absent "$tmp" "XDG unset temp cleanup"
b4_eq "$(b4_wl_count)" 1 "XDG unset copied"

b4_case "share fails cleanly when XDG_RUNTIME_DIR is missing"
B4_RUNTIME=$B4_DIR/missing-runtime
b4_run lerp-share screenshot screen
b4_rc_is 1 "missing XDG dir"
b4_stdout_empty "missing XDG dir stdout"
b4_log_is_empty grim "missing XDG dir ran grim"
b4_eq "$(b4_wl_count)" 0 "missing XDG dir wrote the clipboard"
b4_absent "$B4_RUNTIME" "missing XDG dir was created"

# ---------------------------------------------------------------------------
# C. lerp-window dispatches, tags, state and failure paths
# ---------------------------------------------------------------------------

b4_case "window pop defaults to 1300x900 centred"
b4_active '{"address":"0xabc","floating":false,"pinned":false,"tags":[]}'
b4_run lerp-window pop
b4_rc_zero "pop defaults"
b4_stdout_empty "pop defaults stdout"
b4_stderr_empty "pop defaults stderr"
b4_only_queries activewindow "pop defaults queries"
b4_expect_dispatches "pop defaults dispatch argv" <<'EOF'
hl.dsp.window.float({ action = "enable", window = "address:0xabc" })
hl.dsp.window.resize({ window = "address:0xabc", x = 1300, y = 900 })
hl.dsp.window.center({ window = "address:0xabc" })
hl.dsp.window.pin({ action = "toggle", window = "address:0xabc" })
hl.dsp.window.tag({ tag = "+lerp-pop", window = "address:0xabc" })
EOF
b4_no_eval "pop defaults ran eval"
b4_no_unexpected "pop defaults"

b4_case "window pop explicit size and position"
b4_active '{"address":"0xabc","floating":false,"pinned":false,"tags":[]}'
b4_run lerp-window pop 1600 1000 50 60
b4_rc_zero "pop explicit"
b4_expect_dispatches "pop explicit dispatch argv" <<'EOF'
hl.dsp.window.float({ action = "enable", window = "address:0xabc" })
hl.dsp.window.resize({ window = "address:0xabc", x = 1600, y = 1000 })
hl.dsp.window.move({ window = "address:0xabc", x = 50, y = 60 })
hl.dsp.window.pin({ action = "toggle", window = "address:0xabc" })
hl.dsp.window.tag({ tag = "+lerp-pop", window = "address:0xabc" })
EOF

b4_case "window pop treats empty size arguments as absent"
b4_active '{"address":"0xabc","floating":true,"pinned":true,"tags":[]}'
b4_run lerp-window pop "" ""
b4_rc_zero "pop empty args"
b4_expect_dispatches "pop empty args dispatch" <<'EOF'
hl.dsp.window.resize({ window = "address:0xabc", x = 1300, y = 900 })
hl.dsp.window.center({ window = "address:0xabc" })
hl.dsp.window.tag({ tag = "+lerp-pop", window = "address:0xabc" })
EOF

b4_case "window pop rejects a lone X"
b4_active '{"address":"0xabc","floating":false,"pinned":false,"tags":[]}'
b4_run lerp-window pop 100 200 5
b4_rc_is 1 "pop lone X"
b4_stderr_prefix "lerp-window: " "pop lone X"
b4_contains "$(b4_err)" "both X and Y" "pop lone X diagnostic"
b4_no_dispatch "pop lone X"

b4_case "window pop rejects a lone Y"
b4_active '{"address":"0xabc","floating":false,"pinned":false,"tags":[]}'
b4_run lerp-window pop 100 200 "" 5
b4_rc_is 1 "pop lone Y"
b4_stderr_prefix "lerp-window: " "pop lone Y"
b4_no_dispatch "pop lone Y"

b4_case "window pop rejects non-numeric sizes and positions"
b4_active '{"address":"0xabc","floating":false,"pinned":false,"tags":[]}'
b4_run lerp-window pop 12x 900
b4_rc_is 1 "pop non-numeric width"
b4_stderr_prefix "lerp-window: " "pop non-numeric width"
b4_no_dispatch "pop non-numeric width"
b4_clear_logs
b4_run lerp-window pop 100 200 nope 5
b4_rc_is 1 "pop non-numeric X"
b4_stderr_prefix "lerp-window: " "pop non-numeric X"
b4_no_dispatch "pop non-numeric X"

b4_case "window pop accepts zero and negative integers"
b4_active '{"address":"0xabc","floating":true,"pinned":true,"tags":[]}'
b4_run lerp-window pop -5 0
b4_rc_zero "pop negative size"
b4_expect_dispatches "pop negative size dispatch" <<'EOF'
hl.dsp.window.resize({ window = "address:0xabc", x = -5, y = 0 })
hl.dsp.window.center({ window = "address:0xabc" })
hl.dsp.window.tag({ tag = "+lerp-pop", window = "address:0xabc" })
EOF

b4_case "window pop ignores arguments after Y"
b4_active '{"address":"0xabc","floating":true,"pinned":true,"tags":[]}'
b4_run lerp-window pop 100 200 5 6 ignored
b4_rc_zero "pop extra args"
b4_expect_dispatches "pop extra args dispatch" <<'EOF'
hl.dsp.window.resize({ window = "address:0xabc", x = 100, y = 200 })
hl.dsp.window.move({ window = "address:0xabc", x = 5, y = 6 })
hl.dsp.window.tag({ tag = "+lerp-pop", window = "address:0xabc" })
EOF

b4_case "window pop skips toggles for already floating and pinned windows"
b4_active '{"address":"0xabc","floating":true,"pinned":true,"tags":[]}'
b4_run lerp-window pop
b4_rc_zero "pop already floating and pinned"
b4_expect_dispatches "pop skips toggles" <<'EOF'
hl.dsp.window.resize({ window = "address:0xabc", x = 1300, y = 900 })
hl.dsp.window.center({ window = "address:0xabc" })
hl.dsp.window.tag({ tag = "+lerp-pop", window = "address:0xabc" })
EOF

b4_case "window pop on a tagged window runs the undo sequence without validation"
b4_active '{"address":"0xabc","floating":true,"pinned":true,"tags":["lerp-pop"]}'
b4_run lerp-window pop nonsense
b4_rc_zero "pop tagged"
b4_expect_dispatches "pop tagged undo" <<'EOF'
hl.dsp.window.tag({ tag = "-lerp-pop", window = "address:0xabc" })
hl.dsp.window.pin({ action = "toggle", window = "address:0xabc" })
hl.dsp.window.float({ action = "toggle", window = "address:0xabc" })
EOF

b4_case "window pop tagged combinations only toggle true flags"
b4_active '{"address":"0xabc","floating":false,"pinned":true,"tags":["lerp-pop"]}'
b4_run lerp-window pop
b4_rc_zero "pop tagged pin-only"
b4_expect_dispatches "pop tagged pin-only dispatch" <<'EOF'
hl.dsp.window.tag({ tag = "-lerp-pop", window = "address:0xabc" })
hl.dsp.window.pin({ action = "toggle", window = "address:0xabc" })
EOF
b4_clear_logs
b4_active '{"address":"0xabc","floating":true,"pinned":false,"tags":["lerp-pop"]}'
b4_run lerp-window pop
b4_rc_zero "pop tagged float-only"
b4_expect_dispatches "pop tagged float-only dispatch" <<'EOF'
hl.dsp.window.tag({ tag = "-lerp-pop", window = "address:0xabc" })
hl.dsp.window.float({ action = "toggle", window = "address:0xabc" })
EOF
b4_clear_logs
b4_active '{"address":"0xabc","floating":false,"pinned":false,"tags":["lerp-pop"]}'
b4_run lerp-window pop
b4_rc_zero "pop tagged bare"
b4_expect_dispatches "pop tagged bare dispatch" <<'EOF'
hl.dsp.window.tag({ tag = "-lerp-pop", window = "address:0xabc" })
EOF

b4_case "window unpop leaves an untagged floating and pinned window alone"
b4_active '{"address":"0xabc","floating":true,"pinned":true,"tags":[]}'
b4_run lerp-window unpop
b4_rc_zero "unpop untagged"
b4_no_dispatch "unpop untagged"
b4_stdout_empty "unpop untagged stdout"

b4_case "window unpop undoes a tagged pop and ignores arguments"
b4_active '{"address":"0xabc","floating":true,"pinned":true,"tags":["lerp-pop"]}'
b4_run lerp-window unpop ignored arguments
b4_rc_zero "unpop tagged"
b4_expect_dispatches "unpop tagged dispatch" <<'EOF'
hl.dsp.window.tag({ tag = "-lerp-pop", window = "address:0xabc" })
hl.dsp.window.pin({ action = "toggle", window = "address:0xabc" })
hl.dsp.window.float({ action = "toggle", window = "address:0xabc" })
EOF

b4_case "window unpop without an active window fails the address check"
b4_active '{}'
b4_run lerp-window unpop
b4_rc_is 1 "unpop no active window"
b4_stderr_prefix "lerp-window: " "unpop no active window"
b4_contains "$(b4_err)" "window address" "unpop no active window diagnostic"
b4_no_dispatch "unpop no active window"

b4_case "window unpop rejects a malformed address"
b4_active '{"address":"not-an-address"}'
b4_run lerp-window unpop
b4_rc_is 1 "unpop malformed address"
b4_stderr_prefix "lerp-window: " "unpop malformed address"
b4_no_dispatch "unpop malformed address"

b4_case "window pop stops at the first rejected dispatch"
b4_active '{"address":"0xabc","floating":false,"pinned":false,"tags":[]}'
b4_mode dispatch-fail
b4_run lerp-window pop
b4_rc_is 1 "pop dispatch failure"
b4_stderr_prefix "lerp-window: " "pop dispatch failure"
b4_contains "$(b4_err)" "dispatch failed" "pop dispatch failure diagnostic"
b4_expect_dispatches "pop dispatch failure leaves one call" <<'EOF'
hl.dsp.window.float({ action = "enable", window = "address:0xabc" })
EOF

b4_case "window pop stops mid-sequence on a rejected dispatch"
b4_active '{"address":"0xabc","floating":false,"pinned":false,"tags":[]}'
printf 'resize' >"$B4_DIR/mode-dispatch-match"
b4_run lerp-window pop
b4_rc_is 1 "pop mid dispatch failure"
b4_contains "$(b4_err)" "resize" "pop mid dispatch diagnostic"
b4_expect_dispatches "pop mid dispatch leaves two calls" <<'EOF'
hl.dsp.window.float({ action = "enable", window = "address:0xabc" })
hl.dsp.window.resize({ window = "address:0xabc", x = 1300, y = 900 })
EOF

b4_case "window pop treats a failed activewindow query as no window"
b4_active '{"address":"0xabc","floating":false,"pinned":false,"tags":[]}'
b4_mode activewindow-fail
b4_run lerp-window pop
b4_rc_is 1 "pop activewindow failure"
b4_stderr_prefix "lerp-window: " "pop activewindow failure"
b4_contains "$(b4_err)" "window address" "pop activewindow diagnostic"
b4_no_dispatch "pop activewindow failure"

b4_case "window minimize uses native state when the client has the key"
b4_active '{"address":"0xabc"}'
b4_clients '[{"address":"0xabc","workspace":{"id":2,"name":"2"},"tags":[],"minimized":false}]'
b4_run lerp-window minimize 0xabc
b4_rc_zero "native minimize"
b4_only_queries clients "native minimize queries"
b4_expect_dispatches "native minimize dispatch" <<'EOF'
hl.dsp.window.minimize({ action = "set", window = "address:0xabc" })
EOF

b4_case "window minimize silently ignores a valid but unknown address"
b4_clients '[{"address":"0xbbb","workspace":{"id":2,"name":"2"},"tags":[]}]'
b4_run lerp-window minimize 0xabc
b4_rc_zero "minimize unknown address"
b4_no_dispatch "minimize unknown address"

b4_case "window minimize ignores extra arguments"
b4_clients '[{"address":"0xabc","workspace":{"id":3,"name":"3"},"tags":[],"minimized":false}]'
b4_run lerp-window minimize 0xabc ignored ignored
b4_rc_zero "minimize extra args"
b4_expect_dispatches "minimize extra args dispatch" <<'EOF'
hl.dsp.window.minimize({ action = "set", window = "address:0xabc" })
EOF

b4_case "window minimize uses the focused address and rejects no focus"
b4_active '{"address":"0xabc"}'
b4_clients '[{"address":"0xabc","workspace":{"id":2,"name":"2"},"tags":[],"minimized":false}]'
b4_run lerp-window minimize
b4_rc_zero "minimize focused"
b4_contains "$(b4_dispatches)" "window.minimize" "minimize focused dispatch"
b4_clear_logs
b4_active '{}'
b4_run lerp-window minimize
b4_rc_is 1 "minimize no focus"
b4_stderr_prefix "lerp-window: " "minimize no focus"
b4_no_dispatch "minimize no focus"

b4_case "window restore-minimized native rows in client order"
b4_clients '[{"address":"0xaaa","workspace":{"id":1},"minimized":true},{"address":"0xbbb","workspace":{"id":1},"minimized":false},{"address":"0xccc","workspace":{"id":2},"minimized":true}]'
b4_run lerp-window restore-minimized
b4_rc_zero "native restore"
b4_expect_dispatches "native restore dispatch" <<'EOF'
hl.dsp.window.minimize({ action = "unset", window = "address:0xaaa" })
hl.dsp.window.minimize({ action = "unset", window = "address:0xccc" })
EOF

b4_case "window restore-minimized aborts at a malformed address"
b4_clients '[{"address":"0xaaa","workspace":{"id":1},"minimized":true},{"address":"bad","workspace":{"id":1},"minimized":true}]'
b4_run lerp-window restore-minimized
b4_rc_is 1 "restore malformed address"
b4_stderr_prefix "lerp-window: " "restore malformed address"
b4_expect_dispatches "restore malformed address partial" <<'EOF'
hl.dsp.window.minimize({ action = "unset", window = "address:0xaaa" })
EOF

b4_case "window restore-minimized does nothing for an empty list"
b4_clients '[]'
b4_run lerp-window restore-minimized
b4_rc_zero "restore empty"
b4_no_dispatch "restore empty"

b4_case "window restore-minimized does nothing for invalid JSON"
b4_clients 'not json'
b4_run lerp-window restore-minimized
b4_rc_zero "restore invalid JSON"
b4_stdout_empty "restore invalid JSON stdout"
b4_no_dispatch "restore invalid JSON"

b4_case "window show-minimized restores minimized windows"
b4_clients '[{"address":"0xaaa","workspace":{"id":1},"minimized":true}]'
b4_run lerp-window show-minimized
b4_rc_zero "show native"
b4_only_queries clients "show native queries"
b4_expect_dispatches "show native dispatch" <<'EOF'
hl.dsp.window.minimize({ action = "unset", window = "address:0xaaa" })
EOF

b4_case "window show-minimized does nothing when no windows are minimized"
b4_clients '[]'
b4_run lerp-window show-minimized
b4_rc_zero "show empty"
b4_only_queries clients "show empty queries"
b4_no_dispatch "show empty"

b4_case "window tiled-fullscreen turns client fullscreen off from 2"
b4_active '{"address":"0xabc","fullscreenClient":2}'
b4_run lerp-window tiled-fullscreen
b4_rc_zero "tiled from 2"
b4_expect_dispatches "tiled from 2 dispatch" <<'EOF'
hl.dsp.window.fullscreen_state({ internal = 0, client = 0, window = "address:0xabc" })
EOF

b4_case "window tiled-fullscreen turns client fullscreen on from any other value"
for fs in 0 1 3 missing; do
  b4_clear_logs
  if [ "$fs" = missing ]; then
    b4_active '{"address":"0xabc"}'
  else
    b4_active "{\"address\":\"0xabc\",\"fullscreenClient\":$fs}"
  fi
  b4_run lerp-window tiled-fullscreen
  b4_rc_zero "tiled from $fs"
  printf '%s\n' 'hl.dsp.window.fullscreen_state({ internal = 0, client = 2, window = "address:0xabc" })' >"$B4_DIR/expected.one"
  b4_dispatches >"$B4_DIR/got.one"
  cmp -s "$B4_DIR/expected.one" "$B4_DIR/got.one" || b4_fail "tiled from $fs dispatch: $(b4_dispatches)"
done

b4_case "window tiled-fullscreen floors a fractional client state"
b4_active '{"address":"0xabc","fullscreenClient":2.9}'
b4_run lerp-window tiled-fullscreen
b4_rc_zero "tiled 2.9"
b4_expect_dispatches "tiled 2.9 dispatch" <<'EOF'
hl.dsp.window.fullscreen_state({ internal = 0, client = 0, window = "address:0xabc" })
EOF
b4_clear_logs
b4_active '{"address":"0xabc","fullscreenClient":1.9}'
b4_run lerp-window tiled-fullscreen
b4_rc_zero "tiled 1.9"
b4_expect_dispatches "tiled 1.9 dispatch" <<'EOF'
hl.dsp.window.fullscreen_state({ internal = 0, client = 2, window = "address:0xabc" })
EOF

b4_case "window tiled-fullscreen rejects a malformed address"
b4_active '{"address":"0xzz"}'
b4_run lerp-window tiled-fullscreen
b4_rc_is 1 "tiled malformed address"
b4_stderr_prefix "lerp-window: " "tiled malformed address"
b4_no_dispatch "tiled malformed address"

b4_case "window transparency toggles the opaque property"
b4_active '{"address":"0xabc"}'
b4_run lerp-window transparency
b4_rc_zero "transparency"
b4_expect_dispatches "transparency dispatch" <<'EOF'
hl.dsp.window.set_prop({ window = "address:0xabc", prop = "opaque", value = "toggle" })
EOF

b4_case "window transparency rejects a malformed address"
b4_active '{"address":"nope"}'
b4_run lerp-window transparency
b4_rc_is 1 "transparency malformed address"
b4_stderr_prefix "lerp-window: " "transparency malformed address"
b4_no_dispatch "transparency malformed address"

b4_case "window close-all closes every client in reported order"
b4_clients '[{"address":"0xaaa","workspace":{"id":1,"name":"1"}},{"address":"0xbbb","workspace":{"id":-99,"name":"special:minimized"}},{"address":"0xccc","workspace":{"id":2,"name":"2"}}]'
b4_run lerp-window close-all
b4_rc_zero "close-all"
b4_expect_dispatches "close-all dispatch order" <<'EOF'
hl.dsp.window.close({ window = "address:0xaaa" })
hl.dsp.window.close({ window = "address:0xbbb" })
hl.dsp.window.close({ window = "address:0xccc" })
EOF

b4_case "window close-all with no clients does nothing"
b4_clients '[]'
b4_run lerp-window close-all ignored
b4_rc_zero "close-all empty"
b4_no_dispatch "close-all empty"

b4_case "window close-all aborts at a malformed address"
b4_clients '[{"address":"0xaaa"},{"address":"bad"},{"address":"0xccc"}]'
b4_run lerp-window close-all
b4_rc_is 1 "close-all malformed"
b4_stderr_prefix "lerp-window: " "close-all malformed"
b4_expect_dispatches "close-all malformed partial" <<'EOF'
hl.dsp.window.close({ window = "address:0xaaa" })
EOF

b4_case "window close-all stops at a rejected dispatch"
b4_clients '[{"address":"0xaaa"},{"address":"0xbbb"},{"address":"0xccc"}]'
printf 'address:0xbbb' >"$B4_DIR/mode-dispatch-match"
b4_run lerp-window close-all
b4_rc_is 1 "close-all rejected"
b4_expect_dispatches "close-all rejected partial" <<'EOF'
hl.dsp.window.close({ window = "address:0xaaa" })
hl.dsp.window.close({ window = "address:0xbbb" })
EOF

b4_case "window --state prints sorted compact defaults and values"
b4_active "$(cat "$FIX/data/active-window-full.json")"
b4_run lerp-window --state
b4_rc_zero "--state full"
b4_only_queries activewindow "--state queries"
b4_expect_stdout_file "$FIX/expected/state-full.json" "--state full output"
b4_stderr_empty "--state full stderr"

b4_case "window --state prints defaults without an active window"
b4_active '{}'
b4_run lerp-window --state
b4_rc_zero "--state defaults"
b4_expect_stdout "--state defaults output" <<'EOF'
{"address":"","class":"","floating":false,"fullscreenClient":0,"pinned":false,"tags":[],"title":""}
EOF

b4_case "window --state uses exact boolean truth"
b4_active '{"address":"0xabc","floating":1,"pinned":"true"}'
b4_run lerp-window --state
b4_rc_zero "--state truthiness"
b4_expect_stdout "--state truthiness output" <<'EOF'
{"address":"0xabc","class":"","floating":false,"fullscreenClient":0,"pinned":false,"tags":[],"title":""}
EOF

b4_case "window state alias and extra arguments"
b4_active '{"address":"0xabc","class":"X"}'
b4_run lerp-window state ignored
b4_rc_zero "state alias"
b4_expect_stdout "state alias output" <<'EOF'
{"address":"0xabc","class":"X","floating":false,"fullscreenClient":0,"pinned":false,"tags":[],"title":""}
EOF

b4_case "window --state still prints defaults when the query fails"
b4_mode activewindow-fail
b4_run lerp-window --state
b4_rc_zero "--state query failure"
b4_expect_stdout "--state query failure output" <<'EOF'
{"address":"","class":"","floating":false,"fullscreenClient":0,"pinned":false,"tags":[],"title":""}
EOF

b4_case "window --state prints nothing for invalid JSON"
b4_active 'not json'
b4_run lerp-window --state
b4_rc_zero "--state invalid JSON"
b4_stdout_empty "--state invalid JSON stdout"

b4_case "window --state fails without output for a malformed fullscreenClient"
b4_active '{"address":"0xabc","fullscreenClient":"x"}'
b4_run lerp-window --state
b4_rc_nonzero "--state malformed fullscreenClient"
b4_stdout_empty "--state malformed fullscreenClient stdout"

# ---------------------------------------------------------------------------
# D. lerp-workspace layouts, TSV ordering and eval argv
# ---------------------------------------------------------------------------

b4_case "workspace current prints the active tiled layout"
b4_workspace '{"id":3,"tiledLayout":"scrolling"}'
b4_run lerp-workspace current
b4_rc_zero "current scrolling"
b4_expect_stdout "current scrolling output" <<'EOF'
scrolling
EOF
b4_no_eval "current ran eval"

b4_case "workspace current defaults to dwindle"
b4_workspace '{"id":3,"tiledLayout":""}'
b4_run lerp-workspace current
b4_rc_zero "current empty layout"
b4_expect_stdout "current empty output" <<'EOF'
dwindle
EOF
b4_clear_logs
b4_workspace '{"id":3}'
b4_run lerp-workspace current
b4_rc_zero "current missing layout"
b4_expect_stdout "current missing output" <<'EOF'
dwindle
EOF
b4_clear_logs
b4_workspace ''
b4_run lerp-workspace current
b4_rc_zero "current empty payload"
b4_expect_stdout "current empty payload output" <<'EOF'
dwindle
EOF

b4_case "workspace current prints named-workspace layouts too"
b4_workspace '{"id":-99,"name":"special:x","tiledLayout":"master"}'
b4_run lerp-workspace current
b4_rc_zero "current named"
b4_expect_stdout "current named output" <<'EOF'
master
EOF

b4_case "workspace current fails without stdout on a query failure"
b4_mode activeworkspace-fail
b4_run lerp-workspace current
b4_rc_nonzero "current query failure"
b4_stdout_empty "current query failure stdout"
b4_not_contains "$(b4_err)" "activeworkspace request failed" "current suppressed hyprctl stderr"

b4_case "workspace current fails without stdout on invalid JSON"
b4_workspace 'not json'
b4_run lerp-workspace current
b4_rc_nonzero "current invalid JSON"
b4_stdout_empty "current invalid JSON stdout"

b4_case "workspace set applies and prints the layout"
b4_workspace '{"id":3,"tiledLayout":"dwindle"}'
b4_run lerp-workspace set scrolling
b4_rc_zero "set scrolling"
b4_expect_stdout "set scrolling output" <<'EOF'
scrolling
EOF
b4_expect_evals "set scrolling eval argv" <<'EOF'
hl.workspace_rule({ workspace = "3", layout = "scrolling" })
EOF

b4_case "workspace set requires a layout before querying"
b4_run lerp-workspace set
b4_rc_is 1 "set missing layout"
b4_stderr_prefix "lerp-workspace: " "set missing layout"
b4_contains "$(b4_err)" "layout" "set missing layout diagnostic"
b4_log_is_empty hyprctl "set missing layout queried"
b4_no_eval "set missing layout"

b4_case "workspace set validates the layout characters"
b4_workspace '{"id":3,"tiledLayout":"dwindle"}'
b4_run lerp-workspace set 'bad layout'
b4_rc_is 1 "set bad characters"
b4_stderr_prefix "lerp-workspace: " "set bad characters"
b4_contains "$(b4_err)" "bad layout" "set bad characters diagnostic"
b4_no_eval "set bad characters"

b4_case "workspace set accepts syntactically valid unknown layouts"
b4_workspace '{"id":3,"tiledLayout":"dwindle"}'
b4_run lerp-workspace set My_Layout-2
b4_rc_zero "set unknown layout"
b4_expect_stdout "set unknown layout output" <<'EOF'
My_Layout-2
EOF
b4_expect_evals "set unknown layout eval" <<'EOF'
hl.workspace_rule({ workspace = "3", layout = "My_Layout-2" })
EOF

b4_case "workspace set rejects named and special workspaces"
b4_workspace '{"id":-99,"name":"special:x","tiledLayout":"dwindle"}'
b4_run lerp-workspace set dwindle
b4_rc_is 1 "set special workspace"
b4_stderr_prefix "lerp-workspace: " "set special workspace"
b4_contains "$(b4_err)" "named" "set special workspace diagnostic"
b4_no_eval "set special workspace"

b4_case "workspace set rejects zero and negative ids"
b4_workspace '{"id":0,"tiledLayout":"dwindle"}'
b4_run lerp-workspace set dwindle
b4_rc_is 1 "set zero id"
b4_no_eval "set zero id"
b4_clear_logs
b4_workspace '{"id":-2,"tiledLayout":"dwindle"}'
b4_run lerp-workspace set dwindle
b4_rc_is 1 "set negative id"
b4_no_eval "set negative id"

b4_case "workspace set reports an eval failure without stdout"
b4_workspace '{"id":3,"tiledLayout":"dwindle"}'
b4_mode eval-fail
b4_run lerp-workspace set scrolling
b4_rc_is 1 "set eval failure"
b4_stdout_empty "set eval failure stdout"
b4_stderr_prefix "lerp-workspace: " "set eval failure"
b4_expect_evals "set eval failure argv" <<'EOF'
hl.workspace_rule({ workspace = "3", layout = "scrolling" })
EOF

b4_case "workspace set ignores extra arguments"
b4_workspace '{"id":3,"tiledLayout":"dwindle"}'
b4_run lerp-workspace set dwindle ignored
b4_rc_zero "set extra args"
b4_expect_stdout "set extra args output" <<'EOF'
dwindle
EOF

b4_case "workspace cycle swaps dwindle and scrolling"
b4_workspace '{"id":3,"tiledLayout":"dwindle"}'
b4_run lerp-workspace cycle
b4_rc_zero "cycle default dwindle"
b4_expect_stdout "cycle default output" <<'EOF'
scrolling
EOF
b4_expect_evals "cycle default eval" <<'EOF'
hl.workspace_rule({ workspace = "3", layout = "scrolling" })
EOF
b4_clear_logs
b4_workspace '{"id":3,"tiledLayout":"scrolling"}'
b4_run lerp-workspace cycle back
b4_rc_zero "cycle back scrolling"
b4_expect_stdout "cycle back output" <<'EOF'
dwindle
EOF
b4_expect_evals "cycle back eval" <<'EOF'
hl.workspace_rule({ workspace = "3", layout = "dwindle" })
EOF
b4_clear_logs
# HEAD reads an empty tiledLayout as the dwindle default, so it swaps to
# scrolling; the spec's prose says "everything else -> dwindle", but the code
# (and this harness) treats empty as dwindle before choosing the next layout.
b4_workspace '{"id":3,"tiledLayout":""}'
b4_run lerp-workspace cycle next
b4_rc_zero "cycle empty"
b4_expect_stdout "cycle empty output" <<'EOF'
scrolling
EOF
b4_expect_evals "cycle empty eval" <<'EOF'
hl.workspace_rule({ workspace = "3", layout = "scrolling" })
EOF
b4_clear_logs
b4_workspace '{"id":3,"tiledLayout":"master"}'
b4_run lerp-workspace cycle
b4_rc_zero "cycle third layout"
b4_expect_stdout "cycle third output" <<'EOF'
dwindle
EOF

b4_case "workspace cycle rejects a bad direction before querying"
b4_run lerp-workspace cycle sideways
b4_rc_is 1 "cycle bad direction"
b4_stderr_prefix "lerp-workspace: " "cycle bad direction"
b4_contains "$(b4_err)" "next or back" "cycle bad direction diagnostic"
b4_log_is_empty hyprctl "cycle bad direction queried"
b4_no_eval "cycle bad direction"

b4_case "workspace cycle rejects a special workspace without eval"
b4_workspace '{"id":-99,"name":"special:x","tiledLayout":"dwindle"}'
b4_run lerp-workspace cycle
b4_rc_is 1 "cycle special workspace"
b4_no_eval "cycle special workspace"

b4_case "workspace cycle reports an eval failure"
b4_workspace '{"id":3,"tiledLayout":"dwindle"}'
b4_mode eval-fail
b4_run lerp-workspace cycle
b4_rc_is 1 "cycle eval failure"
b4_stdout_empty "cycle eval failure stdout"

b4_case "workspace cycle ignores extra arguments"
b4_workspace '{"id":3,"tiledLayout":"dwindle"}'
b4_run lerp-workspace cycle next ignored
b4_rc_zero "cycle extra args"
b4_expect_stdout "cycle extra args output" <<'EOF'
scrolling
EOF

b4_case "workspace list sorts, defaults and falls back"
b4_workspaces "$(cat "$FIX/data/workspaces-list.json")"
b4_run lerp-workspace list
b4_rc_zero "list"
b4_expect_stdout_file "$FIX/expected/workspaces-list.tsv" "list TSV"

b4_case "workspace list prints nothing for an empty list"
b4_workspaces '[]'
b4_run lerp-workspace list
b4_rc_zero "list empty"
b4_stdout_empty "list empty stdout"

b4_case "workspace list fails on invalid JSON"
b4_workspaces 'not json'
b4_run lerp-workspace list
b4_rc_nonzero "list invalid JSON"
b4_stdout_empty "list invalid JSON stdout"

b4_case "workspace list ignores extra arguments"
b4_workspaces '[]'
b4_run lerp-workspace list ignored
b4_rc_zero "list extra args"
b4_stdout_empty "list extra args stdout"

# ---------------------------------------------------------------------------
# E. Cross-cutting invariants
# ---------------------------------------------------------------------------

b4_case "successful helpers write no files under HOME"
b4_active '{"address":"0xabc","floating":true,"pinned":true,"tags":[]}'
printf 'body' >"$B4_DIR/text-in"
B4_STDIN=$B4_DIR/text-in
b4_run lerp-share text
b4_rc_zero "cross share text"
b4_clear_logs
b4_run lerp-window pop
b4_rc_zero "cross window pop"
b4_clear_logs
b4_workspace '{"id":3,"tiledLayout":"dwindle"}'
b4_run lerp-workspace set scrolling
b4_rc_zero "cross workspace set"
b4_clear_logs
b4_run lerp-workspace cycle
b4_rc_zero "cross workspace cycle"
b4_clear_logs
b4_run lerp-workspace list
b4_rc_zero "cross workspace list"
b4_home_is_empty "cross-case HOME writes"

b4_case "fixtures are first and only on PATH"
got=$(env -i PATH="$B4_BIN" /bin/sh -c 'command -v grim; command -v slurp; command -v wl-copy; command -v notify-send; command -v hyprctl')
want=$(printf '%s\n' "$B4_BIN/grim" "$B4_BIN/slurp" "$B4_BIN/wl-copy" "$B4_BIN/notify-send" "$B4_BIN/hyprctl")
b4_eq "$got" "$want" "fake PATH resolution"
b4_eq "$(cat "$B4_DIR/env.log" 2>/dev/null || :)" "" "env log before a run"

b4_case "fake grim refuses a non-harness target"
env -i PATH="$B4_BIN" FAKE_STATE_DIR="$B4_DIR" "$FIX/bin/grim" /tmp/not-a-lerp-capture.png >"$B4_DIR/got.out" 2>"$B4_DIR/got.err"
rc=$?
b4_eq "$rc" 99 "fake grim privacy guard status"
b4_contains "$(cat "$B4_DIR/got.err")" "PRIVACY-VIOLATION" "fake grim privacy guard message"
b4_nonempty "$(cat "$B4_DIR/privacy.log")" "fake grim privacy log"

if [ "$B4_BAD" -eq 0 ]; then
  echo "hypr-helpers-actions: ok"
else
  echo "hypr-helpers-actions: FAILED" >&2
fi
exit "$B4_BAD"
