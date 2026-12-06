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
	var wait: int = cp.wait_weeks("a", "b", 1)
	assert_eq(cp.move_in(people["a"], people["b"], 10, 10 + wait - 1, {}, 1), [], "troppo presto")
	assert_eq(cp.move_in(people["a"], people["b"], 10, 10 + wait, {"h1": 1, "h2": 3}, 1), ["a", "b"], "si sposta chi vive con meno persone")


func test_move_in_time_varies_a_lot() -> void:
	var waits: Array = []
	for i in 400:
		waits.append(cp.wait_weeks("a%d" % i, "b", 1))
	waits.sort()
	assert_eq(cp.wait_weeks("a1", "b", 1), cp.wait_weeks("b", "a1", 1), "fisso per coppia")
	assert_true(abs(int(waits[200]) - int(cp.data["move_in_weeks"])) <= 2, "la mediana resta intorno a 8")
	assert_true(int(waits[40]) <= 3, "c'è chi va a vivere insieme subito")
	assert_true(int(waits[360]) >= 20, "e chi aspetta molto")
