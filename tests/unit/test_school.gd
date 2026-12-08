extends "res://tests/framework/test_case.gd"
## D-164: teachers follow the pupils, missing ones are covered.

var s := preload("res://scripts/simulation/school.gd").new()
const N := {"asilo": 8, "elementari": 15, "medie": 10, "superiori": 14}
const ALL := {"asilo": [0.6], "elementari": [0.6], "medie": [0.6], "superiori": [0.6]}


func before_each() -> void:
	s.load_default()


func test_posts_follow_the_pupils() -> void:
	assert_eq(s.posts(N), {"asilo": 1, "elementari": 1, "medie": 1, "superiori": 1})
	assert_eq(s.posts({"asilo": 2, "elementari": 30, "medie": 3, "superiori": 9}), {"asilo": 1, "elementari": 2, "medie": 0, "superiori": 1})
	assert_eq(s.posts({"asilo": 0, "elementari": 2, "medie": 2, "superiori": 0}), {"asilo": 0, "elementari": 1, "medie": 0, "superiori": 0})


func test_a_missing_teacher_is_covered() -> void:
	assert_eq(s.cover(N, ALL, true)["medie"]["how"], "own")
	var here := ALL.duplicate()
	here.erase("medie")
	var r: Dictionary = s.cover(N, here, true)
	assert_eq(r["medie"]["how"], "joined", "dieci e quattordici stanno in una classe")
	assert_eq(r["medie"]["by"], "superiori")
	assert_eq(r["elementari"]["how"], "own", "le altre classi vanno avanti")
	here = ALL.duplicate()
	here.erase("elementari")
	assert_eq(s.cover(N, here, true)["elementari"]["how"], "sub", "insieme sono troppi")
	var poor: Dictionary = s.cover(N, here, false)["elementari"]
	assert_eq(poor["how"], "joined", "il Comune senza soldi accorpa")
	assert_true(poor["quality"] < 0.6)
	here = ALL.duplicate()
	here.erase("asilo")
	assert_eq(s.cover(N, here, false)["asilo"]["how"], "none")


func test_experience_and_raise() -> void:
	var p := {"age": 30, "social": {"teaching": 60}}
	var start := s.skill(p, "medie")
	assert_eq(s.raise(p, false), 0.0, "la base non cambia")
	p["taught"] = {"medie": 520.0}
	assert_true(s.skill(p, "medie") > s.skill(p, "superiori") and s.skill(p, "superiori") > start)
	assert_near(s.raise(p, false), 0.1, 0.001)
	assert_true(s.learn(60.0, 0.15, 52.0) < 45.0)
