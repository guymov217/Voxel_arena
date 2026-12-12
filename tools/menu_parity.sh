#!/bin/sh
# Use this same script and tests/menu_parity.gd in both working trees.
# Start with an imported Godot project, then record and compare the choices.
# sh tools/menu_parity.sh /tmp/before.json
# sh tools/menu_parity.sh /tmp/after.json /tmp/before.json
set -eu
if [ "$#" -lt 1 ] || [ "$#" -gt 2 ]; then
    printf 'Usage: sh tools/menu_parity.sh output.json [reference.json]\n' >&2
    exit 2
fi
project=$(cd "$(dirname "$0")/.." && pwd)
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
export XDG_DATA_HOME="$temp/data" XDG_CACHE_HOME="$temp/cache" XDG_CONFIG_HOME="$temp/config"
export MENU_REPORT="$(realpath -m "$1")" MENU_BASELINE=""
if [ "$#" -eq 2 ]; then
    test -r "$2"
    MENU_BASELINE=$(realpath "$2")
    test "$MENU_REPORT" != "$MENU_BASELINE"
fi
code=0
timeout "${MENU_TIMEOUT:-600s}" "${GODOT:-godot}" --headless --fixed-fps 60 --path "$project" -- --probe menu_parity >"$temp/run.log" 2>&1 || code=$?
cat "$temp/run.log"
if grep -qE '^(SCRIPT ERROR|ERROR:)' "$temp/run.log"; then exit 1; fi
exit "$code"
