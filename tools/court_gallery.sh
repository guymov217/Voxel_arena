#!/bin/sh
# Capture matched player and overhead views, using a separate temporary profile.
set -eu
cd "$(dirname "$0")/.."
export SHOT_DIR="$(mktemp -d "${TMPDIR:-/tmp}/voxel-courts.XXXXXX")"
profile=$(mktemp -d)
trap 'rm -rf "$profile"' EXIT
export XDG_CACHE_HOME="$profile/cache" XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config"
printf 'Gallery %s\n' "$SHOT_DIR"
set -- "${GODOT:-godot}" --rendering-method gl_compatibility --audio-driver Dummy --resolution 960x540 --fixed-fps 120 --path . -- --probe court_gallery
if [ -z "${DISPLAY:-}" ] && command -v xvfb-run >/dev/null; then
	set -- xvfb-run -a -s "-screen 0 1280x720x24" "$@"
fi
"$@" > "$SHOT_DIR/gallery.log" 2>&1 || { cat "$SHOT_DIR/gallery.log" >&2; exit 1; }
if grep -E 'SCRIPT ERROR|SHADER ERROR|Failed to compile|ERROR: Could not save' "$SHOT_DIR/gallery.log" >&2; then
	exit 1
fi
grep '^COURT ' "$SHOT_DIR/gallery.log"
