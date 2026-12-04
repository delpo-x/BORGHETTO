extends RefCounted
## Alcohol, tobacco and drugs, v1 (D-054). Adults only, available but never
## rewarded: each use has its normal effects and, where Italian law says so,
## consequences when an officer sees it. Pure: functions return new states.
##
## Use state of a person (the player's is saved):
##   {bac: g/L, high: 0..100, habit: {item: 0..100}, last: {item: total minute},
##    peak: g/L since waking, stash: {item: count}, hangover_until: total minute}

const PATH := "res://data/definitions/social/substances.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}
var items: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var d: Variant = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or int(d.get("schema_version", -1)) != 1:
		errors.append("sostanze: JSON non valido o schema_version non supportata")
		return false
	for k in ["min_age", "items", "widmark_r", "elimination_per_hour", "levels", "pass_out", "hangover_from",
			"high_per_hour", "craving_from", "craving_hours", "public_drunk", "habits", "offer_warmth", "texts"]:
		if not d.has(k):
			errors.append("sostanze: manca '%s'" % k)
	if not errors.is_empty():
		return false
	data = d
	items.clear()
	for it: Dictionary in d["items"]:
		items[it["id"]] = it
	return true


static func empty() -> Dictionary:
	return {"bac": 0.0, "high": 0.0, "habit": {}, "last": {}, "peak": 0.0, "stash": {}, "hangover_until": 0.0}


func allowed(p: Dictionary) -> bool:
	return int(p.get("age", 0)) >= int(data["min_age"])


## What the bar sells: alcohol by the glass, tobacco by the pack.
func menu(place: String) -> Array:
	var out: Array = []
	for it: Dictionary in data["items"]:
		if (it["sold_at"] as Array).has(place):
			out.append({"id": it["id"], "label": str(it.get("pack_label", it["label"]))})
	return out


## Blood alcohol after `grams` for a body of `kg` and `gender` (Widmark).
func bac_after(bac: float, grams: float, kg: float, gender: String) -> float:
	var r := float(data["widmark_r"].get(gender, data["widmark_r"]["M"]))
	return bac + grams / (maxf(kg, 30.0) * r)


## Uses one `item` at total minute `now`. Returns {state, passed_out}.
func use(state: Dictionary, item: String, now: float, kg: float, gender: String) -> Dictionary:
	var s := state.duplicate(true)
	var it: Dictionary = items.get(item, {})
	if it.is_empty():
		return {"state": s, "passed_out": false}
	match str(it["kind"]):
		"alcohol":
			s["bac"] = snappedf(bac_after(float(s["bac"]), float(it["grams"]), kg, gender), 0.01)
			s["peak"] = maxf(float(s["peak"]), float(s["bac"]))
		"tobacco", "drug":
			s["high"] = minf(100.0, float(s["high"]) + float(it.get("high", 0)))
	var h: Dictionary = s["habit"]
	h[item] = mini(100, int(h.get(item, 0)) + int(it.get("habit", 0)))
	(s["last"] as Dictionary)[item] = now
	return {"state": s, "passed_out": float(s["bac"]) >= float(data["pass_out"])}


## Time passes: `hours` of game time.
func wear_off(state: Dictionary, hours: float) -> Dictionary:
	var s := state.duplicate(true)
	s["bac"] = snappedf(maxf(0.0, float(s["bac"]) - float(data["elimination_per_hour"]) * hours), 0.01)
	s["high"] = maxf(0.0, float(s["high"]) - float(data["high_per_hour"]) * hours)
	return s


## Words for how drunk someone is, "" when sober.
func level(bac: float) -> String:
	var out := ""
	for l: Array in data["levels"]:
		if bac >= float(l[0]):
			out = str(l[1])
	return out


## 0..1: how much the walk sways and slows.
func sway(state: Dictionary) -> float:
	return clampf((float(state["bac"]) - 0.5) / 2.0, 0.0, 1.0) + clampf(float(state["high"]) / 200.0, 0.0, 0.3)


## Tobacco item the smoker is craving now, "" when none.
func craving(state: Dictionary, now: float) -> String:
	for item: String in state["habit"]:
		var it: Dictionary = items.get(item, {})
		if it.get("kind", "") != "tobacco" or int(state["habit"][item]) < int(data["craving_from"]):
			continue
		if now - float(state["last"].get(item, 0.0)) >= float(data["craving_hours"]) * 60.0:
			return item
	return ""


