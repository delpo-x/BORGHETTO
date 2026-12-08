extends RefCounted
## Projects (D-127): diary plans that become real events. Pure. A project
## lives in its plan:
##   plan.project = {id, stage: "gather", "set", "today", "done" or "missed",
##   helpers: [ids], asked: {id: day of the last answer}, crowd}

const PATH := "res://data/definitions/social/projects.json"
const Purse := preload("res://scripts/economy/purse.gd")
const NOTE := "note"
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


## What a plan is about (D-173): the player's own choice wins over the words
## of the title. plan.choice = NOTE, a project id, or absent.
func kind_of(plan: Dictionary) -> Dictionary:
	var c := str(plan.get("choice", ""))
	if c == NOTE:
		return {}
	return from_title(plan["title"]) if kind(c).is_empty() else kind(c)


## "note": an idea, no cost. "project": recognised, nothing started.
## "organised": helpers asked or money spent. "over": it happened.
func state_of(plan: Dictionary) -> String:
	if plan.has("project"):
		return "over" if plan["project"]["stage"] in ["done", "missed"] else "organised"
	return "note" if kind_of(plan).is_empty() else "project"


## Until the day is fixed, the player can say what they really meant. Title
## and steps stay; helpers found for another event do not.
func can_fix(plan: Dictionary) -> bool:
	return not plan.has("project") or plan["project"]["stage"] == "gather"


func choose(plan: Dictionary, id: String) -> bool:
	if not can_fix(plan) or (id != NOTE and kind(id).is_empty()):
		return false
	if plan.has("project") and plan["project"]["id"] == id:
		return true
	plan.erase("project")
	plan["choice"] = id
	return true


## What deleting the plan, or changing its event, throws away.
func loses(plan: Dictionary) -> String:
	if state_of(plan) != "organised":
		return ""
	var pr: Dictionary = plan["project"]
	var out := PackedStringArray()
	if not pr["helpers"].is_empty():
		out.append(text("lose_helper" if pr["helpers"].size() == 1 else "lose_helpers", {"n": pr["helpers"].size()}))
	var cost := int(kind(pr["id"]).get("cost", 0))
	if pr["stage"] != "gather" and cost > 0:
		out.append(text("lose_money", {"cents": Purse.money(cost)}))
	return " ".join(out)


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
