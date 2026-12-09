extends "res://tests/framework/test_case.gd"
## P2, before step 3: with a span of one day the date and the played day are
## the same day, so the port's free_for (by calendar date, Sunday a holiday)
## and the world's routine (by played day) must give the same answer, date by
## date (FASE_2_P2_PROPOSTA.md, «Calendario e verifica delle lezioni»).

const World := preload("res://scripts/world/world.gd")
const ServicesPort := preload("res://scripts/world/services_port.gd")
const Calendar := preload("res://scripts/simulation/calendar.gd")

var span_before: int
var day_before: int
var date_before: int


func before_each() -> void:
	span_before = Calendar.span
	day_before = Calendar.anchor_day
	date_before = Calendar.anchor_date


func after_each() -> void:
	Calendar.span = span_before
	Calendar.anchor_day = day_before
	Calendar.anchor_date = date_before


func test_free_for_matches_the_routine_day_by_day() -> void:
	var w: Node = World.new()
	assert_true(w._calendar.load_default(), "calendario caricato")
	w._workplaces = {"carpenter": "bld_bottega", "barista": "bld_bar"}
	var people := [
		{"id": "a", "home": "h1", "job": "carpenter", "status": "worker", "age": 40},
		{"id": "b", "home": "h2", "job": "barista", "status": "worker", "age": 30},
		{"id": "c", "home": "h3", "job": "", "status": "student", "age": 15},
		{"id": "d", "home": "h4", "job": "", "status": "commuter", "age": 35},
		{"id": "e", "home": "h5", "job": "", "status": "retired", "age": 70},
	]
	for p: Dictionary in people:
		w.people_by_id[p["id"]] = p
	var port := ServicesPort.new(w)
	Calendar.span = 1
	Calendar.anchor_day = 1
	Calendar.anchor_date = 0
	var checked := 0
	for day in range(1, 15):
		var date := Calendar.date_of(day)
		for p: Dictionary in people:
			for from in range(7 * 60, 22 * 60, 30):
				for len in [60, 120]:
					var to: int = mini(from + len, 22 * 60)
					var home := true
					var m := from
					while m < to:
						home = home and w.routine_where(p, m, day) == p["home"]
						m += 30
					home = home and w.routine_where(p, to - 1, day) == p["home"]
					assert_eq(port.free_for(p["id"], date, from, to), home, "%s giorno %d %d-%d" % [p["id"], day, from, to])
					checked += 1
	assert_true(checked > 1000, "%d confronti" % checked)
	w.free()
