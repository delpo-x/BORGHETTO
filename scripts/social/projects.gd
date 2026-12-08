extends RefCounted
## Projects (D-127): diary plans that become real events. Pure. A project
## lives in its plan:
##   plan.project = {id, stage: "gather", "set", "today", "done" or "missed",
##   helpers: [ids], asked: {id: day of the last answer}, crowd}

const PATH := "res://data/definitions/social/projects.json"
const STAGES := ["gather", "set", "today", "done", "missed"]

var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	data = v if typeof(v) == TYPE_DICTIONARY and int(v.get("schema_version", -1)) == 1 else {}
	return not data.is_empty()


func text(key: String, more: Dictionary = {}) -> String:
	return str(data["texts"][key]).format(more)


func kind(id: String) -> Dictionary:
	for k: Dictionary in data.get("projects", []):
		if k["id"] == id:
			return k
	return {}


## The project a plan title is about, {} if none.
func from_title(title: String) -> Dictionary:
	var low := title.to_lower()
	for k: Dictionary in data.get("projects", []):
		if (k["words"] as Array).any(func(w: String) -> bool: return (" " + low).contains(" " + w)):
			return k
	return {}


static func start(plan: Dictionary, id: String) -> void:
	plan["project"] = {"id": id, "stage": "gather", "helpers": [], "asked": {}, "crowd": 0}


## The plan being organised, {} if none.
static func current(plans: Array) -> Dictionary:
	for pl: Dictionary in plans:
		if pl.has("project") and pl["project"]["stage"] in ["gather", "set", "today"]:
			return pl
	return {}


## A saved project, {} when it makes no sense.
static func from_saved(v: Variant) -> Dictionary:
	if typeof(v) != TYPE_DICTIONARY or not str(v.get("stage", "")) in STAGES or typeof(v.get("helpers")) != TYPE_ARRAY or typeof(v.get("asked")) != TYPE_DICTIONARY:
		return {}
	var asked := {}
	for id: String in v["asked"]:
		asked[id] = int(v["asked"][id])
	return {"id": str(v.get("id", "")), "stage": str(v["stage"]), "helpers": (v["helpers"] as Array).map(func(i: Variant) -> String: return str(i)),
		"asked": asked, "crowd": int(v.get("crowd", 0))}


func chance(k: Dictionary, p: Dictionary, rel: Dictionary) -> int:
	return clampi(int(data["base"]) + int(rel.get("familiarity", 0)) / 2 + int(rel.get("warmth", 0)) / 2
		+ (int(p.get("traits", {}).get(k["trait"], 50)) - 50) / 2, 5, 95)


## `p` answers the request for help: "kid", "already", "again", "stranger", "yes",
## "no" or "cold". Changes the project. `roll` is seeded, 0..99.
func ask(pr: Dictionary, p: Dictionary, rel: Dictionary, day: int, roll: int) -> String:
	if int(p.get("age", 0)) < 18:
		return "kid"
	if p["id"] in pr["helpers"]:
		return "already"
	if int(pr["asked"].get(p["id"], -1)) == day:
		return "again"
	pr["asked"][p["id"]] = day
	if int(rel.get("familiarity", 0)) < int(kind(pr["id"]).get("familiarity", 0)):
		return "stranger"  # a signature against the mayor is not for strangers (D-147)
	if roll < chance(kind(pr["id"]), p, rel):
		pr["helpers"].append(p["id"])
		return "yes"
	return "cold" if int(rel.get("warmth", 0)) < 0 else "no"
