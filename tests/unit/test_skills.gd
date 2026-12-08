extends "res://tests/framework/test_case.gd"
## D-169: predisposition, knowledge, competence, experience.

const Skills := preload("res://scripts/simulation/skills.gd")
var k: RefCounted


func before_each() -> void:
	k = Skills.new()
	k.load_default()


func _person(job: String = "", age: int = 18) -> Dictionary:
	var p := {"id": "npc_x", "age": age, "job": job, "traits": {}, "social": {}}
	k.ensure(p, 1)
	return p


func test_catalog() -> void:
	for j: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/definitions/procgen/jobs.json"))["jobs"]:
		assert_true(k.data["jobs"].has(j["id"]), j["id"])
	for j: String in k.data["jobs"]:
		assert_true(k.data["fields"].has(k.field(j)), j)
		for s: String in k.data["jobs"][j][1]:
			assert_true(k.data["skills"].has(s), s)
	for o: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/definitions/economy/player_jobs.json"))["offers"]:
		assert_true(k.field(o["id"]) != "", o["id"])


func test_books_alone_do_not_make_a_cook() -> void:
	var p := _person()
	k.learn(p, "cooking", "read", 20000.0)
	assert_true(float(k.values(p, "cooking")[0]) > 60.0 and float(k.values(p, "cooking")[1]) <= 25.0)
	k.learn(p, "cooking", "practice", 4000.0)
	assert_true(float(k.values(p, "cooking")[1]) > 40.0)


func test_learning_slows_down_and_does_not_depend_on_the_steps() -> void:
	var p := _person()
	k.learn(p, "wood", "work", 1000.0)
	var one := float(k.values(p, "wood")[1])
	k.learn(p, "wood", "work", 1000.0)
	assert_true(float(k.values(p, "wood")[1]) - one < one)
	var q := _person()
	for i in 20:
		k.learn(q, "wood", "work", 100.0)
	assert_near(float(q["skills"]["wood"][1]), float(p["skills"]["wood"][1]), 0.1)


func test_work_shapes_and_changing_job_keeps_the_past() -> void:
	var p := _person("carpenter", 45)
	assert_true(k.able(p, "carpenter") > 0.5 and k.able(p, "doctor") < 0.4)
	var hand: float = k.level(p, "handiness")
	var old: Array = (k.values(p, "wood") as Array).duplicate()
	k.work(p, "plumber", 52.0)
	for y in 10:
		k.live(p, 52.0)
	assert_true(k.level(p, "handiness") >= hand, "la manualità resta")
	assert_true(float(k.values(p, "wood")[1]) < float(old[1]) and float(k.values(p, "wood")[1]) >= 40.0)
	assert_eq(k.values(p, "wood")[0], old[0], "le conoscenze restano")


func test_a_mentor_cannot_teach_more_than_they_know() -> void:
	var p := _person()
	k.learn(p, "creativity", "mentor", 50000.0, 1.0, 50.0)
	assert_true(float(k.values(p, "creativity")[1]) <= 50.0)


func test_children_take_after_parents() -> void:
	var by := {"a": {"gift": {"logic": 95}}, "b": {"gift": {"logic": 95}}, "c": {"gift": {"logic": 5}}, "d": {"gift": {"logic": 5}}}
	var up := 0.0
	for i in 30:
		var x := {"id": "x%d" % i, "age": 1, "parents": ["a", "b"]}
		var y := {"id": "x%d" % i, "age": 1, "parents": ["c", "d"]}
		k.ensure(x, 1, by)
		k.ensure(y, 1, by)
		up += float(x["gift"]["logic"]) - float(y["gift"]["logic"])
	assert_true(up / 30.0 > 50.0)


func test_books_sell_by_quality() -> void:
	assert_true(k.publish(80.0, 0.5)["copies"] > 10 * k.publish(40.0, 0.5)["copies"])
