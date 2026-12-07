extends "res://tests/framework/test_case.gd"
## D-119: the player's dream.

const Dreams := preload("res://scripts/social/dreams.gd")

var d: RefCounted


func before_each() -> void:
	d = Dreams.new()
	d.load_default()


func test_data_loads() -> void:
	assert_true(d.errors.is_empty(), ", ".join(d.errors))
	assert_eq(d.options({"id": "", "done": []}).size(), 4)


func test_progress_counts_steps() -> void:
	var p: Dictionary = d.progress("casa", {"income": 1, "home_down": 40})
	assert_eq(p["met"], 1)
	assert_eq(p["next"]["fact"], "home_down")
	assert_true(not p["true"])
	assert_true(d.describe("casa", {"income": 1, "home_down": 40}).contains("40 su 100%"))
	assert_true(d.morning("casa", {}).contains("0 passi su 3"))


func test_last_step_is_the_dream() -> void:
	# A flat inherited without a job is still a home of one's own.
	var p: Dictionary = d.progress("casa", {"homes": 1})
	assert_true(p["true"])
	assert_eq(p["met"], 3)
	assert_eq(d.morning("casa", {"homes": 1}), "")
	assert_true(not d.progress("", {})["true"])


func test_saved_state_is_cleaned() -> void:
	assert_eq(d.from_saved(null), {"id": "", "done": []})
	assert_eq(d.from_saved({"id": "volare", "done": ["casa", "casa", "x"]}), {"id": "", "done": ["casa"]})
	assert_eq(d.from_saved({"id": "stima"})["id"], "stima")
	assert_eq(d.options({"id": "stima", "done": ["casa"]}).size(), 2)
