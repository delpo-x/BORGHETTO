extends RefCounted
## Builds a TileSet with procedural placeholder art (D-008) from a TileCatalog:
## one atlas row, one tile per catalog entry, square collision on solid tiles.
## Final art will replace the texture without touching the zone data.

const TileCatalog := preload("res://scripts/world/tile_catalog.gd")
const SOURCE_ID := 0
const PHYSICS_LAYER := 0


static func build(catalog: TileCatalog) -> TileSet:
	var ts: int = catalog.tile_size
	var count: int = catalog.size()
	var img := Image.create(ts * count, ts, false, Image.FORMAT_RGBA8)
	for i in count:
		_paint(img, i * ts, ts, catalog.get_tile(i))
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(ts, ts)
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(PHYSICS_LAYER, 1)
	var source := TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(img)
	source.texture_region_size = Vector2i(ts, ts)
	tile_set.add_source(source, SOURCE_ID)
	var h := ts / 2.0
	var square := PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	for i in count:
		var coords := Vector2i(i, 0)
		source.create_tile(coords)
		if catalog.is_solid_index(i):
			var td := source.get_tile_data(coords, 0)
			td.add_collision_polygon(PHYSICS_LAYER)
			td.set_collision_polygon_points(PHYSICS_LAYER, 0, square)
	return tile_set


static func _paint(img: Image, ox: int, ts: int, tile: Dictionary) -> void:
	var base: Color = tile["color"]
	var accent: Color = tile["accent"]
	var dark := base.darkened(0.18)
	img.fill_rect(Rect2i(ox, 0, ts, ts), base)
	match str(tile["pattern"]):
		"dots":
			for p: Vector2i in [Vector2i(3, 4), Vector2i(10, 2), Vector2i(6, 11), Vector2i(13, 9), Vector2i(1, 14)]:
				img.set_pixel(ox + p.x * ts / 16, p.y * ts / 16, dark)
		"stripes_h":
			for y in range(0, ts, 4):
				img.fill_rect(Rect2i(ox, y, ts, 1), dark)
		"stripes_v":
			for x in range(0, ts, 4):
				img.fill_rect(Rect2i(ox + x, 0, 1, ts), dark)
		"grid":
			img.fill_rect(Rect2i(ox, 0, ts, 1), dark)
			img.fill_rect(Rect2i(ox, 0, 1, ts), dark)
		"border":
			var edge := base.darkened(0.4)
			img.fill_rect(Rect2i(ox, 0, ts, 1), edge)
			img.fill_rect(Rect2i(ox, ts - 1, ts, 1), edge)
			img.fill_rect(Rect2i(ox, 0, 1, ts), edge)
			img.fill_rect(Rect2i(ox + ts - 1, 0, 1, ts), edge)
		"circle":
			var c := Vector2(ts / 2.0 - 0.5, ts / 2.0 - 0.5)
			var r := ts * 0.42
			for y in ts:
				for x in ts:
					var d := Vector2(x, y).distance_to(c)
					if d <= r:
						img.set_pixel(ox + x, y, accent if d < r - 1.2 else accent.darkened(0.35))
		_:
			pass
