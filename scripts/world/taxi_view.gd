extends Node2D
## The town taxi on the move (D-140): from its parking place to the passenger,
## to the destination and back. It keeps to the roads as far as it can. Like
## villagers it has no collision, so it can never trap the player.

signal at_pickup
signal at_drop
signal back

const ZoneData := preload("res://scripts/world/zone_data.gd")
const DIR := "res://assets/sprites/furniture/"
const SPEED := 110.0
const WIDTH := {"taxi": 62.0, "taxi_front": 25.0, "taxi_back": 25.0}   # 4.4 m long, 1.8 m wide (D-141)
## Cost of driving over a tile; the car never drives over the others.
const COST := {"road": 1.0, "parking": 2.0, "paving": 8.0, "grass": 14.0}
const ROADS: PackedStringArray = ["road", "parking"]

var ready_to_go := false     # the passenger is on board
var _legs: Array = []        # three paths of points: to the passenger, to the stop, home
var _leg := 0
var _arrived := false
var _sprite := Sprite2D.new()


## Roads of `zone` as a graph for cars.
static func roads(zone: ZoneData) -> AStarGrid2D:
	var g := AStarGrid2D.new()
	g.region = Rect2i(0, 0, zone.width, zone.height)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	g.update()
	for y in zone.height:
		for x in zone.width:
			var c := Vector2i(x, y)
			var t := zone.tile_id_at(c)
			if zone.is_walkable(c) and COST.has(t):
				g.set_point_weight_scale(c, COST[t])
			else:
				g.set_point_solid(c, true)
	return g


## The road or parking cell nearest to `cell`.
static func stop_near(zone: ZoneData, cell: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	for y in zone.height:
		for x in zone.width:
			var c := Vector2i(x, y)
			if zone.tile_id_at(c) in ROADS and zone.is_walkable(c) and (best.x < 0 or (c - cell).length_squared() < (best - cell).length_squared()):
				best = c
	return best


## False when the roads do not connect the stops.
func setup(zone: ZoneData, tile_size: int, park: Vector2i, pickup: Vector2i, drop: Vector2i) -> bool:
	var g := roads(zone)
	for leg: Array in [[park, pickup], [pickup, drop], [drop, park]]:
		var points: Array[Vector2] = []
		for c in g.get_id_path(leg[0], leg[1]):
			points.append((Vector2(c) + Vector2(0.5, 0.5)) * tile_size)
		if points.is_empty():
			return false
		_legs.append(points)
	position = _legs[0][0]
	add_child(_sprite)
	_sprite.centered = false
	_face(Vector2.RIGHT)
	return true


func _face(way: Vector2) -> void:
	var pic := "taxi" if absf(way.x) >= absf(way.y) else ("taxi_front" if way.y > 0.0 else "taxi_back")
	_sprite.texture = load(DIR + pic + ".png")
	var size := _sprite.texture.get_size()
	var k: float = WIDTH[pic] / size.x
	_sprite.scale = Vector2(k, k)
	_sprite.offset = Vector2(-size.x / 2.0, 8.0 / k - size.y)
	_sprite.flip_h = pic == "taxi" and way.x < 0.0


func _process(delta: float) -> void:
	step(delta)


## Public so tests can drive it without a frame loop.
func step(delta: float) -> void:
	if _leg >= _legs.size() or (_leg == 1 and not ready_to_go):
		return
	var path: Array = _legs[_leg]
	var budget := SPEED * delta
	while budget > 0.0 and not path.is_empty():
		var d := position.distance_to(path[0])
		if d <= budget:
			position = path.pop_front()
			budget -= d
		else:
			_face(path[0] - position)
			position = position.move_toward(path[0], budget)
			budget = 0.0
	if path.is_empty():
		_leg += 1
		[at_pickup, at_drop, back][_leg - 1].emit()
