#!/bin/sh
# Behavioural harness for the two process shims:
#   * bin/lerp-profile (profile CLI, IPC argv, process match set, restart)
#   * config/quickshell/Lerp/bin/lerp-plugin (resolution, LERP_DIR, exec)
#
# Everything is offline and fake-binary based.  Temp state lives only under
# /tmp/lerp-process-shims.*; PATH never contains a real qs, pgrep, setsid, lerp-dev,
# lerp-start or pkill.  The profile's kill builtin is disabled for matching
# cases so the fake kill records signals and no real process is ever signalled.
set -u

here=$(CDPATH='' cd -- "$(dirname "$0")" && pwd)
lerp=$(CDPATH='' cd -- "$here/.." && pwd)
repo=$(CDPATH='' cd -- "$lerp/../../.." && pwd)
lerp_dir=$repo/../lerp
if [ -n "${LERP_DIR:-}" ] && [ ! -d "$LERP_DIR/plugins/builtin" ] && [ ! -f "$LERP_DIR/shell.qml" ]; then
  lerp_dir=$LERP_DIR
fi
core_dir=${LERP_CORE_DIR:-$repo/../core}
profile=$lerp_dir/bin/lerp-profile
plugin=$core_dir/bin/lerp-plugin

tmp=$(mktemp -d /tmp/lerp-process-shims.XXXXXX) || {
  echo "process-shims: cannot create /tmp/lerp-process-shims.*" >&2
  exit 1
}
trap 'rm -rf "$tmp"' EXIT INT TERM

