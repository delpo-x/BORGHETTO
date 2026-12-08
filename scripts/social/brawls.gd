extends RefCounted
## When a clash between two adults turns into a brawl (D-177). Nobody fights
## without a reason that can be told: a betrayal, a wrong, provocations, an
## old score. Then relation and character, then the place and who is there;
## the other one can still walk away. Never automatic. Pure: works on the link
## of the pair (npc_interactions.gd):
##   why: {id: {kind, date}}      the worst wrong `id` holds against the other
##   clash: [[date, by, kind]]    their last clashes
##   brawl: date of the last one, until they make peace

const Feelings := preload("res://scripts/social/feelings.gd")
const PATH := "res://data/definitions/social/brawls.json"
const KEEP := 6

var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	data = v if typeof(v) == TYPE_DICTIONARY and int(v.get("schema_version", -1)) == 1 else {}
	return not data.is_empty()


static func wrong(l: Dictionary, id: String, kind: String, date: int) -> void:
	l.get_or_add("why", {})[id] = {"kind": kind, "date": date}


static func clashed(l: Dictionary, by: String, kind: String, date: int) -> void:
	var c: Array = l.get_or_add("clash", [])
	c.append([date, by, kind])
	while c.size() > KEEP:
		c.pop_front()


## Percent a quarter hour in the same place that `p` faces who wronged them:
## once per wrong, while it is fresh, by character.
func confront_pct(l: Dictionary, p: Dictionary, date: int) -> float:
	var y: Dictionary = (l.get("why", {}) as Dictionary).get(p["id"], {})
	if y.is_empty() or y.get("told", false) or date <= int(y["date"]) or date - int(y["date"]) > int(data["confront_days"]) or date < int(l.get("cool", -1)) or int(p.get("age", 0)) < int(data["min_age"]):
		return 0.0
	return float(data["confront"][Feelings.style(p)])


## What `id` has against the other: {kind, weight}, weight 0 if nothing.
## Only what happened before today counts.
func cause(l: Dictionary, id: String, date: int) -> Dictionary:
	var best := {"kind": "", "weight": 0.0}
	var offer := func(kind: String, weight: float) -> void:
		if weight > best["weight"]:
			best["kind"] = kind
			best["weight"] = weight
	var w: Dictionary = data["causes"]
	var fade := func(since: int, days: float) -> float: return clampf(1.0 - (date - since) / days, 0.0, 1.0)
	if (l.get("why", {}) as Dictionary).has(id):
		var y: Dictionary = l["why"][id]
		offer.call(y["kind"], float(w.get(y["kind"], {}).get("weight", 0)) * fade.call(int(y["date"]), float(data["wrong_days"])))
	if l.has("brawl") and int(l["brawl"]) < date:
		offer.call("conto", float(w["conto"]["weight"]) * fade.call(int(l["brawl"]), float(data["wrong_days"])))
	var provoked := 0.0
	for c: Array in l.get("clash", []):
		if int(c[0]) >= date:
			continue
		if c[2] == "feud":
			offer.call("lite", float(w["lite"]["weight"]) * fade.call(int(c[0]), float(data["clash_days"])))
		if c[1] != id:
			provoked += fade.call(int(c[0]), float(data["clash_days"]))
	if provoked >= 1.5:
		offer.call("provocazioni", float(w["provocazioni"]["weight"]) * minf(provoked, 4.0))
	return best


## How close `p` is to hitting the other, 0 or less = not at all. `scene`:
## {event, drunk, family, witnesses, police, kids, quiet, boss}.
func heat(l: Dictionary, p: Dictionary, why: Dictionary, scene: Dictionary) -> float:
	if float(why["weight"]) < float(data["least_cause"]):
		return 0.0
	var h := float(why["weight"]) - float(data["cold"])
	h -= float(data["dislike"]) * int(l["warmth"].get(p["id"], 0))
	h += float(data["distrust"]) * (40 - Feelings.of_link(l, p["id"]))
	h += float(data["style"][Feelings.style(p)])
	h += float(data["impulse"]) * (int(p.get("traits", {}).get("impulsiveness", 50)) - 50)
	h += float(data["event"].get(scene.get("event", ""), 0))
	h -= minf(float(data["scene"]["witness_max"]), float(data["scene"]["witness"]) * int(scene.get("witnesses", 0)))
	for k: String in ["drunk", "family", "police", "kids", "quiet", "boss"]:
		if scene.get(k, false):
			h += float(data["scene"][k])
	return h


