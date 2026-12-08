extends Node2D
## Pictures of the outdoor map (D-123), drawn from the tile ids alone: the
## zone data, the collisions and the doors stay as they are. This node paints
## everything flat (ground, roofs, house fronts) in one static draw list; tall
## things (trees, hedges, the fountain...) are returned by `standing()` as
## nodes to be sorted by y with the people.

const ZoneData := preload("res://scripts/world/zone_data.gd")
const DIR := "res://assets/sprites/furniture"
const PX := 0.5            # world pixels per picture pixel
## Ground picture and tint under each tile; anything else lies on grass.
const GROUND := {
	"road": ["road", Color.WHITE], "parking": ["road", Color(1.15, 1.15, 1.18)], "car": ["road", Color(1.15, 1.15, 1.18)],
	"paving": ["paving", Color.WHITE], "fountain": ["paving", Color.WHITE], "bench": ["paving", Color.WHITE],
	"pitch": ["grass", Color(0.85, 1.12, 0.85)], "lot": ["grass", Color(1.45, 0.95, 1.1)],
	"vineyard": ["grass", Color(1.25, 0.9, 1.0)],
}
## Vehicles are in scale with people (D-141): an adult, 1.72 m, is 24 px tall.
const METRE := 14.0
## Parked on the car tiles, in map order (D-124): the taxi and the truck have
## their own place, the others change every day (D-134). Cars stand nose in,
## one bay (2 cells) each; the truck lies across two bays.
const PARKED: PackedStringArray = ["", "", "taxi_back", "truck"]
const CARS: PackedStringArray = ["compact", "family", "petite", "cargo", "mini", "urban", "executive", "bestia", "r6", "urban_plus", "fulmine"]
## Width in metres, mirrors included, of each model seen from the front.
const CAR_WIDTH := {"compact": 1.7, "family": 2.0, "petite": 1.85, "cargo": 1.9, "mini": 1.7, "urban": 2.0, "executive": 2.1, "bestia": 2.2,
	"r6": 1.75, "urban_plus": 2.1, "fulmine": 2.1, "taxi": 1.8}
const TRUCK_LENGTH := 4.6
static var day := 0
const PLAIN := ["grass", Color.WHITE]
const BUILDINGS: PackedStringArray = ["house", "church", "winery", "door", "door_closed"]
const DOORS: PackedStringArray = ["door", "door_closed"]
const WALL_TINTS := [Color.WHITE, Color("#ffe2b0"), Color("#ffd9c4"), Color("#f3ecdf"), Color("#ffeec4")]
const STONE := Color("#c9bba6")
const FRONT := 26.0        # height of a house front, px
const WINDOW := Rect2(8, 13, 40, 30)   # the shuttered window in house_wall.png
const LINE := Color(0.16, 0.09, 0.09, 0.85)

var _zone: ZoneData
var _ts := 16.0
var _tex := {}
var _floors := {}          # cell of outdoor furniture -> tile id of its ground


func setup(zone: ZoneData, tile_size: int) -> void:
	_zone = zone
	_ts = tile_size
	for f: Dictionary in zone.furniture:
		for x in range(f["rect"].position.x, f["rect"].end.x):
			_floors[Vector2i(x, f["rect"].end.y - 1)] = zone.id_of(f["floor"])
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	for n: String in ["grass", "road", "paving", "roof", "house_wall", "door", "tree", "hedge", "fountain", "bench", "church_front",
			"vine", "door_side", "winery_door", "lamp_post", "taxi_back", "truck"]:
		_tex[n] = load("%s/%s.png" % [DIR, n])
	for n in CARS:
		for way: String in ["front", "back"]:
			_tex["car_%s_%s" % [n, way]] = load("%s/car_%s_%s.png" % [DIR, n, way])