## Morning after (D-050 wake-up): hangover if the night peak was high;
## habits fade a little for each week without use. Blood is clean again.
func morning(state: Dictionary, now: float) -> Dictionary:
	var s := state.duplicate(true)
	var hung := float(s["peak"]) >= float(data["hangover_from"])
	if hung:
		s["hangover_until"] = now + 120.0
	for item: String in s["habit"]:
		if now - float(s["last"].get(item, 0.0)) > 24.0 * 60.0:
			s["habit"][item] = maxi(0, int(s["habit"][item]) - int(data.get("habit_per_day_off", 1)))
	s["bac"] = 0.0
	s["high"] = 0.0
	s["peak"] = 0.0
	return {"state": s, "hangover": hung}


## Puts a bought pack in the pocket.
func buy(state: Dictionary, item: String) -> Dictionary:
	var s := state.duplicate(true)
	var it: Dictionary = items.get(item, {})
	(s["stash"] as Dictionary)[item] = int(s["stash"].get(item, 0)) + int(it.get("pack", 1))
	return s


func take_from_stash(state: Dictionary, item: String) -> Dictionary:
	var s := state.duplicate(true)
	var n := int(s["stash"].get(item, 0)) - 1
	if n <= 0:
		(s["stash"] as Dictionary).erase(item)
	else:
		s["stash"][item] = n
	return s


func pocket(state: Dictionary) -> Array:
	var out: Array = []
	var ids: Array = (state["stash"] as Dictionary).keys()
	ids.sort()
	for id: String in ids:
		out.append({"id": id, "label": "%s (%d)" % [items[id]["label"], int(state["stash"][id])]})
	return out


## Fixed habits of a villager, from the world seed and their traits:
## {tobacco: item or "", drinker: bool, drug: item or ""}. Adults only.
func habits_of(p: Dictionary, world_seed: int) -> Dictionary:
	var out := {"tobacco": "", "drinker": false, "drug": ""}
	if not allowed(p) or p.get("deceased", false):
		return out
	var t: Dictionary = p.get("traits", {})
	var risk := (float(t.get("impulsiveness", 50)) + 100.0 - float(t.get("prudence", 50))) / 100.0
	var hb: Dictionary = data["habits"]
	var roll := func(what: String) -> float: return float(absi(hash([world_seed, "habit", what, p["id"]])) % 10000) / 10000.0
	if roll.call("tobacco") < float(hb["smoker_share"]) * risk:
		var r: float = roll.call("which")
		out["tobacco"] = "cigarette" if r < 0.85 or int(p["age"]) < 40 else ("cigar" if r < 0.93 else "pipe")
	out["drinker"] = roll.call("drink") < float(hb["heavy_drinker_share"]) * risk
	if int(p["age"]) < 60 and roll.call("drug") < float(hb["drug_share"]) * risk:
		var d: Array = hb["drugs"]
		out["drug"] = d[int(roll.call("drugkind") * d.size()) % d.size()]
	return out


## Grams of alcohol a villager has had by `minute` of a day at the bar:
## heavy drinkers about a glass an hour after 18, others one at most.
func villager_bac(p: Dictionary, habits: Dictionary, minute: int, at_bar: bool, kg: float) -> float:
	if not at_bar or not allowed(p):
		return 0.0
	var glasses := 1.0
	if habits["drinker"] and minute >= 18 * 60:
		glasses = 1.0 + float(minute - 18 * 60) / 60.0
	return snappedf(maxf(0.0, bac_after(0.0, glasses * 12.0, kg, str(p.get("gender", "M"))) - 0.15), 0.01)


## Who can pass drugs to the player: an adult user who likes them enough.
## Returns "yes", "no" or "police".
func offer(p: Dictionary, habits: Dictionary, warmth: int) -> String:
	if p.get("job", "") == "police_officer":
		return "police"
	if habits["drug"] != "" and warmth >= int(data["offer_warmth"]):
		return "yes"
	return "no"


static func from_saved(d: Variant) -> Dictionary:
	var s := empty()
	if typeof(d) != TYPE_DICTIONARY:
		return s
	s["bac"] = clampf(float(d.get("bac", 0.0)), 0.0, 6.0)
	s["high"] = clampf(float(d.get("high", 0.0)), 0.0, 100.0)
	s["peak"] = clampf(float(d.get("peak", 0.0)), 0.0, 6.0)
	s["hangover_until"] = float(d.get("hangover_until", 0.0))
	for k in ["habit", "last", "stash"]:
		if typeof(d.get(k)) == TYPE_DICTIONARY:
			for id: String in d[k]:
				s[k][id] = int(d[k][id]) if k != "last" else float(d[k][id])
	return s
