extends RefCounted
## Operation catalog (GDD §18.4) and the plan JSON schema derived from it.
## The schema is built from the catalog so the two can never disagree.
## Pure logic: no nodes, no autoloads.

const DEFAULT_PATH := "res://data/definitions/ai/operations.json"
const PLAN_SCHEMA_VERSION := 0
const MAX_OPERATIONS := 8
const REFUSAL_REASONS: PackedStringArray = ["none", "impossible", "unsupported", "content"]

var errors: PackedStringArray = PackedStringArray()
var entity_kinds: PackedStringArray = PackedStringArray()
var new_entity_kinds: PackedStringArray = PackedStringArray()
## id -> operation dictionary, in file order via `ids`.
var operations: Dictionary = {}
var ids: PackedStringArray = PackedStringArray()


func load_file(path: String = DEFAULT_PATH) -> bool:
	if not FileAccess.file_exists(path):
		errors.append("catalogo operazioni mancante: %s" % path)
		return false
	return load_text(FileAccess.get_file_as_string(path))


func load_text(text: String) -> bool:
	errors.clear()
	operations.clear()
	ids.clear()
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		errors.append("catalogo operazioni: JSON non valido")
		return false
	entity_kinds = PackedStringArray(data.get("entity_kinds", []))
	new_entity_kinds = PackedStringArray(data.get("new_entity_kinds", []))
	for op in data.get("operations", []):
		if typeof(op) != TYPE_DICTIONARY or str(op.get("id", "")).is_empty():
			errors.append("operazione senza id")
			continue
		var id := str(op["id"])
		if operations.has(id):
			errors.append("operazione duplicata: %s" % id)
			continue
		for key in ["target", "secondary", "content", "creates"]:
			if not op.has(key):
				errors.append("%s: campo '%s' mancante" % [id, key])
		if not str(op.get("content", "")) in ["none", "optional", "required"]:
			errors.append("%s: content deve essere none, optional o required" % id)
		var creates := str(op.get("creates", ""))
		if not creates.is_empty() and not creates in new_entity_kinds:
			errors.append("%s: creates '%s' non è un tipo di entità nuova" % [id, creates])
		for key in ["target", "secondary"]:
			var k := str(op.get(key, ""))
			if not k.is_empty() and not is_known_kind_spec(k):
				errors.append("%s: tipo '%s' sconosciuto in %s" % [id, k, key])
		operations[id] = op
		ids.append(id)
	if ids.is_empty():
		errors.append("catalogo operazioni vuoto")
	return errors.is_empty()


func has(op_id: String) -> bool:
	return operations.has(op_id)


func get_op(op_id: String) -> Dictionary:
	return operations.get(op_id, {})


## D-100: malevolent or illicit operation. An NPC action made of one of these
## is described by the local model only, never by a remote service.
func is_sensitive(op_id: String) -> bool:
	return bool(operations.get(op_id, {}).get("sensitive", false))


func plan_is_sensitive(plan: Dictionary) -> bool:
	for op in plan.get("operations", []):
		if typeof(op) == TYPE_DICTIONARY and is_sensitive(str(op.get("op", ""))):
			return true
	return false


func is_known_kind_spec(spec: String) -> bool:
	if spec == "any":
		return true
	for part in spec.split("_or_"):
		if not part in entity_kinds:
			return false
	return true


## True when an entity of `kind` satisfies a catalog spec ("person",
## "person_or_group", "any").
static func kind_matches(spec: String, kind: String) -> bool:
	if spec == "any":
		return true
	return kind in spec.split("_or_")


## JSON Schema of a plan, usable for Claude structured output and Ollama
## "format". Every property is required and strings are never null: empty
## string means "none", which keeps the schema within the subset every
## provider supports.
func plan_schema() -> Dictionary:
	var op_item := {
		"type": "object",
		"additionalProperties": false,
		"required": ["op", "target", "secondary", "place", "means", "content"],
		"properties": {
			"op": {"type": "string", "enum": Array(ids)},
			"target": {"type": "string"},
			"secondary": {"type": "string"},
			"place": {"type": "string"},
			"means": {"type": "array", "items": {"type": "string"}},
			"content": {"type": "string"},
		},
	}
	var entity_item := {
		"type": "object",
		"additionalProperties": false,
		"required": ["temp_id", "kind", "name", "description"],
		"properties": {
			"temp_id": {"type": "string"},
			"kind": {"type": "string", "enum": Array(new_entity_kinds)},
			"name": {"type": "string"},
			"description": {"type": "string"},
		},
	}
	return {
		"type": "object",
		"additionalProperties": false,
		"required": ["intent_summary", "operations", "new_entities", "questions", "refusal"],
		"properties": {
			"intent_summary": {"type": "string"},
			"operations": {"type": "array", "items": op_item},
			"new_entities": {"type": "array", "items": entity_item},
			"questions": {"type": "array", "items": {"type": "string"}},
			"refusal": {
				"type": "object",
				"additionalProperties": false,
				"required": ["reason", "explanation"],
				"properties": {
					"reason": {"type": "string", "enum": Array(REFUSAL_REASONS)},
					"explanation": {"type": "string"},
				},
			},
		},
	}


## Catalog rendered for a prompt: one line per operation.
func to_prompt_text() -> String:
	var lines := PackedStringArray()
	for id in ids:
		var op: Dictionary = operations[id]
		var parts := PackedStringArray()
		parts.append("target: %s%s" % [op["target"], " (facoltativo)" if op.get("target_optional", false) else ""])
		if not str(op["secondary"]).is_empty():
			parts.append("secondary: %s (facoltativo)" % op["secondary"])
		parts.append("content: %s" % op["content"])
		if not str(op["creates"]).is_empty():
			parts.append("crea: %s" % op["creates"])
		lines.append("- %s — %s. %s" % [id, op.get("help", ""), "; ".join(parts)])
	return "\n".join(lines)
