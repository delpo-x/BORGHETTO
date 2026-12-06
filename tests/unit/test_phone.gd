extends "res://tests/framework/test_case.gd"
## Phone v1 (D-073).

const Phone := preload("res://scripts/social/phone.gd")

var ph: RefCounted


func before_each() -> void:
	ph = Phone.new()
	ph.load_default()


func test_data_loads() -> void:
	assert_true(ph.errors.is_empty(), ", ".join(ph.errors))


func test_number_needs_some_trust() -> void:
	assert_false(ph.gives_number({}))
	assert_true(ph.gives_number({"familiarity": 20, "warmth": 5}))
	assert_false(ph.gives_number({"familiarity": 50, "warmth": -10}))


func test_answer_depends_on_hour_place_and_relation() -> void:
	var day: int = ph.answer_chance({}, 15 * 60, "")
	assert_true(day > ph.answer_chance({}, 15 * 60, "work"))
	assert_true(ph.answer_chance({}, 15 * 60, "work") > ph.answer_chance({}, 2 * 60, ""), "di notte si dorme")
	assert_eq(ph.answer_chance({}, 15 * 60, "cells"), 0)
	assert_eq(ph.answer_chance({"warmth": -50}, 15 * 60, ""), 0)
	assert_true(ph.answer_chance({"familiarity": 50}, 15 * 60, "work") > ph.answer_chance({}, 15 * 60, "work"))
	assert_eq(Phone.roll(1, "a", 3, 600), Phone.roll(1, "a", 3, 659), "stessa ora, stesso esito")


func test_log_is_capped_and_saved() -> void:
	var log: Array = []
	for i in 40:
		log = ph.logged(log, "n%d" % i, 1, i, i % 2 == 0)
	assert_eq(log.size(), int(ph.data["log_max"]))
	assert_eq(log[-1]["npc"], "n39")
	assert_eq(Phone.from_saved(JSON.parse_string(JSON.stringify(log))), log)
