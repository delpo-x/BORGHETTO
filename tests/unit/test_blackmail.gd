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
