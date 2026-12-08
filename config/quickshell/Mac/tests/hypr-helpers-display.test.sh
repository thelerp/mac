#!/bin/bash
# Behavioural contract harness for lerp-appearance, lerp-monitor and
# lerp-scale-fix (B4-G2). The production helpers run with env -i against a fake
# hyprctl, fake sleep/date and temporary XDG roots. No live compositor, no
# helper, no user path is reachable.
#
# The test asserts argv, stdout/stderr, exit classes, state/log bytes and the
# documented current defects. It is intentionally independent of the source
# language of the helpers.
set -o pipefail

here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
root=$(CDPATH='' cd -- "$here/.." && pwd)
repo=$(CDPATH='' cd -- "$root/../../.." && pwd)
fix="$here/hypr-helpers-display-fixtures"
core_dir=${LERP_CORE_DIR:-$repo/../core}
app="$core_dir/bin/lerp-appearance"
mon="$core_dir/bin/lerp-monitor"
lerp_dir="$repo/../lerp"
if [ -n "${LERP_DIR:-}" ] && [ ! -d "$LERP_DIR/plugins/builtin" ] && [ ! -f "$LERP_DIR/shell.qml" ]; then
    lerp_dir="$LERP_DIR"
fi
scale="$lerp_dir/bin/lerp-scale-fix"

b4_pass=0
b4_fail=0
# shellcheck source=hypr-helpers-display-fixtures/lib.sh
# shellcheck disable=SC1090,SC1091
. "$fix/lib.sh"

command -v jq >/dev/null 2>&1 || {
    echo "hypr-helpers-display: jq is required" >&2
    exit 1
}

tmp=$(mktemp -d "/tmp/lerp-hypr-helpers-display.XXXXXX")
# lib.sh writes its expected files below TMP.
# shellcheck disable=SC2034
TMP=$tmp
trap 'rm -rf "$tmp"' EXIT INT TERM
mkdir -p "$tmp/cases"

make_path() { # dir
    mkdir -p "$1"
    cp "$fix/bin/hyprctl" "$fix/bin/sleep" "$fix/bin/date" "$1/"
    chmod 755 "$1/hyprctl" "$1/sleep" "$1/date"
    for tool in sed head grep cat mktemp mkdir mv chmod jq awk; do
        resolved=$(command -v "$tool") || {
            echo "hypr-helpers-display: $tool is required" >&2
            exit 1
        }
        ln -s "$resolved" "$1/$tool"
    done
}

path_base="$tmp/path-base"
make_path "$path_base"
path_no_hyprctl="$tmp/path-no-hyprctl"
cp -a "$path_base" "$path_no_hyprctl"
rm -f "$path_no_hyprctl/hyprctl"
path_no_jq="$tmp/path-no-jq"
cp -a "$path_base" "$path_no_jq"
rm -f "$path_no_jq/jq"
path_no_awk="$tmp/path-no-awk"
cp -a "$path_base" "$path_no_awk"
rm -f "$path_no_awk/awk"
path_no_date="$tmp/path-no-date"
cp -a "$path_base" "$path_no_date"
rm -f "$path_no_date/date"

CALL_MONITORS_ALL=$(printf 'monitors\tall\t-j')
CALL_MONITORS=$(printf 'monitors\t-j')

