extends "res://tests/framework/test_case.gd"
## Fights (D-133).

const Combat := preload("res://scripts/social/combat.gd")

var c: RefCounted


func before_each() -> void:
	c = Combat.new()
	c.load_default()


func test_police_shoot_better() -> void:
	assert_eq(c.shot_chance(false), 50.0)
	assert_eq(c.shot_chance(true), 62.5)
	assert_true(c.hits("pistol", true, 60.0))
	assert_false(c.hits("pistol", false, 60.0))
	assert_true(c.hits("fists", false, 99.0) and c.hits("knife", false, 99.0))


func test_aim() -> void:
	var t := {"near": Vector2(10, 0), "up": Vector2(0, -50), "left": Vector2(-60, 0)}
	assert_eq(Combat.pick(Vector2.ZERO, Vector2.ZERO, "", t), "near")
	assert_eq(Combat.pick(Vector2.ZERO, Vector2.UP, "near", t), "up")
	assert_eq(Combat.pick(Vector2.ZERO, Vector2.ZERO, "up", t), "up", "the target stays")
	assert_eq(Combat.pick(Vector2.ZERO, Vector2.DOWN, "left", t), "left", "nobody that way")
	assert_eq(Combat.pick(Vector2.ZERO, Vector2.UP, "up", {}), "")


func test_minors_have_no_guns_and_state_is_saved() -> void:
	c.data["gun_pct"] = 100
	assert_eq(c.arms({"id": "k", "age": 17}, 1), "fists")
	assert_eq(c.arms({"id": "a", "age": 30}, 1), "pistol")
	var s := {"owned": ["knife"], "held": "knife", "hp": 60, "out": {"a": 900}, "ammo": 7}
	assert_eq(c.from_saved(JSON.parse_string(JSON.stringify(s))), s)
	assert_eq(c.from_saved({"held": "rifle"})["held"], "")


func test_only_hostile_impulsive_adults_start_fights() -> void:
	var p := {"id": "a", "age": 30, "traits": {"impulsiveness": 90}}
	assert_true(c.starts(p, -90, 0))
	assert_true(not c.starts(p, 0, 0) and not c.starts(p, -90, 99))
	p["age"] = 17
	assert_true(not c.starts(p, -90, 0))
