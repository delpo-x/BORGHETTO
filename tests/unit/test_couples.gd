extends "res://tests/framework/test_case.gd"
## Couples between villagers (D-092).

const Couples := preload("res://scripts/social/couples.gd")

var cp: RefCounted


class FakeAttraction:
	extends RefCounted
	var score := 80
	func attraction(a: Dictionary, b: Dictionary) -> int:
		return 0 if int(a["age"]) < 18 or int(b["age"]) < 18 else score


func before_each() -> void:
	cp = Couples.new()
	cp.load_default()


func _pair(age_b: int) -> Dictionary:
	return {"a": {"id": "a", "age": 30, "gender": "M", "partner": "", "parents": [], "household": "h1"},
		"b": {"id": "b", "age": age_b, "gender": "F", "partner": "", "parents": [], "household": "h2"}}


func _formed_any(people: Dictionary, links: Dictionary, attr: RefCounted) -> bool:
	for w in 60:
		if not cp.formed(links, people, attr, 1, w).is_empty():
			return true
	return false


func test_close_adults_become_a_couple() -> void:
	var people := _pair(28)
	var links := {"a|b": {"familiarity": 60, "warmth": {"a": 50, "b": 50}}}
	assert_true(_formed_any(people, links, FakeAttraction.new()))
	links["a|b"]["warmth"]["b"] = 10
	assert_false(_formed_any(people, links, FakeAttraction.new()), "serve simpatia da entrambi")


func test_never_with_minors_tourists_or_family() -> void:
	var links := {"a|b": {"familiarity": 90, "warmth": {"a": 90, "b": 90}}}
	assert_false(_formed_any(_pair(17), links, FakeAttraction.new()), "mai con minorenni")
	var t := _pair(30)
	t["b"]["tourist"] = true
	assert_false(_formed_any(t, links, FakeAttraction.new()), "non con i turisti")
	var f := _pair(30)
	f["b"]["parents"] = ["a"]
	assert_false(_formed_any(f, links, FakeAttraction.new()), "mai in famiglia")


func test_break_up_and_move_in() -> void:
	var people := _pair(30)
	people["a"]["partner"] = "b"
	people["b"]["partner"] = "a"
	var links := {"a|b": {"familiarity": 60, "warmth": {"a": -30, "b": 40}}}
	assert_eq(cp.broken(links, people).size(), 1)
	links["a|b"]["warmth"]["a"] = 20
	assert_eq(cp.broken(links, people).size(), 0)
	assert_eq(cp.move_in(people["a"], people["b"], 10, 12, {}), [], "troppo presto")
	assert_eq(cp.move_in(people["a"], people["b"], 10, 30, {"h1": 1, "h2": 3}), ["a", "b"], "si sposta chi vive con meno persone")
