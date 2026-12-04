extends "res://tests/framework/test_case.gd"
## D-048: crimes and arrests among villagers.

const Crimes := preload("res://scripts/social/crimes.gd")
const Custody := preload("res://scripts/social/custody.gd")
const PopulationGenerator := preload("res://scripts/simulation/population_generator.gd")

var c: RefCounted
var cells: RefCounted


func before_each() -> void:
	c = Crimes.new()
	c.load_default()
	cells = Custody.new()
	cells.load_default()


func _p(id: String, age: int, honesty: int = 50, impulsiveness: int = 50) -> Dictionary:
	return {"id": id, "age": age, "traits": {"honesty": honesty, "impulsiveness": impulsiveness}}


func test_data_loads() -> void:
	assert_true(c.errors.is_empty(), ", ".join(c.errors))


func test_never_minors() -> void:
	for r in [0, 1, 2]:
		assert_false(c.theft(_p("k", 16, 0, 100), "shopping", r))
		assert_false(c.brawl(_p("k", 17, 50, 100), _p("a", 40), r))


func test_honesty_and_impulse_matter() -> void:
	var count := func(p: Dictionary) -> int:
		var n := 0
		for r in 10000:
			if c.theft(p, "shopping", r):
				n += 1
		return n
	assert_eq(count.call(_p("saint", 40, 100, 50)), 0, "chi è onestissimo non ruba")
	assert_true(count.call(_p("rogue", 40, 0, 100)) > count.call(_p("avg", 40)), "disonesto e impulsivo ruba di più")
	assert_false(c.theft(_p("rogue", 40, 0, 100), "bar", 0), "solo mentre fa compere")


func test_police_on_duty_catches_more() -> void:
	assert_eq(c.caught_chance(0), 30)
	assert_eq(c.caught_chance(2), 80)
	assert_eq(c.caught_chance(9), 90)


func test_settle_arrests_or_reports() -> void:
	var people := {"a": _p("a", 40), "b": _p("b", 30), "x": _p("x", 50)}
	var res: Dictionary = c.settle("rissa", ["a", "b"], "bld_bar_campanile", 3, 600, 1, 10, {}, cells, people)
	assert_eq(res["record"]["outcome"], "arrested")
	assert_true(Custody.is_held(res["custody"], "a", 3) and Custody.is_held(res["custody"], "b", 3))
	var full: Dictionary = c.settle("furto", ["x"], "bld_alimentari", 3, 610, 1, 10, res["custody"], cells, people)
	assert_eq(full["record"]["outcome"], "reported", "celle piene: denunciato")
	var free: Dictionary = c.settle("furto", ["x"], "bld_alimentari", 3, 610, 0, 99, {}, cells, people)
	assert_eq(free["record"]["outcome"], "unsolved")
	assert_eq(free["custody"], {})
	var log: Array = c.add([], res["record"])
	assert_true(c.describe(log, "a").contains("rissa, arrestato"))


func test_save_roundtrip() -> void:
	var raw := [{"day": 2.0, "minute": 600.0, "kind": "furto", "who": ["npc_001"], "place": "x", "outcome": "arrested"}, {"bad": 1}, 3]
	var clean := Crimes.from_saved(JSON.parse_string(JSON.stringify(raw)))
	assert_eq(clean.size(), 1)
	assert_eq(clean[0]["day"], 2)


func test_crime_is_rare_in_town() -> void:
	# A whole town shopping two hours a day for 30 days: a handful of thefts.
	var gen := PopulationGenerator.new()
	gen.load_default()
	var pop: Dictionary = gen.generate(42)
	var n := 0
	for q in range(30 * 8):
		for p: Dictionary in pop["people"]:
			if c.theft(p, "shopping", Crimes.roll(42, q, "theft", p["id"])):
				n += 1
	print("  furti in 30 giorni (tutti a fare la spesa 2 ore al giorno): ", n)
	assert_true(n <= 20, "il paese rispetta la legge: %d" % n)
