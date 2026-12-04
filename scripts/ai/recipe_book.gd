extends RefCounted
## Recipes (GDD §8.7): validated plans turned into reusable templates. Every
## entity id becomes a typed slot ($e1, $e2...), every free text a text slot
## ($t1...). A weaker local model then only has to pick a recipe and fill the
## slots, which is far easier than writing a plan.

const WorldSnapshot := preload("res://scripts/ai/world_snapshot.gd")

const SCHEMA_VERSION := 1
const MAX_EXAMPLES := 5

var recipes: Array = []


## Builds a recipe from a validated plan of kind "plan". Returns {} when the
## plan cannot become a recipe (refusals, questions, no operations).
static func from_plan(plan: Dictionary, intent_text: String, world: WorldSnapshot) -> Dictionary:
	var ops: Array = plan.get("operations", [])
	if ops.is_empty():
		return {}
	var template: Dictionary = plan.duplicate(true)
	var slots: Array = []
	var by_id := {}
	var counters := {"e": 0, "t": 0}
	var slot_for_id := func(id: String) -> String:
		if id.is_empty() or not world.has(id):
			return id
		if not by_id.has(id):
			counters["e"] += 1
			var name := "e%d" % counters["e"]
			by_id[id] = name
			slots.append({"name": name, "kind": world.kind_of(id), "example": id})
		return "$" + by_id[id]
	var slot_for_text := func(text: String) -> String:
		if text.strip_edges().is_empty():
			return text
		counters["t"] += 1
		var name := "t%d" % counters["t"]
		slots.append({"name": name, "kind": "text", "example": text})
		return "$" + name
	var op_names := PackedStringArray()
	for op in template["operations"]:
		op_names.append(str(op["op"]))
		op["target"] = slot_for_id.call(str(op["target"]))
		op["secondary"] = slot_for_id.call(str(op["secondary"]))
		op["place"] = slot_for_id.call(str(op["place"]))
		var means: Array = []
		for m in op["means"]:
			means.append(slot_for_id.call(str(m)))
		op["means"] = means
		op["content"] = slot_for_text.call(str(op["content"]))
	for e in template.get("new_entities", []):
		e["name"] = slot_for_text.call(str(e["name"]))
		e["description"] = slot_for_text.call(str(e["description"]))
	template["intent_summary"] = "$intent"
	template["questions"] = []
	template["refusal"] = {"reason": "none", "explanation": ""}
	var kinds := PackedStringArray()
	for s in slots:
		kinds.append(str(s["kind"]))
	var signature := "|".join(op_names) + "#" + ",".join(kinds)
	return {
		"id": "r_" + signature.md5_text().substr(0, 10),
		"summary": str(plan.get("intent_summary", "")),
		"examples": [intent_text],
		"slots": slots,
		"template": template,
		"signature": signature,
	}


## Adds a recipe; a recipe with the same signature only gains an example.
## Returns true when a new recipe was added.
func add(recipe: Dictionary) -> bool:
	if recipe.is_empty():
		return false
	for r in recipes:
		if r["signature"] == recipe["signature"]:
			for ex in recipe["examples"]:
				if not ex in r["examples"] and r["examples"].size() < MAX_EXAMPLES:
					r["examples"].append(ex)
			return false
	recipes.append(recipe)
	return true


func find(recipe_id: String) -> Dictionary:
	for r in recipes:
		if r["id"] == recipe_id:
			return r
	return {}


## Fills a recipe. params: slot name -> value. Result {ok, plan, errors}.
static func instantiate(recipe: Dictionary, params: Dictionary, intent_text: String) -> Dictionary:
	var errors := PackedStringArray()
	for s in recipe.get("slots", []):
		var v := str(params.get(s["name"], ""))
		if v.strip_edges().is_empty():
			errors.append("parametro mancante: %s (%s)" % [s["name"], s["kind"]])
	if not errors.is_empty():
		return {"ok": false, "plan": {}, "errors": errors}
	var values := params.duplicate()
	values["intent"] = intent_text
	var plan: Variant = _fill(recipe["template"].duplicate(true), values)
	return {"ok": true, "plan": plan, "errors": errors}


static func _fill(v: Variant, values: Dictionary) -> Variant:
	match typeof(v):
		TYPE_STRING:
			var s: String = v
			if s.begins_with("$") and values.has(s.substr(1)):
				return str(values[s.substr(1)])
			return s
		TYPE_ARRAY:
			var out: Array = []
			for x in v:
				out.append(_fill(x, values))
			return out
		TYPE_DICTIONARY:
			var d := {}
			for k in v:
				d[k] = _fill(v[k], values)
			return d
	return v


## Recipes as the local model sees them: no templates, only meaning and slots.
func to_prompt_text() -> String:
	var list: Array = []
	for r in recipes:
		var slots: Array = []
		for s in r["slots"]:
			slots.append({"name": s["name"], "kind": s["kind"], "example": s["example"]})
		list.append({"recipe_id": r["id"], "summary": r["summary"], "examples": r["examples"], "params": slots})
	return JSON.stringify(list, "", false)


static func match_schema() -> Dictionary:
	return {
		"type": "object",
		"additionalProperties": false,
		"required": ["recipe_id", "params", "confidence"],
		"properties": {
			"recipe_id": {"type": "string"},
			"params": {
				"type": "array",
				"items": {
					"type": "object",
					"additionalProperties": false,
					"required": ["name", "value"],
					"properties": {"name": {"type": "string"}, "value": {"type": "string"}},
				},
			},
			"confidence": {"type": "number"},
		},
	}


func save(path: String) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"schema_version": SCHEMA_VERSION, "recipes": recipes}, "\t"))
	f.close()
	return true


func load_file(path: String) -> bool:
	recipes = []
	if not FileAccess.file_exists(path):
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY or int(data.get("schema_version", -1)) != SCHEMA_VERSION:
		return false
	recipes = data.get("recipes", [])
	return true
