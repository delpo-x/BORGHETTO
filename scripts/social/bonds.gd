extends RefCounted
## Ideas for the town and pacts of mutual help (D-152). Pure: the world moves
## the money and shows things.
##   state = {idea: id or "", believers: [ids], asked: {id: day}, done: [idea
##   ids], pacts: {id: {used: day the player asked, due: cents, left: wake-ups}}}

const Feelings := preload("res://scripts/social/feelings.gd")
const PATH := "res://data/definitions/social/bonds.json"

var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	data = v if typeof(v) == TYPE_DICTIONARY and int(v.get("schema_version", -1)) == 1 else {}
	return not data.is_empty()


static func empty() -> Dictionary:
	return {"idea": "", "believers": [], "asked": {}, "done": [], "pacts": {}}


func from_saved(v: Variant) -> Dictionary:
	var out := empty()
	if typeof(v) != TYPE_DICTIONARY:
		return out
	out["idea"] = str(v.get("idea", "")) if data["ideas"].has(str(v.get("idea", ""))) else ""
	for k: String in ["believers", "done"]:
		if typeof(v.get(k)) == TYPE_ARRAY:
			out[k] = (v[k] as Array).map(func(i: Variant) -> String: return str(i))
	if typeof(v.get("asked")) == TYPE_DICTIONARY:
		for id: String in v["asked"]:
			out["asked"][id] = int(v["asked"][id])
	if typeof(v.get("pacts")) == TYPE_DICTIONARY:
		for id: String in v["pacts"]:
			var p: Dictionary = v["pacts"][id]
			out["pacts"][id] = {"used": int(p.get("used", -99)), "due": int(p.get("due", 0)), "left": int(p.get("left", 0))}
	return out


func text(key: String, more: Dictionary = {}) -> String:
	return str(data["texts"][key]).format(more)


func idea(id: String) -> Dictionary:
	return data["ideas"].get(id, {})


## The player explains the idea to `p`: "kid", "already", "again", "yes" or
## "no". Changes `state`. Rolls are seeded, 0..99.
func pitch(state: Dictionary, p: Dictionary, rel: Dictionary, day: int, roll: int) -> String:
	if int(p.get("age", 0)) < 18:
		return "kid"
	if p["id"] in state["believers"]:
		return "already"
	if int(state["asked"].get(p["id"], -1)) == day:
		return "again"
	state["asked"][p["id"]] = day
	var t := int(p.get("traits", {}).get(idea(state["idea"])["trait"], 50))
	if roll >= clampi(int(data["base"]) + int(rel.get("warmth", 0)) / 2 + int(rel.get("familiarity", 0)) / 4 + (t - 50) / 2, 3, 95):
		return "no"
	state["believers"].append(p["id"])
	return "yes"


## A wake-up: each believer may convince one friend. friends: {id: [adult ids
## they like]}; roll: Callable(id) -> 0..99.
func spread(state: Dictionary, friends: Dictionary, roll: Callable) -> void:
	for id: String in (state["believers"] as Array).duplicate():
		var open: Array = friends.get(id, []).filter(func(f: String) -> bool: return not f in state["believers"])
		var r: int = roll.call(id)
		if not open.is_empty() and r < int(data["spread_pct"]):
			state["believers"].append(open[r % open.size()])


## Enough believers among `adults` people?
func passes(state: Dictionary, adults: int) -> bool:
	return state["idea"] != "" and adults > 0 and state["believers"].size() * 100 >= adults * int(data["majority_pct"])


func effect(state: Dictionary, key: String) -> float:
	var sum := 0.0
	for id: String in state["done"]:
		sum += float(idea(id).get(key, 0.0))
	return sum


func can_pact(state: Dictionary, p: Dictionary, rel: Dictionary) -> bool:
	return int(p.get("age", 0)) >= 18 and not p.get("tourist", false) and not state["pacts"].has(p["id"]) \
		and int(rel.get("warmth", 0)) >= int(data["pact"]["warmth"]) and int(rel.get("familiarity", 0)) >= int(data["pact"]["familiarity"]) \
		and Feelings.of_player(rel) >= Feelings.PACT


## A wake-up for the pacts. cents: what an ally asks; roll: Callable(id) ->
## 0..99. Returns {asked: [ids], broken: [ids]}; broken pacts are gone.
func pact_week(state: Dictionary, cents: int, roll: Callable) -> Dictionary:
	var out := {"asked": [], "broken": []}
	for id: String in state["pacts"].keys():
		var p: Dictionary = state["pacts"][id]
		if int(p["due"]) > 0:
			p["left"] = int(p["left"]) - 1
			if int(p["left"]) <= 0:
				state["pacts"].erase(id)
				out["broken"].append(id)
		elif int(roll.call(id)) < int(data["pact"]["ask_pct"]):
			p["due"] = cents
			p["left"] = int(data["pact"]["wakes"])
			out["asked"].append(id)
	return out
