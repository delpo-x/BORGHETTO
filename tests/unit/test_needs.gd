extends "res://tests/framework/test_case.gd"
## D-041: needs of villagers and free-time choices.

const Needs := preload("res://scripts/npc/needs.gd")
const PopulationGenerator := preload("res://scripts/simulation/population_generator.gd")
const Routine := preload("res://scripts/npc/routine.gd")

var n: RefCounted


func before_each() -> void:
	n = Needs.new()
	n.load_default()


func _p(id: String, age: int = 40) -> Dictionary:
	return {"id": id, "age": age, "home": "house_0", "job": "", "status": "retired", "traits": {"extraversion": 50, "curiosity": 50}}


func _st(hunger: float, energy: float, social: float, fun: float, errands: float) -> Dictionary:
	return {"hunger": hunger, "energy": energy, "social": social, "fun": fun, "errands": errands, "doing": ""}


func test_data_loads() -> void:
	assert_true(n.errors.is_empty(), ", ".join(n.errors))


func test_phase() -> void:
	var p := _p("a")
	assert_eq(Needs.phase(p, "house_0", 23 * 60), "night")
	assert_eq(Needs.phase(p, "house_0", 10 * 60), "free")
	assert_eq(Needs.phase(p, "bld_forno", 10 * 60), "work")


func test_choice_follows_the_pressing_need() -> void:
	var p := _p("a")
	assert_eq(n.choose(p, _st(90, 10, 10, 10, 10), 10 * 60, 1, "")["id"], "home", "fame: si mangia a casa")
	assert_eq(n.choose(p, _st(5, 5, 90, 30, 5), 10 * 60, 1, "")["id"], "bar", "solitudine: al bar")
	assert_eq(n.choose(p, _st(5, 5, 10, 5, 95), 10 * 60, 1, "")["id"], "shopping", "commissioni: la spesa")


func test_closed_places_and_age_limits() -> void:
	var p := _p("a")
	assert_true(n.choose(p, _st(5, 5, 10, 5, 95), 14 * 60, 1, "")["id"] != "shopping", "alimentari chiuso a pranzo")
	var kid := _p("k", 9)
	for minute in [9 * 60, 16 * 60, 20 * 60]:
		assert_eq(n.choose(kid, _st(5, 5, 99, 99, 0), minute, 1, "")["id"], "home", "i bambini restano a casa")
	assert_true(n.choose(_p("t", 13), _st(5, 5, 99, 10, 0), 10 * 60, 1, "")["id"] != "bar", "niente bar sotto i 14 anni")


func test_needs_rise_and_night_rests() -> void:
	var p := _p("a")
	var st := {"a": _st(0, 50, 0, 0, 0)}
	st = n.tick(st, [p], {"a": "bld_forno"}, 10 * 60, 40, 1)
	assert_true(float(st["a"]["hunger"]) > 0.0, "la fame sale al lavoro")
	var night: Dictionary = n.tick(st, [p], {"a": ""}, 23 * 60, 92, 1)
	assert_true(float(night["a"]["energy"]) < float(st["a"]["energy"]), "di notte si riposa")
	assert_eq(night["a"]["doing"], "")


func test_a_day_in_town_is_plausible_and_fixed() -> void:
	var gen := PopulationGenerator.new()
	gen.load_default()
	var pop: Dictionary = gen.generate(42)
	var workplaces := Routine.workplaces_from(gen.jobs_cat)
	var run := func() -> Dictionary:
		var st := {}
		var counts := {}
		for q in range(28, 88):  # 7:00 .. 22:00
			var minute := q * 15
			var usual := {}
			for p: Dictionary in pop["people"]:
				usual[p["id"]] = Routine.where(p, minute, workplaces)
			st = n.tick(st, pop["people"], usual, minute, q, 42)
			for id: String in st:
				var d: String = st[id]["doing"]
				if d != "":
					counts[d] = int(counts.get(d, 0)) + 1
		return {"state": st, "counts": counts}
	var a: Dictionary = run.call()
	var b: Dictionary = run.call()
	assert_eq(a, b, "stesso mondo, stessa giornata")
	var c: Dictionary = a["counts"]
	var out := int(c.get("bar", 0)) + int(c.get("shopping", 0)) + int(c.get("shops", 0)) \
		+ int(c.get("stroll_north", 0)) + int(c.get("stroll_south", 0))
	print("  giornata seed 42: ", c)
	assert_true(int(c.get("home", 0)) > out, "di norma il tempo libero si passa a casa: %s" % str(c))
	assert_true(out > 0 and int(c.get("bar", 0)) > 0 and int(c.get("shopping", 0)) > 0, "ma si esce: %s" % str(c))
	for id: String in a["state"]:
		for k in ["hunger", "energy", "social", "fun", "errands"]:
			assert_true(float(a["state"][id][k]) < 100.0, "%s di %s fuori controllo" % [k, id])


func test_save_roundtrip() -> void:
	var raw := {"npc_001": {"hunger": 150.0, "energy": "x", "doing": "volo"}, "bad": 2}
	var clean: Dictionary = n.from_saved(JSON.parse_string(JSON.stringify(raw)))
	assert_eq(clean.size(), 1)
	assert_eq(float(clean["npc_001"]["hunger"]), 100.0)
	assert_eq(clean["npc_001"]["doing"], "")
	assert_true(n.describe(clean["npc_001"]).contains("fame"))


func test_every_place_is_on_the_map() -> void:
	# D-042: activities and workplaces must have an anchor on the map,
	# or villagers sent there would vanish.
	var WorldData := load("res://scripts/world/world_data.gd")
	var NpcPlacement := load("res://scripts/npc/npc_placement.gd")
	var world: RefCounted = WorldData.new()
	world.load_all()
	var anchors := {}
	for zid: String in world.zones:
		anchors.merge(NpcPlacement.home_anchors(world.zones[zid]))
	for a: Dictionary in n.data["activities"]:
		if a["place"] != "home":
			assert_true(anchors.has(a["place"]), "luogo di '%s' senza porta: %s" % [a["id"], a["place"]])
	assert_true(anchors.has("bld_chiesa"), "chiesa")
	assert_true(anchors.has("piazza"), "piazza")
