extends "res://tests/framework/test_case.gd"
## D-056: a job for the player, paid at the wake-up.

const PlayerWork := preload("res://scripts/economy/player_work.gd")
const Purse := preload("res://scripts/economy/purse.gd")

var w: RefCounted


func before_each() -> void:
	w = PlayerWork.new()
	w.load_default()


func test_data_loads() -> void:
	assert_true(w.errors.is_empty(), ", ".join(w.errors))


func test_hire_and_full_shift_pays_a_week() -> void:
	var st: Dictionary = w.hire(PlayerWork.empty(), "shop_clerk", 30, 3)["state"]
	assert_eq(st["job"], "shop_clerk")
	assert_false(w.hire(PlayerWork.empty(), "shop_clerk", 16, 3)["ok"], "mai minorenni")
	for minute in range(0, 1440, 15):
		st = w.clock_in(st, "bld_alimentari", minute, false, 15.0)
	var res: Dictionary = w.settle(st, false)
	assert_eq(res["share"], 1.0)
	assert_eq(int(res["cents"]), 31000)
	assert_false(res["warned"])
	assert_eq(float(res["state"]["worked"]), 0.0)


func test_wrong_place_or_closed_hours_do_not_count() -> void:
	var st: Dictionary = w.hire(PlayerWork.empty(), "shop_clerk", 30, 3)["state"]
	st = w.clock_in(st, "bld_bar_campanile", 600, false, 60.0)
	st = w.clock_in(st, "bld_alimentari", 14 * 60, false, 60.0)
	st = w.clock_in(st, "bld_alimentari", 600, true, 60.0)
	assert_eq(float(st["worked"]), 0.0, "altro posto, pausa pranzo, festivo")


func test_absences_warn_then_dismiss() -> void:
	var st: Dictionary = w.hire(PlayerWork.empty(), "garage_help", 30, 3)["state"]
	var r1: Dictionary = w.settle(st, false)
	assert_true(r1["warned"])
	assert_eq(int(r1["cents"]), 0)
	var r2: Dictionary = w.settle(r1["state"], false)
	assert_true(r2["fired"])
	assert_eq(r2["state"]["job"], "")
	assert_eq(int(w.settle(PlayerWork.empty(), false)["cents"]), 0)


func test_holiday_off_is_not_an_absence() -> void:
	var st: Dictionary = w.hire(PlayerWork.empty(), "shop_clerk", 30, 3)["state"]
	var r: Dictionary = w.settle(st, true)
	assert_false(r["warned"], "l'alimentari è chiuso nei festivi")
	assert_true(w.shift_minutes(w.offers["bar_help"], true) > 0, "il bar lavora anche nei festivi")


func test_employers_exist_and_pay_from_their_account() -> void:
	var WorldData := load("res://scripts/world/world_data.gd")
	var world: RefCounted = WorldData.new()
	world.load_all()
	var p := Purse.new()
	p.load_default()
	var eco: Dictionary = p.start(1)
	for o: Dictionary in w.data["offers"]:
		assert_false(world.buildings.get_building(o["workplace"]).is_empty(), "posto inesistente: " + o["workplace"])
		eco = Purse.endow(eco, o["workplace"], int(w.data["employer_capital"]), 1)
	var before := Purse.total(eco)
	var paid: Dictionary = p.pay(eco, "bld_alimentari", "player", 31000, "paga", 2, 420)
	assert_true(paid["ok"])
	assert_eq(Purse.total(paid["state"]), before, "la paga sposta soldi, non li crea")
	assert_eq(Purse.endow(eco, "player", 1, 1), eco, "la dotazione si dà una volta sola")


func test_save_roundtrip() -> void:
	var st: Dictionary = w.hire(PlayerWork.empty(), "bar_help", 30, 3)["state"]
	assert_eq(PlayerWork.from_saved(JSON.parse_string(JSON.stringify(st))), st)
	assert_eq(PlayerWork.from_saved(5), PlayerWork.empty())


# --- D-058: tasks during the shift ---------------------------------------

const WorkTasks := preload("res://scripts/economy/work_tasks.gd")


func _tasks() -> RefCounted:
	var t := WorkTasks.new()
	t.load_default()
	return t


func test_tasks_load_for_every_job() -> void:
	var t := _tasks()
	assert_true(t.errors.is_empty(), ", ".join(t.errors))
	for o: Dictionary in w.data["offers"]:
		assert_true((t.data["tasks"].get(o["id"], []) as Array).size() >= 3, "compiti per " + o["id"])


func test_tasks_come_with_time_worked() -> void:
	var t := _tasks()
	var st: Dictionary = w.hire(PlayerWork.empty(), "bar_help", 30, 3)["state"]
	assert_false(t.due(st), "appena assunto, niente compiti")
	st = w.clock_in(st, "bld_bar_campanile", 480, false, 45.0)
	assert_true(t.due(st))
	var task: Dictionary = t.pick(st, 3)
	assert_eq(task, t.pick(st, 3), "stesso giorno, stesso compito")
	var opts: Array = t.options(task, 3)
	assert_eq(opts.size(), 3)
	st = t.answer(st, "good")
	assert_false(t.due(st), "un compito alla volta")
	assert_eq(int(st["rating"]), 62)
	assert_eq(t.challenge(st, "active", 3)["mode"], "timing", "poi una sfida (D-158)")
	assert_eq(int(t.answer(st, "calm")["rating"]), 62, "con calma non cambia niente")


func test_bad_tasks_warn_but_do_not_cut_pay() -> void:
	var t := _tasks()
	var st: Dictionary = w.hire(PlayerWork.empty(), "bar_help", 30, 3)["state"]
	for minute in range(0, 1440, 15):
		st = w.clock_in(st, "bld_bar_campanile", minute, false, 15.0)
	for i in 8:
		st = t.answer(st, "bad" if i % 2 == 0 else "")
	assert_true(t.poor_day(st))
	var res: Dictionary = w.settle(st, false, t.poor_day(st))
	assert_eq(int(res["cents"]), 30000, "la paga segue le ore")
	assert_true(res["warned"])
	assert_eq(res["why"], "tasks")
	assert_eq(int(res["state"]["asked"]), 0, "conteggio azzerato")
	assert_true(int(res["state"]["rating"]) < 30, "l'opinione resta")
	var back := PlayerWork.from_saved(JSON.parse_string(JSON.stringify(res["state"])))
	assert_eq(int(back["rating"]), int(res["state"]["rating"]))
