extends RefCounted
## World save v1 (GDD §17.2, §13): the generated population and the game
## clock, as JSON in user:// (never res://). A save records the world seed
## and the generator version that made it; a save from another seed or
## version is not reused, so a generator update never rewrites old worlds
## silently. The file is written to a temporary name and then renamed, so a
## crash while saving never leaves half a file.

const SCHEMA_VERSION := 1
const ENTERPRISE_VERSION := 4  # newest register of enterprises this game reads (D-179; 2 with the services of phase 2, 3 with its products, 4 with the evenings of firms)
const DEFAULT_PATH := "user://saves/world.json"

var errors: PackedStringArray = PackedStringArray()


func save(path: String, state: Dictionary) -> bool:
	errors.clear()
	var doc := state.duplicate()
	doc["schema_version"] = SCHEMA_VERSION
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		errors.append("impossibile scrivere %s" % tmp)
		return false
	f.store_string(JSON.stringify(doc, "\t"))
	f.close()
	if FileAccess.file_exists(path):
		# The save before this one stays as a reserve.
		DirAccess.remove_absolute(path + ".bak")
		DirAccess.rename_absolute(path, path + ".bak")
	if DirAccess.rename_absolute(tmp, path) != OK:
		errors.append("impossibile rinominare %s" % tmp)
		return false
	return true


## The save to play: `path`, or its reserve when `path` is missing or broken.
## "" when there is neither.
static func usable(path: String) -> String:
	for p: String in [path, path + ".bak"]:
		if seed_of(p) >= 0:
			return p
	return ""


## The world seed written in a save, -1 when the file cannot be read.
static func seed_of(path: String) -> int:
	if not FileAccess.file_exists(path):
		return -1
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return -1
	return int(json.data.get("world_seed", -1))


## True when a saved state comes from before the evenings of firms
## (enterprise version below 4, or no register at all): the copy
## "pre-serate" is kept before it changes. Whether "work" is there does not
## matter: a town played with the services off has none (P5, A1).
static func before_evenings(saved: Dictionary) -> bool:
	var e: Variant = saved.get("enterprise", {})
	return typeof(e) != TYPE_DICTIONARY or int(e.get("v", 1)) < 4


## A lasting copy of `path`, made once: an existing one is never replaced.
static func keep_copy(path: String, to: String) -> bool:
	return FileAccess.file_exists(to) or DirAccess.copy_absolute(path, to) == OK


## Puts the saves at `path` aside under `tag`: nothing is deleted. False when
## a file could not be moved.
static func set_aside(path: String, tag: String) -> bool:
	for p: String in [path, path + ".bak"]:
		if FileAccess.file_exists(p) and DirAccess.rename_absolute(p, "%s.%s" % [p, tag]) != OK:
			return false
	return true


## Returns the saved state, or {} when there is no usable save for this
## seed and generator version (reason in `errors`).
func load_for(path: String, world_seed: int, generator_version: int) -> Dictionary:
	errors.clear()
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		errors.append("salvataggio illeggibile")
		return {}
	var d: Dictionary = json.data
	if int(d.get("schema_version", -1)) != SCHEMA_VERSION:
		errors.append("formato del salvataggio non supportato")
		return {}
	if typeof(d.get("enterprise")) == TYPE_DICTIONARY and int(d["enterprise"].get("v", 1)) > ENTERPRISE_VERSION:
		errors.append("salvataggio di una versione più nuova del gioco")
		return {}
	if int(d.get("world_seed", -1)) != world_seed or int(d.get("generator_version", -1)) != generator_version:
		errors.append("salvataggio di un altro mondo")
		return {}
	if typeof(d.get("people")) != TYPE_ARRAY or typeof(d.get("households")) != TYPE_ARRAY:
		errors.append("salvataggio senza popolazione")
		return {}
	# JSON turns every number into a float: restore the integer fields.
	for p: Dictionary in d["people"]:
		for k in ["age", "unit"]:
			p[k] = int(p[k])
	for h: Dictionary in d["households"]:
		h["unit"] = int(h["unit"])
	return d
