extends "res://tests/framework/test_case.gd"
## Villagers walking: paths on the grid and movement of the view.

const WorldData := preload("res://scripts/world/world_data.gd")
const NpcPlacement := preload("res://scripts/npc/npc_placement.gd")
const Pathing := preload("res://scripts/npc/pathing.gd")
const NpcView := preload("res://scripts/npc/npc_view.gd")

var zone: RefCounted
var pathing: RefCounted


func before_each() -> void:
	var world := WorldData.new()
	world.load_all()
	zone = world.zones[WorldData.START_ZONE]
	pathing = Pathing.new(zone)


func test_every_door_reaches_every_other_door() -> void:
	var anchors := NpcPlacement.home_anchors(zone)
	var school: Vector2i = anchors["bld_scuola"]
	for id: String in anchors:
		var p: Array[Vector2i] = pathing.path(anchors[id], school)
		assert_false(p.is_empty(), "nessun percorso da %s alla scuola" % id)


func test_path_steps_one_tile_on_walkable_ground() -> void:
	var anchors := NpcPlacement.home_anchors(zone)
	var p: Array[Vector2i] = pathing.path(anchors["house_0"], anchors["bld_scuola"])
	assert_eq(p[0], anchors["house_0"])
	assert_eq(p[-1], anchors["bld_scuola"])
	for i in range(1, p.size()):
		assert_eq((p[i] - p[i - 1]).length(), 1.0)
		if i < p.size() - 1:
			assert_true(zone.is_walkable(p[i]), "passa su una tile solida")


func test_path_does_not_leave_doors_walkable() -> void:
	var anchors := NpcPlacement.home_anchors(zone)
	var door: Vector2i = anchors["house_0"]
	var solid: bool = not zone.is_walkable(door)
	pathing.path(door, anchors["bld_scuola"])
	var again: Array[Vector2i] = pathing.path(anchors["house_1"], anchors["bld_scuola"])
	if solid:
		assert_false(door in again.slice(1, again.size() - 1), "una porta chiusa è diventata strada")


func test_view_walks_and_vanishes() -> void:
	var v := NpcView.new()
	v.setup({"id": "npc_001", "age": 30})
	var gone := []
	v.vanished.connect(func(id: String) -> void: gone.append(id))
	var pts: Array[Vector2] = [Vector2(16, 0), Vector2(16, 16)]
	v.walk(pts, true)
	assert_true(v.is_walking())
	v.step(0.5)
	assert_eq(v.position, Vector2(16, 4))
	v.step(1.0)
	assert_false(v.is_walking())
	assert_eq(gone, ["npc_001"])
	v.free()
