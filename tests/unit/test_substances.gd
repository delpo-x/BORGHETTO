extends "res://tests/framework/test_case.gd"
## D-054: alcohol, tobacco and drugs. Adults only, normal effects.

const Substances := preload("res://scripts/social/substances.gd")
const PopulationGenerator := preload("res://scripts/simulation/population_generator.gd")

var s: RefCounted


func before_each() -> void:
	s = Substances.new()
	s.load_default()


func test_data_loads() -> void:
	assert_true(s.errors.is_empty(), ", ".join(s.errors))


func test_never_minors() -> void:
	assert_false(s.allowed({"age": 17}))
	assert_true(s.allowed({"age": 18}))
	var gen := PopulationGenerator.new()
	gen.load_default()
	for p: Dictionary in gen.generate(42)["people"]:
		if int(p["age"]) < 18:
			assert_eq(s.habits_of(p, 42), {"tobacco": "", "drinker": false, "drug": ""}, "nessun vizio sotto i 18")


func test_widmark_and_levels() -> void:
	var st: Dictionary = Substances.empty()
	for i in 3:
		st = s.use(st, "beer", 0.0, 80.0, "M")["state"]
	# 48 g / (80 x 0.68) = 0.88 g/L
	assert_true(absf(float(st["bac"]) - 0.88) < 0.02, str(st["bac"]))
	assert_eq(s.level(float(st["bac"])), "brillo")
	var f: Dictionary = s.use(Substances.empty(), "beer", 0.0, 60.0, "F")["state"]
	assert_true(float(f["bac"]) > 0.45, "a parità di bevuta una donna più leggera sale di più")
	var later: Dictionary = s.wear_off(st, 3.0)
	assert_true(absf(float(later["bac"]) - 0.43) < 0.02, "0,15 g/L l'ora")
	assert_true(s.sway(st) > 0.0 and s.sway(Substances.empty()) == 0.0)


func test_too_much_passes_out_and_hangover() -> void:
	var st: Dictionary = Substances.empty()
	var out := false
	for i in 20:
		var r: Dictionary = s.use(st, "spirits", 0.0, 70.0, "M")
		st = r["state"]
		out = r["passed_out"]
		if out:
			break
	assert_true(out, "con troppa grappa si perdono i sensi")
	var m: Dictionary = s.morning(st, 2000.0)
	assert_true(m["hangover"])
	assert_eq(float(m["state"]["bac"]), 0.0)


func test_tobacco_habit_and_craving() -> void:
	var st: Dictionary = s.buy(Substances.empty(), "cigarette")
	assert_eq(int(st["stash"]["cigarette"]), 20)
	for i in 12:
		st = s.take_from_stash(st, "cigarette")
		st = s.use(st, "cigarette", float(i * 60), 70.0, "M")["state"]
	assert_eq(int(st["stash"]["cigarette"]), 8)
	assert_eq(s.craving(st, 11.0 * 60.0 + 30.0), "", "appena fumato")
	assert_eq(s.craving(st, 11.0 * 60.0 + 200.0), "cigarette", "dopo qualche ora ne vuoi un'altra")


func test_habits_are_rare_and_fixed() -> void:
	var gen := PopulationGenerator.new()
	gen.load_default()
	var people: Array = gen.generate(42)["people"]
	var smokers := 0
	var users := 0
	var adults := 0
	for p: Dictionary in people:
		if int(p["age"]) < 18:
			continue
		adults += 1
		var h: Dictionary = s.habits_of(p, 42)
		assert_eq(h, s.habits_of(p, 42))
		smokers += 1 if h["tobacco"] != "" else 0
		users += 1 if h["drug"] != "" else 0
	print("  fumatori %d, consumatori di droghe %d su %d adulti" % [smokers, users, adults])
	assert_true(smokers > adults / 10 and smokers < adults / 2)
	assert_true(users < adults / 10, "le droghe sono un'eccezione")


func test_offer_and_save_roundtrip() -> void:
	assert_eq(s.offer({"job": "police_officer"}, {"drug": ""}, 90), "police")
	assert_eq(s.offer({"job": ""}, {"drug": "cannabis"}, 0), "no", "solo a chi sta simpatico")
	assert_eq(s.offer({"job": ""}, {"drug": "cannabis"}, 60), "yes")
	var st: Dictionary = s.buy(Substances.empty(), "cigar")
	var back := Substances.from_saved(JSON.parse_string(JSON.stringify(st)))
	assert_eq(int(back["stash"]["cigar"]), 5)
	assert_eq(Substances.from_saved("x"), Substances.empty())
