extends "res://tests/framework/test_case.gd"
## Physical abilities: catalog, genetics, age curves, training (GDD §3.6,
## D-022..D-026). Statistical tests use fixed seeds, so they are stable.

const Catalog := preload("res://scripts/simulation/physical_catalog.gd")
const Genetics := preload("res://scripts/simulation/genetics.gd")
const Training := preload("res://scripts/simulation/training.gd")

var cat: RefCounted


func before_each() -> void:
	cat = Catalog.new()
	cat.load_default()


func test_catalog_loads_six_confirmed_abilities() -> void:
	assert_true(cat.errors.is_empty(), ", ".join(cat.errors))
	assert_eq(cat.ids, PackedStringArray(["strength", "endurance", "speed", "agility", "coordination", "dexterity"]))
	assert_eq(cat.loci_count, 3 * (2 + 6 + 6))
	assert_eq(cat.activities.size(), 7)


func test_paired_abilities_share_two_loci() -> void:
	var common := 0
	for locus in cat.loci_of("strength"):
		if locus in cat.loci_of("endurance"):
			common += 1
	assert_eq(common, 2)
	for locus in cat.loci_of("strength"):
		assert_false(locus in cat.loci_of("dexterity"), "forza e destrezza non condividono geni")


func test_catalog_rejects_bad_data() -> void:
	var bad := Catalog.new()
	assert_false(bad.load_texts("{", "{}"))
	var t := FileAccess.get_file_as_string(Catalog.ACTIVITIES_PATH).replace("\"strength\": 1.0", "\"flying\": 1.0")
	var bad2 := Catalog.new()
	assert_false(bad2.load_texts(FileAccess.get_file_as_string(Catalog.ABILITIES_PATH), t))


func test_player_allocation_limits() -> void:
	var ok := {"strength": 70, "endurance": 65, "speed": 55, "agility": 60, "coordination": 55, "dexterity": 55}
	assert_eq(cat.validate_player_allocation(ok), "")
	var over := ok.duplicate()
	over["strength"] = 90
	over["dexterity"] = 35
	assert_ne(cat.validate_player_allocation(over), "", "sopra 85")
	var short := ok.duplicate()
	short["speed"] = 50
	assert_ne(cat.validate_player_allocation(short), "", "totale diverso da 360")
	var missing := ok.duplicate()
	missing.erase("agility")
	assert_ne(cat.validate_player_allocation(missing), "")


func test_same_seed_same_child() -> void:
	var m := Genetics.random_genome(cat, Genetics.make_rng(42, "founders", "m"))
	var f := Genetics.random_genome(cat, Genetics.make_rng(42, "founders", "f"))
	var a := Genetics.inherit(cat, m, f, Genetics.make_rng(42, "genetics", "child_1"))
	var b := Genetics.inherit(cat, m, f, Genetics.make_rng(42, "genetics", "child_1"))
	var c := Genetics.inherit(cat, m, f, Genetics.make_rng(42, "genetics", "child_2"))
	assert_eq(a, b, "stesso seed e stesso id, stesso figlio")
	assert_ne(a, c, "fratelli diversi")


func test_potential_range() -> void:
	var zeros := PackedByteArray()
	zeros.resize(cat.loci_count * 2)
	var ones := zeros.duplicate()
	ones.fill(1)
	assert_near(Genetics.potential(cat, zeros, "speed"), 20.0)
	assert_near(Genetics.potential(cat, ones, "speed"), 100.0)
	assert_near(Genetics.potential(cat, ones, "speed", 5.0), 100.0, 0.0001, "limitato a 100")
	assert_near(Genetics.potential(cat, zeros, "speed", -5.0), 15.0)