# new_case NAME: fresh isolated roots and base JSON for one scenario.
new_case() {
    CASE="$tmp/cases/$1"
    rm -rf "$CASE"
    mkdir -p "$CASE/fakehome" "$CASE/rt" "$CASE/state" "$CASE/config" "$CASE/cache" \
        "$CASE/xbin" "$CASE/tmp" "$CASE/fake/getoption"
    cp "$fix"/data/appearance/getoption/* "$CASE/fake/getoption/"
    cp "$fix/data/monitor/monitors-all.json" "$CASE/fake/monitors-all.json"
    cp "$fix/data/scale/monitors.json" "$CASE/fake/monitors.json"
    : > "$CASE/hyprctl.log"
    : > "$CASE/sleep.log"
    OUT_FILE="$CASE/out"
    ERR_FILE="$CASE/err"
    : > "$OUT_FILE"
    : > "$ERR_FILE"
    STATE_DIR="$CASE/rt/lerp"
    STATE_FILE="$STATE_DIR/appearance.state"
    LOG_DIR="$CASE/state/lerp"
    LOG_FILE="$LOG_DIR/scale-fix.log"
    CASE_PATH="$path_base"
    ENVS=(
        "HOME=$CASE/fakehome"
        "XDG_RUNTIME_DIR=$CASE/rt"
        "XDG_STATE_HOME=$CASE/state"
        "XDG_CONFIG_HOME=$CASE/config"
        "XDG_BIN_HOME=$CASE/xbin"
        "XDG_CACHE_HOME=$CASE/cache"
        "TMPDIR=$CASE/tmp"
        "LC_ALL=C"
        "LANG=C"
        "TZ=UTC"
        "FAKE_DIR=$CASE/fake"
        "FAKE_HYPRCTL_LOG=$CASE/hyprctl.log"
        "FAKE_SLEEP_LOG=$CASE/sleep.log"
        "FAKE_DATE=2026-11-24 12:34:56"
    )
    EXTRA=()
}

run_tool() {
    : > "$OUT_FILE"
    : > "$ERR_FILE"
    env -i PATH="$CASE_PATH" "${ENVS[@]}" "${EXTRA[@]}" "$@" \
        >"$OUT_FILE" 2>"$ERR_FILE"
    RC=$?
}

run_appearance() { run_tool "$app" "$@"; }
run_monitor() { run_tool "$mon" "$@"; }
run_scale() { run_tool /bin/sh "$scale" "$@"; }

clear_calls() {
    : > "$CASE/hyprctl.log"
    : > "$CASE/sleep.log"
    rm -f "$CASE/fake/eval.count" "$CASE/fake/monitors-all.count" \
        "$CASE/fake/monitors.count"
}

get_path() { printf '%s/getoption/%s' "$CASE/fake" "$1"; }

set_get_json() { # option json
    printf '%s\n' "$2" > "$(get_path "$1").json"
    rm -f "$(get_path "$1").rc" "$(get_path "$1").stderr"
}

set_get_empty() { # option
    : > "$(get_path "$1").json"
    rm -f "$(get_path "$1").rc" "$(get_path "$1").stderr"
}

set_get_invalid() { # option
    cp "$fix/data/appearance/invalid.json" "$(get_path "$1").json"
    rm -f "$(get_path "$1").rc" "$(get_path "$1").stderr"
}

set_bool() { set_get_json "$1" "{\"bool\":$2}"; }
set_int() { set_get_json "$1" "{\"int\":$2}"; }
set_vec2() { set_get_json "$1" "{\"vec2\":$2}"; }

set_eval_fail_count() { printf '%s\n' "$1" > "$CASE/fake/eval.fail-count"; }
set_eval_fail_at() { printf '%s\n' "$1" > "$CASE/fake/eval.fail-at"; }
set_eval_fail_match() { printf '%s\n' "$1" > "$CASE/fake/eval.fail-match"; }

set_monitors_all_fail_count() { printf '%s\n' "$1" > "$CASE/fake/monitors-all.fail-count"; }
set_monitors_all_fail_at() { printf '%s\n' "$1" > "$CASE/fake/monitors-all.fail-at"; }
set_scale_fail_count() { printf '%s\n' "$1" > "$CASE/fake/monitors.fail-count"; }

write_state() { # lines...
    mkdir -p "$STATE_DIR"
    : > "$STATE_FILE"
    for line in "$@"; do printf '%s\n' "$line" >> "$STATE_FILE"; done
}

write_state_raw() { # here-doc on stdin
    mkdir -p "$STATE_DIR"
    cat > "$STATE_FILE"
}

assert_state_set() { # name lines...
    name=$1
    shift
    : > "$tmp/state.want"
    for line in "$@"; do printf '%s\n' "$line" >> "$tmp/state.want"; done
    sort "$tmp/state.want" > "$tmp/state.want.sorted"
    if [ -f "$STATE_FILE" ] && sort "$STATE_FILE" > "$tmp/state.got" &&
        cmp -s "$tmp/state.want.sorted" "$tmp/state.got"; then
        b4_ok
    else
        b4_bad "$name (state differs)"
    fi
}

expect_calls() { : > "$CASE/expected.calls"; }
add_get() { printf 'getoption\t%s\t-j\n' "$1" >> "$CASE/expected.calls"; }
add_eval() { printf 'eval\t%s\n' "$1" >> "$CASE/expected.calls"; }
add_monitors_all() { printf 'monitors\tall\t-j\n' >> "$CASE/expected.calls"; }
add_monitors() { printf 'monitors\t-j\n' >> "$CASE/expected.calls"; }

# ---------------------------------------------------------------- harness ----
new_case harness
got=$(env -i PATH="$CASE_PATH" /bin/sh -c 'command -v hyprctl')
assert_eq "fake hyprctl is the only resolved one" "$CASE_PATH/hyprctl" "$got"
env -i PATH="$CASE_PATH" /bin/sh -c 'test -z "${HYPRLAND_INSTANCE_SIGNATURE:-}"'
assert_eq "no compositor signature in the isolated env" 0 "$?"
clear_calls
run_tool "$CASE_PATH/hyprctl" board
assert_rc "unknown fake verb exits 127" 127
assert_call "unknown fake verb is logged" "$(printf 'board')"
assert_no_user_writes "harness leaves user roots empty"
clear_calls

# ------------------------------------------------------ appearance surface ----
new_case appearance-surface
for arg in -h --help help; do
    clear_calls
    run_appearance "$arg"
    assert_rc "appearance $arg exit 0" 0
    assert_stderr_empty "appearance $arg stderr empty"
    assert_stdout_contains "appearance $arg names command" "lerp-appearance"
    for sub in status animations blur shadows reduce-motion gaps corners aspect; do
        assert_stdout_contains "appearance $arg lists $sub" "$sub"
    done
    assert_stdout_contains "appearance $arg lists boolean modes" "on|off|toggle"
    assert_stdout_contains "appearance $arg lists corner modes" "theme|sharp|rounded|toggle"
    assert_file_not_contains "appearance $arg no shell source" "$OUT_FILE" "set -euo"
    assert_file_not_contains "appearance $arg no function body" "$OUT_FILE" "usage()"
    assert_file_empty "appearance $arg no hyprctl" "$CASE/hyprctl.log"
done
clear_calls
run_appearance
assert_rc "appearance no argument exit 0" 0
assert_stderr_empty "appearance no argument stderr empty"
assert_stdout_contains "appearance no argument usage" "lerp-appearance"
assert_file_empty "appearance no argument no hyprctl" "$CASE/hyprctl.log"

clear_calls
run_appearance wat
assert_rc "appearance unknown exit 2" 2
assert_stdout_empty "appearance unknown stdout empty"
assert_stderr_contains "appearance unknown usage on stderr" "lerp-appearance"
assert_stderr_contains "appearance unknown stderr lists status" "status"
assert_file_empty "appearance unknown no hyprctl" "$CASE/hyprctl.log"

for command in status animations blur shadows reduce-motion gaps corners aspect; do
    new_case "appearance-missing-hyprctl-$command"
    CASE_PATH="$path_no_hyprctl"
    run_appearance "$command"
    assert_rc "appearance $command missing hyprctl exit 1" 1
    assert_stdout_empty "appearance $command missing hyprctl stdout empty"
    assert_stderr_line "appearance $command missing hyprctl text" \
        'lerp-appearance: hyprctl not found (is this a Hyprland session?)'
    assert_file_empty "appearance $command missing hyprctl no call" "$CASE/hyprctl.log"
done

new_case appearance-missing-jq
CASE_PATH="$path_no_jq"
run_appearance animations on
assert_rc_nonzero "appearance action missing jq fails"
assert_stdout_empty "appearance action missing jq stdout empty"
assert_no_eval "appearance action missing jq no eval"
assert_call_count "appearance action missing jq still read" "getoption	" 1

new_case appearance-invalid-modes
run_appearance animations ON
assert_rc "appearance animations ON exit 1" 1
assert_stdout_empty "appearance animations ON stdout empty"
assert_stderr_line "appearance animations ON text" \
    'lerp-appearance: animations expects on, off or toggle'
assert_call_count "appearance animations ON reads once" "getoption	" 1
assert_no_eval "appearance animations ON no eval"
assert_file_absent "appearance animations ON no state" "$STATE_FILE"

clear_calls
run_appearance corners on
assert_rc "appearance corners on exit 1" 1
assert_stderr_line "appearance corners on text" \
    'lerp-appearance: corners expects theme, sharp, rounded or toggle'
assert_call_count "appearance corners on reads twice" "getoption	" 2
assert_no_eval "appearance corners on no eval"

clear_calls
run_appearance gaps sideways
assert_rc "appearance gaps bad mode exit 1" 1
assert_stderr_line "appearance gaps bad mode text" \
    'lerp-appearance: gaps expects on, off or toggle'
assert_call_count "appearance gaps bad mode reads three" "getoption	" 3
assert_no_eval "appearance gaps bad mode no eval"

clear_calls
run_appearance reduce-motion bogus
assert_rc "appearance reduce-motion bad mode exit 1" 1
assert_stderr_line "appearance reduce-motion bad mode text" \
    'lerp-appearance: reduce-motion expects on, off or toggle'
assert_call_count "appearance reduce-motion bad mode reads three" "getoption	" 3

clear_calls
run_appearance aspect bogus
assert_rc "appearance aspect bad mode exit 1" 1
assert_stderr_line "appearance aspect bad mode text" \
    'lerp-appearance: aspect expects on, off or toggle'
assert_call_count "appearance aspect bad mode reads once" "getoption	" 1
assert_no_eval "appearance aspect bad mode no eval"

# ----------------------------------------------------- appearance booleans ----
for cmd in animations blur shadows; do
    case $cmd in
        animations) opt=animations:enabled; expr='hl.config({ animations = { enabled = TARGET } })' ;;
        blur) opt=decoration:blur:enabled; expr='hl.config({ decoration = { blur = { enabled = TARGET } } })' ;;
        shadows) opt=decoration:shadow:enabled; expr='hl.config({ decoration = { shadow = { enabled = TARGET } } })' ;;
    esac
    for mode in on off toggle; do
        new_case "appearance-$cmd-$mode"
        set_bool "$opt" true
        case $mode in
            on) target=true ;;
            off) target=false ;;
            toggle) target=false ;;
        esac
        want=${expr/TARGET/$target}
        expect_calls
        add_get "$opt"
        add_eval "$want"
        run_appearance "$cmd" "$mode"
        assert_rc "appearance $cmd $mode exit 0" 0
        assert_stderr_empty "appearance $cmd $mode stderr empty"
        assert_stdout_line "appearance $cmd $mode stdout" "$cmd $target"
        assert_calls_file "appearance $cmd $mode argv" "$CASE/expected.calls"
        assert_file_absent "appearance $cmd $mode no state" "$STATE_FILE"
        assert_tree_empty "appearance $cmd $mode leaves runtime clean" "$CASE/rt"
        assert_tree_empty "appearance $cmd $mode leaves state-home clean" "$CASE/state"
        assert_no_user_writes "appearance $cmd $mode leaves user roots clean"
    done
done

new_case appearance-animations-empty-mode
expect_calls
add_get animations:enabled
add_eval 'hl.config({ animations = { enabled = false } })'
run_appearance animations
assert_rc "appearance animations empty mode exit 0" 0
assert_stdout_line "appearance animations empty mode toggles true to false" "animations false"
assert_calls_file "appearance animations empty mode argv" "$CASE/expected.calls"

new_case appearance-animations-toggle-from-false
set_bool animations:enabled false
expect_calls
add_get animations:enabled
add_eval 'hl.config({ animations = { enabled = true } })'
run_appearance animations toggle
assert_rc "appearance animations toggle false exit 0" 0
assert_stdout_line "appearance animations toggle false stdout" "animations true"
assert_calls_file "appearance animations toggle false argv" "$CASE/expected.calls"

new_case appearance-animations-empty-string-mode
expect_calls
add_get animations:enabled
add_eval 'hl.config({ animations = { enabled = false } })'
run_appearance animations ""
assert_rc "appearance animations empty-string mode toggles" 0
assert_stdout_line "appearance animations empty-string mode stdout" "animations false"
assert_calls_file "appearance animations empty-string mode argv" "$CASE/expected.calls"

new_case appearance-animations-extra-args
expect_calls
add_get animations:enabled
add_eval 'hl.config({ animations = { enabled = true } })'
run_appearance animations on ignored extra
assert_rc "appearance animations ignores extra args" 0
assert_stdout_line "appearance animations extra args stdout" "animations true"
assert_calls_file "appearance animations extra args argv" "$CASE/expected.calls"

# -------------------------------------------------------- reduce-motion ----
new_case reduce-motion-on-no-state
expect_calls
add_get animations:enabled
add_get decoration:blur:enabled
add_get decoration:shadow:enabled
add_eval 'hl.config({ animations = { enabled = true } })'
add_eval 'hl.config({ decoration = { blur = { enabled = true } } })'
add_eval 'hl.config({ decoration = { shadow = { enabled = true } } })'
run_appearance reduce-motion on
assert_rc "reduce-motion on defaults exit 0" 0
assert_stderr_empty "reduce-motion on defaults stderr empty"
assert_stdout_line "reduce-motion on defaults stdout" "reduce-motion restore"
assert_calls_file "reduce-motion on defaults argv" "$CASE/expected.calls"
assert_file_absent "reduce-motion on defaults no state file" "$STATE_FILE"

new_case reduce-motion-on-saved
write_state animations=false blur=true shadow=false unrelated=keep
expect_calls
add_get animations:enabled
add_get decoration:blur:enabled
add_get decoration:shadow:enabled
add_eval 'hl.config({ animations = { enabled = false } })'
add_eval 'hl.config({ decoration = { blur = { enabled = true } } })'
add_eval 'hl.config({ decoration = { shadow = { enabled = false } } })'
run_appearance reduce-motion on
assert_rc "reduce-motion on saved exit 0" 0
assert_stdout_line "reduce-motion on saved stdout" "reduce-motion restore"
assert_calls_file "reduce-motion on saved argv" "$CASE/expected.calls"
assert_state_set "reduce-motion on saved keeps unrelated line" unrelated=keep
assert_file_mode "reduce-motion on saved state mode" "$STATE_FILE" 600

new_case reduce-motion-on-empty-file
mkdir -p "$STATE_DIR"
: > "$STATE_FILE"
expect_calls
add_get animations:enabled
add_get decoration:blur:enabled
add_get decoration:shadow:enabled
add_eval 'hl.config({ animations = { enabled = true } })'
add_eval 'hl.config({ decoration = { blur = { enabled = true } } })'
add_eval 'hl.config({ decoration = { shadow = { enabled = true } } })'
run_appearance reduce-motion on
assert_rc "reduce-motion on empty state exit 0" 0
assert_stdout_line "reduce-motion on empty state stdout" "reduce-motion restore"
assert_calls_file "reduce-motion on empty state defaults to true" "$CASE/expected.calls"
assert_file_empty "reduce-motion on empty state leaves empty file" "$STATE_FILE"

new_case reduce-motion-off-mixed
write_state unrelated=keep gaps_in=5
expect_calls
add_get animations:enabled
add_get decoration:blur:enabled
add_get decoration:shadow:enabled
add_eval 'hl.config({ animations = { enabled = false } })'
add_eval 'hl.config({ decoration = { blur = { enabled = false } } })'
add_eval 'hl.config({ decoration = { shadow = { enabled = false } } })'
run_appearance reduce-motion off
assert_rc "reduce-motion off mixed exit 0" 0
assert_stdout_line "reduce-motion off mixed stdout" "reduce-motion reduced"
assert_calls_file "reduce-motion off mixed argv" "$CASE/expected.calls"
assert_state_set "reduce-motion off mixed saves live baseline" \
    animations=true blur=false shadow=true unrelated=keep gaps_in=5
assert_file_mode "reduce-motion off mixed state mode" "$STATE_FILE" 600

new_case reduce-motion-off-all-false
set_bool animations:enabled false
set_bool decoration:blur:enabled false
set_bool decoration:shadow:enabled false
expect_calls
add_get animations:enabled
add_get decoration:blur:enabled
add_get decoration:shadow:enabled
add_eval 'hl.config({ animations = { enabled = false } })'
add_eval 'hl.config({ decoration = { blur = { enabled = false } } })'
add_eval 'hl.config({ decoration = { shadow = { enabled = false } } })'
run_appearance reduce-motion off
assert_rc "reduce-motion off all false exit 0" 0
assert_stdout_line "reduce-motion off all false stdout" "reduce-motion reduced"
assert_calls_file "reduce-motion off all false argv" "$CASE/expected.calls"
assert_file_absent "reduce-motion off all false saves nothing" "$STATE_FILE"

new_case reduce-motion-toggle-to-off
write_state unrelated=keep
expect_calls
add_get animations:enabled
add_get decoration:blur:enabled
add_get decoration:shadow:enabled
add_get animations:enabled
add_get decoration:blur:enabled
add_get decoration:shadow:enabled
add_eval 'hl.config({ animations = { enabled = false } })'
add_eval 'hl.config({ decoration = { blur = { enabled = false } } })'
add_eval 'hl.config({ decoration = { shadow = { enabled = false } } })'
run_appearance reduce-motion toggle
assert_rc "reduce-motion toggle to off exit 0" 0
assert_stdout_line "reduce-motion toggle to off stdout" "reduce-motion reduced"
assert_calls_file "reduce-motion toggle to off six reads" "$CASE/expected.calls"
assert_state_set "reduce-motion toggle to off saved" \
    animations=true blur=false shadow=true unrelated=keep

new_case reduce-motion-toggle-to-on
set_bool animations:enabled false
set_bool decoration:blur:enabled false
set_bool decoration:shadow:enabled false
expect_calls
add_get animations:enabled
add_get decoration:blur:enabled
add_get decoration:shadow:enabled
add_get animations:enabled
add_get decoration:blur:enabled
add_get decoration:shadow:enabled
add_eval 'hl.config({ animations = { enabled = true } })'
add_eval 'hl.config({ decoration = { blur = { enabled = true } } })'
add_eval 'hl.config({ decoration = { shadow = { enabled = true } } })'
run_appearance reduce-motion toggle
assert_rc "reduce-motion toggle to on exit 0" 0
assert_stdout_line "reduce-motion toggle to on stdout" "reduce-motion restore"
assert_calls_file "reduce-motion toggle to on six reads" "$CASE/expected.calls"
assert_file_absent "reduce-motion toggle to on no state" "$STATE_FILE"

new_case reduce-motion-partial-write
set_eval_fail_at 2
run_appearance reduce-motion off
assert_rc "reduce-motion partial write exit 1" 1
assert_stdout_empty "reduce-motion partial write stdout empty"
assert_stderr_line "reduce-motion partial write text" \
    'lerp-appearance: eval failed: hl.config({ decoration = { blur = { enabled = false } } })'
assert_call_count "reduce-motion partial write stops at blur" "eval	" 2
assert_state_set "reduce-motion partial write keeps baseline" \
    animations=true blur=false shadow=true

# ---------------------------------------------------------------- gaps ----
new_case gaps-all-zero-off
set_int general:gaps_in 0
set_int general:gaps_out 0
set_int general:border_size 0
run_appearance gaps off
assert_rc "gaps all-zero off exit 0" 0
assert_stdout_line "gaps all-zero off stdout" "gaps off"
assert_no_eval "gaps all-zero off no eval"
assert_call_count "gaps all-zero off reads three" "getoption	" 3
assert_file_absent "gaps all-zero off no state" "$STATE_FILE"

for mode in on toggle; do
    new_case "gaps-all-zero-$mode-defaults"
    set_int general:gaps_in 0
    set_int general:gaps_out 0
    set_int general:border_size 0
    expect_calls
    add_get general:gaps_in
    add_get general:gaps_out
    add_get general:border_size
    add_eval 'hl.config({ general = { gaps_in = 4, gaps_out = 8, border_size = 2 } })'
    run_appearance gaps "$mode"
    assert_rc "gaps all-zero $mode defaults exit 0" 0
    assert_stdout_line "gaps all-zero $mode defaults stdout" "gaps on"
    assert_calls_file "gaps all-zero $mode defaults argv" "$CASE/expected.calls"
    assert_file_absent "gaps all-zero $mode does not create state" "$STATE_FILE"
done

new_case gaps-all-zero-env
set_int general:gaps_in 0
set_int general:gaps_out 0
set_int general:border_size 0
EXTRA=(LERP_GAPS_IN=9 LERP_GAPS_OUT=10 LERP_BORDER_SIZE=3)
expect_calls
add_get general:gaps_in
add_get general:gaps_out
add_get general:border_size
add_eval 'hl.config({ general = { gaps_in = 9, gaps_out = 10, border_size = 3 } })'
run_appearance gaps on
assert_rc "gaps env override exit 0" 0
assert_calls_file "gaps env override expression" "$CASE/expected.calls"

new_case gaps-all-zero-env-empty
set_int general:gaps_in 0
set_int general:gaps_out 0
set_int general:border_size 0
EXTRA=(LERP_GAPS_IN= LERP_GAPS_OUT= LERP_BORDER_SIZE=)
expect_calls
add_get general:gaps_in
add_get general:gaps_out
add_get general:border_size
add_eval 'hl.config({ general = { gaps_in = 4, gaps_out = 8, border_size = 2 } })'
run_appearance gaps on
assert_rc "gaps empty env uses defaults" 0
assert_calls_file "gaps empty env expression" "$CASE/expected.calls"

new_case gaps-restore-saved
write_state gaps_in=1 gaps_out=2 border_size=3 unrelated=keep
set_int general:gaps_in 0
set_int general:gaps_out 0
set_int general:border_size 0
expect_calls
add_get general:gaps_in
add_get general:gaps_out
add_get general:border_size
add_eval 'hl.config({ general = { gaps_in = 1, gaps_out = 2, border_size = 3 } })'
run_appearance gaps toggle
assert_rc "gaps restore saved exit 0" 0
assert_stdout_line "gaps restore saved stdout" "gaps on"
assert_calls_file "gaps restore saved expression" "$CASE/expected.calls"
assert_state_set "gaps restore keeps saved keys" \
    gaps_in=1 gaps_out=2 border_size=3 unrelated=keep

new_case gaps-empty-state-defect
mkdir -p "$STATE_DIR"
: > "$STATE_FILE"
set_int general:gaps_in 0
set_int general:gaps_out 0
set_int general:border_size 0
expect_calls
add_get general:gaps_in
add_get general:gaps_out
add_get general:border_size
add_eval 'hl.config({ general = { gaps_in = 4, gaps_out = 8, border_size = 2 } })'
run_appearance gaps on
assert_rc "gaps existing empty state falls back to defaults" 0
assert_stdout_line "gaps empty state stdout" "gaps on"
assert_calls_file "gaps empty state expression" "$CASE/expected.calls"
assert_file_empty "gaps empty state stays empty" "$STATE_FILE"

new_case gaps-nonzero-on
set_int general:gaps_in 5
set_int general:gaps_out 8
set_int general:border_size 2
run_appearance gaps on
assert_rc "gaps nonzero on no-op exit 0" 0
assert_stdout_line "gaps nonzero on no-op stdout" "gaps on"
assert_no_eval "gaps nonzero on no eval"
assert_file_absent "gaps nonzero on no state" "$STATE_FILE"

for mode in off toggle; do
    new_case "gaps-nonzero-$mode"
    set_int general:gaps_in 5
    set_int general:gaps_out 8
    set_int general:border_size 2
    expect_calls
    add_get general:gaps_in
    add_get general:gaps_out
    add_get general:border_size
    add_eval 'hl.config({ general = { gaps_in = 0, gaps_out = 0, border_size = 0 } })'
    run_appearance gaps "$mode"
    assert_rc "gaps nonzero $mode exit 0" 0
    assert_stdout_line "gaps nonzero $mode stdout" "gaps off"
    assert_calls_file "gaps nonzero $mode argv" "$CASE/expected.calls"
    assert_state_set "gaps nonzero $mode saves baseline" \
        gaps_in=5 gaps_out=8 border_size=2
done

new_case gaps-invalid-mode-zero
set_int general:gaps_in 0
set_int general:gaps_out 0
set_int general:border_size 0
run_appearance gaps sideways
assert_rc "gaps all-zero bad mode exit 1" 1
assert_stderr_line "gaps all-zero bad mode text" \
    'lerp-appearance: gaps expects on, off or toggle'
assert_call_count "gaps all-zero bad mode reads" "getoption	" 3
assert_no_eval "gaps all-zero bad mode no eval"

new_case gaps-invalid-mode-nonzero
set_int general:gaps_in 5
set_int general:gaps_out 8
set_int general:border_size 2
run_appearance gaps sideways
assert_rc "gaps nonzero bad mode exit 1" 1
assert_stdout_empty "gaps nonzero bad mode stdout empty"
assert_stderr_line "gaps nonzero bad mode text" \
    'lerp-appearance: gaps expects on, off or toggle'
assert_call_count "gaps nonzero bad mode reads" "getoption	" 3
assert_no_eval "gaps nonzero bad mode no eval"
assert_file_absent "gaps nonzero bad mode no state" "$STATE_FILE"

new_case gaps-eval-failure-keeps-state
set_int general:gaps_in 5
set_int general:gaps_out 8
set_int general:border_size 2
set_eval_fail_at 1
run_appearance gaps off
assert_rc "gaps eval failure exit 1" 1
assert_stdout_empty "gaps eval failure stdout empty"
assert_stderr_line "gaps eval failure text" \
    'lerp-appearance: eval failed: hl.config({ general = { gaps_in = 0, gaps_out = 0, border_size = 0 } })'
assert_state_set "gaps eval failure state already saved" \
    gaps_in=5 gaps_out=8 border_size=2

if [ "$(id -u)" -ne 0 ]; then
    new_case gaps-unwritable-state
    set_int general:gaps_in 5
    set_int general:gaps_out 8
    set_int general:border_size 2
    mkdir -p "$STATE_DIR"
    chmod 500 "$STATE_DIR"
    run_appearance gaps off
    chmod 700 "$STATE_DIR"
    assert_rc_nonzero "gaps unwritable state fails"
    assert_no_eval "gaps unwritable state no eval"
fi

# ------------------------------------------------------------- corners ----
new_case corners-sharp-no-state
set_int decoration:rounding 12
set_get_json decoration:rounding_power '{"float":1.5}'
expect_calls
add_get decoration:rounding
add_get decoration:rounding_power
add_eval 'hl.config({ decoration = { rounding = 0 } })'
run_appearance corners sharp
assert_rc "corners sharp exit 0" 0
assert_stderr_empty "corners sharp stderr empty"
assert_stdout_line "corners sharp stdout" "corners sharp"
assert_calls_file "corners sharp argv" "$CASE/expected.calls"
assert_state_set "corners sharp saves baseline" rounding=12 rounding_power=1.5

new_case corners-sharp-existing
write_state rounding=9 rounding_power=9.9 unrelated=keep
set_int decoration:rounding 12
set_get_json decoration:rounding_power '{"float":1.5}'
expect_calls
add_get decoration:rounding
add_get decoration:rounding_power
add_eval 'hl.config({ decoration = { rounding = 0 } })'
run_appearance corners sharp
assert_rc "corners sharp existing exit 0" 0
assert_calls_file "corners sharp existing argv" "$CASE/expected.calls"
assert_state_set "corners sharp keeps saved rounding, updates power" \
    rounding=9 rounding_power=1.5 unrelated=keep

new_case corners-rounded-no-state
set_int decoration:rounding 12
set_get_json decoration:rounding_power '{"float":1.5}'
expect_calls
add_get decoration:rounding
add_get decoration:rounding_power
add_eval 'hl.config({ decoration = { rounding = 6, rounding_power = 3 } })'
run_appearance corners rounded
assert_rc "corners rounded exit 0" 0
assert_stdout_line "corners rounded stdout" "corners rounded"
assert_calls_file "corners rounded argv" "$CASE/expected.calls"
assert_state_set "corners rounded saves baseline" rounding=12 rounding_power=1.5

new_case corners-rounded-power-unavailable
set_int decoration:rounding 12
set_get_json decoration:rounding_power '{}'
expect_calls
add_get decoration:rounding
add_get decoration:rounding_power
add_eval 'hl.config({ decoration = { rounding = 6, rounding_power = 3 } })'
run_appearance corners rounded
assert_rc "corners rounded without power baseline exit 0" 0
assert_calls_file "corners rounded without power still writes 3" "$CASE/expected.calls"
assert_state_set "corners rounded without power saves only rounding" rounding=12

new_case corners-theme-power
write_state rounding=9 rounding_power=2.5
set_int decoration:rounding 12
set_get_json decoration:rounding_power '{"float":1.5}'
expect_calls
add_get decoration:rounding
add_get decoration:rounding_power
add_eval 'hl.config({ decoration = { rounding = 9, rounding_power = 2.5 } })'
run_appearance corners theme
assert_rc "corners theme with power exit 0" 0
assert_stdout_line "corners theme with power stdout" "corners theme"
assert_calls_file "corners theme with power argv" "$CASE/expected.calls"
assert_state_set "corners theme retains saved keys" rounding=9 rounding_power=2.5

new_case corners-theme-no-power
write_state rounding=9
set_int decoration:rounding 12
set_get_json decoration:rounding_power '{"float":1.5}'
expect_calls
add_get decoration:rounding
add_get decoration:rounding_power
add_eval 'hl.config({ decoration = { rounding = 9 } })'
run_appearance corners theme
assert_rc "corners theme without power exit 0" 0
assert_stdout_line "corners theme without power stdout" "corners theme"
assert_calls_file "corners theme without power argv" "$CASE/expected.calls"
assert_state_set "corners theme without power keeps rounding" rounding=9

new_case corners-theme-no-saved
set_int decoration:rounding 12
set_get_json decoration:rounding_power '{"float":1.5}'
run_appearance corners theme
assert_rc "corners theme no saved exit 0" 0
assert_stdout_line "corners theme no saved stdout" "corners theme (no saved rounding)"
assert_no_eval "corners theme no saved no eval"
assert_call_count "corners theme no saved two reads" "getoption	" 2
assert_file_absent "corners theme no saved no state" "$STATE_FILE"

new_case corners-theme-empty-state
mkdir -p "$STATE_DIR"
: > "$STATE_FILE"
set_int decoration:rounding 12
set_get_json decoration:rounding_power '{"float":1.5}'
run_appearance corners theme
assert_rc "corners theme empty state exit 0" 0
assert_stdout_line "corners theme empty state stdout" "corners theme (no saved rounding)"
assert_no_eval "corners theme empty state no eval"

new_case corners-toggle-from-zero-saved
write_state rounding=9 rounding_power=2.5
set_int decoration:rounding 0
set_get_json decoration:rounding_power '{"float":1.5}'
expect_calls
add_get decoration:rounding
add_get decoration:rounding_power
add_get decoration:rounding
add_get decoration:rounding_power
add_eval 'hl.config({ decoration = { rounding = 9, rounding_power = 2.5 } })'
run_appearance corners toggle
assert_rc "corners toggle from zero saved exit 0" 0
assert_stdout_line "corners toggle from zero saved stdout" "corners theme"
assert_calls_file "corners toggle from zero saved four reads" "$CASE/expected.calls"

new_case corners-toggle-from-zero-no-saved
set_int decoration:rounding 0
set_get_json decoration:rounding_power '{"float":1.5}'
expect_calls
add_get decoration:rounding
add_get decoration:rounding_power
add_get decoration:rounding
add_get decoration:rounding_power
run_appearance corners toggle
assert_rc "corners toggle from zero no saved exit 0" 0
assert_stdout_line "corners toggle from zero no saved stdout" "corners theme (no saved rounding)"
assert_calls_file "corners toggle from zero no saved four reads" "$CASE/expected.calls"

new_case corners-toggle-from-nonzero
set_int decoration:rounding 12
set_get_json decoration:rounding_power '{"float":1.5}'
expect_calls
add_get decoration:rounding
add_get decoration:rounding_power
add_get decoration:rounding
add_get decoration:rounding_power
add_eval 'hl.config({ decoration = { rounding = 0 } })'
run_appearance corners toggle
assert_rc "corners toggle nonzero exit 0" 0
assert_stdout_line "corners toggle nonzero stdout" "corners sharp"
assert_calls_file "corners toggle nonzero four reads" "$CASE/expected.calls"
assert_state_set "corners toggle nonzero saves baseline" rounding=12 rounding_power=1.5

new_case corners-power-unavailable
set_int decoration:rounding 12
set_get_json decoration:rounding_power '{}'
expect_calls
add_get decoration:rounding
add_get decoration:rounding_power
add_eval 'hl.config({ decoration = { rounding = 0 } })'
run_appearance corners sharp
assert_rc "corners power unavailable exit 0" 0
assert_calls_file "corners power unavailable argv" "$CASE/expected.calls"
assert_state_set "corners power unavailable saves only rounding" rounding=12

new_case corners-power-zero
set_int decoration:rounding 12
set_get_json decoration:rounding_power '{"float":0}'
run_appearance corners sharp
assert_rc "corners power zero exit 0" 0
assert_state_set "corners power zero is saved" rounding=12 rounding_power=0

new_case corners-eval-failure
set_int decoration:rounding 12
set_get_json decoration:rounding_power '{"float":1.5}'
set_eval_fail_at 1
run_appearance corners rounded
assert_rc "corners eval failure exit 1" 1
assert_stdout_empty "corners eval failure stdout empty"
assert_stderr_line "corners eval failure text" \
    'lerp-appearance: eval failed: hl.config({ decoration = { rounding = 6, rounding_power = 3 } })'
assert_state_set "corners eval failure saved baseline" rounding=12 rounding_power=1.5

# --------------------------------------------------------------- aspect ----
aspect_cases=( "1 1|on|1 1" "1 1|off|0 0" "1 1|toggle|0 0" "0 0|toggle|1 1" "1.5 2|toggle|1 1" )
i=0
for spec in "${aspect_cases[@]}"; do
    IFS='|' read -r live mode target <<< "$spec"
    i=$((i + 1))
    new_case "aspect-$i"
    set_vec2 layout:single_window_aspect_ratio "[${live// /,}]"
    expr="hl.config({ layout = { single_window_aspect_ratio = { ${target// /, } } } })"
    expect_calls
    add_get layout:single_window_aspect_ratio
    add_eval "$expr"
    run_appearance aspect "$mode"
    assert_rc "aspect $live $mode exit 0" 0
    assert_stdout_line "aspect $live $mode stdout" "aspect $target"
    assert_calls_file "aspect $live $mode argv" "$CASE/expected.calls"
    assert_file_absent "aspect $live $mode no state" "$STATE_FILE"
done

new_case aspect-read-failure
set_get_empty layout:single_window_aspect_ratio
run_appearance aspect on
assert_rc "aspect empty vec2 reader status" 4
assert_stdout_empty "aspect empty vec2 stdout empty"
assert_no_eval "aspect empty vec2 no eval"
new_case aspect-invalid-vec2
set_vec2 layout:single_window_aspect_ratio '[1]'
run_appearance aspect on
assert_rc "aspect invalid vec2 jq status" 5
assert_stdout_empty "aspect invalid vec2 stdout empty"
assert_no_eval "aspect invalid vec2 no eval"

# --------------------------------------------------------------- status ----
new_case status-ok
expect_calls
add_get animations:enabled
add_get decoration:blur:enabled
add_get decoration:shadow:enabled
add_get general:gaps_in
add_get general:gaps_out
add_get general:border_size
add_get decoration:rounding
add_get layout:single_window_aspect_ratio
run_appearance status
assert_rc "status exit 0" 0
assert_stderr_empty "status stderr empty"
assert_stdout_line "status exact JSON" '{"animations":true,"blur":false,"shadows":true,"gaps_in":5,"gaps_out":8,"border_size":-7,"rounding":12,"aspect":"1 1"}'
assert_calls_file "status query order" "$CASE/expected.calls"
assert_file_absent "status no state" "$STATE_FILE"

new_case status-extra-args
run_appearance status ignored extra
assert_rc "status ignores extra args" 0
assert_stdout_contains "status extra args same JSON" '"animations":true'

status_options=( animations:enabled decoration:blur:enabled decoration:shadow:enabled general:gaps_in general:gaps_out general:border_size decoration:rounding layout:single_window_aspect_ratio )
for opt in "${status_options[@]}"; do
    new_case "status-fail-${opt//:/_}"
    set_get_empty "$opt"
    run_appearance status
    assert_rc "status unreadable $opt exit 1" 1
    assert_stdout_empty "status unreadable $opt stdout empty"
    assert_stderr_line "status unreadable $opt message" "lerp-appearance: cannot read $opt"
    assert_no_eval "status unreadable $opt no eval"
done

new_case status-invalid-json
set_get_invalid decoration:blur:enabled
run_appearance status
assert_rc "status invalid JSON exit 1" 1
assert_stdout_empty "status invalid JSON stdout empty"
assert_stderr_contains "status invalid JSON cannot-read line" \
    'lerp-appearance: cannot read decoration:blur:enabled'
assert_stderr_contains "status invalid JSON keeps jq diagnostic" 'parse error'

# ---------------------------------------------------------------- state ----
new_case state-first-match
write_state_raw <<'STATE'
rounding=9
rounding=12
rounding_power=2.5
STATE
set_int decoration:rounding 12
set_get_json decoration:rounding_power '{"float":1.5}'
run_appearance corners theme
assert_rc "state first match exit 0" 0
assert_stderr_empty "state first match stderr empty"
assert_call "state first match eval uses first line" \
    "$(printf 'eval\thl.config({ decoration = { rounding = 9, rounding_power = 2.5 } })')"

new_case state-mode-and-preserve
set_int general:gaps_in 5
set_int general:gaps_out 8
set_int general:border_size 2
write_state unrelated=keep
run_appearance gaps off
assert_rc "state preserve write exit 0" 0
assert_state_set "state preserve keeps unrelated line" \
    unrelated=keep gaps_in=5 gaps_out=8 border_size=2
assert_file_mode "state is mode 600" "$STATE_FILE" 600
find "$CASE/rt" -mindepth 1 -maxdepth 1 -print > "$tmp/rt.entries"
assert_eq "state directory has only lerp" "$STATE_DIR" "$(cat "$tmp/rt.entries")"

# ------------------------------------------------------- monitor surface ----
new_case monitor-surface
for arg in -h --help help; do
    clear_calls
    run_monitor "$arg"
    assert_rc "monitor $arg exit 0" 0
    assert_stderr_empty "monitor $arg stderr empty"
    assert_stdout_contains "monitor $arg names command" "lerp-monitor"
    for sub in list focused internal external-active external-only recover status; do
        assert_stdout_contains "monitor $arg lists $sub" "$sub"
    done
    assert_stdout_contains "monitor $arg lists internal modes" "on|off|toggle"
    assert_file_not_contains "monitor $arg no shell source" "$OUT_FILE" "set -euo"
    assert_file_empty "monitor $arg no query" "$CASE/hyprctl.log"
done
clear_calls
run_monitor
assert_rc "monitor no argument exit 0" 0
assert_stdout_contains "monitor no argument usage" "lerp-monitor"
assert_file_empty "monitor no argument no query" "$CASE/hyprctl.log"

clear_calls
run_monitor wat
assert_rc "monitor unknown exit 2" 2
assert_stdout_empty "monitor unknown stdout empty"
assert_stderr_contains "monitor unknown usage" "lerp-monitor"
assert_stderr_contains "monitor unknown lists status" "status"
assert_file_empty "monitor unknown no query" "$CASE/hyprctl.log"

for command in list focused internal external-active external-only recover status; do
    new_case "monitor-missing-hyprctl-$command"
    CASE_PATH="$path_no_hyprctl"
    run_monitor "$command"
    assert_rc "monitor $command missing hyprctl exit 1" 1
    assert_stdout_empty "monitor $command missing hyprctl stdout empty"
    assert_stderr_line "monitor $command missing hyprctl text" \
        'lerp-monitor: hyprctl not found (is this a Hyprland session?)'
    assert_file_empty "monitor $command missing hyprctl no query" "$CASE/hyprctl.log"
done
new_case monitor-missing-hyprctl-internal-on
CASE_PATH="$path_no_hyprctl"
run_monitor internal on
assert_rc "monitor internal on missing hyprctl exit 1" 1
assert_stderr_line "monitor internal on missing hyprctl text" \
    'lerp-monitor: hyprctl not found (is this a Hyprland session?)'

new_case monitor-invalid-mode
run_monitor internal foo
assert_rc "monitor internal foo exit 1" 1
assert_stdout_empty "monitor internal foo stdout empty"
assert_stderr_line "monitor internal foo text" \
    'lerp-monitor: internal expects on, off or toggle'
assert_file_empty "monitor internal foo no query" "$CASE/hyprctl.log"

# -------------------------------------------------------- monitor reads ----
new_case monitor-list
run_monitor list
assert_rc "monitor list exit 0" 0
assert_stderr_empty "monitor list stderr empty"
cat > "$tmp/list.want" <<'LIST'
eDP-1	2560x1600	scale=1.5	focused=no
DP-1	1920x1080	scale=1.25	focused=yes
FALLBACK	1024x768	scale=1.5	focused=no
DP-2	0x0	scale=1.75	focused=no
?	0x0	scale=0	focused=no
LIST
assert_stdout_file "monitor list exact fields" "$tmp/list.want"
assert_call "monitor list query" "$CALL_MONITORS_ALL"
assert_call_count "monitor list one query" "$CALL_MONITORS_ALL" 1
assert_no_user_writes "monitor list writes nothing"
assert_tree_empty "monitor list leaves runtime clean" "$CASE/rt"
assert_tree_empty "monitor list leaves state-home clean" "$CASE/state"

new_case monitor-list-empty-array
cp "$fix/data/monitor/empty.json" "$CASE/fake/monitors-all.json"
run_monitor list
assert_rc "monitor list empty exit 0" 0
assert_stdout_empty "monitor list empty prints nothing"

new_case monitor-list-empty-stdout
: > "$CASE/fake/monitors-all.json"
run_monitor list
assert_rc "monitor list empty stdout exit 0" 0
assert_stdout_empty "monitor list empty stdout prints nothing"

new_case monitor-focused
run_monitor focused extra
assert_rc "monitor focused exit 0" 0
assert_stdout_line "monitor focused first true" "DP-1"
assert_call_count "monitor focused one query" "$CALL_MONITORS_ALL" 1

new_case monitor-focused-none
cat > "$CASE/fake/monitors-all.json" <<'JSON'
[{"name":"eDP-1","disabled":false,"width":1,"height":1,"scale":1.0,"focused":false}]
JSON
run_monitor focused
assert_rc "monitor focused none exit 0" 0
assert_stdout_empty "monitor focused none prints nothing"

new_case monitor-focused-malformed-json
cp "$fix/data/monitor/invalid.json" "$CASE/fake/monitors-all.json"
run_monitor focused
assert_rc_nonzero "monitor focused malformed JSON nonzero"
assert_stdout_empty "monitor focused malformed JSON stdout empty"

new_case monitor-focused-missing-jq
CASE_PATH="$path_no_jq"
run_monitor focused
assert_rc_nonzero "monitor focused missing jq nonzero"
assert_stdout_empty "monitor focused missing jq stdout empty"

new_case monitor-internal-name
run_monitor internal
assert_rc "monitor internal name exit 0" 0
assert_stdout_line "monitor internal name" "eDP-1"
assert_call_count "monitor internal name one query" "$CALL_MONITORS_ALL" 1

new_case monitor-internal-disabled
cat > "$CASE/fake/monitors-all.json" <<'JSON'
[{"name":"eDP-1","disabled":true,"width":0,"height":0,"scale":1.0,"focused":false}]
JSON
run_monitor internal
assert_rc "monitor internal disabled exit 0" 0
assert_stdout_line "monitor internal disabled still names it" "eDP-1"

new_case monitor-internal-none
cat > "$CASE/fake/monitors-all.json" <<'JSON'
[{"name":"DP-1","disabled":false,"width":1,"height":1,"scale":1.0,"focused":false}]
JSON
run_monitor internal
assert_rc "monitor internal none exit 0" 0
assert_stdout_empty "monitor internal none prints nothing"

new_case monitor-internal-empty-mode
# HEAD quirk: toggle resolving to off falls through to the on-only tail, so
# an enabled panel makes this a silent no-op instead of disabling it.
expect_calls
add_monitors_all
add_monitors_all
run_monitor internal ""
assert_rc "monitor internal empty mode takes toggle" 0
assert_stdout_empty "monitor internal empty mode is a no-op on HEAD"
assert_calls_file "monitor internal empty mode two queries only" "$CASE/expected.calls"
assert_no_eval "monitor internal empty mode no eval"

new_case monitor-external-active
run_monitor external-active
assert_rc "monitor external-active exit 0" 0
assert_stdout_line "monitor external-active selects first external" "DP-1"
assert_call_count "monitor external-active one query" "$CALL_MONITORS_ALL" 1

new_case monitor-external-active-blank-name
cat > "$CASE/fake/monitors-all.json" <<'JSON'
[{"name":"eDP-1","disabled":false,"width":1,"height":1,"scale":1.0,"focused":false},
 {"disabled":false,"width":1,"height":1,"scale":1.0,"focused":false}]
JSON
run_monitor external-active
assert_rc "monitor external-active blank-name exit 0" 0
assert_stdout_line "monitor external-active blank-name prints one blank line" ""

new_case monitor-focused-blank-name
cat > "$CASE/fake/monitors-all.json" <<'JSON'
[{"disabled":false,"width":1,"height":1,"scale":1.0,"focused":true}]
JSON
run_monitor focused
assert_rc "monitor focused blank-name exit 0" 0
assert_stdout_line "monitor focused blank-name prints one blank line" ""

new_case monitor-external-active-none
cat > "$CASE/fake/monitors-all.json" <<'JSON'
[{"name":"eDP-1","disabled":false,"width":1,"height":1,"scale":1.0,"focused":false},
 {"name":"FALLBACK","disabled":false,"width":1,"height":1,"scale":1.0,"focused":false},
 {"name":"HDMI-A-1","disabled":true,"width":1,"height":1,"scale":1.0,"focused":false}]
JSON
run_monitor external-active
assert_rc "monitor external-active none exits 0 (current defect)" 0
assert_stdout_empty "monitor external-active none prints nothing"

new_case monitor-external-active-malformed-json
cp "$fix/data/monitor/invalid.json" "$CASE/fake/monitors-all.json"
run_monitor external-active
assert_rc_nonzero "monitor external-active malformed JSON nonzero"
assert_stdout_empty "monitor external-active malformed JSON stdout empty"

new_case monitor-external-active-missing-jq
CASE_PATH="$path_no_jq"
run_monitor external-active
assert_rc_nonzero "monitor external-active missing jq nonzero"
assert_stdout_empty "monitor external-active missing jq stdout empty"

new_case monitor-query-failure
printf '1\n' > "$CASE/fake/monitors-all.rc"
: > "$CASE/fake/monitors-all.json"
run_monitor list
assert_rc_nonzero "monitor list query failure nonzero"
assert_stdout_empty "monitor list query failure stdout empty"
new_case monitor-focused-query-failure
printf '1\n' > "$CASE/fake/monitors-all.rc"
: > "$CASE/fake/monitors-all.json"
run_monitor focused
assert_rc_nonzero "monitor focused query failure nonzero"
assert_stdout_empty "monitor focused query failure stdout empty"
new_case monitor-internal-query-failure
printf '1\n' > "$CASE/fake/monitors-all.rc"
: > "$CASE/fake/monitors-all.json"
run_monitor internal
assert_rc "monitor internal name query failure exit 1" 1
assert_stdout_empty "monitor internal name query failure stdout empty"
assert_stderr_empty "monitor internal name query failure has no text on HEAD"
new_case monitor-internal-on-query-failure
printf '1\n' > "$CASE/fake/monitors-all.rc"
: > "$CASE/fake/monitors-all.json"
run_monitor internal on
assert_rc "monitor internal on query failure exit 1" 1
assert_stdout_empty "monitor internal on query failure stdout empty"
assert_stderr_line "monitor internal on query failure text" \
    'lerp-monitor: no built-in display found'
assert_no_eval "monitor internal on query failure no eval"

# ---------------------------------------------------- monitor external-only ----
new_case monitor-external-only
expect_calls
add_monitors_all
add_monitors_all
add_eval 'hl.monitor({ output = "eDP-1", disabled = true })'
run_monitor external-only
assert_rc "monitor external-only exit 0" 0
assert_stderr_empty "monitor external-only stderr empty"
assert_stdout_line "monitor external-only stdout" "disabled eDP-1"
assert_calls_file "monitor external-only two queries and disable" "$CASE/expected.calls"

new_case monitor-external-only-empty-external
cat > "$CASE/fake/monitors-all.json" <<'JSON'
[{"name":"eDP-1","disabled":false,"width":2560,"height":1600,"scale":1.0,"focused":false}]
JSON
expect_calls
add_monitors_all
add_monitors_all
add_eval 'hl.monitor({ output = "eDP-1", disabled = true })'
run_monitor external-only
assert_rc "monitor external-only empty external proceeds (safety defect)" 0
assert_stdout_line "monitor external-only empty external output" "disabled eDP-1"
assert_calls_file "monitor external-only empty external still writes" "$CASE/expected.calls"

new_case monitor-external-only-query-fail
set_monitors_all_fail_at 1
run_monitor external-only
assert_rc "monitor external-only internal query failure exit 1" 1
assert_stdout_empty "monitor external-only internal query failure stdout empty"
assert_stderr_line "monitor external-only internal query failure text" \
    'lerp-monitor: no built-in display found'
assert_no_eval "monitor external-only internal query failure no eval"

new_case monitor-external-only-external-fail
set_monitors_all_fail_at 2
run_monitor external-only
assert_rc "monitor external-only external query failure exit 1" 1
assert_stdout_empty "monitor external-only external query failure stdout empty"
assert_stderr_line "monitor external-only external query failure text" \
    'lerp-monitor: no enabled external display'
assert_no_eval "monitor external-only external query failure no eval"
assert_call_count "monitor external-only external query failure two queries" "$CALL_MONITORS_ALL" 2

new_case monitor-external-only-malformed-guard
cp "$fix/data/monitor/invalid.json" "$CASE/fake/monitors-all.json.2"
run_monitor external-only
assert_rc_nonzero "monitor external-only malformed guard nonzero"
assert_stdout_empty "monitor external-only malformed guard stdout empty"
assert_no_eval "monitor external-only malformed guard does not disable"
assert_call_count "monitor external-only malformed guard two queries" "$CALL_MONITORS_ALL" 2

new_case monitor-external-only-unsafe
cat > "$CASE/fake/monitors-all.json" <<'JSON'
[{"name":"eDP-1 bad","disabled":false,"width":2560,"height":1600,"scale":1.0,"focused":false},
 {"name":"DP-1","disabled":false,"width":1920,"height":1080,"scale":1.0,"focused":false}]
JSON
run_monitor external-only
assert_rc "monitor external-only unsafe name exit 1" 1
assert_stdout_empty "monitor external-only unsafe name stdout empty"
assert_stderr_line "monitor external-only unsafe name text" \
    'lerp-monitor: refusing unsafe monitor name: eDP-1 bad'
assert_no_eval "monitor external-only unsafe name no eval"

new_case monitor-external-only-missing-internal
cat > "$CASE/fake/monitors-all.json" <<'JSON'
[{"name":"DP-1","disabled":false,"width":1920,"height":1080,"scale":1.0,"focused":false}]
JSON
run_monitor external-only
assert_rc "monitor external-only missing internal exit 1" 1
assert_stderr_line "monitor external-only missing internal trailing space" \
    'lerp-monitor: refusing unsafe monitor name: '
assert_no_eval "monitor external-only missing internal no eval"

new_case monitor-external-only-eval-fail
set_eval_fail_at 1
run_monitor external-only
assert_rc "monitor external-only eval failure exit 1" 1
assert_stdout_empty "monitor external-only eval failure stdout empty"
assert_stderr_line "monitor external-only eval failure text" \
    'lerp-monitor: eval failed: hl.monitor({ output = "eDP-1", disabled = true })'

# -------------------------------------------------------- monitor internal ----
new_case monitor-internal-on
expect_calls
add_monitors_all
add_eval 'hl.monitor({ output = "eDP-1", disabled = false })'
run_monitor internal on
assert_rc "monitor internal on exit 0" 0
assert_stdout_line "monitor internal on stdout" "internal on"
assert_calls_file "monitor internal on direct expression" "$CASE/expected.calls"

new_case monitor-internal-on-extra-args
run_monitor internal on ignored
assert_rc "monitor internal on ignores extra args" 0
assert_stdout_line "monitor internal on extra args stdout" "internal on"
assert_call_count "monitor internal on extra args one query" "$CALL_MONITORS_ALL" 1

new_case monitor-internal-on-fallback
set_eval_fail_at 1
expect_calls
add_monitors_all
add_eval 'hl.monitor({ output = "eDP-1", disabled = false })'
add_eval 'hl.monitor({ output = "eDP-1", mode = "preferred", position = "auto", scale = "auto", disabled = false })'
run_monitor internal on
assert_rc "monitor internal on first eval failure falls back" 0
assert_stdout_line "monitor internal on fallback stdout" "internal on"
assert_calls_file "monitor internal on fallback argv" "$CASE/expected.calls"

new_case monitor-internal-on-fallback-fails
set_eval_fail_count 2
run_monitor internal on
assert_rc "monitor internal on fallback failure exit 1" 1
assert_stdout_empty "monitor internal on fallback failure stdout empty"
assert_stderr_line "monitor internal on fallback failure text" \
    'lerp-monitor: eval failed: hl.monitor({ output = "eDP-1", mode = "preferred", position = "auto", scale = "auto", disabled = false })'

new_case monitor-internal-off
expect_calls
add_monitors_all
add_monitors_all
add_eval 'hl.monitor({ output = "eDP-1", disabled = true })'
run_monitor internal off
assert_rc "monitor internal off exit 0" 0
assert_stdout_line "monitor internal off stdout" "internal off"
assert_calls_file "monitor internal off two queries" "$CASE/expected.calls"

new_case monitor-internal-off-empty-external
cat > "$CASE/fake/monitors-all.json" <<'JSON'
[{"name":"eDP-1","disabled":false,"width":2560,"height":1600,"scale":1.0,"focused":false}]
JSON
expect_calls
add_monitors_all
add_monitors_all
add_eval 'hl.monitor({ output = "eDP-1", disabled = true })'
run_monitor internal off
assert_rc "monitor internal off empty external proceeds (safety defect)" 0
assert_stdout_line "monitor internal off empty external output" "internal off"
assert_calls_file "monitor internal off empty external writes" "$CASE/expected.calls"

new_case monitor-internal-off-guard-fail
set_monitors_all_fail_at 2
run_monitor internal off
assert_rc "monitor internal off guard query failure exit 1" 1
assert_stdout_empty "monitor internal off guard query failure stdout empty"
assert_stderr_line "monitor internal off guard query failure text" \
    'lerp-monitor: refusing to disable the only display'
assert_no_eval "monitor internal off guard query failure no eval"
assert_call_count "monitor internal off guard query failure two calls" "$CALL_MONITORS_ALL" 2

new_case monitor-internal-off-malformed-guard
cp "$fix/data/monitor/invalid.json" "$CASE/fake/monitors-all.json.2"
run_monitor internal off
assert_rc_nonzero "monitor internal off malformed guard nonzero"
assert_stdout_empty "monitor internal off malformed guard stdout empty"
assert_no_eval "monitor internal off malformed guard does not disable"
assert_call_count "monitor internal off malformed guard two queries" "$CALL_MONITORS_ALL" 2

new_case monitor-internal-off-eval-fail
set_eval_fail_at 1
run_monitor internal off
assert_rc "monitor internal off eval failure exit 1" 1
assert_stdout_empty "monitor internal off eval failure stdout empty"
assert_stderr_line "monitor internal off eval failure text" \
    'lerp-monitor: eval failed: hl.monitor({ output = "eDP-1", disabled = true })'

new_case monitor-internal-toggle-on
cat > "$CASE/fake/monitors-all.json" <<'JSON'
[{"name":"eDP-1","disabled":true,"width":2560,"height":1600,"scale":1.0,"focused":false},
 {"name":"DP-1","disabled":false,"width":1920,"height":1080,"scale":1.0,"focused":false}]
JSON
expect_calls
add_monitors_all
add_monitors_all
add_eval 'hl.monitor({ output = "eDP-1", disabled = false })'
run_monitor internal toggle
assert_rc "monitor internal toggle true takes on" 0
assert_stdout_line "monitor internal toggle true stdout" "internal on"
assert_calls_file "monitor internal toggle true two queries" "$CASE/expected.calls"

new_case monitor-internal-toggle-off
# HEAD quirk: disabled=false selects off, but the off branch is only entered
# when the original mode was literally off; toggle then does nothing.
expect_calls
add_monitors_all
add_monitors_all
run_monitor internal toggle
assert_rc "monitor internal toggle false exits 0" 0
assert_stdout_empty "monitor internal toggle false is a HEAD no-op"
assert_calls_file "monitor internal toggle false two queries" "$CASE/expected.calls"
assert_no_eval "monitor internal toggle false no eval"

new_case monitor-internal-toggle-missing-disabled
cat > "$CASE/fake/monitors-all.json" <<'JSON'
[{"name":"eDP-1","width":2560,"height":1600,"scale":1.0,"focused":false},
 {"name":"DP-1","disabled":false,"width":1920,"height":1080,"scale":1.0,"focused":false}]
JSON
run_monitor internal toggle
assert_rc "monitor internal toggle missing disabled exits 0" 0
assert_stdout_empty "monitor internal toggle missing disabled is a HEAD no-op"
assert_call_count "monitor internal toggle missing disabled two queries" "$CALL_MONITORS_ALL" 2
assert_no_eval "monitor internal toggle missing disabled no eval"

new_case monitor-internal-toggle-failed-disabled
set_monitors_all_fail_at 2
run_monitor internal toggle
assert_rc "monitor internal toggle failed disabled exits 0" 0
assert_stdout_empty "monitor internal toggle failed disabled is a HEAD no-op"
assert_call_count "monitor internal toggle failed disabled two queries" "$CALL_MONITORS_ALL" 2
assert_no_eval "monitor internal toggle failed disabled no eval"

# --------------------------------------------------------- monitor recover ----
new_case monitor-recover-none
cat > "$CASE/fake/monitors-all.json" <<'JSON'
[{"name":"eDP-1","disabled":false,"width":2560,"height":1600,"scale":1.0,"focused":false},
 {"name":"DP-1","disabled":true,"width":0,"height":0,"scale":1.0,"focused":false}]
JSON
run_monitor recover
assert_rc "monitor recover none exit 0" 0
assert_stdout_empty "monitor recover none prints nothing"
assert_no_eval "monitor recover none no eval"

new_case monitor-recover-one
expect_calls
add_monitors_all
add_eval 'hl.monitor({ output = "DP-2", mode = "preferred", position = "auto" })'
run_monitor recover
assert_rc "monitor recover one exit 0" 0
assert_stderr_empty "monitor recover one stderr empty"
assert_stdout_line "monitor recover one stdout" "recovered DP-2"
assert_calls_file "monitor recover one expression" "$CASE/expected.calls"

new_case monitor-recover-multiple
cat > "$CASE/fake/monitors-all.json" <<'JSON'
[{"name":"DP-3","disabled":false,"width":1920,"height":0,"scale":1.0,"focused":false},
 {"name":"DP-2","disabled":false,"width":0,"height":1080,"scale":1.0,"focused":false},
 {"name":"HDMI-A-1","disabled":true,"width":0,"height":0,"scale":1.0,"focused":false},
 {"name":"eDP-1","disabled":false,"width":0,"height":0,"scale":1.0,"focused":false}]
JSON
expect_calls
add_monitors_all
add_eval 'hl.monitor({ output = "DP-3", mode = "preferred", position = "auto" })'
add_eval 'hl.monitor({ output = "DP-2", mode = "preferred", position = "auto" })'
add_eval 'hl.monitor({ output = "eDP-1", mode = "preferred", position = "auto" })'
run_monitor recover
assert_rc "monitor recover multiple exit 0" 0
cat > "$tmp/recover.want" <<'REC'
recovered DP-3
recovered DP-2
recovered eDP-1
REC
assert_stdout_file "monitor recover multiple JSON order" "$tmp/recover.want"
assert_calls_file "monitor recover multiple skips disabled" "$CASE/expected.calls"

new_case monitor-recover-empty-name
cat > "$CASE/fake/monitors-all.json" <<'JSON'
[{"disabled":false,"width":0,"height":0,"scale":1.0,"focused":false}]
JSON
run_monitor recover
assert_rc "monitor recover empty name exit 0" 0
assert_stdout_empty "monitor recover empty name skipped"
assert_no_eval "monitor recover empty name no eval"

new_case monitor-recover-unsafe-after-good
cat > "$CASE/fake/monitors-all.json" <<'JSON'
[{"name":"DP-2","disabled":false,"width":0,"height":1080,"scale":1.0,"focused":false},
 {"name":"BAD NAME","disabled":false,"width":0,"height":1080,"scale":1.0,"focused":false}]
JSON
run_monitor recover
assert_rc "monitor recover unsafe aborts exit 1" 1
assert_stdout_line "monitor recover unsafe keeps earlier recovery" "recovered DP-2"
assert_stderr_line "monitor recover unsafe text" \
    'lerp-monitor: refusing unsafe monitor name: BAD NAME'
assert_call_count "monitor recover unsafe stops before second eval" "eval	" 1

new_case monitor-recover-eval-mixed
cat > "$CASE/fake/monitors-all.json" <<'JSON'
[{"name":"DP-2","disabled":false,"width":0,"height":1080,"scale":1.0,"focused":false},
 {"name":"DP-3","disabled":false,"width":0,"height":1080,"scale":1.0,"focused":false}]
JSON
set_eval_fail_match DP-2
run_monitor recover
assert_rc "monitor recover mixed failure exit 1" 1
assert_stderr_empty "monitor recover mixed failure has no text"
assert_stdout_line "monitor recover mixed failure keeps success" "recovered DP-3"
assert_call_count "monitor recover mixed failure two evals" "eval	" 2

new_case monitor-recover-query-fail
printf '1\n' > "$CASE/fake/monitors-all.rc"
: > "$CASE/fake/monitors-all.json"
run_monitor recover
assert_rc "monitor recover query failure exit 1" 1
assert_stdout_empty "monitor recover query failure stdout empty"
assert_stderr_line "monitor recover query failure text" \
    'lerp-monitor: cannot read the monitor list'
assert_no_eval "monitor recover query failure no eval"

new_case monitor-recover-invalid-json
cp "$fix/data/monitor/invalid.json" "$CASE/fake/monitors-all.json"
run_monitor recover
assert_rc "monitor recover invalid JSON exit 1" 1
assert_stderr_contains "monitor recover invalid JSON text" \
    'lerp-monitor: cannot read the monitor list'
assert_no_eval "monitor recover invalid JSON no eval"

# ---------------------------------------------------------- monitor status ----
new_case monitor-status
run_monitor status
assert_rc "monitor status exit 0" 0
assert_stderr_empty "monitor status stderr empty"
cat > "$tmp/status.want" <<'STATUS'
[{"description":"Built-in","disabled":false,"focused":false,"height":1600,"name":"eDP-1","scale":1.5,"width":2560},{"description":"External","disabled":false,"focused":true,"height":1080,"name":"DP-1","scale":1.25,"width":1920},{"description":"fallback","disabled":false,"focused":false,"height":768,"name":"FALLBACK","scale":1.5,"width":1024},{"description":"disabled","disabled":true,"focused":false,"height":0,"name":"HDMI-A-1","scale":1.5,"width":0},{"description":"","disabled":false,"focused":false,"height":0,"name":"DP-2","scale":1.75,"width":0},{"description":"","disabled":false,"focused":false,"height":0,"name":"","scale":0,"width":0}]
STATUS
assert_stdout_file "monitor status exact JSON" "$tmp/status.want"
assert_call_count "monitor status one query" "$CALL_MONITORS_ALL" 1

new_case monitor-status-empty-array
cp "$fix/data/monitor/empty.json" "$CASE/fake/monitors-all.json"
run_monitor status
assert_rc "monitor status empty array exit 0" 0
assert_stdout_line "monitor status empty array is []" "[]"

new_case monitor-status-empty-stdout
: > "$CASE/fake/monitors-all.json"
run_monitor status
assert_rc "monitor status empty stdout exit 0" 0
assert_stdout_empty "monitor status empty stdout is zero bytes"

new_case monitor-status-invalid-json
cp "$fix/data/monitor/invalid.json" "$CASE/fake/monitors-all.json"
run_monitor status
assert_rc_nonzero "monitor status invalid JSON nonzero"
assert_stdout_empty "monitor status invalid JSON stdout empty"
assert_stderr_contains "monitor status invalid JSON diagnostic" 'parse error'

new_case monitor-status-query-fail
printf '1\n' > "$CASE/fake/monitors-all.rc"
: > "$CASE/fake/monitors-all.json"
run_monitor status
assert_rc_nonzero "monitor status query failure nonzero"
assert_stdout_empty "monitor status query failure stdout empty"

# ------------------------------------------------------ monitor name guard ----
for bad in 'eDP-1 bad' 'eDP-1/bad' 'eDP-1"bad' 'eDP-1\bad' 'eDP-1:bad'; do
    new_case "monitor-name-${bad//[^A-Za-z0-9]/_}"
    jq -n --arg n "$bad" '[{name:$n,disabled:false,width:1,height:1,scale:1.0,focused:false}]' \
        > "$CASE/fake/monitors-all.json"
    run_monitor internal on
    assert_rc "monitor unsafe [$bad] exit 1" 1
    assert_stdout_empty "monitor unsafe [$bad] stdout empty"
    assert_stderr_line "monitor unsafe [$bad] text" \
        "lerp-monitor: refusing unsafe monitor name: $bad"
    assert_no_eval "monitor unsafe [$bad] no eval"
done

new_case monitor-name-newline
# HEAD quirk: internal_name ends in head -n 1, so a newline-bearing name is
# truncated to its first line before validation rather than rejected.
jq -n --arg n "$(printf 'eDP-1\nx')" '[{name:$n,disabled:false,width:1,height:1,scale:1.0,focused:false}]' \
    > "$CASE/fake/monitors-all.json"
run_monitor internal on
assert_rc "monitor newline name is truncated and accepted on HEAD" 0
assert_stdout_line "monitor newline name truncation stdout" "internal on"
assert_call "monitor newline name truncation expression" \
    "$(printf 'eval\thl.monitor({ output = "eDP-1", disabled = false })')"

new_case monitor-recover-name-newline
# The same name is not truncated by recover, which splits it into two rows.
jq -n --arg n "$(printf 'DP-1\nx')" '[{name:$n,disabled:false,width:0,height:1080,scale:1.0,focused:false}]' \
    > "$CASE/fake/monitors-all.json"
run_monitor recover
assert_rc "monitor recover newline name exit 0" 0
cat > "$tmp/recover-newline.want" <<'REC'
recovered DP-1
recovered x
REC
assert_stdout_file "monitor recover newline name splits rows" "$tmp/recover-newline.want"
assert_call_count "monitor recover newline name two evals" "eval	" 2

new_case monitor-name-empty
cat > "$CASE/fake/monitors-all.json" <<'JSON'
[{"name":"DP-1","disabled":false,"width":1,"height":1,"scale":1.0,"focused":false}]
JSON
run_monitor internal on
assert_rc "monitor empty name exit 1" 1
assert_stderr_line "monitor empty name trailing space" \
    'lerp-monitor: refusing unsafe monitor name: '
assert_no_eval "monitor empty name no eval"

new_case monitor-name-allowed
cat > "$CASE/fake/monitors-all.json" <<'JSON'
[{"name":"eDP-1.a_b-c","disabled":false,"width":1,"height":1,"scale":1.0,"focused":false},
 {"name":"DP-1","disabled":false,"width":1,"height":1,"scale":1.0,"focused":false}]
JSON
run_monitor internal on
assert_rc "monitor allowed alphabet exit 0" 0
assert_stdout_line "monitor allowed alphabet stdout" "internal on"
assert_call "monitor allowed alphabet expression" \
    "$(printf 'eval\thl.monitor({ output = "eDP-1.a_b-c", disabled = false })')"

new_case monitor-list-unsafe
cat > "$CASE/fake/monitors-all.json" <<'JSON'
[{"name":"eDP 1","disabled":false,"width":1,"height":1,"scale":1.0,"focused":false}]
JSON
run_monitor list
assert_rc "monitor list prints unsafe name without validation" 0
assert_stdout_contains "monitor list unsafe name" "eDP 1"

# ------------------------------------------------------------ scale skip ----
if [ ! -x "$scale" ]; then
    echo "SKIP: hypr-helpers-display: lerp absent (set LERP_DIR)"
else
new_case scale-skip-env
EXTRA=(LERP_NO_SCALE_FIX=1)
run_scale
assert_rc "scale LERP_NO_SCALE_FIX=1 exit 0" 0
assert_stdout_empty "scale skip stdout empty"
assert_stderr_empty "scale skip stderr empty"
assert_file_empty "scale skip no hyprctl" "$CASE/hyprctl.log"
assert_file_absent "scale skip no state dir" "$LOG_DIR"

new_case scale-skip-other-value
EXTRA=(LERP_NO_SCALE_FIX=0)
run_scale
assert_rc "scale LERP_NO_SCALE_FIX=0 runs" 0
assert_file_exists "scale skip only exact 1" "$LOG_FILE"

new_case scale-no-hyprctl
CASE_PATH="$path_no_hyprctl"
run_scale
assert_rc "scale missing hyprctl exit 0" 0
assert_stdout_empty "scale missing hyprctl stdout empty"
assert_stderr_empty "scale missing hyprctl stderr empty"
assert_file_absent "scale missing hyprctl no state dir" "$LOG_DIR"
assert_file_empty "scale missing hyprctl no sleep" "$CASE/sleep.log"

new_case scale-skip-before-hyprctl
CASE_PATH="$path_no_hyprctl"
EXTRA=(LERP_NO_SCALE_FIX=1)
run_scale
assert_rc "scale skip without hyprctl exit 0" 0
assert_file_absent "scale skip without hyprctl no state dir" "$LOG_DIR"

new_case scale-state-home-fallback
EXTRA=(XDG_STATE_HOME=)
run_scale
assert_rc "scale empty XDG_STATE_HOME exit 0" 0
assert_file_exists "scale empty XDG_STATE_HOME uses HOME" \
    "$CASE/fakehome/.local/state/lerp/scale-fix.log"
assert_file_absent "scale empty XDG_STATE_HOME writes no case state" "$LOG_FILE"

new_case scale-help-runs-plain
expect_calls
add_monitors
add_monitors
add_eval 'hl.monitor({ output = "eDP-1", mode = "2560x1600@60", position = "0x0", scale = 1.5 })'
run_scale --help
assert_rc "scale --help runs plain exit 0" 0
assert_stdout_empty "scale --help has no usage output"
assert_calls_file "scale --help plain argv" "$CASE/expected.calls"
assert_file_contains "scale --help logs plain" "$LOG_FILE" \
    '2026-11-24 12:34:56 re-applied eDP-1 2560x1600@60 0x0 scale 1.5 (plain)'

new_case scale-extra-arg-plain
EXTRA=(LERP_SCALE_FIX_DELAY=0)
run_scale extra
assert_rc "scale extra argument plain exit 0" 0
assert_file_contains "scale extra argument plain suffix" "$LOG_FILE" '(plain)'

new_case scale-nudge-extra
EXTRA=(LERP_SCALE_FIX_DELAY=0)
run_scale --nudge extra
assert_rc "scale nudge first argument wins exit 0" 0
assert_file_contains "scale nudge suffix" "$LOG_FILE" '(nudge)'
assert_call_count "scale nudge two evals" "eval	" 2

# --------------------------------------------------------- scale wait ----
new_case scale-wait-success
run_scale
assert_rc "scale wait success exit 0" 0
assert_call_count "scale wait one probe plus final" "$CALL_MONITORS" 2
cat > "$tmp/sleep.want" <<'SLEEP'
2
0.15
SLEEP
assert_file_eq "scale default delay and post-apply sleep" "$CASE/sleep.log" "$tmp/sleep.want"

new_case scale-wait-two-failures
set_scale_fail_count 2
run_scale
assert_rc "scale wait two failures exit 0" 0
assert_call_count "scale wait two failures four queries" "$CALL_MONITORS" 4
cat > "$tmp/sleep.want" <<'SLEEP'
0.25
0.25
2
0.15
SLEEP
assert_file_eq "scale wait two failures sleeps" "$CASE/sleep.log" "$tmp/sleep.want"

new_case scale-delay-zero
EXTRA=(LERP_SCALE_FIX_DELAY=0)
run_scale
assert_rc "scale delay zero exit 0" 0
cat > "$tmp/sleep.want" <<'SLEEP'
0
0.15
SLEEP
assert_file_eq "scale delay zero sleeps" "$CASE/sleep.log" "$tmp/sleep.want"

new_case scale-delay-empty
EXTRA=(LERP_SCALE_FIX_DELAY=)
run_scale
assert_rc "scale empty delay exit 0" 0
head -n 1 "$CASE/sleep.log" > "$tmp/sleep.first"
assert_file_line "scale empty delay uses 2" "$tmp/sleep.first" "2"

new_case scale-wait-sixty
set_scale_fail_count 60
run_scale
assert_rc "scale sixty failures exit 0" 0
assert_call_count "scale sixty failures sixty-one queries" "$CALL_MONITORS" 61
assert_eq "scale sixty failures short sleeps" 60 \
    "$(grep -c '^0.25$' "$CASE/sleep.log" || true)"
assert_eq "scale sixty failures final delay" 1 \
    "$(grep -c '^2$' "$CASE/sleep.log" || true)"

new_case scale-invalid-delay
EXTRA=(LERP_SCALE_FIX_DELAY=nope)
run_scale
assert_rc_nonzero "scale invalid delay fails"
assert_stdout_empty "scale invalid delay stdout empty"
assert_file_line "scale invalid delay sleep recorded" "$CASE/sleep.log" "nope"
assert_no_eval "scale invalid delay no eval"
assert_file_absent "scale invalid delay no log" "$LOG_FILE"

new_case scale-final-query-empty
: > "$CASE/fake/monitors.json"
run_scale
assert_rc "scale final query empty is masked" 0
assert_no_eval "scale final query empty no eval"
assert_file_contains "scale final query empty logs no-op" "$LOG_FILE" \
    'nothing to do (no fractional outputs)'

# ---------------------------------------------------- scale selection ----
new_case scale-selection-integer
cat > "$CASE/fake/monitors.json" <<'JSON'
[{"name":"DP-1","width":1920,"height":1080,"refreshRate":60,"x":0,"y":0,"scale":1.0}]
JSON
run_scale
assert_rc "scale integer output exit 0" 0
assert_no_eval "scale integer output skipped"
assert_file_contains "scale integer output no-op log" "$LOG_FILE" \
    'nothing to do (no fractional outputs)'

new_case scale-selection-below-threshold
cat > "$CASE/fake/monitors.json" <<'JSON'
[{"name":"DP-1","width":1920,"height":1080,"refreshRate":60,"x":0,"y":0,"scale":1.0009}]
JSON
run_scale
assert_rc "scale 1.0009 exit 0" 0
assert_no_eval "scale 1.0009 skipped"
assert_file_contains "scale 1.0009 no-op log" "$LOG_FILE" \
    'nothing to do (no fractional outputs)'

new_case scale-selection-1.001-skipped
# HEAD/jq float subtraction makes 1.001 - 1 just below 0.001, so the spec's
# claimed 1.001 selection is not observable; pin the actual skip.
cat > "$CASE/fake/monitors.json" <<'JSON'
[{"name":"DP-1","width":1920,"height":1080,"refreshRate":60,"x":0,"y":0,"scale":1.001}]
JSON
run_scale
assert_rc "scale 1.001 exit 0" 0
assert_no_eval "scale 1.001 is skipped by HEAD float math"
assert_file_contains "scale 1.001 no-op log" "$LOG_FILE" \
    'nothing to do (no fractional outputs)'

new_case scale-selection-three-decimal
cat > "$CASE/fake/monitors.json" <<'JSON'
[{"name":"DP-1","width":1920,"height":1080,"refreshRate":59.94,"x":-1920,"y":0,"scale":1.002}]
JSON
run_scale
assert_rc "scale 1.002 selected exit 0" 0
assert_call "scale 1.002 expression" \
    "$(printf 'eval\thl.monitor({ output = "DP-1", mode = "1920x1080@59.94", position = "-1920x0", scale = 1.002 })')"
assert_file_contains "scale refresh and negative position log" "$LOG_FILE" \
    're-applied DP-1 1920x1080@59.94 -1920x0 scale 1.002 (plain)'

new_case scale-selection-refresh-rounding
cat > "$CASE/fake/monitors.json" <<'JSON'
[{"name":"DP-1","width":1920,"height":1080,"refreshRate":59.999,"x":0,"y":0,"scale":1.5}]
JSON
run_scale
assert_rc "scale refresh rounding exit 0" 0
assert_call "scale refresh rounds 59.999 to 60" \
    "$(printf 'eval\thl.monitor({ output = "DP-1", mode = "1920x1080@60", position = "0x0", scale = 1.5 })')"

new_case scale-selection-multiple
cat > "$CASE/fake/monitors.json" <<'JSON'
[{"name":"DP-1","width":1920,"height":1080,"refreshRate":60,"x":0,"y":0,"scale":1.25},
 {"name":"DP-2","width":2560,"height":1440,"refreshRate":60,"x":1920,"y":0,"scale":1.5},
 {"name":"DP-3","width":3840,"height":2160,"refreshRate":60,"x":4480,"y":0,"scale":1.75}]
JSON
run_scale
assert_rc "scale multiple outputs exit 0" 0
assert_call_count "scale multiple outputs one eval each" "eval	" 3
cat > "$tmp/log.want" <<'LOG'
2026-11-24 12:34:56 re-applied DP-1 1920x1080@60 0x0 scale 1.25 (plain)
2026-11-24 12:34:56 re-applied DP-2 2560x1440@60 1920x0 scale 1.5 (plain)
2026-11-24 12:34:56 re-applied DP-3 3840x2160@60 4480x0 scale 1.75 (plain)
LOG
assert_file_eq "scale multiple outputs log order" "$LOG_FILE" "$tmp/log.want"

new_case scale-selection-missing-width
cat > "$CASE/fake/monitors.json" <<'JSON'
[{"name":"DP-1","height":1080,"refreshRate":60,"x":0,"y":0,"scale":1.5}]
JSON
run_scale
assert_rc "scale missing width is not defaulted exit 0" 0
assert_call "scale missing width interpolates null" \
    "$(printf 'eval\thl.monitor({ output = "DP-1", mode = "nullx1080@60", position = "0x0", scale = 1.5 })')"
assert_file_contains "scale missing width logs null mode" "$LOG_FILE" \
    're-applied DP-1 nullx1080@60 0x0 scale 1.5 (plain)'

new_case scale-invalid-json
cp "$fix/data/scale/invalid.json" "$CASE/fake/monitors.json"
run_scale
assert_rc_nonzero "scale invalid JSON fails"
assert_no_eval "scale invalid JSON no eval"

new_case scale-empty-json
cp "$fix/data/scale/empty.json" "$CASE/fake/monitors.json"
run_scale
assert_rc "scale empty array exit 0" 0
assert_no_eval "scale empty array no eval"
assert_file_contains "scale empty array no-op" "$LOG_FILE" \
    'nothing to do (no fractional outputs)'

# -------------------------------------------------------- scale apply ----
new_case scale-apply-plain
expect_calls
add_monitors
add_monitors
add_eval 'hl.monitor({ output = "eDP-1", mode = "2560x1600@60", position = "0x0", scale = 1.5 })'
run_scale
assert_rc "scale plain exit 0" 0
assert_stdout_empty "scale plain stdout empty"
assert_stderr_empty "scale plain stderr empty"
assert_calls_file "scale plain exact expression" "$CASE/expected.calls"
assert_file_contains "scale plain log" "$LOG_FILE" \
    '2026-11-24 12:34:56 re-applied eDP-1 2560x1600@60 0x0 scale 1.5 (plain)'
assert_no_user_writes "scale plain writes no user config"
assert_tree_empty "scale plain leaves runtime clean" "$CASE/rt"

new_case scale-apply-nudge
expect_calls
add_monitors
add_monitors
add_eval 'hl.monitor({ output = "eDP-1", mode = "2560x1600@60", position = "0x0", scale = 1.55 })'
add_eval 'hl.monitor({ output = "eDP-1", mode = "2560x1600@60", position = "0x0", scale = 1.5 })'
run_scale --nudge
assert_rc "scale nudge exit 0" 0
assert_calls_file "scale nudge up then original" "$CASE/expected.calls"
cat > "$tmp/sleep.want" <<'SLEEP'
2
0.15
0.15
SLEEP
assert_file_eq "scale nudge sleeps" "$CASE/sleep.log" "$tmp/sleep.want"
assert_file_contains "scale nudge log" "$LOG_FILE" \
    '2026-11-24 12:34:56 re-applied eDP-1 2560x1600@60 0x0 scale 1.5 (nudge)'

nudge_case() { # name scale up
    new_case "$1"
    cat > "$CASE/fake/monitors.json" <<JSON
[{"name":"DP-1","width":1920,"height":1080,"refreshRate":60,"x":0,"y":0,"scale":$2}]
JSON
    EXTRA=(LERP_SCALE_FIX_DELAY=0)
    run_scale --nudge
    assert_rc "$1 exit 0" 0
    assert_call "$1 nudge step" \
        "$(printf 'eval\thl.monitor({ output = "DP-1", mode = "1920x1080@60", position = "0x0", scale = %s })' "$3")"
    assert_call "$1 original" \
        "$(printf 'eval\thl.monitor({ output = "DP-1", mode = "1920x1080@60", position = "0x0", scale = %s })' "$2")"
}
nudge_case scale-nudge-1.25 1.25 1.30
nudge_case scale-nudge-1.75 1.75 1.80
nudge_case scale-nudge-1.002 1.002 1.05

new_case scale-nudge-rounding
cat > "$CASE/fake/monitors.json" <<'JSON'
[{"name":"DP-1","width":1920,"height":1080,"refreshRate":60,"x":0,"y":0,"scale":1.234}]
JSON
EXTRA=(LERP_SCALE_FIX_DELAY=0)
run_scale --nudge
assert_rc "scale nudge rounding exit 0" 0
assert_call "scale nudge rounds to two decimals" \
    "$(printf 'eval\thl.monitor({ output = "DP-1", mode = "1920x1080@60", position = "0x0", scale = 1.28 })')"

new_case scale-multiple-apply
cat > "$CASE/fake/monitors.json" <<'JSON'
[{"name":"DP-1","width":1920,"height":1080,"refreshRate":60,"x":0,"y":0,"scale":1.25},
 {"name":"DP-2","width":2560,"height":1440,"refreshRate":60,"x":1920,"y":0,"scale":1.5}]
JSON
expect_calls
add_monitors
add_monitors
add_eval 'hl.monitor({ output = "DP-1", mode = "1920x1080@60", position = "0x0", scale = 1.25 })'
add_eval 'hl.monitor({ output = "DP-2", mode = "2560x1440@60", position = "1920x0", scale = 1.5 })'
EXTRA=(LERP_SCALE_FIX_DELAY=0)
run_scale
assert_rc "scale multiple plain exit 0" 0
assert_calls_file "scale multiple plain array order" "$CASE/expected.calls"

new_case scale-eval-failure
set_eval_fail_at 1
run_scale
assert_rc "scale eval failure ignored exit 0" 0
assert_stdout_empty "scale eval failure stdout empty"
assert_file_contains "scale eval failure still logs re-applied" "$LOG_FILE" \
    're-applied eDP-1 2560x1600@60 0x0 scale 1.5 (plain)'
assert_file_not_contains "scale eval failure no error text" "$LOG_FILE" 'failed'

# ---------------------------------------------------------- scale log ----
new_case scale-log-created
run_scale
assert_rc "scale log created exit 0" 0
assert_file_exists "scale log directory" "$LOG_DIR"
assert_file_line "scale log exact line" "$LOG_FILE" \
    '2026-11-24 12:34:56 re-applied eDP-1 2560x1600@60 0x0 scale 1.5 (plain)'

if [ "$(id -u)" -ne 0 ]; then
    new_case scale-log-unwritable
    mkdir -p "$LOG_DIR"
    chmod 500 "$LOG_DIR"
    run_scale
    chmod 700 "$LOG_DIR"
    assert_rc "scale unwritable log still applies exit 0" 0
    assert_call_count "scale unwritable log still evals" "eval	" 1
    assert_file_absent "scale unwritable log silently lost" "$LOG_FILE"
fi

new_case scale-log-no-date
CASE_PATH="$path_no_date"
run_scale
assert_rc "scale missing date still succeeds" 0
assert_file_exists "scale missing date writes log" "$LOG_FILE"
assert_eq "scale missing date has empty timestamp" " " \
    "$(cut -c1 "$LOG_FILE")"
assert_stderr_contains "scale missing date diagnostic" 'date:'

# ---------------------------------------------------- scale failures ----
new_case scale-final-invalid-json
cp "$fix/data/scale/invalid.json" "$CASE/fake/monitors.json"
run_scale
assert_rc_nonzero "scale final invalid JSON fails"
assert_no_eval "scale final invalid JSON no eval"
head -n 1 "$CASE/sleep.log" > "$tmp/sleep.first"
assert_file_line "scale final invalid JSON did delay" "$tmp/sleep.first" "2"

new_case scale-missing-jq
CASE_PATH="$path_no_jq"
run_scale
assert_rc_nonzero "scale missing jq fails"
assert_no_eval "scale missing jq no eval"
head -n 1 "$CASE/sleep.log" > "$tmp/sleep.first"
assert_file_line "scale missing jq waited" "$tmp/sleep.first" "2"

new_case scale-missing-awk
CASE_PATH="$path_no_awk"
run_scale --nudge
assert_rc_nonzero "scale missing awk nudge fails"
assert_no_eval "scale missing awk fails before eval"
assert_file_absent "scale missing awk no log" "$LOG_FILE"

new_case scale-missing-awk-partial
cat > "$CASE/fake/monitors.json" <<'JSON'
[{"name":"DP-1","width":1920,"height":1080,"refreshRate":60,"x":0,"y":0,"scale":1.25},
 {"name":"DP-2","width":2560,"height":1440,"refreshRate":60,"x":1920,"y":0,"scale":1.5}]
JSON
flaky_awk="$tmp/path-flaky-awk"
cp -a "$path_base" "$flaky_awk"
rm -f "$flaky_awk/awk"
real_awk=$(command -v awk)
cat > "$flaky_awk/awk" <<AWK
#!/bin/sh
count="\$FAKE_AWK_COUNT"
n=0
[ -f "\$count" ] && n=\$(cat "\$count")
n=\$((n + 1))
printf '%s\n' "\$n" > "\$count"
if [ "\$n" -gt 1 ]; then exit 1; fi
exec "$real_awk" "\$@"
AWK
chmod 755 "$flaky_awk/awk"
rm -f "$flaky_awk/awk.orig" 2>/dev/null || true
CASE_PATH="$flaky_awk"
EXTRA=(LERP_SCALE_FIX_DELAY=0 FAKE_AWK_COUNT="$CASE/awk.count")
run_scale --nudge
assert_rc_nonzero "scale awk fails mid-loop"
assert_call_count "scale awk failure keeps first output writes" "eval	" 2
assert_file_contains "scale awk failure logs completed first output" "$LOG_FILE" \
    're-applied DP-1'
assert_file_not_contains "scale awk failure logs no second output" "$LOG_FILE" 'DP-2'

new_case scale-name-quote-defect
cat > "$CASE/fake/monitors.json" <<'JSON'
[{"name":"eDP\"1","width":1920,"height":1080,"refreshRate":60,"x":0,"y":0,"scale":1.5}]
JSON
run_scale
assert_rc "scale unsafe name is interpolated (current defect)" 0
assert_call "scale unsafe name raw in eval" \
    "$(printf 'eval\thl.monitor({ output = "eDP"1", mode = "1920x1080@60", position = "0x0", scale = 1.5 })')"
assert_file_contains "scale unsafe name logged raw" "$LOG_FILE" 'eDP"1'
fi

# ------------------------------------------------------------- summary ----
# Every recorded call across every case must use an allowed compositor verb;
# a rewrite that reaches for dispatch/keyword/socket was already refused by the
# fake, and this catches any case where a failure was swallowed.
grep -h -Ev $'^(getoption|eval|monitors)\t' "$tmp"/cases/*/hyprctl.log \
    > "$tmp/verbs.bad" 2>/dev/null || true
if [ -s "$tmp/verbs.bad" ]; then
    b4_bad "call log contains a non-allowed hyprctl verb" "$(head -n 3 "$tmp/verbs.bad")"
else
    b4_ok
fi

if [ "$b4_fail" -ne 0 ]; then
    printf 'hypr-helpers-display: %d passed, %d FAILED\n' "$b4_pass" "$b4_fail" >&2
    exit 1
fi
printf 'hypr-helpers-display: %d assertions passed\n' "$b4_pass"
