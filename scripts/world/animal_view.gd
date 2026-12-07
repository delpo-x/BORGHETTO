extends Sprite2D
## A cat or a dog that strolls around its home cell and sits down (D-125).
## Only scenery: no collision, no state in the save, nobody owns it. With
## reduced motion it stays seated.

const ZoneData := preload("res://scripts/world/zone_data.gd")
const A11y := preload("res://scripts/ui/a11y.gd")
const DIR := "res://assets/sprites/furniture/"
const SPEED := 16.0   # px/s

var cell := Vector2i.ZERO
var _home := Vector2i.ZERO
var _range := 0
var _zone: ZoneData
var _tile_size := 16
var _stand: Texture2D
var _sit: Texture2D
var _steps_left := 0
var _rest := 0.0


func setup(a: Dictionary, zone: ZoneData, tile_size: int) -> void:
	_zone = zone
	_tile_size = tile_size
	_home = a["cell"]
	_range = a["range"]
	cell = _home
	_stand = load(DIR + picture(a["kind"], a["coat"], false))
	_sit = load(DIR + picture(a["kind"], a["coat"], true))
	centered = false
	position = _center(cell)
	_sit_down()


static func picture(kind: String, coat: String, sitting: bool) -> String:
	return kind + ("_sit" if sitting else "") + ("_" + coat if coat != "" else "") + ".png"


## Cells next to the animal where it may go: near home, off the road and
## not on a doorstep.
func next_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in ZoneData.NEIGHBOURS_4:
		var c := cell + d
		var far := (c - _home).abs()
		if maxi(far.x, far.y) <= _range and _zone.is_walkable(c) and _zone.tile_id_at(c) != "road" and _zone.door_at(c).is_empty():
			out.append(c)
	return out


func _process(delta: float) -> void:
	if A11y.reduce_motion():
		if texture != _sit:
			_sit_down()
		return
	if _rest > 0.0:
		_rest -= delta
		if _rest <= 0.0:
			_steps_left = randi_range(1, 5)
		return
	var to := _center(cell)
	if position != to:
		_show(_stand)
		position = position.move_toward(to, SPEED * delta)
		return
	var options := next_cells()
	if _steps_left <= 0 or options.is_empty():
		_sit_down()
		return
	_steps_left -= 1
	var next: Vector2i = options.pick_random()
	if next.x != cell.x:
		flip_h = next.x < cell.x
	cell = next


func _sit_down() -> void:
	_rest = randf_range(4.0, 15.0)
	_show(_sit)


## The paws stand near the bottom of the cell, the node is at its middle.
func _show(t: Texture2D) -> void:
	texture = t
	offset = Vector2(-floorf(t.get_width() / 2.0), _tile_size / 2.0 - 1.0 - t.get_height())


func _center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * _tile_size
