extends Node2D
## Visual and collision representation of the current zone. Rebuilt on each
## zone change; the logical state of other zones lives in data, not here
## (GDD §6.2: interiors are instantiated only when needed).

const ZoneData := preload("res://scripts/world/zone_data.gd")
const TilesetBuilder := preload("res://scripts/world/tileset_builder.gd")
const StreetView := preload("res://scripts/world/street_view.gd")
const AnimalView := preload("res://scripts/world/animal_view.gd")
const FURNITURE_DIR := "res://assets/sprites/furniture"
## World pixels per picture pixel on floors and walls.
const SURFACE_SCALE := 0.5
const BOUND_THICKNESS := 64.0

var layer: TileMapLayer


func build(zone: ZoneData, tile_set: TileSet, tile_size: int) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	layer = TileMapLayer.new()
	layer.name = "Tiles"
	layer.tile_set = tile_set
	layer.z_index = -2
	add_child(layer)
	for y in zone.height:
		for x in zone.width:
			var cell := Vector2i(x, y)
			layer.set_cell(cell, TilesetBuilder.SOURCE_ID, Vector2i(zone.tile_index_at(cell), 0))
	# Everything flat goes here: over the tiles, under people, not sorted by y.
	var ground := Node2D.new()
	ground.name = "Ground"
	ground.z_index = -1
	add_child(ground)
	_add_furniture(zone, tile_set, tile_size, ground)
	if zone.kind == "exterior":
		var street := StreetView.new()
		street.setup(zone, tile_size)
		ground.add_child(street)
		for n in street.standing():
			add_child(n)
	for a: Dictionary in zone.animals:
		var animal := AnimalView.new()
		animal.setup(a, zone, tile_size)
		add_child(animal)
	_add_bounds(Vector2(zone.width, zone.height) * tile_size)


## Pictures over the furniture cells (D-115): bare floor below, then the
## sprite, as wide as its cells and standing on their bottom edge. People and
## furniture are sorted by y, so who stands behind is hidden.
func _add_furniture(zone: ZoneData, tile_set: TileSet, tile_size: int, ground: Node2D) -> void:
	var under := TileMapLayer.new()
	under.name = "FurnitureFloor"
	under.tile_set = tile_set
	under.collision_enabled = false
	ground.add_child(under)
	_add_surfaces(zone, tile_size, ground)
	for f: Dictionary in zone.furniture:
		var rect: Rect2i = f["rect"]
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				under.set_cell(Vector2i(x, y), TilesetBuilder.SOURCE_ID, Vector2i(int(f["floor"]), 0))
		for i: int in f["repeat"]:
			var s := Sprite2D.new()
			s.texture = load("%s/%s.png" % [FURNITURE_DIR, f["sprite"]])
			s.centered = false
			s.flip_h = f["flip"]
			var part_w: float = float(rect.size.x * tile_size) / f["repeat"]
			var w: float = f["width"] if f["width"] > 0.0 else part_w
			var left := rect.position.x * tile_size + part_w * i + (part_w - w) / 2.0
			var k := w / s.texture.get_width()
			s.scale = Vector2(k, k)
			if f["flat"]:
				var spare := rect.size.y * tile_size - s.texture.get_height() * k
				s.position = Vector2(left, rect.position.y * tile_size + spare / 2.0)
				ground.add_child(s)
				continue
			var half := tile_size / 2.0
			s.position = Vector2(left, rect.end.y * tile_size - half)
			s.offset = Vector2(0.0, (half - f["lift"]) / k - s.texture.get_height())
			if f["seat"] == "back":   # seen from behind: it covers who sits there
				s.position.y += 1.0
				s.offset.y -= 1.0 / k
			add_child(s)


## Drawn floor and walls (D-116). The floor picture repeats across the room;
## a wall shows its front where the room lies below it, its top elsewhere.
## Doors keep their tile unless the zone names a door picture.
func _add_surfaces(zone: ZoneData, tile_size: int, ground: Node2D) -> void:
	if zone.surfaces.is_empty():
		return
	var floors: Dictionary = zone.surfaces.get("floors", {})
	var under := {}   # furniture cell -> tile id of its floor
	for f: Dictionary in zone.furniture:
		for y in range(f["rect"].position.y, f["rect"].end.y):
			for x in range(f["rect"].position.x, f["rect"].end.x):
				under[Vector2i(x, y)] = zone.id_of(f["floor"])
	for y in zone.height:
		for x in zone.width:
			var cell := Vector2i(x, y)
			if not zone.door_at(cell).is_empty():
				if zone.surfaces.has("door"):
					var d := Sprite2D.new()
					d.texture = load("%s/%s.png" % [FURNITURE_DIR, zone.surfaces["door"]])
					d.centered = false
					d.scale = Vector2(tile_size, tile_size) / d.texture.get_size()
					d.position = Vector2(cell * tile_size)
					ground.add_child(d)
				continue
			var picture: String = floors.get(under.get(cell, zone.tile_id_at(cell)), zone.surfaces["floor"])
			if zone.tile_index_at(cell) == zone.wall_index:
				var below := zone.tile_index_at(cell + Vector2i.DOWN)
				picture = zone.surfaces["wall_top" if below == -1 or below == zone.wall_index else "wall"]
			var s := Sprite2D.new()
			s.texture = load("%s/%s.png" % [FURNITURE_DIR, picture])
			s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
			s.centered = false
			s.region_enabled = true
			s.region_rect = Rect2(Vector2(cell * tile_size) / SURFACE_SCALE, Vector2(tile_size, tile_size) / SURFACE_SCALE)
			s.scale = Vector2(SURFACE_SCALE, SURFACE_SCALE)
			s.position = Vector2(cell * tile_size)
			ground.add_child(s)


