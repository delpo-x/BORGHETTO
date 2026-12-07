extends "res://tests/framework/test_case.gd"
## D-118: who opens the door to the player.

const Visits := preload("res://scripts/social/visits.gd")

var v: RefCounted


func before_each() -> void:
	v = Visits.new()
	v.load_default()


func _p(id: String, age: int, hh: String = "h1", surname: String = "Rossi") -> Dictionary:
	return {"id": id, "age": age, "household": hh, "surname": surname, "home": "house_1"}


func test_data_loads() -> void:
	assert_true(v.errors.is_empty(), ", ".join(v.errors))


func test_one_bell_per_household() -> void:
	var people := [_p("a", 40), _p("b", 41, "h1", "Bianchi"), _p("c", 8), _p("d", 70, "h2", "Alba")]
	var b: Array = Visits.bells(people, "house_1")
	assert_eq(b.size(), 2)
	assert_eq(b[0]["label"], "Alba")
	assert_eq(b[1]["label"], "Rossi - Bianchi")
	assert_eq(Visits.bells(people, "house_2").size(), 0)


func test_only_acquaintances_open() -> void:
	var known := {"a": {"familiarity": 20, "warmth": 5}}
	assert_eq(v.answer([_p("a", 40)], known, 600)["host"], "a")
	assert_eq(v.answer([_p("a", 40)], {}, 600)["why"], "refused")
	assert_eq(v.answer([], known, 600)["why"], "nobody")
	assert_eq(v.answer([_p("a", 40)], {"a": {"familiarity": 50, "warmth": -5}}, 600)["why"], "disliked")


func test_not_at_night_and_never_a_child() -> void:
	var known := {"a": {"familiarity": 90, "warmth": 50}}
	assert_eq(v.answer([_p("a", 40)], known, 1320)["why"], "late")
	assert_eq(v.answer([_p("a", 12)], known, 600)["why"], "nobody")


func test_who_works_at_home_opens_to_customers() -> void:
	var v: RefCounted = preload("res://scripts/social/visits.gd").new()
	v.load_default()
	var p := {"id": "a", "age": 40}
	assert_eq(v.answer([p], {}, 600, "a"), {"host": "a", "why": "customer"})
	assert_eq(v.answer([p], {}, 600)["host"], "")
	assert_eq(v.answer([], {}, 600, "a")["host"], "")
