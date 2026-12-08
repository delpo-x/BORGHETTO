#!/bin/bash
# run.sh <project folder> <output folder> <weeks> <seed>... : one town per seed, in parallel.
# SAVE=<file> starts from a copy of that save instead of a new town.
G="${GODOT:-/c/Users/jdelp/Documents/Godot/Godot_v4.7-stable_win64_console.exe}"
HERE="$(cd "$(dirname "$0")" && pwd)"; P="$1"; O="$2"; W="$3"; shift 3; mkdir -p "$O"
for s in "$@"; do
 A="$O/fakeapp$s"; mkdir -p "$A/Borghetto/saves"
 [ -n "$SAVE" ] && cp "$SAVE" "$A/Borghetto/saves/world.json"
 ( cd "$P" && APPDATA="$(cygpath -w "$A")" WEEKS=$W timeout 7000 "$G" --headless --path . -s "$(cygpath -m "$HERE")/soak.gd" -- $([ -z "$SAVE" ] && echo --set=simulation.rng_seed=$s) > "$O/$s.log" 2>&1 ) &
done; wait
for s in "$@"; do echo "== $s errori di script: $(grep -c 'SCRIPT ERROR' "$O/$s.log")"; grep -E "^R " "$O/$s.log" | cut -c1-420; grep -A1 "SCRIPT ERROR" "$O/$s.log" | sort | uniq -c | sort -rn | head -4; done
