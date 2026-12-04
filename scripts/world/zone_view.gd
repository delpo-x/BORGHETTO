extends Node2D
## Visual and collision representation of the current zone. Rebuilt on each
## zone change; the logical state of other zones lives in data, not here
## (GDD §6.2: interiors are instantiated only when needed).

const ZoneData := preload("res://scripts/world/zone_data.gd")
const TilesetBuilder := preload("res://scripts/world/tileset_builder.gd")
const BOUND_THICKNESS := 64.0

var layer: TileMapLayer


func build(zone: ZoneData, tile_set: TileSet, tile_size: int) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	layer = TileMapLayer.new()
	layer.name = "Tiles"
	layer.tile_set = tile_set
	add_child(layer)
	for y in zone.height:
		for x in zone.width:
			var cell := Vector2i(x, y)
			layer.set_cell(cell, TilesetBuilder.SOURCE_ID, Vector2i(zone.tile_index_at(cell), 0))
	_add_bounds(Vector2(zone.width, zone.height) * tile_size)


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
