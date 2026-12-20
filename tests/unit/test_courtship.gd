extends "res://tests/framework/test_case.gd"
## D-035: courtship steps, consent by thresholds, player profile.

const Courtship := preload("res://scripts/social/courtship.gd")
const PlayerProfile := preload("res://scripts/simulation/player_profile.gd")
const Appearance := preload("res://scripts/simulation/appearance.gd")
const Attraction := preload("res://scripts/social/attraction.gd")

var c: RefCounted


func before_each() -> void:
	c = Courtship.new()
	c.load_default()


func _npc(age: int = 30, partner: String = "", honesty: int = 50) -> Dictionary:
	return {"id": "npc_001", "age": age, "gender": "F", "partner": partner, "traits": {"honesty": honesty}}


func _ctx(warmth: int, fam: int, attr: int, stage: String = "") -> Dictionary:
	return {"rel": {"warmth": warmth, "familiarity": fam, "romance": stage}, "attraction": attr, "seed": 1, "day": 1}


func test_data_loads() -> void:
	assert_true(c.errors.is_empty(), ", ".join(c.errors))


func test_no_courtship_with_minors() -> void:
	assert_eq(c.available(_npc(17), {}), [])
	var r: Dictionary = c.resolve("invite", _npc(16), _ctx(100, 100, 100))
	assert_false(r["valid"])
	assert_false(r["ok"])
	assert_eq(r["stage"], "")


func test_steps_follow_the_stages() -> void:
	var ids: Array = c.available(_npc(), {}).map(func(a: Dictionary) -> String: return a["id"])
	assert_eq(ids, ["compliment", "invite"])
	assert_false(c.resolve("declare", _npc(), _ctx(100, 100, 100))["valid"], "niente dichiarazione senza frequentarsi")


func test_consent_needs_every_threshold() -> void:
	assert_eq(c.resolve("invite", _npc(), _ctx(15, 20, 55))["stage"], "dating")
	var low: Dictionary = c.resolve("invite", _npc(), _ctx(80, 80, 54))
	assert_false(low["ok"], "attrazione sotto soglia")
	assert_eq(low["warmth"], -3)
	assert_eq(c.resolve("declare", _npc(), _ctx(40, 40, 60, "dating"))["stage"], "couple")
	assert_eq(c.resolve("propose", _npc(), _ctx(70, 70, 55, "living"))["stage"], "married")
	assert_eq(c.resolve("break_up", _npc(), _ctx(0, 0, 0, "living"))["stage"], "ex")
	assert_false(c.resolve("break_up", _npc(), _ctx(0, 0, 0, "married"))["valid"], "chapter 3: a spouse is not left, the pair separates")


func test_same_inputs_same_answer() -> void:
	assert_eq(c.resolve("invite", _npc(), _ctx(30, 30, 60)), c.resolve("invite", _npc(), _ctx(30, 30, 60)))


func test_once_per_day() -> void:
	var ctx := _ctx(80, 80, 80)
	ctx["tried"] = true
	var r: Dictionary = c.resolve("invite", _npc(), ctx)
	assert_false(r["valid"])
	assert_eq(r["stage"], "")


func test_partner_makes_it_harder_and_honest_ones_refuse() -> void:
	assert_false(c.resolve("invite", _npc(30, "npc_009"), _ctx(15, 20, 55))["ok"])
	assert_true(c.resolve("invite", _npc(30, "npc_009"), _ctx(30, 35, 70))["ok"])
	assert_false(c.resolve("invite", _npc(30, "npc_009", 80), _ctx(100, 100, 100))["ok"])


func test_player_profile_is_an_adult_with_looks() -> void:
	var ap := Appearance.new()
	ap.load_default()
	var bad := PlayerProfile.default_choice()
	bad["age"] = 16
	assert_false(PlayerProfile.validate(bad, ap).is_empty())
	var ch := PlayerProfile.default_choice()
	ch["gender"] = "F"
	ch["height_cm"] = 170
	ch["build"] = "slim"
	assert_true(PlayerProfile.validate(ch, ap).is_empty())
	var p := PlayerProfile.build(ch)
	assert_eq(ap.height_cm(p["appearance"], 30), 170.0, "statura scelta = statura vista")
	assert_eq(p["appearance"]["beard"], "none")
	assert_eq(PlayerProfile.from_saved({"choice": ch}, ap)["gender"], "F")
	assert_eq(PlayerProfile.from_saved({"choice": {}}, ap), {}, "nessuna scelta: si riapre la creazione")
	assert_eq(PlayerProfile.from_saved({"choice": {"gender": "F"}}, ap)["gender"], "F", "scelte parziali: il resto di partenza")
	assert_eq(PlayerProfile.from_saved(null, ap), {})


