#!/bin/sh
# tone.sh is the auto-contrast probe. A missing grim/image reader must be a
# visible, non-zero failure with a "tone: ..." line (ToneService logs and
# notifies it and falls back to the solid bar), never a silent empty result.
set -eu
cd "$(dirname "$0")/.."

repo=$(CDPATH='' cd -- "../../.." 2>/dev/null && pwd || true)
core_dir=${LERP_CORE_DIR:-${repo:+$repo/../core}}
script="$core_dir/qml/Lerp/Core/assets/tone.sh"
[ -f "$script" ] || { echo "tone-sh: missing $script (set LERP_CORE_DIR)" >&2; exit 1; }
tmp=$(mktemp -d "${TMPDIR:-/tmp}/lerp-tone-test.XXXXXX")
trap 'rm -rf "$tmp"' EXIT INT TERM
bad=0
check() { if [ "$1" -ne "$2" ]; then echo "tone-sh: $3 (got $1, want $2)"; bad=1; fi; }
contains() { case "$1" in *"$2"*) ;; *) echo "tone-sh: missing '$2' in: $1"; bad=1 ;; esac; }

# fake grim that writes a tiny valid PPM to its last argument
cat > "$tmp/grim" <<'EOF'
#!/bin/sh
last=""
for a in "$@"; do last=$a; done
printf 'P6\n2 1\n255\n\200\200\200\040\040\040' > "$last"
EOF
chmod +x "$tmp/grim"

# ── probe: all tools present ───────────────────────────────────────────────
printf '#!/bin/sh\nexit 0\n' > "$tmp/magick"
chmod +x "$tmp/magick"
set +e; out=$(PATH="$tmp" /bin/sh "$script" --check 2>&1); rc=$?; set -e
check "$rc" 0 "probe with grim + magick"
case "$out" in ok\ grim=1\ image=*) ;; *) echo "tone-sh: bad probe output: $out"; bad=1 ;; esac

# ── probe: grim missing ────────────────────────────────────────────────────
rm -f "$tmp/grim"
set +e; out=$(PATH="$tmp" /bin/sh "$script" --check 2>&1); rc=$?; set -e
check "$rc" 2 "probe without grim"
contains "$out" "grim is not installed"

# ── probe: no image reader ────────────────────────────────────────────────
printf '#!/bin/sh\nexit 0\n' > "$tmp/grim"
chmod +x "$tmp/grim"
rm -f "$tmp/magick"
set +e; out=$(PATH="$tmp" LERP_DEV='' LERP_DIR="$tmp/no-lerp" /bin/sh "$script" --check 2>&1); rc=$?; set -e
check "$rc" 3 "probe without an image reader"
contains "$out" "no image reader"

# ── grim capture failure is reported, not swallowed ───────────────────────
cat > "$tmp/grim" <<'EOF'
#!/bin/sh
echo "compositor refused the capture" >&2
exit 1
EOF
chmod +x "$tmp/grim"
printf '#!/bin/sh\nexit 0\n' > "$tmp/magick"
chmod +x "$tmp/magick"
set +e; out=$(PATH="$tmp:/usr/bin:/bin" /bin/sh "$script" 0.25 0 0 100 28 2>&1); rc=$?; set -e
check "$rc" 3 "failed grim capture"
contains "$out" "grim failed to capture"
contains "$out" "compositor refused the capture"

# ── a working probe still prints exactly one "<brightness> <spread>" line ─
cat > "$tmp/grim" <<'EOF'
#!/bin/sh
last=""
for a in "$@"; do last=$a; done
printf 'P6\n2 1\n255\n\200\200\200\040\040\040' > "$last"
EOF
chmod +x "$tmp/grim"
rm -f "$tmp/magick"
# Use the host image tools: ImageMagick 7 or the lerp-dev reader.
set +e; out=$(PATH="$tmp:/usr/bin:/bin" /bin/sh "$script" 0.25 0 0 100 28 2>&1); rc=$?; set -e
check "$rc" 0 "successful tone reading"
if ! printf '%s\n' "$out" | LC_ALL=C awk '
    NR == 1 && NF == 2 && $1 ~ /^[0-9]+\.[0-9]+$/ && $2 ~ /^[0-9]+\.[0-9]+$/ { valid = 1 }
    END { exit !(valid && NR == 1) }
'; then
    echo "tone-sh: unexpected reading: $out"
    bad=1
fi

# ── the capture file lands in XDG_RUNTIME_DIR, then TMPDIR; failure is exit 1 ─
cat > "$tmp/grim" <<'EOF'
#!/bin/sh
last=""
for a in "$@"; do last=$a; done
printf '%s\n' "$last" > "$TONE_TARGET_LOG"
printf 'P6\n2 1\n255\n\200\200\200\040\040\040' > "$last"
EOF
chmod +x "$tmp/grim"
mkdir "$tmp/rt" "$tmp/tm"
TONE_TARGET_LOG="$tmp/target"; export TONE_TARGET_LOG
set +e; out=$(PATH="$tmp:/usr/bin:/bin" XDG_RUNTIME_DIR="$tmp/rt" TMPDIR="$tmp/tm" /bin/sh "$script" 0.25 0 0 100 28 2>&1); rc=$?; set -e
check "$rc" 0 "capture with XDG_RUNTIME_DIR set"
case "$(cat "$tmp/target")" in "$tmp/rt/lerp-tone."*) ;; *) echo "tone-sh: capture not under XDG_RUNTIME_DIR: $(cat "$tmp/target")"; bad=1 ;; esac
[ -z "$(ls -A "$tmp/rt")" ] || { echo "tone-sh: capture file left in XDG_RUNTIME_DIR"; bad=1; }
set +e; out=$(env -u XDG_RUNTIME_DIR PATH="$tmp:/usr/bin:/bin" TMPDIR="$tmp/tm" /bin/sh "$script" 0.25 0 0 100 28 2>&1); rc=$?; set -e
check "$rc" 0 "capture with only TMPDIR set"
case "$(cat "$tmp/target")" in "$tmp/tm/lerp-tone."*) ;; *) echo "tone-sh: capture not under TMPDIR: $(cat "$tmp/target")"; bad=1 ;; esac
set +e; out=$(PATH="$tmp:/usr/bin:/bin" XDG_RUNTIME_DIR="$tmp/missing" /bin/sh "$script" 0.25 0 0 100 28 2>&1); rc=$?; set -e
check "$rc" 1 "unwritable capture dir"
contains "$out" "could not create a temporary file"

if [ "$bad" -ne 0 ]; then exit 1; fi
echo "tone-sh: ok"