## Chimney tops, px (D-137): one per house, two on long ones, on the far
## slope of a roof at least three cells deep. Churches and the winery: none.
static func chimneys(zone: ZoneData, ts: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var seen := {}
	for y in zone.height:
		for x in zone.width:
			var start := Vector2i(x, y)
			if seen.has(start) or not zone.tile_id_at(start) in BUILDINGS:
				continue
			var cells: Array[Vector2i] = [start]
			seen[start] = true
			var i := 0
			var house := true
			while i < cells.size():
				var c := cells[i]
				i += 1
				house = house and not zone.tile_id_at(c) in ["church", "winery"]
				for d in ZoneData.NEIGHBOURS_4:
					if zone.tile_id_at(c + d) in BUILDINGS and not seen.has(c + d):
						seen[c + d] = true
						cells.append(c + d)
			if not house:
				continue
			var tops := cells.filter(func(c: Vector2i) -> bool:
				return zone.tile_id_at(c) == "house" and not zone.tile_id_at(c + Vector2i.UP) in BUILDINGS \
					and zone.tile_id_at(c + Vector2i.DOWN) in BUILDINGS and zone.tile_id_at(c + Vector2i(0, 2)) in BUILDINGS)
			if tops.is_empty():
				continue
			tops.sort()
			var picks := [tops[tops.size() / 4]]
			if tops.size() >= 8:
				picks.append(tops[tops.size() * 3 / 4])
			for c: Vector2i in picks:
				out.append((Vector2(c) + Vector2(0.5, 0.25)) * ts)
	return out


func _is_building(c: Vector2i) -> bool:
	return _zone.tile_id_at(c) in BUILDINGS


func _ground(c: Vector2i) -> Array:
	var t := _zone.tile_id_at(c)
	if t == "prop" and _floors.has(c):
		return GROUND.get(_floors[c], PLAIN)
	if t in ["lamp", "prop"]:
		t = "paving" if _zone.tile_id_at(c + Vector2i.LEFT) == "paving" else ""
	return GROUND.get(t, PLAIN)


func _draw() -> void:
	for y in _zone.height:
		var x := 0
		while x < _zone.width:
			var g := _ground(Vector2i(x, y))
			var n := 1
			while x + n < _zone.width and _ground(Vector2i(x + n, y)) == g:
				n += 1
			_fill(g[0], Rect2(x * _ts, y * _ts, n * _ts, _ts), g[1])
			x += n
	var seen := {}
	for y in _zone.height:
		for x in _zone.width:
			var c := Vector2i(x, y)
			_markings(c)
			if _is_building(c) and not seen.has(c):
				_building(c, seen)
	for at in chimneys(_zone, _ts):
		draw_rect(Rect2(at + Vector2(-4, -1), Vector2(8, 11)), Color("#2a1712"))
		draw_rect(Rect2(at + Vector2(-3, 3), Vector2(6, 6)), Color("#a8624a"))
		draw_rect(Rect2(at + Vector2(1, 3), Vector2(2, 6)), Color("#7d4436"))
		draw_rect(Rect2(at + Vector2(-3, 0), Vector2(6, 2)), Color("#d9c3a6"))


## A repeated picture, aligned to the map so neighbours join up.
func _fill(pic: String, r: Rect2, tint: Color) -> void:
	draw_texture_rect_region(_tex[pic], r, Rect2(r.position / PX, r.size / PX), tint)


## White lines: parking bays and the edge of the football pitch.
func _markings(c: Vector2i) -> void:
	var t := _zone.tile_id_at(c)
	var at := Vector2(c) * _ts
	if t in ["parking", "car"] and c.y % 3 != 2 and c.x % 2 == 1:
		draw_rect(Rect2(at, Vector2(1, _ts)), Color(1, 1, 1, 0.6))
	elif t == "pitch":
		for d in ZoneData.NEIGHBOURS_4:
			if _zone.tile_id_at(c + d) == "pitch":
				continue
			var far := _ts - 3.0
			var line := Rect2(at.x + (far if d.x > 0 else 2.0), at.y, 1, _ts) if d.x != 0 else Rect2(at.x, at.y + (far if d.y > 0 else 2.0), _ts, 1)
			draw_rect(line, Color(1, 1, 1, 0.75))


## One building: roof over its cells, a front with windows along every edge
## that looks down the map, its doors.
func _building(start: Vector2i, seen: Dictionary) -> void:
	var cells: Array[Vector2i] = [start]
	seen[start] = true
	var i := 0
	var kind := "house"
	while i < cells.size():
		var c := cells[i]
		i += 1
		if _zone.tile_id_at(c) in ["church", "winery"]:
			kind = _zone.tile_id_at(c)
		for d in ZoneData.NEIGHBOURS_4:
			if _is_building(c + d) and not seen.has(c + d):
				seen[c + d] = true
				cells.append(c + d)
	var wall: Color = STONE if kind == "church" else WALL_TINTS[(start.x * 7 + start.y * 3) % WALL_TINTS.size()]
	var roof := Color(0.8, 0.74, 0.78) if kind != "house" else Color.WHITE
	for c in cells:
		_fill("roof", Rect2(Vector2(c) * _ts, Vector2(_ts, _ts)), roof)
	# The far slope of the roof is in shade: top half of each column.
	for c in cells:
		if not _is_building(c + Vector2i.UP):
			var h := 1
			while _is_building(c + Vector2i(0, h)):
				h += 1
			draw_rect(Rect2(Vector2(c) * _ts, Vector2(_ts, maxf(0.0, floorf((h * _ts - FRONT) / 2.0)))), Color(0.2, 0.05, 0.1, 0.22))
	for c in cells:
		if not _faces_down(c) or _faces_down(c + Vector2i.LEFT):
			continue
		var n := 1
		while _faces_down(c + Vector2i(n, 0)):
			n += 1
		_front(c, n, wall, kind)
	for c in cells:
		var at := Vector2(c) * _ts
		if not _is_building(c + Vector2i.UP):
			draw_rect(Rect2(at, Vector2(_ts, 1)), LINE)
		if not _is_building(c + Vector2i.DOWN):
			draw_rect(Rect2(at + Vector2(0, _ts - 1), Vector2(_ts, 1)), LINE)
		if not _is_building(c + Vector2i.LEFT):
			draw_rect(Rect2(at, Vector2(1, _ts)), LINE)
		if not _is_building(c + Vector2i.RIGHT):
			draw_rect(Rect2(at + Vector2(_ts - 1, 0), Vector2(1, _ts)), LINE)
	for c in cells:
		if _zone.tile_id_at(c) in DOORS:
			_door(c, wall, kind)


func _faces_down(c: Vector2i) -> bool:
	return _is_building(c) and not _is_building(c + Vector2i.DOWN)


func _front(c: Vector2i, n: int, wall: Color, kind: String) -> void:
	var bottom := (c.y + 1) * _ts
	var top := bottom - FRONT
	var r := Rect2(c.x * _ts, top, n * _ts, FRONT)
	draw_texture_rect_region(_tex["house_wall"], r, Rect2(1, 1, 2, 2), wall)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), LINE)
	draw_rect(Rect2(r.position + Vector2(0, 2), Vector2(r.size.x, 2)), Color(0, 0, 0, 0.18))
	draw_rect(Rect2(r.position.x, bottom - 4, r.size.x, 4), Color(0.35, 0.25, 0.2, 0.35))
	if kind == "church":
		return
	# Windows share the wall on each side of a door.
	var from := 0
	for i in n + 1:
		if i < n and not _zone.tile_id_at(c + Vector2i(i, 0)) in DOORS:
			continue
		var w := (i - from) * _ts
		var count := int(w / 24.0)
		for k in count:
			var mid := (c.x + from) * _ts + w * (k + 0.5) / count
			var size := WINDOW.size * PX
			draw_texture_rect_region(_tex["house_wall"], Rect2(Vector2(roundf(mid - size.x / 2.0), top + 5.0), size), WINDOW, wall)
		from = i + 1


