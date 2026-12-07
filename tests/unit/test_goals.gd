extends "res://tests/framework/test_case.gd"
## D-121: villagers' dreams.

const Goals := preload("res://scripts/social/goals.gd")

var g: RefCounted


func before_each() -> void:
	g = Goals.new()
	g.load_default()


func _ctx(extra: Dictionary = {}) -> Dictionary:
	var c := {"people": {}, "renters": {}, "buyers": {}, "owners": {}, "with_player": {}, "foes": {},
		"founders": {"min_age": 25, "max_age": 60, "min_ambition": 60, "max_prudence": 80}}
	c.merge(extra, true)
	return c


func _p(age: int, extra: Dictionary = {}) -> Dictionary:
	var p := {"id": "a", "age": age, "household": "h", "status": "worker", "job": "x", "partner": "", "traits": {"ambition": 50}}
	p.merge(extra, true)
	return p


func test_data_loads() -> void:
	assert_true(g.errors.is_empty(), ", ".join(g.errors))


func test_dreams_follow_life() -> void:
	assert_eq(g.possible(_p(30), _ctx()), ["amore"])
	assert_eq(g.possible(_p(30), _ctx({"with_player": {"a": true}})), [])
	assert_eq(g.possible(_p(80), _ctx()), [])
	assert_eq(g.possible(_p(30, {"status": "unemployed", "traits": {"ambition": 70}}), _ctx({"renters": {"h": true}, "foes": {"a": "b"}})),
		["lavoro", "casa", "amore", "attivita", "pace"])


func test_never_a_minor_or_a_tourist() -> void:
	assert_eq(g.possible(_p(17), _ctx({"renters": {"h": true}, "foes": {"a": "b"}})), [])
	assert_eq(g.possible(_p(30, {"tourist": true}), _ctx()), [])


func test_come_true() -> void:
	assert_true(not g.come_true(_p(30), _ctx(), true))
	assert_true(g.come_true(_p(30, {"goal": {"id": "lavoro"}}), _ctx(), false))
	assert_true(not g.come_true(_p(30, {"goal": {"id": "casa"}}), _ctx(), false))
	assert_true(g.come_true(_p(30, {"goal": {"id": "casa"}}), _ctx({"buyers": {"h": true}}), false))
	assert_true(g.come_true(_p(30, {"goal": {"id": "pace"}}), _ctx(), true))


func test_draw() -> void:
	var n := 0
	for day in 200:
		n += 0 if g.draw(_p(30), _ctx(), 1, day).is_empty() else 1
	assert_true(n > 25 and n < 80, str(n))
