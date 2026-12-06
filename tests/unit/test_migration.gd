extends "res://tests/framework/test_case.gd"
## People who leave and come (D-090).

const Migration := preload("res://scripts/simulation/migration.gd")
const PopulationGenerator := preload("res://scripts/simulation/population_generator.gd")

var mg: RefCounted


func before_each() -> void:
	mg = Migration.new()
	mg.load_default()


func test_hard_weeks_and_leaving() -> void:
	var idle := [{"status": "unemployed"}]
	assert_true(mg.hard_week(idle, 1000, false), "senza lavoro e senza soldi")
	assert_false(mg.hard_week(idle, 900000, false), "senza lavoro ma con risparmi")
	assert_false(mg.hard_week([{"status": "worker"}], 0, true), "chi lavora resta")
	assert_false(mg.hard_week([{"status": "retired"}], 0, false), "la pensione basta")
	assert_true(mg.hard_week(idle, 900000, true), "ospite senza lavoro")
	assert_false(mg.leaves(5))
	assert_true(mg.leaves(6))


func test_arrivals_follow_wage_and_rent() -> void:
	var cheap := 0
	var dear := 0
	for w in 400:
		if mg.arrives(40000, 8000.0, 1, "lawyer", w, 0):
			cheap += 1
		if mg.arrives(40000, 40000.0, 1, "lawyer", w, 0):
			dear += 1
	assert_true(cheap > dear * 2, "affitti alti, meno arrivi")
	var fam: Array = mg.family(1, "lawyer", 7)
	assert_eq(str(fam[0]["job"]), "lawyer")
	assert_eq(mg.family(1, "lawyer", 7), fam, "fissato dal seme")


func test_newcomer_is_a_full_villager() -> void:
	var gen := PopulationGenerator.new()
	assert_true(gen.load_default())
	var pop: Dictionary = gen.generate(42)
	var p: Dictionary = gen.newcomer(pop["people"], 33, "F", "", "lawyer", 42)
	for k in ["first_name", "surname", "traits", "appearance", "genome", "potential", "physical", "social"]:
		assert_true(p.has(k), k)
	assert_eq(str(p["status"]), "worker")
	assert_false(pop["people"].any(func(o: Dictionary) -> bool: return o["id"] == p["id"]), "id nuovo")
