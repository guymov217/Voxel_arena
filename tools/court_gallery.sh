#!/bin/sh
# Capture matched player and overhead views, using a separate temporary profile.
set -eu
cd "$(dirname "$0")/.."
export SHOT_DIR="$(mktemp -d "${TMPDIR:-/tmp}/voxel-courts.XXXXXX")"
profile=$(mktemp -d)
trap 'rm -rf "$profile"' EXIT
export XDG_CACHE_HOME="$profile/cache" XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config"
printf 'Gallery %s\n' "$SHOT_DIR"
probe=court_gallery
size=960x540
if [ "${COURT_MATCHES:-0}" = "1" ]; then
	probe=campaign_match_shots
	size=1280x720
fi
set -- "${GODOT:-godot}" --rendering-method gl_compatibility --audio-driver Dummy --resolution "$size" --fixed-fps 120 --path . -- --probe "$probe"
if [ -z "${DISPLAY:-}" ] && command -v xvfb-run >/dev/null; then
	set -- xvfb-run -a -s "-screen 0 1280x720x24" "$@"
fi
"$@" > "$SHOT_DIR/gallery.log" 2>&1 || { cat "$SHOT_DIR/gallery.log" >&2; exit 1; }
if grep -E 'SCRIPT ERROR|SHADER ERROR|Failed to compile|ERROR: Could not save' "$SHOT_DIR/gallery.log" >&2; then
	exit 1
fi
grep -E '^(COURT|MODELS|MATCH|OPPONENT|SHOT) ' "$SHOT_DIR/gallery.log"
