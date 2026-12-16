extends "res://tests/framework/test_case.gd"
## Walking villagers step aside for the player, without collisions.

const World := preload("res://scripts/world/world.gd")
const PlayerScript := preload("res://scripts/world/player.gd")
const NpcView := preload("res://scripts/npc/npc_view.gd")
const Crowd := preload("res://scripts/npc/crowd.gd")

var w: Node
var c: RefCounted


func before_each() -> void:
	c = Crowd.new()
	c.load_default()
	w = World.new()
	w._player = PlayerScript.new()


func _done() -> void:
	for v in w._views.values():
		v.free()
	w._player.free()
	w.free()


## A villager walks past the player; the least distance between the two.
func _pass(dir: Vector2, off: Vector2) -> float:
	var v := NpcView.new()
	v.setup({"id": "npc_001", "age": 30})
	w._views = {"npc_001": v}
	w._player.position = Vector2(200, 200) + off
	v.position = Vector2(200, 200) - dir * 60.0
	var path: Array[Vector2] = [Vector2(200, 200) + dir * 60.0]
	v.walk(path, false)
	var least := INF
	for i in 60 * 4:
		w._crowd_tick()
		v.step(1.0 / 60.0)
		least = minf(least, (v.position + v.side()).distance_to(w._player.position))
	assert_eq(v.position, path[0], "arriva comunque, per la stessa strada")
	assert_eq(v.side(), Vector2.ZERO, "torna in linea")
	v.free()
	w._views = {}
	return least


func test_never_walks_over_the_player() -> void:
	for dir: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		for off: float in [-5.0, 0.0, 5.0]:
			var d := _pass(dir, Crowd.right_of(dir) * off)
			assert_true(d >= 4.0, "passa a %.1f px (verso %s, scarto %d)" % [d, dir, off])
	_done()


func _w(id: String, pos: Vector2, dir: Vector2) -> Dictionary:
	return {"id": id, "pos": pos, "dir": dir}


func test_takes_the_freer_side_and_never_waits() -> void:
	var a := _w("a", Vector2.ZERO, Vector2.RIGHT)
	assert_eq(c.callv("steer", [[a], [_w("p", Vector2(10, 4), Vector2.ZERO)]])["a"]["side"], Vector2(0, -6))
	assert_eq(c.callv("steer", [[a], [_w("p", Vector2(10, -4), Vector2.ZERO)]])["a"]["side"], Vector2(0, 6))
	assert_false(c.callv("steer", [[a], [_w("p", Vector2(5, 0), Vector2.RIGHT)]])["a"]["wait"], "un giocatore non tiene in coda nessuno")
	_done()


func test_far_player_changes_nothing() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 200:
		var all: Array = []
		for n in 8:
			all.append(_w(str(n), Vector2(rng.randf_range(0, 80), rng.randf_range(0, 80)), [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN][rng.randi() % 5]))
		assert_eq(c.callv("steer", [all, [_w("p", Vector2(200, 200), Vector2.ZERO)]]), c.steer(all))
	_done()


func test_several_players() -> void:
	var s: Dictionary = c.callv("steer", [[_w("a", Vector2.ZERO, Vector2.RIGHT), _w("b", Vector2(0, 100), Vector2.RIGHT)],
		[_w("p1", Vector2(10, 3), Vector2.ZERO), _w("p2", Vector2(10, 97), Vector2.ZERO)]])
	assert_eq([s["a"]["side"], s["b"]["side"]], [Vector2(0, -6), Vector2(0, 6)])
	assert_eq(s.size(), 2, "i giocatori non vengono spostati")
	_done()
