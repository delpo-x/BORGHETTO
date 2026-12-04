extends RefCounted
## Walking paths on the tile grid of one zone (AStarGrid2D, no diagonals).
## Built once per zone; solid tiles are walls, doors are walkable. Pure
## logic: the same zone always gives the same path.

const ZoneData := preload("res://scripts/world/zone_data.gd")

var _grid := AStarGrid2D.new()


func _init(zone: ZoneData) -> void:
	_grid.region = Rect2i(0, 0, zone.width, zone.height)
	_grid.cell_size = Vector2.ONE
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	_grid.update()
	for y in zone.height:
		for x in zone.width:
			var c := Vector2i(x, y)
			if not zone.is_walkable(c):
				_grid.set_point_solid(c, true)


## Cells from `from` to `to`, both included; empty when there is no path.
## A start or end on a solid cell (a closed door in a wall) is allowed: the
## villager steps in or out of it.
func path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not _grid.is_in_boundsv(from) or not _grid.is_in_boundsv(to):
		return out
	var solid_from := _grid.is_point_solid(from)
	var solid_to := _grid.is_point_solid(to)
	_grid.set_point_solid(from, false)
	_grid.set_point_solid(to, false)
	for c in _grid.get_id_path(from, to):
		out.append(c)
	_grid.set_point_solid(from, solid_from)
	_grid.set_point_solid(to, solid_to)
	return out