func test_villager_attraction_to_the_player() -> void:
	var ap := Appearance.new()
	ap.load_default()
	var at := Attraction.new()
	at.load_default(ap)
	var me := PlayerProfile.build(PlayerProfile.default_choice())
	var anyp := {"hair": "any", "eyes": "any", "height": "any", "build": "any", "beard": "any"}
	var her := {"id": "npc_001", "gender": "F", "age": 30, "appearance": ap.generate({"gender": "F"}, [], RandomNumberGenerator.new()),
		"attraction": {"orientation": "hetero", "prefs": anyp}}
	assert_eq(at.attraction(her, me), 50)
	her["attraction"]["orientation"] = "homo"
	assert_eq(at.attraction(her, me), 0)


func test_exceptions_are_rare_and_never_with_minors() -> void:
	var spark := 0
	var cold := 0
	for day in 1000:
		var below := _ctx(0, 0, 40)
		below["day"] = day
		if c.resolve("invite", _npc(), below)["exception"] == "spark":
			spark += 1
		var above := _ctx(90, 90, 90)
		above["day"] = day
		if c.resolve("invite", _npc(), above)["exception"] == "cold_feet":
			cold += 1
		var kid := _ctx(90, 90, 90)
		kid["day"] = day
		assert_false(c.resolve("invite", _npc(17), kid)["ok"])
	assert_true(spark > 20 and spark < 90, "colpi di fulmine %d/1000" % spark)
	assert_true(cold > 5 and cold < 40, "ripensamenti %d/1000" % cold)


func test_no_spark_outside_orientation() -> void:
	for day in 300:
		var ctx := _ctx(90, 90, 0)
		ctx["day"] = day
		assert_false(c.resolve("invite", _npc(), ctx)["ok"])


func test_town_has_one_or_two_exceptional_villagers() -> void:
	var gen = load("res://scripts/simulation/population_generator.gd").new()
	gen.load_default()
	for seed_n in [1, 42, 777]:
		var people: Array = gen.generate(seed_n)["people"]
		var ex := people.filter(func(p: Dictionary) -> bool: return p.has("exceptional"))
		assert_true(ex.size() >= 1 and ex.size() <= 2, "seed %d: %d" % [seed_n, ex.size()])
		for p: Dictionary in ex:
			if p["exceptional"] == "beauty":
				assert_true(int(p["age"]) >= 18)



func test_saved_spot_restores_only_valid_cells() -> void:
	var WorldData := load("res://scripts/world/world_data.gd")
	var world: RefCounted = WorldData.new()
	world.load_all()
	var zone: RefCounted = world.zones[WorldData.START_ZONE]
	var spawn: Vector2i = zone.spawns[WorldData.START_SPAWN]
	var ok := PlayerProfile.saved_spot({"zone": zone.id, "cell": [spawn.x, spawn.y]}, world.zones)
	assert_eq(ok, {"zone": zone.id, "cell": spawn})
	assert_eq(PlayerProfile.saved_spot({"zone": "nowhere", "cell": [1, 1]}, world.zones), {})
	assert_eq(PlayerProfile.saved_spot({"zone": zone.id, "cell": [-5, -5]}, world.zones), {})
	assert_eq(PlayerProfile.saved_spot("rotto", world.zones), {})


func test_night_needs_dating_and_never_a_minor() -> void:
	var rel := {"warmth": 50, "familiarity": 50, "romance": "dating"}
	var r: Dictionary = c.resolve("night", _npc(), {"rel": rel, "attraction": 80})
	assert_true(r["ok"], "adulti che si frequentano")
	assert_false(c.resolve("night", _npc(), {"rel": {"warmth": 50, "familiarity": 50, "romance": ""}, "attraction": 80})["valid"], "prima vi frequentate")
	assert_false(c.resolve("night", _npc(16), {"rel": rel, "attraction": 80})["ok"], "mai minori")
