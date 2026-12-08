extends "res://tests/framework/test_case.gd"
## D-050: calendar (a played day is a week), holidays, sleep.

const Calendar := preload("res://scripts/simulation/calendar.gd")
const Routine := preload("res://scripts/npc/routine.gd")
const Needs := preload("res://scripts/npc/needs.gd")
const BuildingRegistry := preload("res://scripts/world/building_registry.gd")

var cal: RefCounted


func before_each() -> void:
	cal = Calendar.new()
	Calendar.from_saved({}, 1)
	cal.load_default()


func test_data_loads() -> void:
	assert_true(cal.errors.is_empty(), ", ".join(cal.errors))


func test_days_alternate() -> void:
	assert_false(Calendar.is_holiday(1))
	assert_true(Calendar.is_holiday(2))
	Calendar.from_saved({}, 1)
	assert_eq(Calendar.label(3, 12 * 60 + 5), "15 gennaio, anno 1, feriale — 12:05")
	assert_eq(Calendar.label(4, 7 * 60), "22 gennaio, anno 1, festivo — 07:00")


func test_sixteen_waking_hours_last_32_minutes() -> void:
	var waking := int(cal.data["bedtime"]) - int(cal.data["wake"])
	assert_eq(waking, 16 * 60)
	var rate: float = JSON.parse_string(FileAccess.get_file_as_string("res://data/defaults/config.json"))["time"]["game_minutes_per_real_second"]
	assert_near(waking / rate / 60.0, 32.0)


func test_sleep_rules() -> void:
	assert_false(cal.can_sleep(20 * 60), "alle 20 è presto")
	assert_true(cal.can_sleep(23 * 60))
	assert_true(cal.can_sleep(2 * 60))
	assert_false(cal.collapses(2 * 60 + 59))
	assert_true(cal.collapses(3 * 60))
	assert_eq(cal.next_wake(23 * 60.0), 1440.0 + 420.0, "da sera: la mattina dopo")
	assert_eq(cal.next_wake(1440.0 + 120.0), 1440.0 + 420.0, "dopo mezzanotte: la stessa mattina")
	assert_false(Calendar.all_asleep({}))
	assert_false(Calendar.all_asleep({"player": true, "friend": false}), "si salta solo se dormono tutti")
	assert_true(Calendar.all_asleep({"player": true}))


func test_holiday_routine_and_shops() -> void:
	var wp := {"baker": "bld_portici_nord", "priest": "bld_chiesa"}
	var baker := {"id": "a", "age": 40, "home": "house_0", "job": "baker", "status": ""}
	var priest := {"id": "b", "age": 60, "home": "house_1", "job": "priest", "status": ""}
	var pupil := {"id": "c", "age": 10, "home": "house_2", "job": "", "status": "child"}
	var hj: Array = cal.data["holiday_jobs"]
	assert_eq(Routine.where(baker, 10 * 60, wp, true, hj), "house_0", "festivo: il fornaio è a casa")
	assert_eq(Routine.where(priest, 10 * 60, wp, true, hj), "bld_chiesa", "il parroco lavora la domenica")
	assert_eq(Routine.where(pupil, 10 * 60, wp, true, hj), "house_2", "niente scuola")
	var shop := {"id": "shopping", "min_age": 18, "open": [[480, 780]], "holiday_open": []}
	assert_true(Needs.available(shop, baker, 600, false))
	assert_false(Needs.available(shop, baker, 600, true), "spesa chiusa nei festivi")
	var reg := BuildingRegistry.new()
	reg.load_text(FileAccess.get_file_as_string("res://data/definitions/buildings/buildings.json"))
	var alim := reg.get_building("bld_alimentari")
	assert_false(BuildingRegistry.is_open(alim, 600, true))
	assert_true(BuildingRegistry.can_enter(alim, "player", 600, true)["reason"].begins_with("Oggi è festivo"))
	assert_true(BuildingRegistry.is_open(reg.get_building("bld_bar_campanile"), 600, true), "il bar apre anche la domenica")
	assert_true(BuildingRegistry.is_open(reg.get_building("bld_casa_giocatore"), 600, true))


# --- D-062: how long a played day lasts ------------------------------------


func test_span_changes_at_wake_up() -> void:
	Calendar.from_saved({}, 1)
	assert_eq(Calendar.advance(2, 30), 7, "il giorno appena finito valeva una settimana")
	assert_eq(Calendar.date_of(2), 7)
	assert_eq(Calendar.date_of(3), 37, "da ora un mese a giornata")
	assert_eq(Calendar.date_text(37), "7 febbraio, anno 1")
	assert_eq(Calendar.date_text(365), "1 gennaio, anno 2")
	assert_eq(Calendar.clean_span(25), 30)
	assert_eq(Calendar.played_days(28), 1, "il lutto di 4 settimane dura una giornata da un mese")


func test_one_day_span_has_sundays() -> void:
	Calendar.from_saved({"span": 1, "anchor_day": 1, "anchor_date": 0}, 1)
	var holidays := 0
	for d in range(1, 15):
		if Calendar.is_holiday(d):
			holidays += 1
	assert_eq(holidays, 2, "una domenica a settimana")
	assert_true(Calendar.is_holiday(7))
	assert_eq(Calendar.played_days(14), 14)


func test_weeks_for_birthdays() -> void:
	assert_eq(Calendar.weeks_starting(0, 7), [1])
	assert_eq(Calendar.weeks_starting(1, 1), [], "un giorno a metà settimana: nessun compleanno")
	assert_eq(Calendar.weeks_starting(0, 60).size(), 9)
	assert_eq(Calendar.to_saved()["span"], 7)


func test_weekly_things_follow_the_span() -> void:
	for r in 100:
		assert_eq(Calendar.weekly(r), r, "con una settimana non cambia")
	assert_eq(Calendar.times(123), 1)
	Calendar.span = 30
	var n := 0
	for i in 2000:
		n += Calendar.times(hash(i))
	assert_true(absf(n / 2000.0 - 30.0 / 7.0) < 0.1)
	var more := range(100).filter(func(r: int) -> bool: return Calendar.weekly(r) < 10).size()
	assert_true(more > 30 and more < 43, str(more))
	Calendar.span = 1
	assert_true(range(100).filter(func(r: int) -> bool: return Calendar.weekly(r) < 10).size() < 5)
	Calendar.span = 7