func _door(c: Vector2i, wall: Color, kind: String) -> void:
	var at := Vector2(c) * _ts
	var tint := Color(0.7, 0.7, 0.75) if _zone.tile_id_at(c) == "door_closed" else Color.WHITE
	if _faces_down(c):
		if kind == "church":
			var t: Texture2D = _tex["church_front"]
			draw_texture_rect(t, Rect2(Vector2(at.x + (_ts - t.get_width()) / 2.0, at.y + _ts - t.get_height()), t.get_size()), false)
		else:
			draw_texture_rect(_tex["door"], Rect2(at + Vector2(0, -4), Vector2(_ts, _ts + 4)), false, tint)
		return
	if _is_building(c + Vector2i.UP):
		# An entrance on the left or right side.
		var side: Texture2D = _tex["door_side"]
		var size := side.get_size() * 0.45
		var right := not _is_building(c + Vector2i.RIGHT)
		var x := at.x + (_ts - size.x + 5.0 if right else -5.0)
		draw_texture_rect(side, Rect2(x, at.y + _ts - size.y, size.x if right else -size.x, size.y), false, tint)
		return
	if kind == "winery":
		draw_texture_rect(_tex["winery_door"], Rect2(at + Vector2(-2, -4), Vector2(20, 20)), false)
		return
	# An entrance on the far side: a small porch over its cell.
	draw_texture_rect_region(_tex["house_wall"], Rect2(at, Vector2(_ts, _ts)), Rect2(1, 1, 2, 2), wall)
	draw_texture_rect(_tex["door"], Rect2(at + Vector2(1.5, 2), Vector2(13, _ts - 2)), false, tint)
	draw_rect(Rect2(at, Vector2(_ts, _ts)), LINE, false, 1.0)


