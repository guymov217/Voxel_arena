#!/bin/sh
# Compare poses, HP, hit counts and occupied cells under identical conditions.
# sh tools/replay_check.sh > before.txt   ...   sh tools/replay_check.sh | diff before.txt -
# If the same build diverges across runs, repeat both with REPLAY_ORDERED=1
# to isolate contact ordering, as in the campaign and giant agents.
set -eu
GODOT=${GODOT:-godot}
cd "$(dirname "$0")/.."
log=$(mktemp)
created=0
cleanup() {
	rm -f "$log"
	if [ "$created" = 1 ]; then rm -f override.cfg; fi
}
trap cleanup EXIT
trap 'exit 130' INT TERM
if [ -e override.cfg ]; then
	echo "Using existing override.cfg. Check worker_pool/max_threads=1 on both builds." >&2
else
	(set -C; printf '[threading]\nworker_pool/max_threads=1\n' > override.cfg)
	created=1
fi
replay() {
	if ! "$GODOT" --headless --fixed-fps 120 --path . -- --probe replay_dump >"$log" 2>&1 ||
		grep -Eq '^(SCRIPT ERROR|SHADER ERROR|ERROR):' "$log" ||
		[ "$(grep -c '^REPLAY ' "$log")" -ne "${REPLAY_SECS:-10}" ]; then
		cat "$log" >&2
		exit 1
	fi
	sed -n "s/^REPLAY /$1 REPLAY /p" "$log"
}
for n in 16 6; do
	REPLAY_N=$n replay "n=$n"
done
for o in 0 6; do
	REPLAY_MIX=1 REPLAY_N=24 REPLAY_OFF=$o replay "mix$o"
done
