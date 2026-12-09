extends RefCounted
## The capabilities of phase 2 (FASE_2_SERVIZI.md §3): elementary actions a
## service is made of. This file knows actions, materials and tools, never a
## kind of firm or a trade: what a firm does is the list of its steps.
## Hours, materials and tools of a step come from the thing worked on and
## from how good the person is. Pure.

const PATH := "res://data/definitions/enterprise/capabilities.json"

var products: RefCounted = null  # P1: products.gd, only when products are on
var data: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	var v: Variant = JSON.parse_string(text)
	data = v if typeof(v) == TYPE_DICTIONARY and int(v.get("schema_version", -1)) == 1 else {}
	return not data.is_empty()


func has(cap: String) -> bool:
	return data["capabilities"].has(cap)


func spec(cap: String) -> Dictionary:
	return data["capabilities"].get(cap, {})


## Hours of a step on `t` (a thing of wear.json, {} if none) by someone at
## `level` 0..100. Better people are quicker, down to half the time.
func hours(step: Dictionary, t: Dictionary, level: float) -> float:
	var base := float(spec(step["do"]).get("hours", 1.0))
	if step["do"] in ["repair", "restore", "make"] and not t.is_empty():
		base *= float(t["hours"])
	if step.has("skill"):
		base *= 1.5 - clampf(level, 0.0, 100.0) / 100.0
	return snappedf(base, 0.01)


## {material: units} a step uses up.
func materials(step: Dictionary, t: Dictionary) -> Dictionary:
	var m: String = str(spec(step["do"]).get("material", ""))
	if m == "":
		return {}
	if m == "thing":
		return t.get("materials", {}).duplicate()
	return {m: 1}


## The tool a step needs, "" if none.
func tool(step: Dictionary, t: Dictionary) -> String:
	var name: String = str(spec(step["do"]).get("tool", ""))
	if name == "van_if_bulky":
		return "van" if t.get("bulky", false) else ""
	return name


func material_price(m: String, cpi: float) -> int:
	return int(round(float(data["materials"].get(m, 0)) * cpi))


func tool_price(name: String, cpi: float) -> int:
	return int(round(float(data["tools"][name]["price"]) * cpi))
