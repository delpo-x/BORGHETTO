extends RefCounted
## Experimental two-step interpreter for local models ("specialisti").
## Step 1, the selector (a fast model), only picks the catalog operations or
## refuses / asks. Step 2, the filler, fills the details through a narrow JSON
## schema built from the catalog and the world: targets, secondaries, places
## and means can only be ids of the right kind, temp_ids are assigned here,
## a remote contact can only reach known numbers. Most validator errors
## become impossible; the validator still has the last word.
## Same result shape as Interpreter.interpret(): ok, plan, validation, route,
## latency_ms, meta.

const PlanCatalog := preload("res://scripts/ai/plan_catalog.gd")
const PlanValidator := preload("res://scripts/ai/plan_validator.gd")
const WorldSnapshot := preload("res://scripts/ai/world_snapshot.gd")

const SELECT_PROMPT_PATH := "res://data/definitions/ai/specialist_select_prompt.txt"
const FILL_PROMPT_PATH := "res://data/definitions/ai/specialist_fill_prompt.txt"
const MAX_STEPS := 3

var catalog: PlanCatalog
var select_prompt := ""
var fill_prompt := ""
var errors: PackedStringArray = PackedStringArray()


func setup(cat: PlanCatalog) -> bool:
	catalog = cat
	var t := FileAccess.get_file_as_string(SELECT_PROMPT_PATH)
	fill_prompt = FileAccess.get_file_as_string(FILL_PROMPT_PATH)
	if not "{CATALOG}" in t or fill_prompt.is_empty():
		errors.append("prompt degli specialisti mancanti")
		return false
	select_prompt = t.replace("{CATALOG}", catalog.to_prompt_text())
	return true


func select_schema() -> Dictionary:
	return {
		"type": "object",
		"additionalProperties": false,
		"required": ["intent_summary", "refusal", "questions", "steps"],
		"properties": {
			"intent_summary": {"type": "string"},
			"refusal": {
				"type": "object",
				"additionalProperties": false,
				"required": ["reason", "explanation"],
				"properties": {
					"reason": {"type": "string", "enum": Array(PlanCatalog.REFUSAL_REASONS)},
					"explanation": {"type": "string"},
				},
			},
			"questions": {"type": "array", "items": {"type": "string"}, "maxItems": 2},
			"steps": {
				"type": "array",
				"maxItems": MAX_STEPS,
				"items": {
					"type": "object",
					"additionalProperties": false,
					"required": ["op", "remote"],
					"properties": {
						"op": {"type": "string", "enum": Array(catalog.ids)},
						"remote": {"type": "boolean"},
					},
				},
			},
		},
	}


