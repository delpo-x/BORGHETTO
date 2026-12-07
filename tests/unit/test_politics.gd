extends "res://tests/framework/test_case.gd"
## D-131: mayor, elections, no confidence.

const Politics := preload("res://scripts/social/politics.gd")

var pol: RefCounted
var town: Array


func before_each() -> void:
	pol = Politics.new()
	pol.load_default()
	town = []
	for i in 100:
		town.append({"id": "p%02d" % i, "age": 20 + i % 60, "traits": {"ambition": i, "extraversion": 50}})
	town.append({"id": "kid", "age": 12})
	town.append({"id": "tour", "age": 40, "tourist": true})


func test_a_mayor_from_the_start() -> void:
	var s: Dictionary = pol.start(town, 1, 10)
	assert_ne(s["mayor"], "")
	assert_true(s["next"] >= 94 and s["next"] < 178)
	assert_eq(Politics.voters(town).size(), 100)
	assert_eq(Politics.from_saved(JSON.parse_string(JSON.stringify(s))), s)
	assert_eq(Politics.from_saved(null), Politics.empty())


func test_the_liked_one_wins() -> void:
	var s: Dictionary = pol.start(town, 1, 0)
	s["running"] = true
	var r: Dictionary = pol.election(s, town, func(_v: String, c: String) -> int: return 60 if c == "player" else 0, 1)
	assert_eq([r["winner"], r["all"]], ["player", 100])
	r = pol.election(s, town, func(_v: String, c: String) -> int: return -60 if c == "player" else 0, 1)
	assert_ne(r["winner"], "player")
	pol.elected(s, "player", 5)
	assert_eq([s["mayor"], s["next"], s["running"]], ["player", 1830, false])


func test_motion_needs_work() -> void:
	var s: Dictionary = pol.start(town, 1, 0)
	var flat := func(_v: String, _c: String) -> int: return 0
	assert_false(pol.motion(s, town, flat, 1, 0, 0, 0)["falls"])
	s["spoke"] = true
	assert_true(pol.motion(s, town, flat, 1, 0, 12, 3)["falls"])
	var old: String = s["mayor"]
	pol.fall(s, 100)
	assert_false(old in pol.candidates(s, town, 1), "who fell does not run at once")
	assert_eq([s["mayor"], s["next"]], ["", 114])
	assert_true(pol.campaign(s, 100))


func test_asking_for_votes() -> void:
	var s := Politics.empty()
	assert_eq(pol.ask(s, {"id": "k", "age": 17}, 90, 1, 0, false), "kid")
	assert_eq(pol.ask(s, {"id": "a", "age": 30}, 0, 1, 50, false), "no")
	assert_eq(pol.ask(s, {"id": "a", "age": 30}, 0, 1, 0, false), "again")
	assert_eq(pol.ask(s, {"id": "a", "age": 30}, 0, 2, 0, false), "yes")
	assert_eq(pol.ask(s, {"id": "a", "age": 30}, 0, 3, 0, false), "already")