func test_heritability_and_sibling_spread() -> void:
	# GDD §3.6: children follow the parents' mean (slope near 1), siblings differ.
	var xs: Array[float] = []
	var ys: Array[float] = []
	var sib_diff := 0.0
	var n := 600
	for i in n:
		var m := Genetics.random_genome(cat, Genetics.make_rng(7, "m", str(i)))
		var f := Genetics.random_genome(cat, Genetics.make_rng(7, "f", str(i)))
		var c1 := Genetics.inherit(cat, m, f, Genetics.make_rng(7, "c1", str(i)))
		var c2 := Genetics.inherit(cat, m, f, Genetics.make_rng(7, "c2", str(i)))
		xs.append((Genetics.potential(cat, m, "strength") + Genetics.potential(cat, f, "strength")) / 2.0)
		ys.append(Genetics.potential(cat, c1, "strength"))
		sib_diff += absf(Genetics.potential(cat, c1, "strength") - Genetics.potential(cat, c2, "strength"))
	var slope := _slope(xs, ys)
	assert_true(slope > 0.8 and slope < 1.2, "pendenza genitori-figli %.2f" % slope)
	sib_diff /= n
	assert_true(sib_diff > 4.0 and sib_diff < 12.0, "differenza media tra fratelli %.1f" % sib_diff)
	var sd := _sd(ys)
	assert_true(sd > 6.0 and sd < 14.0, "deviazione del potenziale %.1f" % sd)


func test_variety_survives_ten_generations() -> void:
	# Small closed town of 100, random mating, mutation on: no collapse to clones.
	var pop: Array[PackedByteArray] = []
	for i in 100:
		pop.append(Genetics.random_genome(cat, Genetics.make_rng(3, "g0", str(i))))
	for gen in 10:
		var next: Array[PackedByteArray] = []
		var rng := Genetics.make_rng(3, "mating", str(gen))
		for i in 100:
			var m := pop[rng.randi_range(0, 99)]
			var f := pop[rng.randi_range(0, 99)]
			next.append(Genetics.inherit(cat, m, f, Genetics.make_rng(3, "g%d" % (gen + 1), str(i))))
		pop = next
	var values: Array[float] = []
	for g in pop:
		values.append(Genetics.potential(cat, g, "agility"))
	assert_true(_sd(values) > 5.0, "varietà dopo 10 generazioni: %.1f" % _sd(values))


func test_age_curves_match_gdd_examples() -> void:
	# GDD §3.6: factors at 10 / 50 / 80 years.
	var expected := {"strength": [0.42, 0.88, 0.54], "speed": [0.65, 0.75, 0.33], "dexterity": [0.33, 0.98, 0.80]}
	var ages: Array[float] = [10.0, 50.0, 80.0]
	for ability: String in expected:
		var e: Array = expected[ability]
		for i in 3:
			assert_near(cat.age_factor(ability, ages[i]), e[i], 0.01, "%s a %d anni" % [ability, int(ages[i])])
	for ability in cat.ids:
		var p: Dictionary = cat.abilities[ability]
		assert_near(cat.age_factor(ability, p["peak_start"]), 1.0, 0.0001, "%s al picco" % ability)
		assert_true(cat.age_factor(ability, 120.0) >= float(p["floor"]), "%s mai sotto il minimo" % ability)
		assert_true(cat.age_factor(ability, 1.0) < cat.age_factor(ability, 12.0), "%s cresce" % ability)


func test_old_person_slow_but_skilled() -> void:
	var v_speed: float = Genetics.current_value(cat, 70.0, "speed", 80.0, 0.8)
	var v_dex: float = Genetics.current_value(cat, 70.0, "dexterity", 80.0, 0.8)
	assert_true(v_dex > v_speed * 2.0, "a 80 anni destrezza %.0f, velocità %.0f" % [v_dex, v_speed])


func test_month_of_training_is_noticeable() -> void:
	# GDD §3.6: ~4 points in a month at 3 medium sessions a week, ~12 in six months.
	var state := Training.new_state(cat, 0.8, 0)
	var rng := Genetics.make_rng(1, "training", "p")
	var day := 0
	for week in 26:
		for s in 3:
			_session_no_injury(state, "gym_weights", day, rng)
			day += 2
		day += 1
		if week == 3:
			var month := (float(state["development"]["strength"]) - 0.8) * 70.0
			assert_true(month > 3.0 and month < 5.0, "un mese: %.1f punti" % month)
	var half_year := (float(state["development"]["strength"]) - 0.8) * 70.0
	assert_true(half_year > 9.0 and half_year < 15.0, "sei mesi: %.1f punti" % half_year)
	assert_true(float(state["development"]["strength"]) <= 1.0)


func test_older_people_gain_less() -> void:
	var young := Training.session_gain(cat, 1.0, "medium", 1.0, 25.0, 1.0, 0.8)
	var old := Training.session_gain(cat, 1.0, "medium", 1.0, 70.0, 1.0, 0.8)
	assert_near(old / young, 0.4, 0.001)
	assert_near(Training.session_gain(cat, 1.0, "medium", 1.0, 25.0, 1.0, 1.0), 0.0, 0.0001, "al potenziale non si cresce")


