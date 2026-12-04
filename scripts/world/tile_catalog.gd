extends RefCounted
## Tile types (data/definitions/tiles.json): id, colour, solidity, pattern.
## Pure data: the TileSet is built from it by tileset_builder.gd.

const SCHEMA_VERSION := 1
const PATTERNS: PackedStringArray = ["plain", "dots", "stripes_h", "stripes_v", "grid", "border", "circle"]

var errors: PackedStringArray = PackedStringArray()
var tile_size: int = 16

var _tiles: Array[Dictionary] = []
var _index: Dictionary = {}


func load_text(text: String) -> bool:
	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		errors.append("tiles: JSON non valido")
		return false
	var data: Dictionary = json.data
	if int(data.get("schema_version", -1)) != SCHEMA_VERSION:
		errors.append("tiles: schema_version non supportata")
		return false
	tile_size = int(data.get("tile_size", 16))
	if tile_size < 4 or tile_size > 256:
		errors.append("tiles: tile_size fuori intervallo (%d)" % tile_size)
	var list: Variant = data.get("tiles")
	if typeof(list) != TYPE_ARRAY:
		errors.append("tiles: manca l'elenco 'tiles'")
		return false
	for t: Variant in list:
		_add_tile(t)
	if _tiles.is_empty():
		errors.append("tiles: nessuna tile valida")
	return errors.is_empty()


func _add_tile(t: Variant) -> void:
	if typeof(t) != TYPE_DICTIONARY:
		errors.append("tiles: voce non valida")
		return
	var id := str(t.get("id", ""))
	if id.is_empty() or _index.has(id):
		errors.append("tiles: id mancante o duplicato '%s'" % id)
		return
	var pattern := str(t.get("pattern", "plain"))
	if not PATTERNS.has(pattern):
		errors.append("tiles: pattern sconosciuto '%s' per '%s'" % [pattern, id])
		return
	var color_text := str(t.get("color", ""))
	if not Color.html_is_valid(color_text):
		errors.append("tiles: colore non valido per '%s'" % id)
		return
	var base := Color.html(color_text)
	var accent := base.darkened(0.35)
	if t.has("accent"):
		var accent_text := str(t.get("accent"))
		if not Color.html_is_valid(accent_text):
			errors.append("tiles: accent non valido per '%s'" % id)
			return
		accent = Color.html(accent_text)
	_index[id] = _tiles.size()
	_tiles.append({"id": id, "color": base, "accent": accent,
		"solid": bool(t.get("solid", false)), "pattern": pattern})


func has(id: String) -> bool:
	return _index.has(id)


func index_of(id: String) -> int:
	return _index.get(id, -1)


func size() -> int:
	return _tiles.size()


func get_tile(i: int) -> Dictionary:
	return _tiles[i]


func is_solid_index(i: int) -> bool:
	return _tiles[i]["solid"]
