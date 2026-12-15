extends RefCounted
## The player's dream (D-119). Pure: progress is read from a dictionary of
## facts. State: {id: current dream or "", done: ids that came true}.

const PATH := "res://data/definitions/social/dreams.json"
const FACTS := ["home_down", "income", "homes", "romance", "biz_money", "biz", "biz_weeks", "known", "fame"]
const ROMANCE := {"dating": 1, "couple": 2, "living": 3, "married": 4}

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	errors.clear()
	if typeof(v) != TYPE_DICTIONARY or int(v.get("schema_version", -1)) != 1:
		errors.append("sogni: JSON non valido")
		return false
	for d: Dictionary in v["dreams"]:
		if (d["steps"] as Array).is_empty():
			errors.append("sogni: '%s' non ha passi" % d["id"])
		for s: Dictionary in d["steps"]:
			if not s["fact"] in FACTS:
				errors.append("sogni: dato sconosciuto '%s'" % s["fact"])
	if not errors.is_empty():
		return false
	data = v
	return true


func text(id: String) -> String:
	return str(data["texts"][id])


func dream(id: String) -> Dictionary:
	for d: Dictionary in data.get("dreams", []):
		if d["id"] == id:
			return d
	return {}


## A saved state, without dreams that no longer exist.
func from_saved(v: Variant) -> Dictionary:
	var out := {"id": "", "done": []}
	if typeof(v) != TYPE_DICTIONARY:
		return out
	if typeof(v.get("done")) == TYPE_ARRAY:
		for id: Variant in v["done"]:
			if not dream(str(id)).is_empty() and not str(id) in out["done"]:
				out["done"].append(str(id))
	var now := str(v.get("id", ""))
	if not dream(now).is_empty() and not now in out["done"]:
		out["id"] = now
	return out


## Dreams that can be chosen: not the current one, not those come true.
func options(state: Dictionary) -> Array:
	var out: Array = []
	for d: Dictionary in data.get("dreams", []):
		if d["id"] != state["id"] and not d["id"] in state["done"]:
			out.append({"id": d["id"], "label": d["label"]})
	return out


## {met, of, true, next: first step still open or {}, steps: [bool]}.
func progress(id: String, facts: Dictionary) -> Dictionary:
	var steps: Array = dream(id).get("steps", [])
	var ok: Array = []
	for s: Dictionary in steps:
		ok.append(int(facts.get(s["fact"], 0)) >= int(s["at"]))
	var come_true: bool = not ok.is_empty() and ok[-1]
	var next := {}
	for i in ok.size():
		ok[i] = ok[i] or come_true
		if not ok[i] and next.is_empty():
			next = steps[i]
	return {"met": ok.count(true), "of": ok.size(), "true": come_true, "next": next, "steps": ok}


## The steps in words, one per line, and what helps now.
func describe(id: String, facts: Dictionary) -> String:
	var p := progress(id, facts)
	var lines := PackedStringArray()
	var steps: Array = dream(id)["steps"]
	for i in steps.size():
		var s: Dictionary = steps[i]
		var line := "%s: %s" % [s["label"], "fatto" if p["steps"][i] else "da fare"]
		if not p["steps"][i] and s.has("unit"):
			line = "%s: %d su %d%s" % [s["label"], clampi(int(facts.get(s["fact"], 0)), 0, int(s["at"])), int(s["at"]), s["unit"]]
		lines.append(line)
	if not (p["next"] as Dictionary).is_empty():
		lines.append("\n" + str(p["next"]["help"]))
	return "\n".join(lines)


## The line for the morning message, "" without a dream.
func morning(id: String, facts: Dictionary) -> String:
	var p := progress(id, facts)
	if (p["next"] as Dictionary).is_empty():
		return ""
	return text("morning").format({"dream": str(dream(id)["label"]).to_lower(), "met": p["met"], "of": p["of"], "step": str(p["next"]["label"]).to_lower()})


## Full town weeks of the oldest of `firms` without unpaid weeks. A firm counts
## its days of the town, so the length of a played day does not matter.
static func firm_weeks(firms: Array) -> int:
	var days := 0
	for f: Dictionary in firms:
		if int(f["missed"]) == 0:
			days = maxi(days, int(f["days"]))
	return days / 7
