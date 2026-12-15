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


func _firm_dream(days: int) -> bool:
	return d.progress("attivita", {"biz_weeks": Dreams.firm_weeks([{"missed": 0, "days": days}])})["true"]


func test_twelve_weeks_are_exactly_84_days() -> void:
	assert_eq(Dreams.firm_weeks([{"missed": 0, "days": 83}]), 11)
	assert_eq(Dreams.firm_weeks([{"missed": 0, "days": 84}]), 12)
	assert_true(not _firm_dream(83), "83 giorni non bastano")
	assert_true(_firm_dream(84), "84 giorni bastano")


## Wake-ups needed for the dream when every played day lasts `span` town days.
func test_the_length_of_a_played_day_does_not_matter() -> void:
	for c: Array in [[1, 84], [7, 12], [14, 6], [30, 3], [60, 2]]:
		var days := 0
		var nights := 0
		while not _firm_dream(days):
			days += int(c[0])
			nights += 1
		assert_eq(nights, c[1], "giornata da %d giorni" % c[0])
	assert_true(not _firm_dream(6 * 7 + 41), "durata cambiata a meta': 83 giorni")
	assert_true(_firm_dream(6 * 7 + 42), "durata cambiata a meta': 84 giorni")


func test_firms_with_unpaid_weeks_do_not_count() -> void:
	assert_eq(Dreams.firm_weeks([]), 0)
	assert_eq(Dreams.firm_weeks([{"missed": 1, "days": 200}, {"missed": 0, "days": 21}]), 3)
