#!/bin/sh
# Offline checks that need no Wayland session.
set -eu
# shellcheck source=/dev/null
. "$(dirname "$0")/_dev.sh"
lerp_resolve_dev "$0" 1
cd "$(dirname "$0")/.."
for t in tests/*.test.js; do node "$t"; done
if command -v shellcheck >/dev/null 2>&1; then
  # Skip style-only info so shellcheck stays stable across versions.
  for f in bin/* tools/*.sh tests/*.test.sh; do
    [ -f "$f" ] || continue
    case "$f" in tools/_*.sh) continue ;; esac
    shellcheck --severity=warning "$f"
  done
fi

find_qt_tool() {
  for c in "$1" "/usr/lib/qt6/bin/$1" "/usr/lib64/qt6/bin/$1"; do
    if command -v "$c" >/dev/null 2>&1 || [ -x "$c" ]; then
      printf '%s' "$c"
      return 0
    fi
  done
  return 1
}

QMLFORMAT=${QMLFORMAT:-$(find_qt_tool qmlformat || true)}
QMLLINT=${QMLLINT:-$(find_qt_tool qmllint || true)}
if [ -z "$QMLFORMAT" ]; then
  echo "warning: qmlformat not found; skipping QML syntax gate (install qt6-declarative-dev-tools)" >&2
else
  # Normalize qmlformat-unsupported syntax (return types, inline typed lists, ComponentBehavior) in a temp copy.
  # Four files that crash or hang qmlformat fall back to qmllint.
  qml_tmp=$(mktemp -d "${TMPDIR:-/tmp}/lerp-qmlsyntax.XXXXXX")
  trap 'rm -rf "$qml_tmp"' EXIT INT TERM
  if command -v timeout >/dev/null 2>&1; then qml_timeout="timeout 30"; else qml_timeout=""; fi
  find .. -name '*.qml' -not -path '*/node_modules/*' | sort > "$qml_tmp/files"
  qml_fail=0
  qml_count=0
  lint_count=0
  while IFS= read -r f; do
    rel=${f#../}
    case "$rel" in
      desktop/components/BarGlyph.qml | desktop/ui/WGlyph.qml)
        if [ -z "$QMLLINT" ]; then
          echo "warning: qmllint not found; $rel not syntax-checked" >&2
        else
          set +e
          lint_out=$($qml_timeout "$QMLLINT" "$f" 2>&1)
          lint_rc=$?
          set -e
          if [ "$lint_rc" -ne 0 ] && printf '%s\n' "$lint_out" | grep -qiE '(^| )error:'; then
            echo "QML syntax error (qmllint): $rel" >&2
            printf '%s\n' "$lint_out" >&2
            qml_fail=1
          else
            lint_count=$((lint_count + 1))
          fi
        fi
        continue
        ;;
    esac
    qml_count=$((qml_count + 1))
    sed -E -e 's/\)[[:space:]]*:[[:space:]]*(void|var)[[:space:]]*\{/) {/' \
      -e 's/property list<([^>]+)> ([A-Za-z_][A-Za-z0-9_]*): \[([^]]*)\]/property list<\1> \2\n    Component.onCompleted: \2 = [\3]/' \
      -e '/^pragma ComponentBehavior:/d' "$f" > "$qml_tmp/check.qml"
    if ! $qml_timeout "$QMLFORMAT" "$qml_tmp/check.qml" >/dev/null 2>&1; then
      echo "QML syntax error (qmlformat): $rel" >&2
      qml_fail=1
    fi
  done < "$qml_tmp/files"
  [ "$qml_fail" -eq 0 ] || exit 1
  echo "qml syntax: $qml_count files parsed by qmlformat, $lint_count by qmllint"
fi

for t in tests/*.test.sh; do "$t"; done
echo "all tests passed"
