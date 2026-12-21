#!/bin/sh
# Run after Godot has imported the project. Files signal readiness only.
set -eu
cd "$(dirname "$0")/.."
GATE_INFO=$(mktemp -d)
GATE_INFO=$(cd "$GATE_INFO" && pwd)
export GATE_INFO NET_PORT="${NET_PORT:-28726}"
echo "Loopback campaign logs $GATE_INFO"
host_pid=
guest_pid=
cleanup() {
	for pid in $host_pid $guest_pid; do kill "$pid" 2>/dev/null || true; done
	rm -rf "$GATE_INFO/host" "$GATE_INFO/guest"
}
trap cleanup EXIT
trap 'exit 2' INT TERM
peer() {
	export GATE_PEER="$1" XDG_DATA_HOME="$GATE_INFO/$1/data" XDG_CACHE_HOME="$GATE_INFO/$1/cache" XDG_CONFIG_HOME="$GATE_INFO/$1/config"
	mkdir -p "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME"
	ulimit -f 2048
	exec timeout 280s "${GODOT:-godot}" --headless --max-fps 40 --path . -- --probe loopback_campaign
}
: >"$GATE_INFO/host.log"
peer host >"$GATE_INFO/host.log" 2>&1 &
host_pid=$!
until [ -f "$GATE_INFO/listening" ]; do
	if ! kill -0 "$host_pid" 2>/dev/null || grep -qE '^(SCRIPT ERROR|ERROR:)' "$GATE_INFO/host.log"; then
		cat "$GATE_INFO/host.log"; exit 1
	fi
	sleep 1
done
peer guest >"$GATE_INFO/guest.log" 2>&1 &
guest_pid=$!
failed=0
wait "$guest_pid" || { failed=1; touch "$GATE_INFO/abort"; }
guest_pid=
wait "$host_pid" || failed=1
host_pid=
for side in host guest; do
	log="$GATE_INFO/$side.log"
	cat "$log"
	if grep -qE '^(SCRIPT ERROR|ERROR:)' "$log" || ! grep -q ' RECEIPT_RESULT PASS errors=0$' "$log"; then
		failed=1
	fi
done
exit "$failed"
