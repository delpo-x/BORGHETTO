extends RefCounted
## Phone v1 (GDD §18.9, D-073): numbers are knowledge ("phone" fact), a call
## opens the dialogue at a distance, a log keeps who was called and whether
## they answered. Pure: the caller stores what the functions return.

const PATH := "res://data/definitions/social/phone.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var v: Variant = JSON.parse_string(text)
	if typeof(v) != TYPE_DICTIONARY or int(v.get("schema_version", -1)) != 1:
		errors.append("telefono: JSON non valido")
		return false
	for k in ["give", "answer", "log_max", "topic", "texts"]:
		if not v.has(k):
			errors.append("telefono: manca '%s'" % k)
	if errors.is_empty():
		data = v
	return errors.is_empty()


## Does the villager give their number? rel: their relation to the player.
func gives_number(rel: Dictionary) -> bool:
	var g: Dictionary = data["give"]
	return int(rel.get("familiarity", 0)) >= int(g["min_familiarity"]) and int(rel.get("warmth", 0)) >= int(g["min_warmth"])


## Chance 0..95 that `p` answers. where: "work", "cells" or "" (elsewhere).
func answer_chance(rel: Dictionary, minute: int, where: String) -> int:
	var a: Dictionary = data["answer"]
	if where == "cells" or int(rel.get("warmth", 0)) < int(a["hang_up_warmth"]):
		return 0
	var base := int(a["base"])
	if minute >= int(a["night_from"]) or minute < int(a["night_to"]):
		base = int(a["night"])
	elif where == "work":
		base = int(a["at_work"])
	return clampi(base + int(rel.get("familiarity", 0)) / int(a["familiarity_divisor"]), 0, 95)


## Fixed per world, villager, day and hour: calling again at once changes nothing.
static func roll(seed: int, id: String, day: int, minute: int) -> int:
	return absi(hash([seed, id, day, minute / 60, "phone"])) % 100 + 1


## Log with one more call, newest last, at most log_max.
func logged(log: Array, id: String, day: int, minute: int, answered: bool) -> Array:
	var out := log.duplicate(true)
	out.append({"npc": id, "day": day, "minute": minute, "answered": answered})
	while out.size() > int(data["log_max"]):
		out.pop_front()
	return out


func text(key: String, seed: int = 0, id: String = "") -> String:
	var t: Variant = data["texts"][key]
	if typeof(t) == TYPE_ARRAY:
		return str(t[absi(hash([seed, id, key])) % (t as Array).size()])
	return str(t)


static func from_saved(d: Variant) -> Array:
	var out: Array = []
	if typeof(d) != TYPE_ARRAY:
		return out
	for e in d:
		if typeof(e) == TYPE_DICTIONARY and e.has("npc"):
			out.append({"npc": str(e["npc"]), "day": int(e.get("day", 0)), "minute": int(e.get("minute", 0)), "answered": bool(e.get("answered", false))})
	return out
