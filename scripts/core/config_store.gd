extends RefCounted
## Pure configuration store, independent of files and autoloads so it can be
## unit-tested. The `Config` autoload feeds it text read from disk.
##
## Layering (later wins): defaults (res://) -> user file (user://) -> CLI.
## Keys are flattened with dots, e.g. "time.game_minutes_per_real_second".
## Only keys present in the defaults are accepted, and an override must have
## the same kind of value as the default (number, bool, string, array).
## JSON has a single number type, so integers are read with get_int().

const SCHEMA_VERSION := 1

## Human-readable problems found while loading; never fatal.
var errors: PackedStringArray = PackedStringArray()

var _defaults: Dictionary = {}
var _values: Dictionary = {}
var _sources: Dictionary = {}


func load_defaults_text(text: String) -> bool:
	var data: Variant = _parse_object(text, "defaults")
	if data == null:
		return false
	var version: Variant = data.get("schema_version")
	if not _is_number(version) or int(version) != SCHEMA_VERSION:
		_error("defaults: schema_version %s non supportata (attesa %d)" % [str(version), SCHEMA_VERSION])
		return false
	var body: Dictionary = data.duplicate(true)
	body.erase("schema_version")
	_defaults = _flatten(body, "")
	_values = _defaults.duplicate(true)
	_sources.clear()
	for key: String in _values:
		_sources[key] = "default"
	return true


## Applies a JSON override document (e.g. user://config.json).
## Returns the number of keys applied.
func apply_override_text(text: String, source: String) -> int:
	if text.strip_edges().is_empty():
		return 0
	var data: Variant = _parse_object(text, source)
	if data == null:
		return 0
	var version: Variant = data.get("schema_version")
	if not _is_number(version):
		_error("%s: schema_version mancante" % source)
		return 0
	if int(version) > SCHEMA_VERSION:
		_error("%s: schema_version %d più recente di quella supportata (%d)" % [source, int(version), SCHEMA_VERSION])
		return 0
	var body: Dictionary = data.duplicate(true)
	body.erase("schema_version")
	return apply_override_dict(body, source)


func apply_override_dict(data: Dictionary, source: String) -> int:
	var applied := 0
	var flat := _flatten(data, "")
	for key: String in flat:
		if set_value(key, flat[key], source):
			applied += 1
	return applied


## Accepts "--set=key=value" or "--set key=value" among user CLI args
## (the ones after "--" on the Godot command line).
func apply_cli_args(args: PackedStringArray) -> int:
	var applied := 0
	var i := 0
	while i < args.size():
		var arg := args[i]
		var pair := ""
		if arg.begins_with("--set="):
			pair = arg.substr(6)
		elif arg == "--set":
			if i + 1 >= args.size():
				_error("cli: --set senza valore")
				break
			i += 1
			pair = args[i]
		i += 1
		if pair.is_empty():
			continue
		var eq := pair.find("=")
		if eq <= 0:
			_error("cli: formato non valido '%s' (atteso chiave=valore)" % pair)
			continue
		if set_value(pair.substr(0, eq), parse_cli_value(pair.substr(eq + 1)), "cli"):
			applied += 1
	return applied


func set_value(key: String, value: Variant, source: String) -> bool:
	if not _defaults.has(key):
		_error("%s: chiave sconosciuta '%s'" % [source, key])
		return false
	if not _same_kind(_defaults[key], value):
		_error("%s: tipo non valido per '%s' (atteso %s, ricevuto %s)" % [
			source, key, type_string(typeof(_defaults[key])), type_string(typeof(value))])
		return false
	_values[key] = value
	_sources[key] = source
	return true


## Returns `text` (a user config JSON document, possibly empty or invalid)
## with `key` set to `value`, keeping every other override already there.
static func merge_user_text(text: String, key: String, value: Variant) -> String:
	var json := JSON.new()
	var data: Variant = json.data if json.parse(text) == OK else null
	var root: Dictionary = data if data is Dictionary else {}
	root["schema_version"] = SCHEMA_VERSION
	var node: Dictionary = root
	var parts := key.split(".")
	for i in parts.size() - 1:
		if not (node.get(parts[i]) is Dictionary):
			node[parts[i]] = {}
		node = node[parts[i]]
	node[parts[-1]] = value
	return JSON.stringify(root, "	")


func has_key(key: String) -> bool:
	return _values.has(key)


func get_value(key: String, fallback: Variant = null) -> Variant:
	return _values.get(key, fallback)


func get_float(key: String, fallback: float = 0.0) -> float:
	var v: Variant = _values.get(key)
	return float(v) if _is_number(v) else fallback


func get_int(key: String, fallback: int = 0) -> int:
	var v: Variant = _values.get(key)
	return int(v) if _is_number(v) else fallback


func get_bool(key: String, fallback: bool = false) -> bool:
	var v: Variant = _values.get(key)
	return v if typeof(v) == TYPE_BOOL else fallback


func get_string(key: String, fallback: String = "") -> String:
	var v: Variant = _values.get(key)
	return v if typeof(v) == TYPE_STRING else fallback


func source_of(key: String) -> String:
	return _sources.get(key, "")


func keys() -> PackedStringArray:
	var out := PackedStringArray(_values.keys())
	out.sort()
	return out


static func parse_cli_value(raw: String) -> Variant:
	var lower := raw.to_lower()
	if lower == "true":
		return true
	if lower == "false":
		return false
	if raw.is_valid_float():
		return raw.to_float()
	return raw


func _parse_object(text: String, source: String) -> Variant:
	var json := JSON.new()
	if json.parse(text) != OK:
		_error("%s: JSON non valido (riga %d: %s)" % [source, json.get_error_line(), json.get_error_message()])
		return null
	if typeof(json.data) != TYPE_DICTIONARY:
		_error("%s: la radice deve essere un oggetto JSON" % source)
		return null
	return json.data


func _flatten(data: Dictionary, prefix: String) -> Dictionary:
	var out := {}
	for k: Variant in data:
		var full := str(k) if prefix.is_empty() else "%s.%s" % [prefix, str(k)]
		var v: Variant = data[k]
		if typeof(v) == TYPE_DICTIONARY:
			out.merge(_flatten(v, full))
		else:
			out[full] = v
	return out


static func _is_number(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


static func _same_kind(a: Variant, b: Variant) -> bool:
	if _is_number(a):
		return _is_number(b)
	return typeof(a) == typeof(b)


func _error(msg: String) -> void:
	errors.append(msg)
