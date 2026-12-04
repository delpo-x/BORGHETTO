extends RefCounted
## What each villager remembers of the player, v1 (GDD §8.5). A memory is
## {pinned: [entry], recent: [entry]}; an entry is
## {day, kind, topic, about, weight}. Kinds: met, asked (topic), asked_about
## (about = person id), good_word_ok / good_word_no (about), lie_caught.
## Entries with weight >= pin_weight are pinned: an important fact is never
## dropped because it is old. The others last keep_days and at most
## max_recent (consolidation). Plain dictionaries, saved with the world.
## Only memories of the player for now: no beliefs, no sources, no memories
## of other villagers.

const PATH := "res://data/definitions/dialogue/memory.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	errors.clear()
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(PATH)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		errors.append("ricordi: JSON non valido")
		return false
	data = json.data
	for k in ["pin_weight", "keep_days", "max_recent", "when", "topics", "already_told", "recall", "card"]:
		if not data.has(k):
			errors.append("ricordi: manca '%s'" % k)
	return errors.is_empty()


static func empty() -> Dictionary:
	return {"pinned": [], "recent": []}


## Adds one entry; the same kind, topic and person on the same day is kept once.
func add(mem: Dictionary, day: int, kind: String, weight: int, topic := "", about := "") -> Dictionary:
	var out := {"pinned": (mem.get("pinned", []) as Array).duplicate(true), "recent": (mem.get("recent", []) as Array).duplicate(true)}
	var e := {"day": day, "kind": kind, "topic": topic, "about": about, "weight": weight}
	for list: Array in [out["pinned"], out["recent"]]:
		for old: Dictionary in list:
			if old["day"] == day and old["kind"] == kind and old["topic"] == topic and old["about"] == about:
				return out
	if weight >= int(data["pin_weight"]):
		out["pinned"].append(e)
	else:
		out["recent"].append(e)
	return consolidate(out, day)


## Forgets ordinary memories older than keep_days, and the oldest beyond max_recent.
func consolidate(mem: Dictionary, day: int) -> Dictionary:
	var kept: Array = []
	for e: Dictionary in mem.get("recent", []):
		if day - int(e["day"]) <= int(data["keep_days"]):
			kept.append(e)
	while kept.size() > int(data["max_recent"]):
		kept.pop_front()
	return {"pinned": (mem.get("pinned", []) as Array).duplicate(true), "recent": kept}


static func entries(mem: Dictionary) -> Array:
	var all: Array = (mem.get("pinned", []) as Array) + (mem.get("recent", []) as Array)
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["day"]) < int(b["day"]))
	return all


static func has_met(mem: Dictionary) -> bool:
	for e: Dictionary in mem.get("pinned", []):
		if e["kind"] == "met":
			return true
	return false


static func has(mem: Dictionary, kind: String) -> bool:
	for e: Dictionary in entries(mem):
		if e["kind"] == kind:
			return true
	return false


## Last day the player talked with the villager (any entry), or -1.
static func last_day(mem: Dictionary) -> int:
	var d := -1
	for e: Dictionary in entries(mem):
		d = maxi(d, int(e["day"]))
	return d


static func told_today(mem: Dictionary, topic: String, day: int) -> bool:
	for e: Dictionary in mem.get("recent", []):
		if e["kind"] == "asked" and e["topic"] == topic and int(e["day"]) == day:
			return true
	return false


## A sentence recalling the most telling earlier memory, or "".
## `names` maps person ids to names.
func recall_line(mem: Dictionary, day: int, names: Dictionary) -> String:
	var earlier: Array = entries(mem).filter(func(e: Dictionary) -> bool: return int(e["day"]) < day)
	if earlier.is_empty():
		return ""
	var pick: Dictionary = {}
	for e: Dictionary in earlier:
		if e["kind"] == "lie_caught":
			pick = e
	if pick.is_empty():
		for e: Dictionary in earlier:
			if e["kind"] != "met":
				pick = e  # entries are sorted by day: the last is the latest
	if pick.is_empty():
		pick = earlier[-1]
	return _fill(str(data["recall"][pick["kind"]]), pick, day, names)


## The card's lines, newest first, at most `limit`.
func describe(mem: Dictionary, names: Dictionary, limit := 4) -> PackedStringArray:
	var out := PackedStringArray()
	var all := entries(mem)
	all.reverse()
	for e: Dictionary in all:
		if out.size() >= limit:
			break
		out.append(_fill(str(data["card"][e["kind"]]), e, int(e["day"]), names))
	if out.is_empty():
		out.append(str(data["card"]["none"]))
	return out


func already_told() -> String:
	return str(data["already_told"])


func _fill(text: String, e: Dictionary, day: int, names: Dictionary) -> String:
	var gap := day - int(e["day"])
	var when: String = data["when"]["today"] if gap <= 0 else (data["when"]["yesterday"] if gap == 1 else data["when"]["older"])
	return text.format({"when": when, "other": str(names.get(e["about"], "qualcuno")),
		"topic": str(data["topics"].get(e["topic"], e["topic"])), "day": int(e["day"])})


## Rebuilds the memories from a save: integers back from JSON floats,
## malformed entries dropped.
static func from_saved(d: Variant) -> Dictionary:
	var out := {}
	if typeof(d) != TYPE_DICTIONARY:
		return out
	for id: String in d:
		var m: Variant = d[id]
		if typeof(m) != TYPE_DICTIONARY:
			continue
		var clean := empty()
		for part in ["pinned", "recent"]:
			var list: Variant = m.get(part, [])
			if typeof(list) != TYPE_ARRAY:
				continue
			for e: Variant in list:
				if typeof(e) == TYPE_DICTIONARY and e.has("day") and e.has("kind"):
					clean[part].append({"day": int(e["day"]), "kind": str(e["kind"]), "topic": str(e.get("topic", "")),
						"about": str(e.get("about", "")), "weight": int(e.get("weight", 1))})
		out[id] = clean
	return out
