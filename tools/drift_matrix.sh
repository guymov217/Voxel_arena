#!/bin/sh
# Does a player's man with nobody touching him stay where he is? (the owner's #426 / #429.) Every weapon preset, three off hands, six places for the hands, and four shoves in four directions
# (tests/driftmatrix.gd), on four processes; a line for each man who goes anywhere and a summary. About ten minutes on four cores.
#   GODOT=/path/to/godot sh tools/drift_matrix.sh            the game's own stance (light)
#   GODOT=... STANCE=off sh tools/drift_matrix.sh            neutral, as before
#   GODOT=... SHARDS=2 sh tools/drift_matrix.sh              fewer processes; WHAT=guards (or shoves) for one half; ONLY=ram,warhammer for some weapons
GODOT=${GODOT:-godot}
SHARDS=${SHARDS:-4}
cd "$(dirname "$0")/.."
OUT=${TMPDIR:-/tmp}/drift_matrix.$$
mkdir -p "$OUT"
i=0
while [ "$i" -lt "$SHARDS" ]; do
	SHARDS=$SHARDS SHARD=$i "$GODOT" --headless --fixed-fps 120 --path . -- --probe driftmatrix > "$OUT/$i.txt" 2>&1 &
	i=$((i + 1))
done
wait
cat "$OUT"/*.txt | grep -E "FAIL"
cat "$OUT"/*.txt | grep -E "^DRIFTMATRIX"
RUNS=$(cat "$OUT"/*.txt | grep -cE "^(DRIFT|SHOVE) ")
BAD=$(cat "$OUT"/*.txt | grep -cE "FAIL")
echo "$RUNS men tried, $BAD went anywhere (results in $OUT)"
[ "$BAD" -eq 0 ]