func test_fatigue_halves_gains_and_sleep_recovers() -> void:
	var state := Training.new_state(cat, 0.8, 0)
	var rng := Genetics.make_rng(1, "training", "f")
	state["fatigue"] = 70.0
	var tired: float = Training.train(cat, state, "running", "medium", 1.0, 30.0, 1.0, 1, rng)["gains"]["endurance"]
	var expected := Training.session_gain(cat, 1.0, "medium", 1.0, 30.0, 1.0, 0.8) * 0.5
	assert_near(tired, expected, 0.00001)
	Training.rest_night(cat, state, 1.0)
	Training.rest_night(cat, state, 1.0)
	Training.rest_night(cat, state, 1.0)
	assert_true(float(state["fatigue"]) < 10.0)


func test_detraining_slides_to_sedentary_only() -> void:
	var state := Training.new_state(cat, 0.9, 0)
	for day in range(1, 200):
		Training.daily_detraining(cat, state, day)
	assert_near(float(state["development"]["speed"]), 0.7, 0.0001)
	var low := Training.new_state(cat, 0.65, 0)
	for day in range(1, 60):
		Training.daily_detraining(cat, low, day)
	assert_near(float(low["development"]["speed"]), 0.65, 0.0001, "chi è sotto il sedentario non scende oltre")


func test_injury_rate_and_effects() -> void:
	var p := Training.injury_chance(cat, 0.0, "medium", 30.0)
	assert_near(p, 0.002, 0.00001)
	assert_true(Training.injury_chance(cat, 75.0, "hard", 60.0) > p * 5.0, "fatica, intensità ed età aumentano il rischio")
	var injuries := 0
	var severe := 0
	for i in 20000:
		var state := Training.new_state(cat, 0.8, 0)
		var r: Dictionary = Training.train(cat, state, "five_a_side", "medium", 1.0, 30.0, 1.0, 0,
			Genetics.make_rng(5, "inj", str(i)))
		var inj: Dictionary = r["injury"]
		if inj.is_empty():
			continue
		injuries += 1
		assert_true(int(state["blocked_until"][inj["ability"]]) >= 7, "abilità bloccata")
		if inj["severe"]:
			severe += 1
	assert_true(injuries > 20 and injuries < 65, "infortuni su 20000 sessioni: %d" % injuries)
	assert_true(severe < injuries / 3 + 2, "gravi: %d su %d" % [severe, injuries])


func test_injured_ability_does_not_train() -> void:
	var state := Training.new_state(cat, 0.8, 0)
	state["blocked_until"]["strength"] = 30
	var r: Dictionary = Training.train(cat, state, "gym_weights", "medium", 1.0, 30.0, 1.0, 10,
		Genetics.make_rng(1, "x", "y"))
	assert_false(r["gains"].has("strength"))
	assert_true(r["gains"].has("endurance"))


## One session with injuries undone, so only the gain formula is measured.
func _session_no_injury(state: Dictionary, activity: String, day: int, rng: RandomNumberGenerator) -> void:
	var before: Dictionary = state["development"].duplicate()
	var r: Dictionary = Training.train(cat, state, activity, "medium", 1.0, 30.0, 1.0, day, rng)
	if not r["injury"].is_empty():
		state["development"] = before
		for k: String in r["gains"]:
			state["development"][k] = float(before[k]) + float(r["gains"][k])
		state["blocked_until"].clear()
		state["potential_loss"].clear()
	Training.rest_night(cat, state, 1.0)


static func _slope(xs: Array[float], ys: Array[float]) -> float:
	var mx := 0.0
	var my := 0.0
	for i in xs.size():
		mx += xs[i]
		my += ys[i]
	mx /= xs.size()
	my /= ys.size()
	var cov := 0.0
	var vx := 0.0
	for i in xs.size():
		cov += (xs[i] - mx) * (ys[i] - my)
		vx += (xs[i] - mx) * (xs[i] - mx)
	return cov / vx


static func _sd(v: Array[float]) -> float:
	var m := 0.0
	for x in v:
		m += x
	m /= v.size()
	var s := 0.0
	for x in v:
		s += (x - m) * (x - m)
	return sqrt(s / v.size())
