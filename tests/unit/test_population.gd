extends "res://tests/framework/test_case.gd"
## Population generator v1 (GDD §3.1, §17.4, §17.10; D-027).

const Generator := preload("res://scripts/simulation/population_generator.gd")

var gen: RefCounted


func before_each() -> void:
	gen = Generator.new()
	gen.load_default()


func test_catalogs_load() -> void:
	assert_true(gen.errors.is_empty(), ", ".join(gen.errors))
	assert_eq(gen.mandatory_places(), 59)


func test_same_seed_same_population() -> void:
	var a: Dictionary = gen.generate(12345)
	var g2: RefCounted = Generator.new()
	g2.load_default()
	var b: Dictionary = g2.generate(12345)
	assert_true(a["ok"], "; ".join(a["errors"]))
	assert_eq(a["fingerprint"], b["fingerprint"])


func test_different_seeds_differ() -> void:
	var a: Dictionary = gen.generate(1)
	var b: Dictionary = gen.generate(2)
	assert_ne(a["fingerprint"], b["fingerprint"])


func test_invariants_hold_on_200_seeds() -> void:
	var failed := 0
	var retries := 0
	for s in 200:
		var r: Dictionary = gen.generate(s * 7919 + 3)
		if not r["ok"]:
			failed += 1
			continue
		retries += int(r["attempt"])
		var people: Array = r["people"]
		assert_true(people.size() >= 145 and people.size() <= 155, "abitanti %d" % people.size())
		var minors := 0
		for p: Dictionary in people:
			if int(p["age"]) < 18:
				minors += 1
			if p["job"] == "actor":
				assert_eq(p["gender"], "M")
			if p["job"] == "actress":
				assert_eq(p["gender"], "F")
			assert_eq((p["physical"] as Dictionary).size(), 6)
			assert_eq((p["social"] as Dictionary).size(), 10)
		assert_true(minors >= 57, "minorenni %d" % minors)
	assert_eq(failed, 0, "semi senza mondo valido")
	print("  tentativi extra su 200 semi: %d" % retries)


func test_validate_catches_broken_world() -> void:
	var r: Dictionary = gen.generate(42)
	var people: Array = r["people"].duplicate(true)
	for p: Dictionary in people:
		if p["job"] != "":
			p["job"] = ""
			break
	assert_false(gen.validate(people, r["households"]).is_empty())


func test_household_fits_one_flat() -> void:
	var r: Dictionary = gen.generate(7)
	var cap := int(gen.pop_cat["unit_capacity"])
	for h: Dictionary in r["households"]:
		assert_true((h["members"] as Array).size() <= cap)
		assert_ne(str(h["home"]), "")
