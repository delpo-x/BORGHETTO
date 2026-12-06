extends "res://tests/framework/test_case.gd"
## Wages by Marshall's scissors (D-076).

const Labour := preload("res://scripts/economy/labour.gd")

var lb: RefCounted
var jobs := {
	"clerk": {"id": "clerk", "slots": 2, "physical_class": "office"},
	"smith": {"id": "smith", "slots": 2, "physical_class": "heavy"},
	"doctor": {"id": "doctor", "slots": 1, "physical_class": "office"},
}
var by_class := {"office": 38000, "heavy": 35000}
var by_job := {"doctor": 85000}


func before_each() -> void:
	lb = Labour.new()
	lb.load_default()


func _people(unemployed: int) -> Array:
	var out: Array = [{"job": "clerk", "age": 30}, {"job": "clerk", "age": 40}, {"job": "smith", "age": 30},
		{"job": "smith", "age": 50}, {"job": "doctor", "age": 45}]
	for i in unemployed:
		out.append({"job": "", "status": "unemployed", "age": 25})
	return out


func _run(people: Array, index: float, weeks: int = 10) -> Dictionary:
	var w := {}
	for k in range(1, weeks + 1):
		w = lb.week(w, Labour.anchors(by_class, by_job), lb.curves(people, jobs, by_job, index), 1, k)
	return w


func test_data_loads() -> void:
	assert_true(lb.errors.is_empty(), ", ".join(lb.errors))


func test_unemployment_lowers_open_wages_not_professions() -> void:
	var full := _run(_people(0), 1.0)
	var slack := _run(_people(8), 1.0)
	assert_true(slack["office"] < full["office"], "con disoccupati gli stipendi aperti scendono")
	assert_near(float(slack["doctor"]), float(full["doctor"]), 1.0)


func test_scarce_workers_and_costly_life_raise_wages() -> void:
	var few := _people(0)
	few.pop_front()  # a clerk less
	assert_true(_run(few, 1.0)["office"] > _run(_people(0), 1.0)["office"])
	assert_true(_run(_people(0), 1.5)["heavy"] > _run(_people(0), 1.0)["heavy"], "il carovita spinge gli stipendi")


func test_wages_stay_in_bounds_and_offers_follow_class() -> void:
	var w := _run(_people(100), 1.0, 40)
	assert_true(float(w["office"]) >= 38000 * float(lb.data["floor"]) - 0.01)
	var offer := {"weekly_net": 35000, "class": "office"}
	assert_eq(Labour.offer_pay({"office": 19000.0}, offer, by_class), 17500)
	assert_eq(Labour.offer_pay({}, {"weekly_net": 30000}, by_class), 30000)
