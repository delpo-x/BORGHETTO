extends RefCounted
## Smuggling of protected animals (D-126). Pure: the world moves money and
## shows things. It starts only when a player proposes it to a villager, in
## so many words and naming the animal.
##   state = {stage: "", "offer" or "hold",
##   animal, mornings: wake-ups with the crate at home, last: town date of
##   the last offer, rescued: animal at the shelter, rescued_for: wake-ups}

const PATH := "res://data/definitions/social/smuggling.json"

var data: Dictionary = {}


func load_default() -> bool:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	data = d if typeof(d) == TYPE_DICTIONARY else {}
	return not data.is_empty()


static func empty() -> Dictionary:
	return {"stage": "", "animal": "", "mornings": 0, "last": -100000, "rescued": "", "rescued_for": 0}


func from_saved(v: Variant) -> Dictionary:
	var out := empty()
	if typeof(v) != TYPE_DICTIONARY:
		return out
	for k in ["mornings", "last", "rescued_for"]:
		out[k] = int(v.get(k, out[k]))
	if str(v.get("stage", "")) in ["offer", "hold"] and data.get("animals", {}).has(v.get("animal", "")):
		out["stage"] = str(v["stage"])
		out["animal"] = str(v["animal"])
	if data.get("animals", {}).has(v.get("rescued", "")):
		out["rescued"] = str(v["rescued"])
	return out


func text(key: String, animal: String = "", more: Dictionary = {}) -> String:
	var a: Dictionary = data["animals"].get(animal, {})
	return str(data["texts"][key]).format({"animal": a.get("label", "")}).format(more)


## A new wake-up. Changes `s`; returns "found" (the neighbours
## heard the animal and called the forest police), "late" (the buyer is
## gone), or "". An offer left unanswered expires. `roll` is seeded, 0..99.
func morning(s: Dictionary, roll: int) -> String:
	if s["rescued"] != "":
		s["rescued_for"] += 1
		if s["rescued_for"] >= int(data["shelter_mornings"]):
			s["rescued"] = ""
	if s["stage"] == "hold":
		s["mornings"] += 1
		if roll < int(data["noise"]):
			return "found"
		return "late" if s["mornings"] == int(data["buyer_mornings"]) else ""
	s["stage"] = ""
	s["animal"] = ""
	return ""


## What the player's words propose: "" = nothing of the kind, "?" = smuggling
## without a known animal, else the animal id.
func proposal(said: String) -> String:
	var low := said.to_lower()
	if not (data["intent"] as Array).any(func(k: String) -> bool: return low.contains(k)):
		return ""
	var words := low.replace("'", " ").replace("’", " ").replace(",", " ").replace(".", " ").replace("?", " ").replace("!", " ").split(" ", false)
	for id: String in data["animals"]:
		if (data["animals"][id]["words"] as Array).any(func(k: String) -> bool: return k in words):
			return id
	return "?" if low.contains("animal") else ""


## How `p` answers a proposal: "kid", "shocked" (tells others), "busy", "no"
## or "yes" (a stranger will write). `familiarity` with the player.
func answer(s: Dictionary, p: Dictionary, familiarity: int, date: int) -> String:
	if int(p.get("age", 0)) < 18:
		return "kid"
	var honesty := int(p.get("traits", {}).get("honesty", 50))
	if p.get("job", "") == "police_officer" or honesty >= int(data["shocked_honesty"]):
		return "shocked"
	if honesty > int(data["contact_honesty"]) or familiarity < int(data["contact_familiarity"]):
		return "no"
	return "busy" if s["stage"] != "" or date - s["last"] < int(data["cooldown"]) else "yes"


static func offer(s: Dictionary, animal: String, date: int) -> void:
	s["stage"] = "offer"
	s["animal"] = animal
	s["last"] = date


static func accept(s: Dictionary) -> void:
	s["stage"] = "hold"
	s["mornings"] = 0


## The deal ends. `to_shelter`: the animal is saved.
static func close(s: Dictionary, to_shelter: bool) -> void:
	if to_shelter:
		s["rescued"] = s["animal"]
		s["rescued_for"] = 0
	s["stage"] = ""
	s["animal"] = ""


func can_deliver(s: Dictionary, minute: int) -> bool:
	return s["stage"] == "hold" and s["mornings"] < int(data["buyer_mornings"]) \
		and (minute >= int(data["deliver_from"]) or minute < int(data["deliver_to"]))


## Who, among the people in sight, reports the delivery: an officer always,
## other adults by honesty, minors never. "" if nobody. `rolls` id -> 0..99.
func reporter(seen_by: Array, rolls: Dictionary) -> String:
	for p: Dictionary in seen_by:
		if int(p.get("age", 0)) < 18:
			continue
		if p.get("job", "") == "police_officer" or int(rolls[p["id"]]) < int(p.get("traits", {}).get("honesty", 50)) / int(data["honesty_divisor"]):
			return p["id"]
	return ""
