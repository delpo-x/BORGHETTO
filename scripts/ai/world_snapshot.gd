extends RefCounted
## A small read-only view of the world given to the interpreter (GDD §18.3,
## step 2: "contesto limitato"). In phase 1b it is loaded from a fixture; later
## the simulation will build it from the authoritative state.
##
## Format: {"schema_version": 1, "player": {...}, "entities": [{id, kind, name,
## description, place?, owner?, access?}]}

const SCHEMA_VERSION := 1

var errors: PackedStringArray = PackedStringArray()
var player: Dictionary = {}
## id -> entity dictionary
var entities: Dictionary = {}
var _raw: Dictionary = {}


func load_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		errors.append("contesto mancante: %s" % path)
		return false
	return load_text(FileAccess.get_file_as_string(path))


func load_text(text: String) -> bool:
	errors.clear()
	entities.clear()
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		errors.append("contesto: JSON non valido")
		return false
	if int(data.get("schema_version", -1)) != SCHEMA_VERSION:
		errors.append("contesto: schema_version non supportata")
		return false
	_raw = data
	player = data.get("player", {})
	for e in data.get("entities", []):
		if typeof(e) != TYPE_DICTIONARY:
			errors.append("entità non valida")
			continue
		var id := str(e.get("id", ""))
		if id.is_empty() or str(e.get("kind", "")).is_empty():
			errors.append("entità senza id o kind: %s" % str(e))
			continue
		if entities.has(id):
			errors.append("entità duplicata: %s" % id)
			continue
		entities[id] = e
	var pid := player_id()
	if pid.is_empty() or kind_of(pid) != "person":
		errors.append("il giocatore deve essere un'entità person")
	for id in player.get("inventory", []):
		if kind_of(str(id)) != "item":
			errors.append("inventario: %s non è un oggetto" % id)
	for id in player.get("known_numbers", []):
		if kind_of(str(id)) != "person":
			errors.append("known_numbers: %s non è una persona" % id)
	if not phone_item().is_empty() and kind_of(phone_item()) != "item":
		errors.append("phone_item: %s non è un oggetto" % phone_item())
	return errors.is_empty()


func has(id: String) -> bool:
	return entities.has(id)


func kind_of(id: String) -> String:
	return str(entities.get(id, {}).get("kind", ""))


func player_id() -> String:
	return str(player.get("id", ""))


func phone_item() -> String:
	return str(player.get("phone_item", ""))


func owns(item_id: String) -> bool:
	return item_id in Array(player.get("inventory", []))


func knows_number(person_id: String) -> bool:
	return person_id in Array(player.get("known_numbers", []))


## Context as compact JSON, the form both Claude and local models read best.
func to_prompt_text() -> String:
	return JSON.stringify(_raw, "", false)
