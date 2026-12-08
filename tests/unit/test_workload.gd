extends "res://tests/framework/test_case.gd"
## D-159: every job has work, queues and prices follow the hours.

var load_ := preload("res://scripts/economy/workload.gd").new()
## The town at the start (seeded population, measured).
const START := {"one": 1, "people": 150, "adults": 92, "preschool": 8, "pupils": 41, "elders": 25, "frail": 12, "households": 55, "workplaces": 17,
	"tourists": 60, "cars": 39, "patients": 13, "operations": 0.6, "births": 0.05, "crimes": 1, "events": 0.3, "repairs": 12, "outside": 300,
	"elementari": 15, "medie": 10, "superiori": 16, "elementari_classes": 1, "medie_classes": 1, "superiori_classes": 1}


func before_each() -> void:
	load_.load_default()


func test_every_job_has_enough_work_at_the_start() -> void:
	var jobs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/definitions/procgen/jobs.json"))
	for j: Dictionary in jobs["jobs"]:
		var part: float = load_.asked(j["id"], START) / load_.given(int(j["slots"]), 0, 1.0)
		assert_true(part <= 1.05, "%s: troppo lavoro %.2f" % [j["id"], part])
		if not j["id"] in ["carpenter", "plumber", "electrician", "mechanic"]:  # plus the real repairs
			assert_true(part >= 0.55, "%s: poco lavoro %.2f" % [j["id"], part])


func test_needs_and_products_name_known_things() -> void:
	for job: String in load_.data["needs"]:
		for n: Array in load_.data["needs"][job]:
			assert_true(START.has(n[1]), "%s: %s" % [job, n[1]])
	for p: String in load_.data["products"]:
		assert_true(load_.data["needs"].has(load_.data["products"][p]["by"]), p)


func test_queue_then_outside() -> void:
	var calm := load_.step(0.0, 30.0, 38.0, 1.0)
	assert_eq(calm["queue"], 0.0)
	assert_eq(calm["served"], 1.0)
	var busy := load_.step(0.0, 60.0, 38.0, 1.0)
	assert_eq(busy["queue"], 22.0)
	assert_eq(busy["over"], 0.0)
	assert_true(busy["price"] > calm["price"], "più richieste, prezzo più alto")
	var none := load_.step(5.0, 30.0, 0.0, 1.0)
	assert_eq(none["over"], 35.0)
	assert_eq(none["served"], 0.0)


func test_illness_takes_one_week_at_most() -> void:
	assert_eq(load_.given(1, 1, 1.0), 0.0)
	assert_eq(load_.given(1, 1, 4.0), 114.0)
