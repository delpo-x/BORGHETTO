extends "res://tests/framework/test_case.gd"
## D-043: holding cells in the local police station.

const Custody := preload("res://scripts/social/custody.gd")

var c: RefCounted


func before_each() -> void:
	c = Custody.new()
	c.load_default()


func _p(id: String, age: int = 40) -> Dictionary:
	return {"id": id, "age": age}


func test_data_loads() -> void:
	assert_true(c.errors.is_empty(), ", ".join(c.errors))


func test_never_minors() -> void:
	var r: Dictionary = c.hold({}, _p("k", 16), 1, 600, 24, "prova")
	assert_false(r["ok"])
	assert_eq(r["reason"], "minore")


func test_cells_and_max_hours() -> void:
	var cus := {}
	for id in ["a", "b"]:
		var r: Dictionary = c.hold(cus, _p(id), 1, 600, 500, "prova", 7)
		assert_true(r["ok"])
		cus = r["custody"]
	assert_eq(int(cus["a"]["until_day"]), 1, "72 ore al massimo: con una settimana per giornata sono circa 10 ore d'orologio")
	assert_eq(int(cus["a"]["until_minute"]), 600 + roundi(72 * 60 / 7.0))
	var full: Dictionary = c.hold(cus, _p("c"), 1, 700, 1, "prova")
	assert_eq(full["reason"], "celle piene")
	assert_true(Custody.is_held(cus, "a", 1, 1000))
	assert_false(Custody.is_held(cus, "a", 1, 1300), "rilasciato in serata")
	assert_false(Custody.is_held(cus, "a", 2), "rilasciato dopo")
	assert_eq(Custody.released(cus, 2), {}, "le schede scadute spariscono")
	assert_true(c.hold(cus, _p("c"), 2, 600, 1, "prova")["ok"], "posto libero di nuovo")


func test_stay_follows_the_span() -> void:
	var day1: Dictionary = c.hold({}, _p("a"), 3, 600, 48, "rissa", 1)["custody"]["a"]
	assert_eq([day1["until_day"], day1["until_minute"]], [5, 600], "un giorno per giornata: due giornate intere")
	var month: Dictionary = c.hold({}, _p("a"), 3, 600, 48, "rissa", 60)["custody"]["a"]
	assert_eq([month["until_day"], month["until_minute"]], [3, 648], "due mesi per giornata: meno di un'ora")
	var late: Dictionary = c.hold({}, _p("a"), 3, 1400, 48, "rissa", 7)["custody"]["a"]
	assert_eq(int(late["until_day"]), 4, "a tarda sera si esce il giorno dopo")


func test_save_roundtrip() -> void:
	var raw := {"a": {"from_day": 2.0, "until_day": 3.0, "reason": "rissa"}, "bad": {"x": 1}, "worse": 3}
	var clean := Custody.from_saved(JSON.parse_string(JSON.stringify(raw)))
	assert_eq(clean.size(), 1)
	assert_true(c.describe(clean, "a", 2).contains("giorno 3"))
	assert_eq(c.describe(clean, "a", 9), "")


func test_station_is_on_the_map() -> void:
	var WorldData := load("res://scripts/world/world_data.gd")
	var NpcPlacement := load("res://scripts/npc/npc_placement.gd")
	var world: RefCounted = WorldData.new()
	world.load_all()
	assert_true(NpcPlacement.home_anchors(world.zones[WorldData.START_ZONE]).has(c.data["place"]))
