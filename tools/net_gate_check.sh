#!/bin/sh
# sh tools/net_gate_check.sh  (Linux, after importing the project in Godot)
# GODOT selects the engine, NET_PORT the loopback UDP port. Each run gets
# two new saves. Keep just the two logs and comparable snapshots for review.
set -eu
cd "$(dirname "$0")/.."
GATE_INFO=$(mktemp -d)
GATE_INFO=$(cd "$GATE_INFO" && pwd)
export GATE_INFO NET_PORT="${NET_PORT:-28547}"
printf 'Campaign gate logs: %s\n' "$GATE_INFO"
host_pid=
guest_pid=
cleanup() {
	for pid in $host_pid $guest_pid; do
		kill "$pid" 2>/dev/null || true
	done
	rm -rf "$GATE_INFO/host" "$GATE_INFO/guest"
	rm -f "$GATE_INFO/listening" "$GATE_INFO/joined" "$GATE_INFO/observed" "$GATE_INFO/guest-done" "$GATE_INFO/abort"
}
trap cleanup EXIT
trap 'exit 2' INT TERM
run_peer() {
	export GATE_PEER="$1" XDG_DATA_HOME="$GATE_INFO/$1/data" XDG_CACHE_HOME="$GATE_INFO/$1/cache" XDG_CONFIG_HOME="$GATE_INFO/$1/config"
	mkdir -p "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME"
	exec timeout 390s "${GODOT:-godot}" --headless --max-fps 40 --path . -- --probe net_gate
}
: >"$GATE_INFO/host.log"
run_peer host >"$GATE_INFO/host.log" 2>&1 &
host_pid=$!
until [ -f "$GATE_INFO/listening" ]; do
	if [ -f "$GATE_INFO/abort" ] || ! kill -0 "$host_pid" 2>/dev/null || grep -qE '^(SCRIPT ERROR|ERROR:)' "$GATE_INFO/host.log"; then
		cat "$GATE_INFO/host.log"
		exit 1
	fi
	sleep 1
done
run_peer guest >"$GATE_INFO/guest.log" 2>&1 &
guest_pid=$!
failed=0
wait "$guest_pid" || { failed=1; touch "$GATE_INFO/abort"; }
guest_pid=
wait "$host_pid" || failed=1
host_pid=
for side in host guest; do
	log="$GATE_INFO/$side.log"
	cat "$log"
	tag=$(printf '%s' "$side" | tr '[:lower:]' '[:upper:]')
	if grep -qE '^(SCRIPT ERROR|ERROR:)' "$log" || ! grep -qx "$tag GATE_RESULT PASS errors=0" "$log"; then
		failed=1
	fi
	# Only the roles differ. Include every opponent, wave, caption and arena.
	sed -n -e "s/^$tag CARDS /CARDS /p" -e "s/^$tag FIGHT role=$side /FIGHT /p" "$log" >"$GATE_INFO/$side.txt"
	grep -q '^CARDS .' "$GATE_INFO/$side.txt" && grep -q '^FIGHT .' "$GATE_INFO/$side.txt" || failed=1
done
diff -u "$GATE_INFO/host.txt" "$GATE_INFO/guest.txt"
[ "$failed" -eq 0 ] || exit 1
echo "PASS: both peers saw the same offers and entered the selected co-op fight."
