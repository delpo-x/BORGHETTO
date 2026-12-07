extends "res://tests/framework/test_case.gd"
## D-120: town events.

const TownEvents := preload("res://scripts/simulation/town_events.gd")

var t: RefCounted


func before_each() -> void:
	t = TownEvents.new()
	t.load_default()


func _p(id: String, age: int, hh: String) -> Dictionary:
	return {"id": id, "age": age, "household": hh, "traits": {"extraversion": 50}}


func test_data_loads() -> void:
	assert_true(t.errors.is_empty(), ", ".join(t.errors))


func test_recurrences_come_every_year() -> void:
	assert_eq(t.pick(196, 7, {}, {}, 1), "festa_paese")
	assert_eq(t.pick(365 + 200, 1, {}, {"festa_paese": 200}, 1), "festa_paese")
	assert_true(t.pick(201, 7, {}, {"festa_paese": 196}, 1) == "")


func test_events_need_a_cause_and_rest() -> void:
	var seen := {}
	for date in range(0, 7 * 520, 7):
		var id: String = t.pick(date, 7, {}, {}, 5)
		seen[id] = true
	assert_true(not seen.has("colletta") and not seen.has("assemblea") and not seen.has("pulizie"))
	assert_true(seen.has("acqua"))
	var last := {}
	var count := 0
	var prev := -1000
	for date in range(0, 7 * 520, 7):
		var id: String = t.pick(date, 7, {"poor": true, "crimes": true, "holiday": true}, last, 5)
		if id == "":
			continue
		if not t.event(id).has("doy"):
			assert_true(date - prev >= 14)
			count += 1
		prev = date
		last[id] = date
	assert_true(count > 40 and count < 150, "in ten years: %d" % count)


func test_children_come_with_an_adult() -> void:
	var free := [_p("a", 40, "h1"), _p("b", 8, "h1"), _p("c", 9, "h2")]
	var c: Array = t.crowd("festa_paese", free, 1, 1)
	assert_true(c.has("a") and c.has("b") and not c.has("c"))
	assert_eq(t.crowd("assemblea", free, 1, 1), ["a"])


func test_is_on_and_saved() -> void:
	var ev := {"id": "acqua", "day": 3, "start": 540, "end": 690, "crowd": []}
	assert_true(TownEvents.is_on(ev, 3, 540) and not TownEvents.is_on(ev, 3, 690) and not TownEvents.is_on(ev, 4, 600))
	assert_true(not TownEvents.is_on({}, 3, 540))
	assert_eq(t.from_saved(null), {})
	assert_eq(t.from_saved({"id": "x", "crowd": []}), {})
	assert_eq(t.from_saved(ev)["day"], 3)
