#!/bin/sh
# Run a headless ENet host and guest for one arena. Only the two peers run at once.
set -u
case "${1:-}" in
	-h|--help)
		cat <<'HELP'
Usage: sh tools/net_map_check.sh [arena]
Environment: GODOT, NET_PORT (17777), NET_LAG (0 ms), NET_LOSS (0%), NET_MAP_RECOVER (0).
NET_MAP_EVOLUTION=1 selects Evolution rules even on a classic map.
NET_MAP_RECOVER=1 drops the initial guest after the map changes and reuses the reserved seat.
The arena defaults to ruined_temple. NET_MAP_LOG_DIR selects the output folder.
NET_MAP_PLAIN=1 runs the local fixture without DTLS for handshake troubleshooting.
HELP
		exit 0
		;;
esac
map=${1:-ruined_temple}
case "$map" in
	temple|hippodrome|twilight_forest|marsh|ruined_temple|lava_cave|frozen_lake|dragon_lair) ;;
	*) printf 'Unknown map: %s\n' "$map" >&2; exit 2 ;;
esac
cd "$(dirname "$0")/.." || exit 1
log_dir=${NET_MAP_LOG_DIR:-$(mktemp -d)}
mkdir -p "$log_dir" || exit 1
engine=${GODOT:-godot}
export NET_MAP="$map" NET_PORT=${NET_PORT:-17777}
export NET_LAG=${NET_LAG:-0} NET_LOSS=${NET_LOSS:-0} NET_MAP_RECOVER=${NET_MAP_RECOVER:-0}
run_peer() {
	side=$1
	mkdir -p "$log_dir/$side-data" "$log_dir/$side-cache" "$log_dir/$side-config" || return 1
	XDG_DATA_HOME="$log_dir/$side-data" XDG_CACHE_HOME="$log_dir/$side-cache" XDG_CONFIG_HOME="$log_dir/$side-config" \
		timeout 95s "$engine" --headless --path . -- --probe "net_map_$side" >"$log_dir/$side.log" 2>&1
}
run_peer host &
host_pid=$!
trap 'kill "$host_pid" 2>/dev/null || true' INT TERM
sleep 3
run_peer guest
guest_status=$?
wait "$host_pid"
host_status=$?
for side in host guest; do
	grep -E '^(HOST|GUEST|SCRIPT ERROR|ERROR:)' "$log_dir/$side.log" || true
done
printf '%s host=%s guest=%s logs=%s\n' "$map" "$host_status" "$guest_status" "$log_dir"
if grep -qE '^(SCRIPT ERROR|ERROR:)' "$log_dir/host.log" "$log_dir/guest.log"; then
	exit 1
fi
[ "$host_status" -eq 0 ] && [ "$guest_status" -eq 0 ]
