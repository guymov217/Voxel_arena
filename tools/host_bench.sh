#!/bin/sh
# How many fighters this computer can host smoothly, without graphics or live network peers.
case "${1:-}" in
	-h|--help)
		cat <<'HELP'
Usage: [BENCH_ARENA=colosseum] [BENCH_COLLAPSE=0] sh tools/host_bench.sh
Arena IDs: colosseum, temple, hippodrome, twilight_forest, marsh, ruined_temple,
           lava_cave, frozen_lake, dragon_lair, yard
Run the same arena with BENCH_COLLAPSE=1 to add one controlled fall in ruined_temple
or twilight_forest. The report gives the worst sampled step for the fall run and
still reports the mean for each fighter count. GODOT overrides the executable.
HELP
		exit 0
		;;
	"") ;;
	*) printf 'Unknown option: %s (use --help)\n' "$1" >&2; exit 2 ;;
esac
GODOT=${GODOT:-godot}
cd "$(dirname "$0")/.." || exit 1
BENCH_LOG=$(mktemp) || exit 1
trap 'rm -f "$BENCH_LOG"' 0
if "$GODOT" --headless --fixed-fps 120 --path . -- --probe host_bench >"$BENCH_LOG" 2>&1; then
	if grep -qE 'SCRIPT ERROR|Parse Error' "$BENCH_LOG"; then
		cat "$BENCH_LOG" >&2
		exit 1
	fi
	grep -E 'host check|^SCENARIO|^COLLAPSE|fighters|RESULT|guest' "$BENCH_LOG"
else
	BENCH_STATUS=$?
	cat "$BENCH_LOG" >&2
	exit "$BENCH_STATUS"
fi