## Nodes for the tall things, placed at the middle of their row like people.
func standing() -> Array[Node2D]:
	var out: Array[Node2D] = []
	var parked := 0
	for y in _zone.height:
		var x := 0
		while x < _zone.width:
			var c := Vector2i(x, y)
			var t := _zone.tile_id_at(c)
			var n := 1
			match t:
				"tree":
					out.append(_prop("tree", c, 26.0))
				"lamp":
					out.append(_prop("lamp_post", c, 11.0))
				"car":
					var model := PARKED[parked % PARKED.size()]
					n = 4 if model == "truck" else 2
					var kind := "taxi"
					if model == "":
						kind = CARS[(day * 3 + parked) % CARS.size()]
						model = "car_%s_%s" % [kind, "front" if (day + parked) % 2 == 0 else "back"]
					var car := _prop(model, c, (TRUCK_LENGTH if model == "truck" else float(CAR_WIDTH[kind])) * METRE)
					if model == "taxi_back":
						car.name = "ParkedTaxi"
					car.position.x += _ts * (n - 1) / 2.0
					out.append(car)
					parked += 1
				"fountain":
					out.append(_prop("fountain", c, 28.0))
				"bench":
					out.append(_prop("bench", c, 24.0))
				"sign":
					out.append(_sign(c))
				"hedge", "vineyard":
					while _zone.tile_id_at(Vector2i(x + n, y)) == t:
						n += 1
					out.append(_row(c, n, t == "vineyard"))
			x += n
	return out


func _prop(pic: String, c: Vector2i, w: float) -> Node2D:
	var s := Sprite2D.new()
	s.texture = _tex[pic]
	s.centered = false
	var k := w / s.texture.get_width()
	s.scale = Vector2(k, k)
	s.position = (Vector2(c) + Vector2(0.5, 0.5)) * _ts
	s.offset = Vector2(-s.texture.get_width() / 2.0, _ts / 2.0 / k - s.texture.get_height())
	return s


func _sign(c: Vector2i) -> Node2D:
	var s := Node2D.new()
	s.position = (Vector2(c) + Vector2(0.5, 0.5)) * _ts
	s.draw.connect(func() -> void:
		s.draw_rect(Rect2(-1, -6, 2, 13), Color("#5a3a24"))
		s.draw_rect(Rect2(-7, -11, 14, 8), Color("#3a2418"))
		s.draw_rect(Rect2(-6, -10, 12, 6), Color("#e0c070"))
		s.draw_rect(Rect2(-4, -8, 8, 1), Color("#5a3a24"))
		s.draw_rect(Rect2(-4, -6, 6, 1), Color("#5a3a24")))
	return s


## A row of hedge `n` cells long. Two copies, one higher, close the
## gaps in a column; vines have their own picture, one copy.
func _row(c: Vector2i, n: int, vines: bool) -> Node2D:
	var s := Node2D.new()
	s.position = Vector2(c.x * _ts, (c.y + 0.5) * _ts)
	var t: Texture2D = _tex["vine" if vines else "hedge"]
	var w := n * _ts
	var count := maxi(1, roundi(w / (t.get_width() * PX)))
	var h := t.get_height() * PX
	var low := _ts / 2.0 - h
	s.draw.connect(func() -> void:
		for lift: float in ([0.0] if vines else [7.0, 0.0]):
			for i in count:
				s.draw_texture_rect(t, Rect2(w * i / count, low - lift, w / count, h), false))
	return s
