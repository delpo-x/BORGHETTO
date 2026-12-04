extends RefCounted
## One zone (exterior map or building interior) loaded from data/zones/*.json
## and validated against a TileCatalog. Pure logic: no nodes, testable.
##
## Cells are Vector2i (x = column, y = row). A door is a walkable cell that
## moves the player to another zone; an interactable is a cell the player
## can act on from an adjacent cell.

const TileCatalog := preload("res://scripts/world/tile_catalog.gd")
const SCHEMA_VERSION := 1
const KINDS: PackedStringArray = ["exterior", "interior"]
const NEIGHBOURS_4: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const NEIGHBOURS_DIAG: Array[Vector2i] = [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

var errors: PackedStringArray = PackedStringArray()
var id: String = ""
var display_name: String = ""
var kind: String = ""
var building_id: String = ""
var width: int = 0
var height: int = 0
var spawns: Dictionary = {}                 # name -> Vector2i
var doors: Array[Dictionary] = []           # {id, cell, to_zone, to_spawn, building}
var interactables: Array[Dictionary] = []   # {id, cell, kind, verb, title, text, place, jobs}

var _cells: PackedInt32Array = PackedInt32Array()
var _solid: PackedByteArray = PackedByteArray()
var _door_by_cell: Dictionary = {}
var _interactable_by_cell: Dictionary = {}


func load_text(text: String, catalog: TileCatalog) -> bool:
	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		errors.append("zona: JSON non valido")
		return false
	var data: Dictionary = json.data
	id = str(data.get("id", ""))
	if id.is_empty():
		errors.append("zona: id mancante")
		return false
	if int(data.get("schema_version", -1)) != SCHEMA_VERSION:
		_err("schema_version non supportata")
		return false
	display_name = str(data.get("name", id))
	kind = str(data.get("kind", ""))
	if not KINDS.has(kind):
		_err("kind non valido '%s'" % kind)
	if data.get("building") != null:
		building_id = str(data.get("building"))
	if not _load_grid(data, catalog):
		return false
	_load_spawns(data.get("spawns"))
	_load_doors(data.get("doors"))
	_load_interactables(data.get("interactables"))
	for spawn_name: String in spawns:
		if _door_by_cell.has(spawns[spawn_name]):
			_err("spawn '%s' sopra una porta" % spawn_name)
	return errors.is_empty()


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func tile_index_at(cell: Vector2i) -> int:
	return _cells[cell.y * width + cell.x] if in_bounds(cell) else -1


func is_walkable(cell: Vector2i) -> bool:
	return in_bounds(cell) and _solid[cell.y * width + cell.x] == 0


func door_at(cell: Vector2i) -> Dictionary:
	return doors[_door_by_cell[cell]] if _door_by_cell.has(cell) else {}


func interactable_at(cell: Vector2i) -> Dictionary:
	return interactables[_interactable_by_cell[cell]] if _interactable_by_cell.has(cell) else {}


## The interactable the player at `cell` looking towards `facing` would use:
## the faced cell first, then the own cell, the 4 sides, the diagonals.
func find_interactable(cell: Vector2i, facing: Vector2i) -> Dictionary:
	var order: Array[Vector2i] = [cell + facing, cell]
	for d in NEIGHBOURS_4:
		order.append(cell + d)
	for d in NEIGHBOURS_DIAG:
		order.append(cell + d)
	for c in order:
		if _interactable_by_cell.has(c):
			return interactables[_interactable_by_cell[c]]
	return {}


## Cells reachable on foot from `start` (4-neighbour flood fill).
func reachable_from(start: Vector2i) -> Dictionary:
	var seen := {}
	if not is_walkable(start):
		return seen
	var queue: Array[Vector2i] = [start]
	seen[start] = true
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d in NEIGHBOURS_4:
			var n := c + d
			if not seen.has(n) and is_walkable(n):
				seen[n] = true
				queue.append(n)
	return seen


func _load_grid(data: Dictionary, catalog: TileCatalog) -> bool:
	var legend: Variant = data.get("legend")
	var rows: Variant = data.get("rows")
	if typeof(legend) != TYPE_DICTIONARY or typeof(rows) != TYPE_ARRAY or (rows as Array).is_empty():
		_err("legend o rows mancanti")
		return false
	var char_to_index := {}
	for ch: Variant in legend:
		var tile_id := str(legend[ch])
		if str(ch).length() != 1:
			_err("chiave di legenda non valida '%s'" % ch)
		elif not catalog.has(tile_id):
			_err("tile sconosciuta '%s' in legenda" % tile_id)
		else:
			char_to_index[str(ch)] = catalog.index_of(tile_id)
	height = (rows as Array).size()
	width = str(rows[0]).length()
	if width == 0:
		_err("righe vuote")
		return false
	_cells.resize(width * height)
	_solid.resize(width * height)
	for y in height:
		var row := str(rows[y])
		if row.length() != width:
			_err("riga %d lunga %d invece di %d" % [y, row.length(), width])
			return false
		for x in width:
			var ch := row[x]
			if not char_to_index.has(ch):
				_err("carattere '%s' non in legenda (riga %d, colonna %d)" % [ch, y, x])
				return false
			var idx: int = char_to_index[ch]
			_cells[y * width + x] = idx
			_solid[y * width + x] = 1 if catalog.is_solid_index(idx) else 0
	return errors.is_empty()


func _load_spawns(raw: Variant) -> void:
	if typeof(raw) != TYPE_DICTIONARY or (raw as Dictionary).is_empty():
		_err("nessuno spawn definito")
		return
	for spawn_name: Variant in raw:
		var cell: Variant = _parse_cell(raw[spawn_name])
		if cell == null or not is_walkable(cell):
			_err("spawn '%s' non valido o non calpestabile" % spawn_name)
			continue
		spawns[str(spawn_name)] = cell


func _load_doors(raw: Variant) -> void:
	if raw == null:
		return
	if typeof(raw) != TYPE_ARRAY:
		_err("doors deve essere un elenco")
		return
	var ids := {}
	for d: Variant in raw:
		if typeof(d) != TYPE_DICTIONARY:
			_err("porta non valida")
			continue
		var door_id := str(d.get("id", ""))
		var cell: Variant = _parse_cell(d.get("at"))
		var to_zone := str(d.get("to_zone", ""))
		var to_spawn := str(d.get("to_spawn", ""))
		if door_id.is_empty() or ids.has(door_id):
			_err("porta con id mancante o duplicato '%s'" % door_id)
		elif cell == null or not is_walkable(cell):
			_err("porta '%s' fuori mappa o su tile solida" % door_id)
		elif to_zone.is_empty() or to_spawn.is_empty():
			_err("porta '%s' senza destinazione" % door_id)
		else:
			ids[door_id] = true
			_door_by_cell[cell] = doors.size()
			doors.append({"id": door_id, "cell": cell, "to_zone": to_zone, "to_spawn": to_spawn,
				"building": str(d.get("building", "")) if d.get("building") != null else ""})


func _load_interactables(raw: Variant) -> void:
	if raw == null:
		return
	if typeof(raw) != TYPE_ARRAY:
		_err("interactables deve essere un elenco")
		return
	var ids := {}
	for it: Variant in raw:
		if typeof(it) != TYPE_DICTIONARY:
			_err("interattivo non valido")
			continue
		var it_id := str(it.get("id", ""))
		var cell: Variant = _parse_cell(it.get("at"))
		if it_id.is_empty() or ids.has(it_id):
			_err("interattivo con id mancante o duplicato '%s'" % it_id)
			continue
		if cell == null or not in_bounds(cell) or _interactable_by_cell.has(cell):
			_err("interattivo '%s' fuori mappa o sovrapposto" % it_id)
			continue
		var entry := {"id": it_id, "cell": cell, "kind": str(it.get("kind", "")),
			"verb": str(it.get("verb", "")), "title": str(it.get("title", "")), "text": str(it.get("text", "")),
			"place": str(it.get("place", "")), "jobs": _str_list(it.get("jobs"))}
		if entry["verb"].is_empty() or entry["title"].is_empty() or entry["text"].is_empty():
			_err("interattivo '%s' senza verbo, titolo o testo" % it_id)
			continue
		ids[it_id] = true
		_interactable_by_cell[cell] = interactables.size()
		interactables.append(entry)


static func _parse_cell(v: Variant) -> Variant:
	if typeof(v) != TYPE_ARRAY or (v as Array).size() != 2:
		return null
	for n: Variant in v:
		if typeof(n) != TYPE_INT and typeof(n) != TYPE_FLOAT:
			return null
	return Vector2i(int(v[0]), int(v[1]))


func _err(msg: String) -> void:
	errors.append("%s: %s" % [id if not id.is_empty() else "zona", msg])


## Job ids of a workstation (D-046); anything else gives an empty list.
static func _str_list(v: Variant) -> PackedStringArray:
	var out := PackedStringArray()
	if typeof(v) == TYPE_ARRAY:
		for x: Variant in v:
			out.append(str(x))
	return out
