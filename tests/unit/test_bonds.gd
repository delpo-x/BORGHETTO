extends "res://tests/framework/test_case.gd"
## Ideas for the town and pacts (D-152).

const Bonds := preload("res://scripts/social/bonds.gd")

var b: RefCounted


func before_each() -> void:
	b = Bonds.new()
	b.load_default()


func test_an_idea_spreads_until_it_passes() -> void:
	var s := Bonds.empty()
	s["idea"] = "mercatino"
	assert_eq(b.pitch(s, {"id": "k", "age": 17}, {}, 1, 0), "kid")
	assert_eq(b.pitch(s, {"id": "a", "age": 40}, {}, 1, 99), "no")
	assert_eq(b.pitch(s, {"id": "a", "age": 40}, {}, 1, 0), "again")
	assert_eq(b.pitch(s, {"id": "a", "age": 40}, {}, 2, 0), "yes")
	assert_true(not b.passes(s, 4))
	b.spread(s, {"a": ["c"]}, func(_i: String) -> int: return 99)
	assert_eq(s["believers"], ["a"])
	b.spread(s, {"a": ["c"]}, func(_i: String) -> int: return 0)
	assert_eq(s["believers"], ["a", "c"])
	assert_true(b.passes(s, 4))
	s["done"].append("mercatino")
	assert_eq(b.effect(s, "tourists"), 0.1)


func test_pacts_break_without_help() -> void:
	var s := Bonds.empty()
	var rel := {"warmth": 50, "familiarity": 50}
	assert_true(b.can_pact(s, {"id": "a", "age": 40}, rel))
	assert_true(not b.can_pact(s, {"id": "a", "age": 17}, rel))
	assert_true(not b.can_pact(s, {"id": "a", "age": 40}, {}))
	s["pacts"]["a"] = {"used": -99, "due": 0, "left": 0}
	assert_eq(b.pact_week(s, 100, func(_i: String) -> int: return 0)["asked"], ["a"])
	assert_eq(b.from_saved(JSON.parse_string(JSON.stringify(s))), s)
	b.pact_week(s, 100, func(_i: String) -> int: return 99)
	assert_eq(b.pact_week(s, 100, func(_i: String) -> int: return 99)["broken"], ["a"])
	assert_true(s["pacts"].is_empty())
