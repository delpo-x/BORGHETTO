extends "res://tests/framework/test_case.gd"
## D4: whoever works in a building enters it during their own shift, even when
## it is closed to the public. Opening hours and everyone else stay as they were.

const World := preload("res://scripts/world/world.gd")
const WorldDataScript := preload("res://scripts/world/world_data.gd")
const BuildingRegistry := preload("res://scripts/world/building_registry.gd")
const PlayerWork := preload("res://scripts/economy/player_work.gd")

const OFFICE := "bld_palazzo_uffici"

var w: Node
var workday := 0
var feast := 0


func before_each() -> void:
	w = World.new()
	w.data = WorldDataScript.new()
	w.data.load_all()
	assert_true(w._work.load_default(), "dati del lavoro")
	workday = 0
	feast = 0
	for d in range(1, 60):
		_at(d, 600)
		if w.holiday():
			feast = d if feast == 0 else feast
		elif workday == 0:
			workday = d
	assert_true(workday > 0 and feast > 0, "un giorno feriale e uno festivo")


func _done() -> void:
	w.free()


func _at(day: int, minute: int) -> void:
	w.clock.total_minutes = float((day - 1) * 1440 + minute)


func _job(id: String) -> void:
	w.work_state = PlayerWork.empty()
	w.work_state["job"] = id


func _enters(building: String, minute: int, day := -1) -> bool:
	_at(workday if day < 0 else day, minute)
	return w.door_verdict(w.data.buildings.get_building(building))["allowed"]


func test_office_worker_enters_at_the_start_of_each_part() -> void:
	_job("office_clerk")
	assert_true(_enters(OFFICE, 540), "9:00, inizio del turno")
	assert_true(_enters(OFFICE, 840), "14:00, palazzo chiuso al pubblico")
	_done()


func test_office_worker_enters_during_the_shift() -> void:
	_job("office_clerk")
	for m in [750, 765, 779, 860, 1050, 1079]:
		assert_true(_enters(OFFICE, m), "in turno alle %d:%02d" % [m / 60, m % 60])
	_done()


func test_no_entry_in_the_break_after_the_shift_or_on_a_holiday() -> void:
	_job("office_clerk")
	for m in [780, 810, 839, 1080, 1140, 480]:
		assert_false(_enters(OFFICE, m), "fuori turno alle %d:%02d" % [m / 60, m % 60])
	assert_false(_enters(OFFICE, 600, feast), "festivo: l'ufficio non lavora e il palazzo è chiuso")
	_done()


func test_public_hours_still_let_the_worker_in_off_shift() -> void:
	_job("office_clerk")
	assert_true(_enters(OFFICE, 515), "8:35, aperto al pubblico")
	assert_true(_enters(OFFICE, 1040), "17:20, aperto al pubblico")
	_done()


func test_nobody_else_gets_in() -> void:
	for job in ["", "shop_clerk", "bar_help", "workshop_help", "garage_help"]:
		_job(job)
		for m in [765, 840, 1060]:
			assert_false(_enters(OFFICE, m), "%s alle %d:%02d" % [job if job != "" else "senza lavoro", m / 60, m % 60])
	_done()


func test_the_shift_is_counted_and_paid_as_before() -> void:
	_job("office_clerk")
	var before: Dictionary = w.work_state.duplicate()
	for m in [765, 840, 1065]:
		_enters(OFFICE, m)
	assert_eq(w.work_state, before, "entrare non tocca le ore")
	var s: Dictionary = w.work_state
	for m in range(0, 1440, 15):
		s = w._work.clock_in(s, OFFICE, m, false, 15.0)
	assert_eq(float(s["worked"]), 480.0, "conta solo il turno, come prima")
	var r: Dictionary = w._work.settle(s, false)
	assert_eq(int(r["cents"]), int(w._work.offers["office_clerk"]["weekly_net"]), "paga piena")
	_done()


## Every other door, with or without a job, answers as the building alone does.
func test_other_buildings_answer_as_before() -> void:
	for job in ["", "office_clerk", "shop_clerk", "bar_help", "workshop_help", "garage_help"]:
		_job(job)
		var place := "" if job == "" else str(w._work.offers[job]["workplace"])
		for id: String in w.data.buildings.ids():
			var b: Dictionary = w.data.buildings.get_building(id)
			if id == place:
				continue
			for m in [300, 470, 515, 765, 840, 1065, 1200, 1400]:
				_at(workday, m)
				assert_eq(w.door_verdict(b), BuildingRegistry.can_enter(b, w.PLAYER_ID, m, false), "%s, %s, %d" % [job, b["id"], m])
	_done()


## Each job's own building: off shift the door is the building's.
func test_own_building_off_shift_is_the_building() -> void:
	for job in ["shop_clerk", "bar_help", "workshop_help", "garage_help", "office_clerk"]:
		_job(job)
		var o: Dictionary = w._work.offers[job]
		var b: Dictionary = w.data.buildings.get_building(str(o["workplace"]))
		for m in range(0, 1440, 15):
			_at(workday, m)
			var alone: bool = BuildingRegistry.can_enter(b, w.PLAYER_ID, m, false)["allowed"]
			assert_eq(w.door_verdict(b)["allowed"], alone or w._work.on_duty(o, m, false), "%s alle %d" % [job, m])
	_done()
