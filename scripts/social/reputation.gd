extends RefCounted
## Reputation of the player, v1 (D-059). Stories about the player travel
## through gossip (gossip.gd); each villager who learns one changes their
## opinion of the player. Opinions fade slowly. The town's reputation is
## their average. Pure: functions return new states.
##   state = {npc_id: opinion float, -100..100}

const PATH := "res://data/definitions/social/reputation.json"
const PLAYER := "player"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var d: Variant = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or int(d.get("schema_version", -1)) != 1:
		errors.append("reputazione: JSON non valido o schema_version non supportata")
		return false
	for k in ["heard_factor", "fade_per_week", "min_known", "refuse_hire", "praise_rating", "deeds", "labels"]:
		if not d.has(k):
			errors.append("reputazione: manca '%s'" % k)
	if not errors.is_empty():
		return false
	data = d
	return true


func is_deed(kind: String) -> bool:
	return data["deeds"].has(kind)


## A gossip record for a deed of the player.
static func record(kind: String, place: String, day: int, minute: int) -> Dictionary:
	return {"day": day, "minute": minute, "kind": kind, "who": [PLAYER], "place": place, "outcome": ""}


## `id` learned a story of `kind` about the player.
func learned(state: Dictionary, id: String, kind: String, seen: bool) -> Dictionary:
	if not is_deed(kind) or id == PLAYER:
		return state
	var pts := float(data["deeds"][kind]["points"]) * (1.0 if seen else float(data["heard_factor"]))
	var out := state.duplicate()
	out[id] = clampf(float(out.get(id, 0.0)) + pts, -100.0, 100.0)
	return out


## Fading over `weeks` weeks (D-062); opinions close to zero are dropped.
func fade(state: Dictionary, weeks: float = 1.0) -> Dictionary:
	var out := {}
	var keep := pow(1.0 - float(data["fade_per_week"]), weeks)
	for id: String in state:
		var v := float(state[id]) * keep
		if absf(v) >= 1.0:
			out[id] = v
	return out


static func opinion(state: Dictionary, id: String) -> int:
	return int(round(float(state.get(id, 0.0))))


## {known: how many have an opinion, score: their average (0 when too few)}.
func town(state: Dictionary, alive: Dictionary = {}) -> Dictionary:
	var n := 0
	var sum := 0.0
	for id: String in state:
		if alive.is_empty() or alive.has(id):
			n += 1
			sum += float(state[id])
	if n < int(data["min_known"]):
		return {"known": n, "score": 0}
	return {"known": n, "score": int(round(sum / n))}


func label(t: Dictionary) -> String:
	if int(t["known"]) < int(data["min_known"]):
		return "nessuna, quasi nessuno sa chi sei"
	var out := ""
	for l: Dictionary in data["labels"]:
		if int(t["score"]) >= int(l["from"]):
			out = l["label"]
	return out


func refuses_hire(t: Dictionary) -> bool:
	return int(t["known"]) >= int(data["min_known"]) and int(t["score"]) < int(data["refuse_hire"])


## The story told about the player, in Italian. `fem`: the player is a woman.
func story(kind: String, when: String, where: String, fem: bool) -> String:
	var t := str(data["deeds"].get(kind, {}).get("text", ""))
	var o := "a" if fem else "o"
	return t.replace("{when}", when).replace("{of_who}", "della nuova arrivata" if fem else "del nuovo arrivato").replace("{who}", "la nuova arrivata" if fem else "il nuovo arrivato") \
		.replace("{where}", where).replace("{o}", o).strip_edges()


static func from_saved(d: Variant) -> Dictionary:
	var out := {}
	if typeof(d) != TYPE_DICTIONARY:
		return out
	for id: String in d:
		if typeof(d[id]) in [TYPE_FLOAT, TYPE_INT]:
			out[id] = clampf(float(d[id]), -100.0, 100.0)
	return out