## Percent that `p`, faced with it, lets it go and leaves.
func walk_away(p: Dictionary, scene: Dictionary) -> int:
	var t: Dictionary = p.get("traits", {})
	var w: Dictionary = data["walk"]
	var x := float(w["base"]) + float(w["prudence"]) * (int(t.get("prudence", 50)) - 50) + float(w["empathy"]) * (int(t.get("empathy", 50)) - 50) - float(w["impulse"]) * (int(t.get("impulsiveness", 50)) - 50)
	return clampi(roundi(x + (float(w["drunk"]) if scene.get("drunk", false) else 0.0)), 5, 95)


## A clash between `a` and `b`: {} if it stays one, or {by, to, kind, out}:
## who loses their temper, over what, and whether it ends in a "brawl" or the
## other "leaves". `r` and `r2` 0..99.99.
func decide(l: Dictionary, a: Dictionary, b: Dictionary, date: int, scene: Dictionary, r: float, r2: float) -> Dictionary:
	if int(a.get("age", 0)) < int(data["min_age"]) or int(b.get("age", 0)) < int(data["min_age"]) or date < int(l.get("cool", -1)):
		return {}
	var best := {}
	var top := 0.0
	for pair: Array in [[a, b], [b, a]]:
		var why := cause(l, pair[0]["id"], date)
		if scene.get("drunk", false) and scene.get("event", "") == "feud" and float(data["causes"]["bicchieri"]["weight"]) > float(why["weight"]):
			why = {"kind": "bicchieri", "weight": float(data["causes"]["bicchieri"]["weight"])}
		var h := heat(l, pair[0], why, scene)
		if h > top:
			top = h
			best = {"by": pair[0]["id"], "to": pair[1]["id"], "kind": why["kind"], "heat": h}
	if best.is_empty() or r >= minf(float(data["pct_max"]), top * float(data["pct"])):
		return {}
	best["out"] = "leaves" if r2 < walk_away(b if best["by"] == a["id"] else a, scene) else "brawl"
	return best


func text(kind: String) -> String:
	return str(data["causes"].get(kind, {}).get("label", ""))


## After it: both like and trust each other less, then weeks apart.
func aftermath(l: Dictionary, d: Dictionary, date: int) -> void:
	var c: Dictionary = data["after"]
	var fought: bool = d["out"] == "brawl"
	for id: String in [d["by"], d["to"]]:
		l["warmth"][id] = clampi(int(l["warmth"].get(id, 0)) - int(c["by" if id == d["by"] else "to"]) / (1 if fought else 3), -100, 100)
		Feelings.hit_link(l, id, -int(c["trust"]) / (1 if fought else 3))
	l["cool"] = date + int(c["apart"])
	if fought:
		l["brawl"] = date
		wrong(l, d["to"], "conto", date)  # who was hit has a reason now


## Percent a week that two who fought make peace: good hearts, and a friend of
## both who puts in a word.
func peace_pct(a: Dictionary, b: Dictionary, friend: bool) -> float:
	var c: Dictionary = data["peace"]
	var s := 0.0
	for p: Dictionary in [a, b]:
		for t: String in ["empathy", "honesty"]:
			s += (int(p.get("traits", {}).get(t, 50)) - 50) / 100.0
	return maxf(0.2, float(c["base"]) + float(c["heart"]) * s + (float(c["friend"]) if friend else 0.0))


func make_peace(l: Dictionary) -> void:
	for k: String in ["brawl", "why", "clash", "cool"]:
		l.erase(k)
	for id: String in l["warmth"]:
		l["warmth"][id] = maxi(int(l["warmth"][id]) + int(data["peace"]["warmth"]), int(data["peace"]["floor"]))


## The fields above, read from a save into `out`.
static func from_saved(l: Dictionary, out: Dictionary) -> void:
	if l.has("brawl"):
		out["brawl"] = int(l["brawl"])
	if typeof(l.get("why")) == TYPE_DICTIONARY:
		for id: String in l["why"]:
			if typeof(l["why"][id]) == TYPE_DICTIONARY:
				wrong(out, id, str(l["why"][id].get("kind", "")), int(l["why"][id].get("date", 0)))
				if l["why"][id].get("told", false):
					out["why"][id]["told"] = true
	if typeof(l.get("clash")) == TYPE_ARRAY:
		for c: Variant in l["clash"]:
			if typeof(c) == TYPE_ARRAY and c.size() == 3:
				clashed(out, str(c[1]), str(c[2]), int(c[0]))