## What stands on each pair of feast cells, in order (D-138).
const FEAST: PackedStringArray = ["market_stall", "market_stall", "stage", "party_table"]


## Things that come and go (D-138): [{sprite, cell, width, lift}], not solid.
func set_props(props: Array, tile_size: int) -> void:
	for c in get_children():
		if c.is_in_group("prop"):
			remove_child(c)
			c.queue_free()
	for p: Dictionary in props:
		var s := Sprite2D.new()
		s.add_to_group("prop")
		s.texture = load("%s/%s.png" % [FURNITURE_DIR, p["sprite"]])
		s.centered = false
		var k: float = p["width"] / s.texture.get_width()
		s.scale = Vector2(k, k)
		s.position = (Vector2(p["cell"]) + Vector2(0.5, 0.5)) * tile_size
		s.offset = Vector2(-s.texture.get_width() / 2.0, (tile_size / 2.0 - p.get("lift", 0.0)) / k - s.texture.get_height())
		if p.get("lift", 0.0) > 0.0:   # on top of the furniture of its cell
			s.position.y += 1.0
			s.offset.y -= 1.0 / k
		add_child(s)
		if p.get("solid", false):
			var body := StaticBody2D.new()
			body.add_to_group("prop")
			body.position = s.position
			var box := RectangleShape2D.new()
			box.size = Vector2(tile_size, tile_size)
			var shape := CollisionShape2D.new()
			shape.shape = box
			body.add_child(shape)
			add_child(body)


## The stalls of a feast (D-124): a picture and a solid box every two cells.
func set_stalls(cells: Array[Vector2i], tile_size: int) -> void:
	for c in get_children():
		if c.is_in_group("stall"):
			remove_child(c)
			c.queue_free()
	for i in range(0, cells.size(), 2):
		var body := StaticBody2D.new()
		body.add_to_group("stall")
		body.position = (Vector2(cells[i]) + Vector2(1.0, 0.5)) * tile_size
		var box := RectangleShape2D.new()
		box.size = Vector2(tile_size * 2, tile_size)
		var shape := CollisionShape2D.new()
		shape.shape = box
		body.add_child(shape)
		var s := Sprite2D.new()
		s.texture = load("%s/%s.png" % [FURNITURE_DIR, FEAST[i / 2 % FEAST.size()]])
		s.centered = false
		var k := 36.0 / s.texture.get_width()
		s.scale = Vector2(k, k)
		s.position = Vector2(-18.0, tile_size / 2.0 - s.texture.get_height() * k)
		body.add_child(s)
		add_child(body)


## Paintings on the top wall, one per column of `cells` (D-175).
func set_paintings(pictures: Array, cells: Array, tile_size: int) -> void:
	for c in get_children():
		if c.is_in_group("painting"):
			remove_child(c)
			c.queue_free()
	for i in mini(pictures.size(), cells.size()):
		var s := Sprite2D.new()
		s.add_to_group("painting")
		s.texture = pictures[i]
		s.scale = Vector2(0.5, 0.5)
		s.position = Vector2(float(cells[i]) + 0.5, 0.5) * tile_size
		add_child(s)


## A protected animal (D-126): its picture if there is one, else a closed
## crate. "" takes it away.
func set_crate(animal: String, cell: Vector2i, tile_size: int) -> void:
	for c in get_children():
		if c.is_in_group("crate"):
			remove_child(c)
			c.queue_free()
	if animal == "":
		return
	var n := Node2D.new()
	n.add_to_group("crate")
	n.position = (Vector2(cell) + Vector2(0.5, 0.5)) * tile_size
	var path := "%s/%s.png" % [FURNITURE_DIR, animal]
	if ResourceLoader.exists(path):
		var s := Sprite2D.new()
		s.texture = load(path)
		s.centered = false
		s.offset = Vector2(-floorf(s.texture.get_width() / 2.0), tile_size / 2.0 - 1.0 - s.texture.get_height())
		n.add_child(s)
	else:
		var s := Sprite2D.new()
		s.texture = load(FURNITURE_DIR + "/crate.png")
		s.scale = Vector2(0.5, 0.5)
		n.add_child(s)
	add_child(n)


## Invisible walls just outside the map edges.
func _add_bounds(size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.name = "Bounds"
	var t := BOUND_THICKNESS
	for r: Rect2 in [Rect2(-t, -t, size.x + 2 * t, t), Rect2(-t, size.y, size.x + 2 * t, t),
			Rect2(-t, 0, t, size.y), Rect2(size.x, 0, t, size.y)]:
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = r.size
		shape.shape = rect
		shape.position = r.get_center()
		body.add_child(shape)
	add_child(body)