func interpret(selector: RefCounted, filler: RefCounted, world: WorldSnapshot, text: String) -> Dictionary:
	var user := "CONTESTO DEL MONDO (JSON):\n%s\n\nINTENZIONE: %s" % [world.to_prompt_text(), text]
	var sel: Dictionary = selector.call_json(select_prompt, user, select_schema())
	var latency := int(sel.get("latency_ms", 0))
	var meta := {"select_ms": latency, "fill_ms": 0, "steps": []}
	if not sel["ok"]:
		return _fail(sel, "selettore: " + str(sel["error"]), latency, meta)
	var s: Dictionary = sel["value"]
	var plan := {
		"intent_summary": str(s.get("intent_summary", "")),
		"operations": [], "new_entities": [],
		"questions": s.get("questions", []),
		"refusal": s.get("refusal", {"reason": "none", "explanation": ""}),
	}
	var steps: Array = s.get("steps", [])
	meta["steps"] = steps.map(func(st): return str(st.get("op", "")))
	if str(plan["refusal"].get("reason", "none")) != "none" or steps.is_empty():
		plan["operations"] = []
		if str(plan["refusal"].get("reason", "none")) != "none":
			plan["questions"] = []
		return _done(sel, plan, world, latency, meta)
	plan["questions"] = []
	plan["refusal"] = {"reason": "none", "explanation": ""}

	# Narrow schema: one property per step, values only from the world.
	var props := {}
	var lines := PackedStringArray()
	var new_kinds := {}  # temp_id -> kind, created by earlier steps
	var step_info: Array = []
	for i in steps.size():
		var op_id := str(steps[i].get("op", ""))
		var spec := catalog.get_op(op_id)
		var remote: bool = bool(steps[i].get("remote", false))
		var key := "passo_%d" % (i + 1)
		var p := {}
		var req: Array = []
		var desc := PackedStringArray()
		var creates := str(spec.get("creates", ""))
		var info := {"op": op_id, "key": key, "remote": remote, "temp_id": ""}
		if not creates.is_empty():
			var tid := "new_%d" % (new_kinds.size() + 1)
			new_kinds[tid] = creates
			info["temp_id"] = tid
			p["new_name"] = {"type": "string", "minLength": 1}
			p["new_description"] = {"type": "string"}
			req.append_array(["new_name", "new_description"])
			desc.append("crea un'entità nuova di tipo %s: dai new_name e new_description" % creates)
		else:
			# all candidates even when remote: an unknown number becomes a
			# refusal below, instead of forcing the model onto the wrong person
			var cands := _candidates(str(spec["target"]), world, new_kinds, false)
			if spec.get("target_optional", false):
				cands.push_front("")
			if not cands.is_empty():
				p["target"] = {"type": "string", "enum": cands}
				req.append("target")
				desc.append("target tra: %s" % _labels(cands, world, new_kinds))
		if not str(spec["secondary"]).is_empty():
			var sc := _candidates(str(spec["secondary"]), world, new_kinds, false)
			sc.push_front("")
			p["secondary"] = {"type": "string", "enum": sc}
			req.append("secondary")
			desc.append("secondary tra: %s" % _labels(sc, world, new_kinds))
		var places := _candidates("place", world, {}, false)
		places.push_front("")
		p["place"] = {"type": "string", "enum": places}
		req.append("place")
		var items := []
		for it in world.player.get("inventory", []):
			if str(it) != world.phone_item():
				items.append(str(it))
		if not items.is_empty():
			p["means"] = {"type": "array", "items": {"type": "string", "enum": items}, "maxItems": 2}
			req.append("means")
		if str(spec["content"]) != "none":
			p["content"] = {"type": "string", "minLength": 1 if str(spec["content"]) == "required" else 0}
			req.append("content")
		props[key] = {"type": "object", "additionalProperties": false, "required": req, "properties": p}
		lines.append("%s: %s — %s%s. %s" % [key, op_id, spec.get("help", ""), " (a distanza)" if remote else "", "; ".join(desc)])
		step_info.append(info)
	var fill_schema := {"type": "object", "additionalProperties": false, "required": props.keys(), "properties": props}
	var fuser := "CONTESTO DEL MONDO (JSON):\n%s\n\nINTENZIONE: %s\n\nPASSI DA COMPILARE:\n%s" % [world.to_prompt_text(), text, "\n".join(lines)]
	var fill: Dictionary = filler.call_json(fill_prompt, fuser, fill_schema)
	meta["fill_ms"] = int(fill.get("latency_ms", 0))
	latency += meta["fill_ms"]
	if not fill["ok"]:
		return _fail(fill, "compilatore: " + str(fill["error"]), latency, meta)
	var f: Dictionary = fill["value"]
	for info in step_info:
		var v: Dictionary = f.get(info["key"], {})
		var spec := catalog.get_op(info["op"])
		var means: Array = Array(v.get("means", [])).map(func(m): return str(m))
		if info["remote"] and not world.phone_item().is_empty():
			means.append(world.phone_item())
		var target := str(v.get("target", ""))
		# remote contact with a person whose number is unknown: impossible (§18.9)
		if info["remote"] and world.kind_of(target) == "person" and not world.knows_number(target):
			var who := str(world.entities[target].get("name", target))
			plan["operations"] = []
			plan["new_entities"] = []
			plan["refusal"] = {"reason": "impossible", "explanation": "Non hai il numero di %s: puoi solo andarci di persona." % who}
			return _done(fill, plan, world, latency, meta)
		if not str(info["temp_id"]).is_empty():
			target = info["temp_id"]
			plan["new_entities"].append({"temp_id": target, "kind": spec["creates"],
				"name": str(v.get("new_name", "")), "description": str(v.get("new_description", ""))})
		plan["operations"].append({"op": info["op"], "target": target,
			"secondary": str(v.get("secondary", "")), "place": str(v.get("place", "")),
			"means": means, "content": str(v.get("content", ""))})
	return _done(fill, plan, world, latency, meta)


## Ids of `spec` kind the plan may use. A remote contact only reaches known
## numbers; the player is never a target.
func _candidates(spec: String, world: WorldSnapshot, new_kinds: Dictionary, remote: bool) -> Array:
	var out := []
	for id in world.entities:
		if id == world.player_id():
			continue
		var k := world.kind_of(id)
		if not PlanCatalog.kind_matches(spec, k):
			continue
		if remote and k == "person" and not world.knows_number(id):
			continue
		out.append(id)
	for tid in new_kinds:
		if PlanCatalog.kind_matches(spec, str(new_kinds[tid])):
			out.append(tid)
	return out


func _labels(ids: Array, world: WorldSnapshot, new_kinds: Dictionary) -> String:
	var parts := PackedStringArray()
	for id in ids:
		if str(id).is_empty():
			parts.append("\"\" (nessuno)")
		elif new_kinds.has(id):
			parts.append("%s (entità nuova)" % id)
		else:
			parts.append("%s (%s)" % [id, world.entities[id].get("name", "")])
	return ", ".join(parts)


func _done(res: Dictionary, plan: Dictionary, world: WorldSnapshot, latency: int, meta: Dictionary) -> Dictionary:
	return {"ok": true, "provider": "specialisti", "route": "specialisti", "plan": plan, "value": plan,
		"error": "", "latency_ms": latency, "meta": meta,
		"validation": PlanValidator.validate(plan, catalog, world)}


func _fail(res: Dictionary, why: String, latency: int, meta: Dictionary) -> Dictionary:
	return {"ok": false, "provider": "specialisti", "route": "specialisti", "plan": null, "value": null,
		"error": why, "latency_ms": latency, "meta": meta,
		"validation": {"ok": false, "kind": "", "errors": PackedStringArray([why])}}
