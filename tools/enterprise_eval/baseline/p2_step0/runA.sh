# runA.sh <out> <weeks> <extra-set> <seeds...>; fake APPDATA under <out>, never the real saves
G="E:/ClaudeApps/godot/Godot_v4.7-stable_win64_console.exe"; O="$1"; W="$2"; X="$3"; shift 3; mkdir -p "$O"
for s in "$@"; do
 A="$O/fakeapp$s"; mkdir -p "$A/Borghetto/saves"
 ( APPDATA="$(cygpath -w "$A")" WEEKS=$W LAB=$LAB KEEP=$KEEP NOCRAFT=$NOCRAFT WAKELOG=$WAKELOG timeout 9000 "$G" --headless --path . -s res://tools/enterprise_eval/soak.gd -- --set=simulation.rng_seed=$s --set=log.file_enabled=false --set=ai.dialogue_voice=none $X > "$O/$s.log" 2>&1 ) &
done; wait
for s in "$@"; do echo "== $s errori: $(grep -c 'SCRIPT ERROR' "$O/$s.log")"; grep -E "^R " "$O/$s.log" | cut -c1-400; grep -A1 "SCRIPT ERROR" "$O/$s.log" | sort | uniq -c | sort -rn | head -4; done
