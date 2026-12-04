extends "res://tests/framework/test_case.gd"
## D-044: villagers avoid each other in the street.

const Crowd := preload("res://scripts/npc/crowd.gd")
const NpcView := preload("res://scripts/npc/npc_view.gd")

var c: RefCounted


func before_each() -> void:
	c = Crowd.new()
	c.load_default()


func _w(id: String, pos: Vector2, dir: Vector2) -> Dictionary:
	return {"id": id, "pos": pos, "dir": dir}


func test_data_loads() -> void:
	assert_true(c.errors.is_empty(), ", ".join(c.errors))


func test_oncoming_both_keep_right() -> void:
	var s: Dictionary = c.steer([_w("a", Vector2(0, 0), Vector2.RIGHT), _w("b", Vector2(16, 0), Vector2.LEFT)])
	assert_eq(s["a"]["side"], Vector2(0, 6), "verso est la destra è a sud")
	assert_eq(s["b"]["side"], Vector2(0, -6), "verso ovest la destra è a nord")
	assert_true((s["a"]["side"] - s["b"]["side"]).length() >= 12.0, "si incrociano senza toccarsi")
	assert_false(s["a"]["wait"])


func test_standing_villager_is_walked_around() -> void:
	var s: Dictionary = c.steer([_w("a", Vector2(0, 0), Vector2.DOWN), _w("b", Vector2(0, 16), Vector2.ZERO)])
	assert_eq(s["a"]["side"], Vector2(-6, 0))
	assert_false(s.has("b"), "chi sta fermo non si sposta")


func test_follower_waits_and_nobody_else_reacts() -> void:
	var s: Dictionary = c.steer([_w("a", Vector2(0, 0), Vector2.RIGHT), _w("b", Vector2(8, 0), Vector2.RIGHT),
		_w("far", Vector2(0, 40), Vector2.LEFT), _w("behind", Vector2(-20, 0), Vector2.LEFT)])
	assert_true(s["a"]["wait"], "troppo vicino a chi va nello stesso verso")
	assert_false(s["b"]["wait"])
	assert_eq(s["far"]["side"], Vector2.ZERO, "fuori corsia")
	assert_eq(s["behind"]["side"], Vector2.ZERO, "si sta allontanando")


func test_view_shifts_but_keeps_its_path() -> void:
	var v := NpcView.new()
	v.setup({"id": "npc_001", "age": 30})
	var pts: Array[Vector2] = [Vector2(100, 0)]
	v.walk(pts, false)
	assert_eq(v.heading(), Vector2.RIGHT)
	v.side_target = Vector2(0, 6)
	v.step(1.0)
	assert_eq(v.position, Vector2(40, 0), "la posizione resta sulla strada")
	assert_eq(v.side(), Vector2(0, 6))
	v.waiting = true
	v.step(1.0)
	assert_eq(v.position, Vector2(40, 0), "aspetta")
	v.free()