fakes=$tmp/fixtures/fakebin
mkdir -p "$tmp/fixtures"
cp -R "$here/process-shims-fixtures/." "$tmp/fixtures/"
chmod +x "$fakes"/*

# The match-set tests disable bash's kill builtin so the fake kill records the
# signals.  Refuse to continue if that is ineffective: a real kill with a
# fabricated PID must never be possible.
if ! PATH="$fakes:/usr/bin:/bin" bash -c 'enable -n kill; [ "$(command -v kill)" = "$1" ]' sh "$fakes/kill"; then
  echo "process-shims: cannot disable the kill builtin; refusing signal tests" >&2
  exit 1
fi

bad=0
ncase=0
fail() {
  printf 'FAIL process-shims: %s\n' "$*" >&2
  bad=1
}

new_case() {
  ncase=$((ncase + 1))
  c=$tmp/case$ncase
  LOG=$c/log
  HOME_C=$c/home
  XDG_C=$c/xdg
  BIN_C=$c/bin
  PLAIN=$c/plainbin
  PROC=$c/proc/list
  OUT=$c/out
  ERR=$c/err
  EV=$c/events
  mkdir -p "$LOG" "$HOME_C/.local/bin" "$XDG_C" "$BIN_C" "$c/proc" "$c/tools" "$PLAIN"
  : >"$PROC"
  : >"$EV"
  : >"$OUT"
  : >"$ERR"
  cp "$fakes/lerp-start" "$BIN_C/lerp-start"
  chmod +x "$BIN_C/lerp-start"
  cp "$fakes/lerp-start" "$HOME_C/.local/bin/lerp-start"
  chmod +x "$HOME_C/.local/bin/lerp-start"
  ln -s /usr/bin/dirname "$PLAIN/dirname"
  ln -s /usr/bin/readlink "$PLAIN/readlink"
  ln -s /bin/sh "$PLAIN/sh"
  ln -s /bin/bash "$PLAIN/bash"

  RPATH="$fakes:$PLAIN"
  PPATH="$fakes:$PLAIN"
  XDG_BIN_HOME_C=$BIN_C
  LERP_NAME_C=Lerp
  FAKE_UID=4242
  PGREP_STATUS=0
  QS_OTHER_STATUS=1
  QS_SHOW_STATUS=0
  QS_SHOW_OUT=
  QS_SHOW_ERR=
  QS_SHOW_OUT_FILE=
  QS_SET_STATUS=0
  QS_SET_OUT=true
  QS_SET_ERR=
  QS_SET_OUT_FILE=
  QS_FLUSH_STATUS=0
  QS_FLUSH_OUT=
  QS_FLUSH_ERR=
  QS_FLUSH_OUT_FILE=
  FAKE_ID_STATUS=0
  FAKE_SLEEP_REAL=0
  FAKE_SLEEP_STATUS=0
  FAKE_SETSID_STATUS=0
  FAKE_SETSID_EXEC=1
  FAKE_SETSID_SLEEP=
  FAKE_KILL_STATUS=0
  FAKE_START_STATUS=0
  FAKE_START_LOG=$LOG/lerp-start.log
  LERP_DEV_C=$fakes/lerp-dev
  LERP_DIR_C=
  LERP_PLUGIN_C=keep-plugin
  LERP_ROOT_C=keep-root
  LERP_DEV_OUT=
  LERP_DEV_ERR=
  LERP_DEV_OUT_FILE=
  LERP_DEV_ERR_FILE=
  LERP_DEV_STATUS=0
  LERP_DEV_NATIVE=0
  LERP_DEV_READ_STDIN=0
  LERP_DEV_SIGNAL=
  rc=0
}

make_tools() {
  d=$c/tools
  rm -rf "$d"
  mkdir -p "$d"
  for n in "$@"; do
    cp "$fakes/$n" "$d/$n"
    chmod +x "$d/$n"
  done
  ln -s /bin/sh "$d/sh"
}

make_tree() { # dest [plugins]
  d=$1
  l=$d/config/quickshell/Lerp
  mkdir -p "$l/bin"
  if [ "${2:-}" = plugins ]; then mkdir -p "$l/plugins/builtin"; fi
  cp "$plugin" "$l/bin/lerp-plugin"
  chmod +x "$l/bin/lerp-plugin"
  printf '%s\n' "$l"
}

copy_plugin() { # dir
  d=$1
  mkdir -p "$d"
  cp "$plugin" "$d/lerp-plugin"
  chmod +x "$d/lerp-plugin"
  printf '%s\n' "$d/lerp-plugin"
}

make_build_tool() { # tree root
  d=$1/build/tools
  mkdir -p "$d"
  cp "$fakes/lerp-dev" "$d/lerp-dev"
  chmod +x "$d/lerp-dev"
}

run_env() {
  _cmd=$1
  shift
  env -i \
    PATH="$RPATH" \
    HOME="$HOME_C" \
    XDG_BIN_HOME="$XDG_BIN_HOME_C" \
    XDG_CONFIG_HOME="$XDG_C" \
    TMPDIR="$tmp" \
    LERP_NAME="$LERP_NAME_C" \
    LERP_FAKE_LOG="$LOG" \
    LERP_FAKE_EVENTS="$EV" \
    LERP_FAKE_UID="$FAKE_UID" \
    PGREP_PROC_FILE="$PROC" \
    PGREP_STATUS="$PGREP_STATUS" \
    QS_OTHER_STATUS="$QS_OTHER_STATUS" \
    QS_SHOW_STATUS="$QS_SHOW_STATUS" \
    QS_SHOW_OUT="$QS_SHOW_OUT" \
    QS_SHOW_ERR="$QS_SHOW_ERR" \
    QS_SHOW_OUT_FILE="$QS_SHOW_OUT_FILE" \
    QS_SET_STATUS="$QS_SET_STATUS" \
    QS_SET_OUT="$QS_SET_OUT" \
    QS_SET_ERR="$QS_SET_ERR" \
    QS_SET_OUT_FILE="$QS_SET_OUT_FILE" \
    QS_FLUSH_STATUS="$QS_FLUSH_STATUS" \
    QS_FLUSH_OUT="$QS_FLUSH_OUT" \
    QS_FLUSH_ERR="$QS_FLUSH_ERR" \
    QS_FLUSH_OUT_FILE="$QS_FLUSH_OUT_FILE" \
    FAKE_ID_STATUS="$FAKE_ID_STATUS" \
    FAKE_SLEEP_REAL="$FAKE_SLEEP_REAL" \
    FAKE_SLEEP_STATUS="$FAKE_SLEEP_STATUS" \
    FAKE_SETSID_STATUS="$FAKE_SETSID_STATUS" \
    FAKE_SETSID_EXEC="$FAKE_SETSID_EXEC" \
    FAKE_SETSID_SLEEP="$FAKE_SETSID_SLEEP" \
    FAKE_KILL_STATUS="$FAKE_KILL_STATUS" \
    FAKE_START_STATUS="$FAKE_START_STATUS" \
    FAKE_START_LOG="$FAKE_START_LOG" \
    "$_cmd" "$@"
}

runp() {
  run_env "$profile" "$@"
}

runp_bash() {
  run_env bash -c 'enable -n kill; . "$0"' "$profile" "$@"
}

runp_unset() { # "VAR..." profile-args...
  _vars=$1
  shift
  run_env sh -c "unset $_vars; exec \"\$@\"" sh "$profile" "$@"
}

invoke_profile() {
  runp "$@" >"$OUT" 2>"$ERR"
  rc=$?
}

invoke_profile_bash() {
  runp_bash "$@" >"$OUT" 2>"$ERR"
  rc=$?
}

invoke_profile_unset() {
  _vars=$1
  shift
  runp_unset "$_vars" "$@" >"$OUT" 2>"$ERR"
  rc=$?
}

run_plugin() { # wrapper args...
  _w=$1
  shift
  env -i \
    PATH="$PPATH" \
    HOME="$HOME_C" \
    XDG_CONFIG_HOME="$XDG_C" \
    TMPDIR="$tmp" \
    LERP_FAKE_LOG="$LOG" \
    LERP_FAKE_EVENTS="$EV" \
    LERP_DEV="$LERP_DEV_C" \
    LERP_DIR="$LERP_DIR_C" \
    LERP_PLUGIN="$LERP_PLUGIN_C" \
    LERP_ROOT="$LERP_ROOT_C" \
    LERP_DEV_OUT="$LERP_DEV_OUT" \
    LERP_DEV_ERR="$LERP_DEV_ERR" \
    LERP_DEV_OUT_FILE="$LERP_DEV_OUT_FILE" \
    LERP_DEV_ERR_FILE="$LERP_DEV_ERR_FILE" \
    LERP_DEV_STATUS="$LERP_DEV_STATUS" \
    LERP_DEV_NATIVE="$LERP_DEV_NATIVE" \
    LERP_DEV_READ_STDIN="$LERP_DEV_READ_STDIN" \
    LERP_DEV_SIGNAL="$LERP_DEV_SIGNAL" \
    "$_w" "$@"
}

invoke_plugin() {
  _w=$1
  shift
  run_plugin "$_w" "$@" >"$OUT" 2>"$ERR"
  rc=$?
}

run_plugin_unset() { # "VAR..." wrapper args...
  _vars=$1
  _w=$2
  shift 2
  run_plugin sh -c "unset $_vars; exec \"\$@\"" sh "$_w" "$@"
}

invoke_plugin_unset() {
  _vars=$1
  _w=$2
  shift 2
  run_plugin_unset "$_vars" "$_w" "$@" >"$OUT" 2>"$ERR"
  rc=$?
}

expect_rc() {
  _want=$1
  _label=$2
  [ "$rc" -eq "$_want" ] || fail "$_label: exit $rc, want $_want"
}

expect_empty() {
  [ -s "$1" ] && fail "$2: expected empty, got: $(cat "$1")"
}

expect_text() { # file exact-bytes label
  printf '%s' "$2" >"$c/want"
  cmp -s "$c/want" "$1" || fail "$3: content mismatch: got '$(cat "$1")'"
}

expect_line() { # file one-line label
  printf '%s\n' "$2" >"$c/want"
  cmp -s "$c/want" "$1" || fail "$3: line mismatch: got '$(cat "$1")'"
}

assert_same() {
  cmp -s "$1" "$2" || fail "$3: files differ"
}

invocation_count() {
  if [ -f "$1.count" ]; then /bin/cat "$1.count"; else printf '0\n'; fi
}

assert_invocations() { # prefix want label
  _got=$(invocation_count "$1")
  [ "$_got" -eq "$2" ] || fail "$3: $_got invocations, want $2"
}

assert_none() { # prefix label
  [ ! -f "$1.count" ] || fail "$2: unexpected $(invocation_count "$1") invocation(s)"
}

assert_arg() { # prefix n idx want label
  _f="$1.$2.arg$3"
  if [ ! -f "$_f" ]; then
    fail "$5: missing argv[$3]"
    return
  fi
  printf '%s' "$4" >"$c/want"
  cmp -s "$c/want" "$_f" || fail "$5: argv[$3] is '$(cat "$_f")', want '$4'"
}

assert_argv() { # prefix n label expected...
  _p=$1
  _n=$2
  _label=$3
  shift 3
  _want=$#
  _got=$(/bin/cat "$_p.$_n.argc" 2>/dev/null || printf '0\n')
  [ "$_got" -eq "$_want" ] || fail "$_label: argc $_got, want $_want"
  _i=0
  for _a in "$@"; do
    assert_arg "$_p" "$_n" "$_i" "$_a" "$_label"
    _i=$((_i + 1))
  done
}

assert_arg_count() { # prefix n want label
  _got=$(/bin/cat "$1.$2.argc" 2>/dev/null || printf '0\n')
  [ "$_got" -eq "$3" ] || fail "$4: argc $_got, want $3"
}

assert_arg_nonempty() { # prefix n idx label
  _f="$1.$2.arg$3"
  [ -s "$_f" ] || fail "$4: argv[$3] is empty"
}

assert_pattern() { # prefix n command want(yes|no) label
  _pat=$(/bin/cat "$1.$2.arg3" 2>/dev/null || true)
  if printf '%s\n' "$3" | /bin/grep -Eq -- "$_pat"; then _got=yes; else _got=no; fi
  [ "$_got" = "$4" ] || fail "$5: match set '$3' is $_got, want $4"
}

assert_env() { # prefix n name want label
  _f="$1.$2.env.$3"
  if [ -e "$_f.unset" ]; then
    fail "$5: $3 is unset, want '$4'"
    return
  fi
  if [ ! -f "$_f" ]; then
    fail "$5: missing env $3"
    return
  fi
  printf '%s' "$4" >"$c/want"
  cmp -s "$c/want" "$_f" || fail "$5: env $3 is '$(cat "$_f")', want '$4'"
}

assert_env_unset() { # prefix n name label
  [ -e "$1.$2.env.$3.unset" ] || fail "$4: $3 was set"
}

assert_text() { # file want label
  printf '%s' "$2" >"$c/want"
  cmp -s "$c/want" "$1" || fail "$3: got '$(cat "$1")', want '$2'"
}

assert_restart_path() { # prefix n expected label [expected-name]
  _p=$1
  _n=$2
  _want=$3
  _label=$4
  _name=${5:-Lerp}
  _argc=$(/bin/cat "$_p.$_n.argc" 2>/dev/null || printf '0\n')
  [ "$_argc" -ge 2 ] || fail "$_label: no relaunch argv"
  if [ "$_argc" -gt 3 ]; then fail "$_label: relaunch argv too long ($_argc)"; fi
  assert_arg "$_p" "$_n" 0 sh "$_label shell word"
  assert_arg "$_p" "$_n" 1 "$_want" "$_label path"
  if [ "$_argc" -eq 3 ]; then assert_arg "$_p" "$_n" 2 "$_name" "$_label name"; fi
}

assert_restart_fds() { # prefix n label
  _i=0
  while [ "$_i" -le 2 ]; do
    _fds=$(/bin/cat "$1.$2.fd$_i" 2>/dev/null || true)
    [ "$_fds" = /dev/null ] || fail "$3: fd$_i is '$_fds', want /dev/null"
    _i=$((_i + 1))
  done
}

assert_kill_sequence() { # expected-space-list label
  _want=$1
  _label=$2
  _got=
  if [ -f "$LOG/kill.count" ]; then
    _n=$(/bin/cat "$LOG/kill.count")
    _i=1
    while [ "$_i" -le "$_n" ]; do
      _argc=$(/bin/cat "$LOG/kill.$_i.argc")
      [ "$_argc" -ge 2 ] || fail "$_label: kill without a PID"
      _j=0
      _first=$(/bin/cat "$LOG/kill.$_i.arg0")
      case "$_first" in
        -TERM|-SIGTERM|-15) _j=1 ;;
        -s)
          _sig=$(/bin/cat "$LOG/kill.$_i.arg1" 2>/dev/null || true)
          case "$_sig" in
            TERM|SIGTERM|15) _j=2 ;;
            *) fail "$_label: signal '$_sig', want SIGTERM only" ;;
          esac
          ;;
        --) _j=1 ;;
        *) fail "$_label: signal option '$_first', want SIGTERM only" ;;
      esac
      if [ "$_j" -lt "$_argc" ]; then
        _a=$(/bin/cat "$LOG/kill.$_i.arg$_j")
        if [ "$_a" = -- ]; then _j=$((_j + 1)); fi
      fi
      while [ "$_j" -lt "$_argc" ]; do
        _a=$(/bin/cat "$LOG/kill.$_i.arg$_j")
        _got="$_got $_a"
        _j=$((_j + 1))
      done
      _i=$((_i + 1))
    done
  fi
  if [ -z "$_want" ]; then
    [ -z "$_got" ] || fail "$_label: unexpected kill sequence '$_got'"
  else
    [ "$_got" = " $_want" ] || fail "$_label: kill sequence '$_got', want ' $_want'"
  fi
}

expect_events() { # label line...
  _label=$1
  shift
  : >"$c/want"
  for _line in "$@"; do printf '%s\n' "$_line" >>"$c/want"; done
  cmp -s "$c/want" "$EV" || fail "$_label: event order differs"
}

wait_for() { # file label
  _i=0
  while [ ! -e "$1" ] && [ "$_i" -lt 100 ]; do
    /bin/sleep 0.02
    _i=$((_i + 1))
  done
  [ -e "$1" ] || fail "$2: timed out waiting for $1"
}

# ---------------------------------------------------------------------------
# lerp-profile: argument validation, preconditions, IPC and exit matrix
# ---------------------------------------------------------------------------
if [ ! -x "$profile" ]; then
  echo "SKIP: process-shims: lerp absent (set LERP_DIR)"
else

usage_case() { # label [args...]
  _label=$1
  shift
  new_case
  invoke_profile "$@"
  expect_rc 2 "$_label"
  expect_line "$OUT" 'usage: lerp-profile full|lite' "$_label usage"
  expect_empty "$ERR" "$_label stderr"
  assert_none "$LOG/qs" "$_label qs"
  assert_none "$LOG/pgrep" "$_label pgrep"
  assert_none "$LOG/id" "$_label id"
  assert_none "$LOG/sleep" "$_label sleep"
  assert_none "$LOG/setsid" "$_label setsid"
  assert_none "$LOG/pkill" "$_label pkill"
  [ ! -s "$EV" ] || fail "$_label: external command ran before validation"
}

usage_case no-argument
usage_case uppercase-full Full
usage_case uppercase-lite LITE
usage_case help --help
usage_case empty-word ''

# The one accepted trailing-argument case: EXTRA is ignored, not forwarded.
new_case
invoke_profile full EXTRA
expect_rc 0 'full-extra'
expect_line "$OUT" 'profile: full' 'full-extra stdout'
assert_invocations "$LOG/qs" 3 'full-extra qs'
assert_argv "$LOG/qs" 2 'full-extra set' \
  -c Lerp ipc call config set bar profile full

new_case
make_tools id sleep setsid pgrep
RPATH=$c/tools
invoke_profile full
expect_rc 1 missing-qs
expect_empty "$OUT" missing-qs-stdout
expect_line "$ERR" 'lerp-profile: qs (Quickshell) is not installed' missing-qs-stderr
assert_none "$LOG/qs" missing-qs-qs

new_case
make_tools qs id sleep setsid pgrep
chmod -x "$c/tools/qs"
RPATH=$c/tools
invoke_profile full
expect_rc 1 non-exec-qs
expect_empty "$OUT" non-exec-qs-stdout
expect_line "$ERR" 'lerp-profile: qs (Quickshell) is not installed' non-exec-qs-stderr
assert_none "$LOG/qs" non-exec-qs-qs

new_case
QS_SHOW_STATUS=1
QS_SHOW_OUT=show-stdout
QS_SHOW_ERR=show-stderr
invoke_profile full
expect_rc 1 show-failure
expect_empty "$OUT" show-failure-stdout
expect_line "$ERR" 'lerp-profile: Lerp is not running; start it with lerp-start' show-failure-stderr
assert_invocations "$LOG/qs" 1 show-failure-qs
assert_argv "$LOG/qs" 1 show-failure-probe -c Lerp ipc show
assert_none "$LOG/sleep" show-failure-sleep
assert_none "$LOG/setsid" show-failure-setsid

new_case
QS_SHOW_OUT=show-stdout
QS_SHOW_ERR=show-stderr
invoke_profile lite
expect_rc 0 show-success
expect_line "$OUT" 'profile: lite' show-success-stdout
expect_empty "$ERR" show-success-stderr
assert_invocations "$LOG/qs" 3 show-success-qs

new_case
QS_SET_OUT=false
invoke_profile full
expect_rc 1 set-reject
expect_empty "$OUT" set-reject-stdout
expect_line "$ERR" 'lerp-profile: the shell rejected profile=full' set-reject-stderr
assert_invocations "$LOG/qs" 2 set-reject-qs
assert_none "$LOG/sleep" set-reject-sleep
assert_none "$LOG/setsid" set-reject-setsid

new_case
printf 'false\n\n' >"$c/set-out"
QS_SET_OUT_FILE=$c/set-out
invoke_profile lite
expect_rc 1 set-reject-newlines
expect_line "$ERR" 'lerp-profile: the shell rejected profile=lite' set-reject-newlines-stderr
assert_invocations "$LOG/qs" 2 set-reject-newlines-qs
assert_none "$LOG/sleep" set-reject-newlines-sleep

for value in true 0 False; do
  new_case
  QS_SET_OUT=$value
  invoke_profile full
  expect_rc 0 "set-$value"
  expect_line "$OUT" 'profile: full' "set-$value stdout"
  assert_invocations "$LOG/qs" 3 "set-$value qs"
done

new_case
QS_SET_OUT=
invoke_profile lite
expect_rc 0 set-empty
expect_line "$OUT" 'profile: lite' set-empty-stdout
assert_invocations "$LOG/qs" 3 set-empty-qs

new_case
QS_SET_STATUS=5
QS_SET_OUT=true
QS_SET_ERR=set-child-error
invoke_profile full
expect_rc 1 set-child-failure
expect_empty "$OUT" set-child-failure-stdout
expect_text "$ERR" set-child-error set-child-failure-stderr
assert_invocations "$LOG/qs" 2 set-child-failure-qs
assert_none "$LOG/sleep" set-child-failure-sleep

new_case
QS_SET_ERR=set-warning
invoke_profile full
expect_rc 0 set-stderr-visible
expect_line "$OUT" 'profile: full' set-stderr-visible-stdout
expect_text "$ERR" set-warning set-stderr-visible-stderr

new_case
QS_FLUSH_STATUS=7
QS_FLUSH_OUT=flush-stdout
QS_FLUSH_ERR=flush-child-error
invoke_profile lite
expect_rc 7 flush-failure
expect_empty "$OUT" flush-failure-stdout
expect_text "$ERR" flush-child-error flush-failure-stderr
assert_invocations "$LOG/qs" 3 flush-failure-qs
assert_none "$LOG/sleep" flush-failure-sleep
assert_none "$LOG/setsid" flush-failure-setsid

# Exact IPC argv, event order, and the detached launch.
new_case
QS_SHOW_OUT=ignored-show-out
QS_SHOW_ERR=ignored-show-err
QS_FLUSH_OUT=ignored-flush-out
invoke_profile lite
expect_rc 0 success
expect_line "$OUT" 'profile: lite' success-stdout
expect_empty "$ERR" success-stderr
assert_invocations "$LOG/qs" 3 success-qs
assert_argv "$LOG/qs" 1 success-show -c Lerp ipc show
assert_argv "$LOG/qs" 2 success-set -c Lerp ipc call config set bar profile lite
assert_argv "$LOG/qs" 3 success-flush -c Lerp ipc call config flush
assert_none "$LOG/sleep" success-sleep
wait_for "$LOG/setsid.count" success-setsid
expect_events success qs-show qs-set qs-flush pgrep pgrep setsid
assert_invocations "$LOG/setsid" 1 success-setsid-count
assert_restart_path "$LOG/setsid" 1 "$BIN_C/lerp-start" success-relaunch
assert_restart_fds "$LOG/setsid" 1 success-relaunch
wait_for "$FAKE_START_LOG" success-start
assert_invocations "$LOG/pkill" 0 success-pkill
assert_none "$LOG/kill" success-kill
[ ! -e "$XDG_C/lerp" ] || fail 'success: helper wrote settings/config state'

# ---------------------------------------------------------------------------
# lerp-profile: process match sets and SIGTERM order/scope
# ---------------------------------------------------------------------------

new_case
cat >"$PROC" <<'EOF'
4242|9999100|qs -c Lerp
4242|9999101|/usr/bin/qs -c Lerp
4242|9999102|quickshell --config Lerp
4242|9999103|qs --no-color -c Lerp --extra
4242|9999200|qs -c LerpSettings
4242|9999201|qs -c LerpLock
4242|9999202|notqs -c Lerp
4242|9999300|lerp-start
4242|9999301|/opt/u/.local/bin/lerp-start
4242|9999302|sh /path/lerp-start
4242|9999303|lerp-start LerpAlt
4242|9999304|notlerp-start
4242|9999305|lerp-startx
5000|9999400|qs -c Lerp
5000|9999401|lerp-start
EOF
invoke_profile_bash full
expect_rc 0 match-set
expect_line "$OUT" 'profile: full' match-set-stdout
# lerp_restart_shell queries supervisor (1), confirms gone (2), queries shell (3), confirms gone (4).
assert_invocations "$LOG/pgrep" 4 match-set-pgrep
assert_arg_count "$LOG/pgrep" 1 4 match-set-supervisor
assert_arg "$LOG/pgrep" 1 0 -u match-set-supervisor
assert_arg "$LOG/pgrep" 1 1 4242 match-set-supervisor
assert_arg "$LOG/pgrep" 1 2 -f match-set-supervisor
assert_arg_nonempty "$LOG/pgrep" 1 3 match-set-supervisor
assert_arg_count "$LOG/pgrep" 3 4 match-set-shell
assert_arg "$LOG/pgrep" 3 0 -u match-set-shell
assert_arg "$LOG/pgrep" 3 1 4242 match-set-shell
assert_arg "$LOG/pgrep" 3 2 -f match-set-shell
assert_arg_nonempty "$LOG/pgrep" 3 3 match-set-shell
assert_pattern "$LOG/pgrep" 1 'lerp-start' yes match-set-supervisor
assert_pattern "$LOG/pgrep" 1 'sh /path/lerp-start' yes match-set-supervisor
assert_pattern "$LOG/pgrep" 1 'lerp-start LerpAlt' yes match-set-supervisor
assert_pattern "$LOG/pgrep" 1 'notlerp-start' no match-set-supervisor
assert_pattern "$LOG/pgrep" 1 'lerp-startx' no match-set-supervisor
assert_pattern "$LOG/pgrep" 3 'qs -c Lerp' yes match-set-shell
assert_pattern "$LOG/pgrep" 3 '/usr/bin/qs -c Lerp' yes match-set-shell
assert_pattern "$LOG/pgrep" 3 'quickshell --config Lerp' yes match-set-shell
assert_pattern "$LOG/pgrep" 3 'qs --no-color -c Lerp --extra' yes match-set-shell
assert_pattern "$LOG/pgrep" 3 'qs -c LerpSettings' no match-set-shell
assert_pattern "$LOG/pgrep" 3 'qs -c LerpLock' no match-set-shell
assert_pattern "$LOG/pgrep" 3 'notqs -c Lerp' no match-set-shell
assert_kill_sequence '9999300 9999301 9999302 9999303 9999100 9999101 9999102 9999103' match-set-term
assert_none "$LOG/pkill" match-set-pkill
assert_none "$LOG/sleep" match-set-sleep
wait_for "$LOG/setsid.count" match-set-setsid
assert_restart_path "$LOG/setsid" 1 "$BIN_C/lerp-start" match-set-relaunch
assert_argv "$LOG/qs" 2 match-set-ipc -c Lerp ipc call config set bar profile full

new_case
LERP_NAME_C=LerpAlt
cat >"$PROC" <<'EOF'
4242|9999100|qs -c Lerp
4242|9999101|qs -c LerpAlt
4242|9999102|quickshell --config LerpAlt
4242|9999200|qs -c LerpSettings
4242|9999300|lerp-start LerpAlt
EOF
invoke_profile_bash lite
expect_rc 0 lerp-name
expect_line "$OUT" 'profile: lite' lerp-name-stdout
assert_kill_sequence '9999300 9999101 9999102' lerp-name-term
assert_argv "$LOG/qs" 2 lerp-name-ipc -c Lerp ipc call config set bar profile lite
assert_invocations "$LOG/pgrep" 4 lerp-name-pgrep
assert_pattern "$LOG/pgrep" 1 'lerp-start LerpAlt' yes lerp-name-supervisor
assert_pattern "$LOG/pgrep" 3 'qs -c Lerp' no lerp-name-pattern
assert_pattern "$LOG/pgrep" 3 'qs -c LerpAlt' yes lerp-name-pattern
wait_for "$LOG/setsid.count" lerp-name-setsid
assert_restart_path "$LOG/setsid" 1 "$BIN_C/lerp-start" lerp-name-relaunch LerpAlt

new_case
LERP_NAME_C=
cat >"$PROC" <<'EOF'
4242|9999100|qs -c Lerp
4242|9999101|qs -c LerpAlt
EOF
invoke_profile_bash full
expect_rc 0 lerp-name-empty
assert_kill_sequence '9999100' lerp-name-empty-term

new_case
invoke_profile_bash full
expect_rc 0 no-match
expect_line "$OUT" 'profile: full' no-match-stdout
assert_kill_sequence '' no-match-term
assert_none "$LOG/sleep" no-match-sleep
wait_for "$LOG/setsid.count" no-match-setsid
wait_for "$FAKE_START_LOG" no-match-start
expect_events no-match qs-show qs-set qs-flush pgrep pgrep setsid

# ---------------------------------------------------------------------------
# lerp-profile: missing tools, failed signalling and relaunch failures
# ---------------------------------------------------------------------------

new_case
make_tools qs id sleep setsid
RPATH=$c/tools
invoke_profile full
expect_rc 0 missing-pgrep
expect_line "$OUT" 'profile: full' missing-pgrep-stdout
assert_none "$LOG/pgrep" missing-pgrep-tool
assert_none "$LOG/kill" missing-pgrep-kill
assert_none "$LOG/sleep" missing-pgrep-sleep
wait_for "$LOG/setsid.count" missing-pgrep-setsid

for st in 1 127; do
  new_case
  PGREP_STATUS=$st
  printf '4242|9999100|qs -c Lerp\n' >"$PROC"
  invoke_profile_bash full
  expect_rc 0 "pgrep-status-$st"
  expect_line "$OUT" 'profile: full' "pgrep-status-$st stdout"
  assert_kill_sequence '' "pgrep-status-$st term"
  assert_none "$LOG/sleep" "pgrep-status-$st sleep"
  wait_for "$LOG/setsid.count" "pgrep-status-$st setsid"
done

new_case
make_tools qs pgrep id sleep
RPATH=$c/tools
invoke_profile full
expect_rc 0 missing-setsid
expect_line "$OUT" 'profile: full' missing-setsid-stdout
assert_none "$LOG/setsid" missing-setsid-tool
assert_none "$LOG/sleep" missing-setsid-sleep

new_case
FAKE_SETSID_STATUS=3
invoke_profile full
expect_rc 0 failing-setsid
expect_line "$OUT" 'profile: full' failing-setsid-stdout
wait_for "$LOG/setsid.count" failing-setsid-setsid
assert_invocations "$LOG/setsid" 1 failing-setsid-tool
[ ! -e "$FAKE_START_LOG" ] || fail 'failing-setsid: launch ran after setsid failure'

new_case
rm -f "$BIN_C/lerp-start"
make_tools qs pgrep id sleep setsid
RPATH=$c/tools
invoke_profile full
expect_rc 0 absent-lerp-start
expect_line "$OUT" 'profile: full' absent-lerp-start-stdout
assert_none "$LOG/setsid" absent-lerp-start-setsid
[ ! -e "$FAKE_START_LOG" ] || fail 'absent-lerp-start: marker appeared without a launcher'

new_case
FAKE_START_STATUS=4
invoke_profile full
expect_rc 0 failing-lerp-start
expect_line "$OUT" 'profile: full' failing-lerp-start-stdout
wait_for "$FAKE_START_LOG" failing-lerp-start-marker
assert_invocations "$LOG/setsid" 1 failing-lerp-start-setsid

# When kill fails to terminate the running shell, lerp_restart_shell escalates to SIGKILL and aborts relaunch.
new_case
printf '4242|9999100|qs -c Lerp\n' >"$PROC"
FAKE_KILL_STATUS=1
invoke_profile_bash full
expect_rc 1 failing-kill
assert_invocations "$LOG/kill" 2 failing-kill-tool
assert_arg "$LOG/kill" 1 0 -TERM failing-kill-term
assert_arg "$LOG/kill" 2 0 -KILL failing-kill-sigkill
assert_none "$LOG/setsid" failing-kill-setsid

# XDG_BIN_HOME set, empty, unset; HOME fallback; both unset.
new_case
invoke_profile full
expect_rc 0 xdg-set
expect_line "$OUT" 'profile: full' xdg-set-stdout
wait_for "$LOG/setsid.count" xdg-set-setsid
assert_restart_path "$LOG/setsid" 1 "$BIN_C/lerp-start" xdg-set-relaunch
wait_for "$FAKE_START_LOG" xdg-set-start

new_case
XDG_BIN_HOME_C=
invoke_profile full
expect_rc 0 xdg-empty
wait_for "$LOG/setsid.count" xdg-empty-setsid
assert_restart_path "$LOG/setsid" 1 "$HOME_C/.local/bin/lerp-start" xdg-empty-relaunch
wait_for "$FAKE_START_LOG" xdg-empty-start

new_case
invoke_profile_unset XDG_BIN_HOME full
expect_rc 0 xdg-unset
wait_for "$LOG/setsid.count" xdg-unset-setsid
assert_restart_path "$LOG/setsid" 1 "$HOME_C/.local/bin/lerp-start" xdg-unset-relaunch
wait_for "$FAKE_START_LOG" xdg-unset-start

new_case
make_tools qs pgrep id sleep setsid
RPATH=$c/tools
invoke_profile_unset 'HOME XDG_BIN_HOME' full
expect_rc 0 home-unset
expect_line "$OUT" 'profile: full' home-unset-stdout
assert_none "$LOG/setsid" home-unset-setsid
fi

# ---------------------------------------------------------------------------
# lerp-plugin: executable resolution and the source-tree fallback
# ---------------------------------------------------------------------------

new_case
tree=$(make_tree "$c/tree" plugins)
w=$tree/bin/lerp-plugin
cp "$fakes/lerp-dev" "$c/dev-a"
chmod +x "$c/dev-a"
LERP_DEV_C=$c/dev-a
PPATH="$fakes:$PLAIN"
invoke_plugin "$w" list
expect_rc 0 lerp-dev-set
assert_invocations "$LOG/lerp-dev" 1 lerp-dev-set
assert_text "$LOG/lerp-dev.1.self" "$c/dev-a" lerp-dev-set-self
assert_env "$LOG/lerp-dev" 1 LERP_DEV "$c/dev-a" lerp-dev-set-env
assert_argv "$LOG/lerp-dev" 1 lerp-dev-set-argv plugin list

new_case
tree=$(make_tree "$c/tree" plugins)
w=$tree/bin/lerp-plugin
LERP_DEV_C=
PPATH="$fakes:$PLAIN"
invoke_plugin "$w" list
expect_rc 0 lerp-dev-empty
assert_text "$LOG/lerp-dev.1.self" "$fakes/lerp-dev" lerp-dev-empty-self
assert_env "$LOG/lerp-dev" 1 LERP_DEV '' lerp-dev-empty-env

new_case
tree=$(make_tree "$c/tree" plugins)
make_build_tool "$c/tree"
w=$tree/bin/lerp-plugin
cp "$fakes/lerp-dev" "$c/dev-noexec"
chmod -x "$c/dev-noexec"
LERP_DEV_C=$c/dev-noexec
PPATH="$fakes:$PLAIN"
invoke_plugin "$w" list
expect_rc 1 lerp-dev-noexec
expect_empty "$OUT" lerp-dev-noexec-stdout
expect_line "$ERR" 'lerp-plugin: lerp-dev not found (run tools/build-dev.sh or install.sh)' lerp-dev-noexec-stderr
assert_none "$LOG/lerp-dev" lerp-dev-noexec-fallthrough

new_case
tree=$(make_tree "$c/tree" plugins)
make_build_tool "$c/tree"
w=$tree/bin/lerp-plugin
LERP_DEV_C=$c/does-not-exist
PPATH="$fakes:$PLAIN"
invoke_plugin "$w" list
expect_rc 1 lerp-dev-missing
expect_line "$ERR" 'lerp-plugin: lerp-dev not found (run tools/build-dev.sh or install.sh)' lerp-dev-missing-stderr
assert_none "$LOG/lerp-dev" lerp-dev-missing-fallthrough

new_case
w=$(copy_plugin "$c/install/bin")
make_tree "$c/tree" plugins >/dev/null
make_build_tool "$c/tree"
LERP_DEV_C=
PPATH="$fakes:$PLAIN"
invoke_plugin_unset 'LERP_DEV LERP_DIR' "$w" list
expect_rc 0 path-tool
assert_text "$LOG/lerp-dev.1.self" "$fakes/lerp-dev" path-tool-self
assert_env_unset "$LOG/lerp-dev" 1 LERP_DEV path-tool-unset
assert_env_unset "$LOG/lerp-dev" 1 LERP_DIR path-tool-ldir

new_case
tree=$(make_tree "$c/tree" plugins)
make_build_tool "$c/tree"
w=$tree/bin/lerp-plugin
LERP_DEV_C=
PPATH="$fakes:$PLAIN"
invoke_plugin "$w" list
expect_rc 0 path-before-tree
assert_text "$LOG/lerp-dev.1.self" "$fakes/lerp-dev" path-before-tree-self

new_case
w=$(copy_plugin "$c/core/bin")
make_build_tool "$c/lerp"
LERP_DEV_C=
PPATH="$PLAIN"
invoke_plugin_unset 'LERP_DEV LERP_DIR' "$w" list
expect_rc 0 sibling-fallback
assert_text "$LOG/lerp-dev.1.self" "$c/core/../lerp/build/tools/lerp-dev" sibling-fallback-self
assert_env_unset "$LOG/lerp-dev" 1 LERP_DIR sibling-fallback-ldir

new_case
w=$(copy_plugin "$c/isolated/bin")
make_tree "$c/tree" plugins >/dev/null
LERP_DEV_C=
PPATH="$PLAIN"
invoke_plugin_unset 'LERP_DEV LERP_DIR' "$w" list
expect_rc 1 no-tool
expect_empty "$OUT" no-tool-stdout
expect_line "$ERR" 'lerp-plugin: lerp-dev not found (run tools/build-dev.sh or install.sh)' no-tool-stderr
assert_none "$LOG/lerp-dev" no-tool-call

new_case
w=$(copy_plugin "$c/install/bin")
mkdir -p "$c/pathbin"
cp "$fakes/lerp-dev" "$c/pathbin/lerp-dev"
chmod +x "$c/pathbin/lerp-dev"
LERP_DEV_C=
PPATH="$c/pathbin:$PLAIN"
invoke_plugin_unset 'LERP_DEV LERP_DIR' "$w" list
expect_rc 0 installed-layout
assert_text "$LOG/lerp-dev.1.self" "$c/pathbin/lerp-dev" installed-layout-self
assert_env_unset "$LOG/lerp-dev" 1 LERP_DIR installed-layout-ldir

# ---------------------------------------------------------------------------
# lerp-plugin: LERP_DIR injection, symlinks, PATH invocation, missing readlink
# ---------------------------------------------------------------------------

new_case
tree=$(make_tree "$c/tree" plugins)
w=$tree/bin/lerp-plugin
LERP_DEV_C=$fakes/lerp-dev
invoke_plugin_unset LERP_DIR "$w" list
expect_rc 0 ldir-inject
assert_env "$LOG/lerp-dev" 1 LERP_DIR "$tree" ldir-inject-value

new_case
tree=$(make_tree "$c/tree" plugins)
w=$tree/bin/lerp-plugin
LERP_DIR_C=$c/elsewhere
invoke_plugin "$w" list
expect_rc 0 ldir-preserve
assert_env "$LOG/lerp-dev" 1 LERP_DIR "$c/elsewhere" ldir-preserve-value

new_case
tree=$(make_tree "$c/tree" plugins)
w=$tree/bin/lerp-plugin
LERP_DIR_C=
invoke_plugin "$w" list
expect_rc 0 ldir-empty
assert_env "$LOG/lerp-dev" 1 LERP_DIR "$tree" ldir-empty-value

new_case
w=$(copy_plugin "$c/install/bin")
LERP_DEV_C=$fakes/lerp-dev
invoke_plugin_unset LERP_DIR "$w" list
expect_rc 0 ldir-absent
assert_env_unset "$LOG/lerp-dev" 1 LERP_DIR ldir-absent-value

new_case
tree=$(make_tree "$c/tree with space" plugins)
w=$tree/bin/lerp-plugin
LERP_DEV_C=$fakes/lerp-dev
invoke_plugin "$w" list
expect_rc 0 ldir-space
assert_env "$LOG/lerp-dev" 1 LERP_DIR "$tree" ldir-space-value

new_case
tree=$(make_tree "$c/tree" plugins)
mkdir -p "$c/links"
ln -s "$tree/bin/lerp-plugin" "$c/links/lerp-plugin"
LERP_DEV_C=$fakes/lerp-dev
invoke_plugin "$c/links/lerp-plugin" list
expect_rc 0 ldir-symlink
assert_env "$LOG/lerp-dev" 1 LERP_DIR "$tree" ldir-symlink-value

new_case
tree=$(make_tree "$c/tree" plugins)
old=$PWD
cd "$tree/bin" || fail 'ldir-path: cannot enter tree'
PPATH="$tree/bin:$fakes:$PLAIN"
invoke_plugin_unset 'LERP_DEV LERP_DIR' lerp-plugin list
cd "$old" || fail 'ldir-path: cannot restore cwd'
expect_rc 0 ldir-path
assert_text "$LOG/lerp-dev.1.self" "$fakes/lerp-dev" ldir-path-self
assert_env "$LOG/lerp-dev" 1 LERP_DIR "$tree" ldir-path-value

new_case
tree=$(make_tree "$c/tree" plugins)
w=$tree/bin/lerp-plugin
make_tools lerp-dev
ln -s /usr/bin/dirname "$c/tools/dirname"
LERP_DEV_C=$fakes/lerp-dev
PPATH=$c/tools
invoke_plugin "$w" list
expect_rc 0 ldir-noreadlink
assert_env "$LOG/lerp-dev" 1 LERP_DIR "$tree" ldir-noreadlink-value

# ---------------------------------------------------------------------------
# lerp-plugin: argv forwarding, streams, status and exec replacement
# ---------------------------------------------------------------------------

check_forward() { # label args...
  _label=$1
  shift
  new_case
  tree=$(make_tree "$c/tree" plugins)
  LERP_DEV_C=$fakes/lerp-dev
  invoke_plugin "$tree/bin/lerp-plugin" "$@"
  expect_rc 0 "$_label"
  assert_invocations "$LOG/lerp-dev" 1 "$_label"
  assert_argv "$LOG/lerp-dev" 1 "$_label" plugin "$@"
  expect_empty "$ERR" "$_label stderr"
}

check_forward forward-none
check_forward forward-list list --json
check_forward forward-remove remove org.example.plugin
check_forward forward-add add https://example.invalid/repo.git --yes --expect-id org.example.plugin
check_forward forward-empty-arg ''
check_forward forward-literal-dash --
check_forward forward-special 'a b*c' 'line1
line2' '--rev' 'v1.2.3'

new_case
tree=$(make_tree "$c/tree" plugins)
LERP_DEV_NATIVE=1
invoke_plugin "$tree/bin/lerp-plugin"
expect_rc 2 no-args-native
expect_empty "$OUT" no-args-native-stdout
expect_line "$ERR" 'usage: lerp-plugin <command>' no-args-native-stderr
assert_argv "$LOG/lerp-dev" 1 no-args-native-argv plugin

new_case
tree=$(make_tree "$c/tree" plugins)
LERP_DEV_NATIVE=1
invoke_plugin "$tree/bin/lerp-plugin" reload all
expect_rc 2 reload-rejected
expect_empty "$OUT" reload-rejected-stdout
expect_line "$ERR" 'lerp-plugin: unknown command: reload' reload-rejected-stderr
assert_argv "$LOG/lerp-dev" 1 reload-rejected-argv plugin reload all

new_case
tree=$(make_tree "$c/tree" plugins)
LERP_DEV_NATIVE=1
invoke_plugin "$tree/bin/lerp-plugin" --help
expect_rc 2 help-unknown
expect_line "$ERR" 'lerp-plugin: unknown command: --help' help-unknown-stderr
assert_argv "$LOG/lerp-dev" 1 help-unknown-argv plugin --help

new_case
tree=$(make_tree "$c/tree" plugins)
printf 'out bytes\nline two\n' >"$c/devout"
printf 'err bytes\nline two\n' >"$c/deverr"
LERP_DEV_OUT_FILE=$c/devout
LERP_DEV_ERR_FILE=$c/deverr
invoke_plugin "$tree/bin/lerp-plugin" list --json
expect_rc 0 stream-bytes
assert_same "$OUT" "$c/devout" stream-bytes-stdout
assert_same "$ERR" "$c/deverr" stream-bytes-stderr

for st in 1 2 42; do
  new_case
  tree=$(make_tree "$c/tree" plugins)
  LERP_DEV_STATUS=$st
  invoke_plugin "$tree/bin/lerp-plugin" list
  expect_rc "$st" "status-$st"
  expect_empty "$OUT" "status-$st stdout"
  expect_empty "$ERR" "status-$st stderr"
done

new_case
tree=$(make_tree "$c/tree" plugins)
printf 'stdin bytes\nsecond line' >"$c/stdin"
LERP_DEV_READ_STDIN=1
run_plugin "$tree/bin/lerp-plugin" add https://example.invalid/r --yes <"$c/stdin" >"$OUT" 2>"$ERR"
rc=$?
expect_rc 0 stdin
assert_same "$LOG/lerp-dev.stdin" "$c/stdin" stdin-bytes
assert_argv "$LOG/lerp-dev" 1 stdin-argv plugin add https://example.invalid/r --yes

new_case
tree=$(make_tree "$c/tree" plugins)
invoke_plugin "$tree/bin/lerp-plugin" list
expect_rc 0 exec-replacement
assert_text "$LOG/lerp-dev.1.ppid" "$$" exec-replacement-ppid
assert_text "$LOG/lerp-dev.1.self" "$fakes/lerp-dev" exec-replacement-self

new_case
tree=$(make_tree "$c/tree" plugins)
LERP_DEV_SIGNAL=TERM
(run_plugin "$tree/bin/lerp-plugin" list >"$OUT" 2>"$ERR") 2>/dev/null
rc=$?
expect_rc 143 signal-death

new_case
tree=$(make_tree "$c/tree" plugins)
LERP_DEV_C=$fakes/lerp-dev
LERP_PLUGIN_C=keep-plugin
LERP_ROOT_C=keep-root
invoke_plugin "$tree/bin/lerp-plugin" list
expect_rc 0 env-inherit
assert_env "$LOG/lerp-dev" 1 LERP_DEV "$fakes/lerp-dev" env-inherit-dev
assert_env "$LOG/lerp-dev" 1 LERP_PLUGIN keep-plugin env-inherit-plugin
assert_env "$LOG/lerp-dev" 1 LERP_ROOT keep-root env-inherit-root
assert_env "$LOG/lerp-dev" 1 XDG_CONFIG_HOME "$XDG_C" env-inherit-xdg
assert_env "$LOG/lerp-dev" 1 HOME "$HOME_C" env-inherit-home
assert_env "$LOG/lerp-dev" 1 PATH "$PPATH" env-inherit-path
assert_env "$LOG/lerp-dev" 1 LERP_DIR "$tree" env-inherit-ldir

new_case
tree=$(make_tree "$c/tree" plugins)
LERP_DEV_C=$fakes/lerp-dev
invoke_plugin "$tree/bin/lerp-plugin" list
expect_rc 0 no-hidden-work
assert_none "$LOG/qs" no-hidden-qs
[ ! -e "$XDG_C/lerp" ] || fail 'no-hidden-work: wrapper created settings state'
[ -z "$(find "$XDG_C" -type f 2>/dev/null)" ] || fail 'no-hidden-work: wrapper wrote a file'

if [ "$bad" -eq 0 ]; then
  echo "process-shims: ok ($ncase cases)"
fi
exit "$bad"
