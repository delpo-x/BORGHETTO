extends RefCounted
## Needs of villagers and free-time choices, v1 (D-041, GDD §4, Phase 2).
## Each villager has urges 0..100 (hunger, energy, social, fun, errands):
## 0 satisfied, 100 pressing. They rise with time, faster at work, and
## change at night. Work, school and sleep stay fixed by the routine; in
## free daytime (the routine sends them home) the villager picks every
## quarter hour the activity with the highest utility (a small Utility AI):
## stay home, bar, shopping, shops, a stroll under the arcades. State per
## villager: {hunger, energy, social, fun, errands, doing}; saved with the
## world. Deterministic: the only noise is a jitter fixed per world, villager
## and quarter. Pure.

const PATH := "res://data/definitions/simulation/needs.json"
const NIGHT_START := 22 * 60
const NIGHT_END := 7 * 60

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}
var _acts: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var d: Variant = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or int(d.get("schema_version", -1)) != 1:
		errors.append("bisogni: JSON non valido o schema_version non supportata")
		return false
	for k in ["inertia", "jitter", "needs", "activities"]:
		if not d.has(k):
			errors.append("bisogni: manca '%s'" % k)
	if not errors.is_empty():
		return false
	_acts.clear()
	for a: Dictionary in d["activities"]:
		_acts[a["id"]] = a
	if not _acts.has("home"):
		errors.append("bisogni: manca l'attività 'home'")
		return false
	data = d
	return true


## Starting urges, fixed per world and villager: a calm morning.
func initial(p: Dictionary, world_seed: int) -> Dictionary:
	var st := {"doing": ""}
	for n: Dictionary in data["needs"]:
		st[n["id"]] = float(absi(hash([world_seed, p["id"], n["id"], "start"])) % 30)
	return st


## What the routine says about this moment: night, work (work, school or out
## of town) or free (daytime at home).
static func phase(p: Dictionary, usual: String, minute: int) -> String:
	if minute >= NIGHT_START or minute < NIGHT_END:
		return "night"
	if usual == str(p["home"]):
		return "free"
	return "work"


## One quarter hour for every villager. `usual` maps id -> place from the
## routine. Returns the new state of everyone.
func tick(state: Dictionary, people: Array, usual: Dictionary, minute: int, quarter: int,
		world_seed: int, holiday: bool = false) -> Dictionary:
	var out := {}
	var taken := {}
	# Places fill up (D-129): every quarter the turn starts from someone else.
	for n in people.size():
		var p: Dictionary = people[(n + quarter * 37) % people.size()]
		var old: Dictionary = state.get(p["id"], {})
		var st: Dictionary = (old if not old.is_empty() else initial(p, world_seed)).duplicate()
		var ph := phase(p, str(usual.get(p["id"], "")), minute)
		_rise(st, p, ph)
		st["doing"] = ""
		if ph == "free":
			var act := choose(p, st, minute, hash([world_seed, p["id"], quarter]), str(old.get("doing", "")), holiday, taken)
			taken[act["id"]] = int(taken.get(act["id"], 0)) + 1
			st["doing"] = act["id"]
			for k: String in act["effects"]:
				st[k] = clampf(float(st.get(k, 0.0)) + float(act["effects"][k]), 0.0, 100.0)
		out[p["id"]] = st
	return out


func _rise(st: Dictionary, p: Dictionary, ph: String) -> void:
	var traits: Dictionary = p.get("traits", {})
	for n: Dictionary in data["needs"]:
		if int(p["age"]) < int(n.get("min_age", 0)):
			st[n["id"]] = 0.0
			continue
		var per_hour := float(n["night_per_hour"] if ph == "night" else (n["work_per_hour"] if ph == "work" else n["per_hour"]))
		if n.has("trait") and per_hour > 0.0:
			per_hour *= float(traits.get(n["trait"], 50)) / 50.0
		st[n["id"]] = clampf(float(st.get(n["id"], 0.0)) + per_hour / 4.0, 0.0, 100.0)


## The best free-time activity now.
func choose(p: Dictionary, st: Dictionary, minute: int, h: int, current: String, holiday: bool = false, taken: Dictionary = {}) -> Dictionary:
	var best: Dictionary = _acts["home"]
	var best_u := -INF
	for a: Dictionary in data["activities"]:
		if not available(a, p, minute, holiday) or (a.has("room") and int(taken.get(a["id"], 0)) >= int(a["room"])):
			continue
		var u := utility(a, st)
		if a["id"] == current:
			u += float(data["inertia"])
		u += float(absi(hash([h, a["id"]])) % 1000) / 1000.0 * float(data["jitter"])
		if u > best_u:
			best_u = u
			best = a
	return best


## On a holiday (D-050) `holiday_open` replaces `open` when present.
static func available(a: Dictionary, p: Dictionary, minute: int, holiday: bool = false) -> bool:
	if int(p["age"]) < int(a.get("min_age", 0)):
		return false
	if p.has("mourning_until") and not a.get("in_mourning", false):
		return false  # D-052: close family stays home or goes to church
	var spans: Array = a.get("holiday_open", a["open"]) if holiday else a["open"]
	for span: Array in spans:
		if minute >= int(span[0]) and minute < int(span[1]):
			return true
	return false


## Sum of urge x relief, on the same 0..100 scale as the urges.
static func utility(a: Dictionary, st: Dictionary) -> float:
	var u := 0.0
	for k: String in a["relief"]:
		u += float(st.get(k, 0.0)) * float(a["relief"][k])
	return u


## Where the villager is: the place of the chosen activity, or the routine.
func where(usual: String, st: Dictionary) -> String:
	var doing := str(st.get("doing", ""))
	if doing == "" or doing == "home" or not _acts.has(doing):
		return usual
	return str(_acts[doing]["place"])


func label(doing: String) -> String:
	return str(_acts.get(doing, {}).get("label", ""))


## Debug text: urges and what the villager is doing.
func describe(st: Dictionary) -> String:
	if st.is_empty():
		return "Nessun dato."
	var parts := PackedStringArray()
	for n: Dictionary in data["needs"]:
		parts.append("%s %d" % [n["label"], roundi(float(st.get(n["id"], 0.0)))])
	var doing := str(st.get("doing", ""))
	return ", ".join(parts) + (". Ora " + label(doing) + "." if doing != "" else ".")


## Cleans state read from a save.
func from_saved(d: Variant) -> Dictionary:
	var out := {}
	if typeof(d) != TYPE_DICTIONARY or data.is_empty():
		return out
	for id: String in d:
		var s: Variant = d[id]
		if typeof(s) != TYPE_DICTIONARY:
			continue
		var st := {"doing": str(s.get("doing", ""))}
		if not _acts.has(st["doing"]):
			st["doing"] = ""
		for n: Dictionary in data["needs"]:
			st[n["id"]] = clampf(float(s.get(n["id"], 0.0)), 0.0, 100.0)
		out[id] = st
	return out
