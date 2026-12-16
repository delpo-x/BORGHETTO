extends "res://tests/framework/test_case.gd"
## Who answers the action button: in front first, then on the same cell.

const World := preload("res://scripts/world/world.gd")
const PlayerScript := preload("res://scripts/world/player.gd")
const NpcView := preload("res://scripts/npc/npc_view.gd")
const WorldDataScript := preload("res://scripts/world/world_data.gd")
const HERE := Vector2i(10, 10)

var w: Node


func before_each() -> void:
	w = World.new()
	w.data = WorldDataScript.new()
	w.data.load_all()
	w.current_zone = w.data.zones["ext_borghetto"]
	w._player = PlayerScript.new()
	w.place_player(HERE)


func _done() -> void:
	for v in w._views.values():
		v.free()
	w._player.free()
	w.free()


func _stand(id: String, cell: Vector2i, off := Vector2.ZERO) -> void:
	var v := NpcView.new()
	v.npc_id = id
	v.position = w.cell_center(cell) + off
	w._views[id] = v
	w.people_by_id[id] = {"id": id, "first_name": "Ada", "surname": id, "age": 40, "job": ""}


func _focus(way: Vector2i) -> String:
	w._player.facing = way
	return str(w._npc_focus(HERE).get("id", ""))


func test_front_wins_in_any_order_and_direction() -> void:
	for way: Vector2i in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
		for same_first: bool in [true, false]:
			_stand("a", HERE if same_first else HERE + way)
			_stand("b", HERE + way if same_first else HERE)
			assert_eq(_focus(way), "b" if same_first else "a")
			_done()
			before_each()
	_done()


func test_same_cell_is_still_reachable() -> void:
	_stand("a", HERE)
	assert_eq(_focus(Vector2i.UP), "a")
	_done()


func test_nearest_of_two_in_the_same_cell() -> void:
	_stand("far", HERE + Vector2i.RIGHT, Vector2(6, 0))
	_stand("near", HERE + Vector2i.RIGHT, Vector2(-6, 0))
	assert_eq(_focus(Vector2i.RIGHT), "near")
	_done()


func test_nobody_beside_or_behind() -> void:
	_stand("a", HERE + Vector2i.LEFT)
	_stand("b", HERE + Vector2i.RIGHT * 2)
	assert_eq(_focus(Vector2i.RIGHT), "")
	_done()


func test_a_crowd_does_not_hide_the_counter() -> void:
	w.current_zone = w.data.zones["int_bar_campanile"]
	var counter: Vector2i = Vector2i.ZERO
	for it: Dictionary in w.current_zone.interactables:
		if it["id"] == "bar_counter":
			counter = it["cell"]
	var here := counter + Vector2i.UP
	w.place_player(here)
	_stand("a", here)
	w._player.facing = Vector2i.DOWN
	assert_true(w._npc_focus(here).is_empty(), "davanti al bancone si ordina")
	w._player.facing = Vector2i.UP
	assert_eq(str(w._npc_focus(here).get("id", "")), "a", "girandosi si parla")
	_done()
