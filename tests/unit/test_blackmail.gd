extends "res://tests/framework/test_case.gd"
## Blackmail with a secret affair (D-100).

const Blackmail := preload("res://scripts/social/blackmail.gd")

var b: RefCounted


func before_each() -> void:
	b = Blackmail.new()
	b.load_default()


func test_demand_is_bounded() -> void:
	assert_eq(b.demand(0), 5000)
	assert_eq(b.demand(100000000), 200000)


func test_timid_and_attached_pay_more_often() -> void:
	var timid := {"traits": {"assertiveness": 10}}
	var bold := {"traits": {"assertiveness": 90}}
	assert_true(b.chance(timid, 80) > b.chance(bold, 0))


func test_honest_who_refuses_confesses() -> void:
	var r: Dictionary = b.resolve({"traits": {"honesty": 90}}, 0, false, 99)
	assert_false(r["paid"])
	assert_true(r["confess"])
	assert_false(b.resolve({"traits": {"honesty": 10}}, 0, false, 99)["confess"])


func test_bold_victims_report_more() -> void:
	var bold := {"traits": {"assertiveness": 90}}
	var timid := {"traits": {"assertiveness": 3}}
	assert_true(b.reports(bold, 20))
	assert_false(b.reports(timid, 20))
	assert_eq(b.fine(40000), 20000)


## D-142
func test_dishonest_victims_strike_back() -> void:
	var sly := {"traits": {"honesty": 10, "assertiveness": 10}}
	var fair := {"traits": {"honesty": 40, "assertiveness": 90}}
	var honest := {"traits": {"honesty": 80}}
	assert_true(b.counters(sly, 0, 30))
	assert_false(b.counters(fair, 0, 30))
	assert_false(b.counters(honest, 0, 0))
	assert_true(b.counters(sly, 1, 0) and not b.counters(fair, 1, 0), "solo chi è avido richiede")
	assert_false(b.counters(sly, 2, 0), "mai più di due volte")
	assert_true(b.asks_again(sly, 1) and not b.asks_again(sly, 2) and not b.asks_again(fair, 1))
	assert_true(b.gives_in(sly, 60) and not b.gives_in(fair, 60), "chi è timido cede")


func test_counter_texts_are_filled() -> void:
	for k: String in ["news", "text", "paid", "refused", "standoff_ok", "standoff_no", "dropped"]:
		assert_false(b.counter_text(k, {"first_name": "Ada", "gender": "F"}, "10").contains("{"), k)
