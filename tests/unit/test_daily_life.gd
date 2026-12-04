extends "res://tests/framework/test_case.gd"
## Save, clock and daily routine v1.

const Generator := preload("res://scripts/simulation/population_generator.gd")
const WorldSave := preload("res://scripts/persistence/world_save.gd")
const GameClock := preload("res://scripts/simulation/game_clock.gd")
const Routine := preload("res://scripts/npc/routine.gd")
const WorldData := preload("res://scripts/world/world_data.gd")
const NpcPlacement := preload("res://scripts/npc/npc_placement.gd")
const PATH := "user://test_saves/world.json"

var gen: RefCounted
var pop: Dictionary


func before_each() -> void:
	gen = Generator.new()
	gen.load_default()
	pop = gen.generate(99)


func _person(job: String, status: String, age: int) -> Dictionary:
	return {"id": "x", "home": "house_0", "job": job, "status": status, "age": age}


func test_save_round_trip_keeps_fingerprint() -> void:
	var s := WorldSave.new()
	assert_true(s.save(PATH, {"world_seed": 99, "generator_version": Generator.VERSION,
		"clock_minutes": 600.0, "people": pop["people"], "households": pop["households"]}), ", ".join(s.errors))
	var back := s.load_for(PATH, 99, Generator.VERSION)
	assert_false(back.is_empty(), ", ".join(s.errors))
	assert_eq(Generator.fingerprint(back["people"]), Generator.fingerprint(pop["people"]))
	assert_eq(float(back["clock_minutes"]), 600.0)
	assert_false(FileAccess.file_exists(PATH + ".tmp"))


func test_save_of_other_world_is_ignored() -> void:
	var s := WorldSave.new()
	s.save(PATH, {"world_seed": 99, "generator_version": Generator.VERSION,
		"people": pop["people"], "households": pop["households"]})
	assert_true(s.load_for(PATH, 100, Generator.VERSION).is_empty())
	assert_true(s.load_for(PATH, 99, Generator.VERSION + 1).is_empty())
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("{rotto")
	f.close()
	assert_true(s.load_for(PATH, 99, Generator.VERSION).is_empty())
	assert_contains_text(s.errors, "illeggibile")


func test_clock_counts_days_and_hours() -> void:
	var c := GameClock.new()
	assert_eq(c.label(), "Giorno 1, 08:00")
	c.advance(150.0, 0.4)
	assert_eq(c.label(), "Giorno 1, 09:00")
	c.advance(-10.0, 0.4)
	assert_eq(c.label(), "Giorno 1, 09:00")
	c.total_minutes = 24 * 60 + 5
	assert_eq(c.label(), "Giorno 2, 00:05")


func test_routine_timetable() -> void:
	var wp := {"baker": "bld_portici_nord"}
	var worker := _person("baker", "worker", 40)
	assert_eq(Routine.where(worker, 3 * 60, wp), "")
	assert_eq(Routine.where(worker, 9 * 60, wp), "bld_portici_nord")
	assert_eq(Routine.where(worker, 14 * 60, wp), "house_0")
	var pupil := _person("", "child", 8)
	assert_eq(Routine.where(pupil, 10 * 60, wp), Routine.SCHOOL)
	assert_eq(Routine.where(_person("", "child", 3), 10 * 60, wp), "house_0")
	assert_eq(Routine.where(_person("", "commuter", 35), 12 * 60, wp), "")
	assert_eq(Routine.where(_person("", "retired", 75), 12 * 60, wp), "house_0")


func test_every_workplace_is_on_the_map_or_declared_absent() -> void:
	var world := WorldData.new()
	world.load_all()
	var anchors := NpcPlacement.home_anchors(world.zones[WorldData.START_ZONE])
	var missing := PackedStringArray()
	for wp: String in Routine.workplaces_from(gen.jobs_cat).values():
		if wp != "" and not anchors.has(wp) and not missing.has(wp):
			missing.append(wp)
	# D-042: the church door is linked; only the winery's own id is spelled
	# without the prefix, and it has a door too.
	assert_eq(missing, PackedStringArray())
	assert_true(anchors.has(Routine.SCHOOL))


func test_morning_village_has_pupils_by_the_school() -> void:
	var world := WorldData.new()
	world.load_all()
	var zone = world.zones[WorldData.START_ZONE]
	var wp := Routine.workplaces_from(gen.jobs_cat)
	var where: Dictionary = {}
	var at_school := 0
	for p: Dictionary in pop["people"]:
		where[p["id"]] = Routine.where(p, 10 * 60, wp)
		if where[p["id"]] == Routine.SCHOOL:
			at_school += 1
	var cells := NpcPlacement.place(zone, pop["people"], where)
	var school_cell: Vector2i = NpcPlacement.home_anchors(zone)[Routine.SCHOOL]
	var near := 0
	for npc_id: String in cells:
		if where[npc_id] == Routine.SCHOOL:
			near += 1
			assert_true((cells[npc_id] - school_cell).length() <= NpcPlacement.MAX_RADIUS)
	assert_true(at_school > 20)
	assert_eq(near, at_school, "alunni senza posto vicino alla scuola")
	var night := NpcPlacement.place(zone, pop["people"], _all(pop["people"], ""))
	assert_true(night.is_empty(), "di notte non c'è nessuno in strada")


func _all(people: Array, v: String) -> Dictionary:
	var d: Dictionary = {}
	for p: Dictionary in people:
		d[p["id"]] = v
	return d
