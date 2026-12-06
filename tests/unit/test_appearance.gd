extends "res://tests/framework/test_case.gd"
## D-033: visible appearance, inherited and described.

const Appearance := preload("res://scripts/simulation/appearance.gd")
const Attraction := preload("res://scripts/social/attraction.gd")
const PopulationGenerator := preload("res://scripts/simulation/population_generator.gd")

var ap: RefCounted


func before_each() -> void:
	ap = Appearance.new()
	ap.load_default()


func _rng(n: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = n
	return r


func test_catalog_loads() -> void:
	assert_true(ap.errors.is_empty(), ", ".join(ap.errors))
	assert_false(Appearance.new().load_text('{"schema_version": 1}'))


func test_same_seed_same_look() -> void:
	var p := {"gender": "F"}
	assert_eq(ap.generate(p, [], _rng(7)), ap.generate(p, [], _rng(7)))


func test_colours_are_mostly_inherited() -> void:
	var mum: Dictionary = ap.generate({"gender": "F"}, [], _rng(1))
	var dad: Dictionary = ap.generate({"gender": "M"}, [], _rng(2))
	mum["eyes"] = "green"
	dad["eyes"] = "green"
	var same := 0
	for i in 200:
		if ap.generate({"gender": "M"}, [mum, dad], _rng(100 + i))["eyes"] == "green":
			same += 1
	assert_true(same > 150, "occhi verdi ereditati %d/200" % same)


func test_tall_parents_make_taller_children() -> void:
	var mum := {"sex": "F", "adult_height_cm": 178.0, "skin": "fair", "hair": "blond", "eyes": "blue"}
	var dad := {"sex": "M", "adult_height_cm": 195.0, "skin": "fair", "hair": "blond", "eyes": "blue"}
	var total := 0.0
	for i in 100:
		total += float(ap.generate({"gender": "M"}, [mum, dad], _rng(i))["adult_height_cm"])
	assert_true(total / 100.0 > 181.0, "media figli %.1f" % (total / 100.0))


func test_height_grows_then_shrinks_and_stays_in_range() -> void:
	var a := {"adult_height_cm": 180.0}
	assert_true(ap.height_cm(a, 5) < ap.height_cm(a, 12))
	assert_eq(ap.height_cm(a, 30), 180.0)
	assert_true(ap.height_cm(a, 85) < 180.0)
	for i in 300:
		var g: Dictionary = ap.generate({"gender": "F" if i % 2 else "M"}, [], _rng(i))
		assert_true(float(g["adult_height_cm"]) >= 145.0 and float(g["adult_height_cm"]) <= 205.0)


func test_hair_greys_with_age() -> void:
	var a := {"hair": "black", "grey_age": 50}
	assert_eq(ap.hair_now(a, 40), "black")
	assert_eq(ap.hair_now(a, 52), "salt_pepper")
	assert_eq(ap.hair_now(a, 62), "grey")
	assert_eq(ap.hair_now(a, 80), "white")


func test_minors_get_colours_only() -> void:
	var a: Dictionary = ap.generate({"gender": "F"}, [], _rng(3))
	var kid := {"age": 14, "appearance": a, "physical": {"strength": 40, "endurance": 40}}
	var lines: PackedStringArray = ap.describe(kid)
	assert_eq(lines.size(), 1, "solo colori per i minori")
	var text := " ".join(lines).to_lower()
	assert_false(text.contains("seno") or text.contains("glutei"))
	var adult := {"age": 30, "appearance": a, "physical": {"strength": 40, "endurance": 40}}
	assert_true(" ".join(ap.describe(adult)).to_lower().contains("seno"))


func test_men_have_no_chest_women_no_beard() -> void:
	for i in 50:
		assert_eq(ap.generate({"gender": "M"}, [], _rng(i))["chest"], "")
		assert_eq(ap.generate({"gender": "F"}, [], _rng(i))["beard"], "none")


func test_population_has_appearance() -> void:
	var gen := PopulationGenerator.new()
	assert_true(gen.load_default(), ", ".join(gen.errors))
	var r: Dictionary = gen.generate(42)
	assert_eq(int(r["version"]), 7)
	for p: Dictionary in r["people"]:
		assert_true(p.has("appearance"), p["id"])
		assert_true(p.has("attraction"), p["id"])


func _adult(id: String, gender: String, age: int, seed_n: int, orientation: String) -> Dictionary:
	var anyp := {"hair": "any", "eyes": "any", "height": "any", "build": "any", "beard": "any"}
	return {"id": id, "gender": gender, "age": age, "appearance": ap.generate({"gender": gender}, [], _rng(seed_n)),
		"attraction": {"orientation": orientation, "prefs": anyp}}


func _attr() -> RefCounted:
	var at: RefCounted = Attraction.new()
	assert_true(at.load_default(ap), ", ".join(at.errors))
	return at


func test_attraction_never_involves_minors() -> void:
	var at := _attr()
	var a := _adult("a", "M", 30, 1, "bi")
	var kid := _adult("k", "F", 17, 2, "bi")
	assert_eq(at.attraction(a, kid), 0)
	assert_eq(at.attraction(kid, a), 0)


func test_orientation_decides_who_can_attract() -> void:
	var at := _attr()
	var m := _adult("m", "M", 30, 1, "hetero")
	var f := _adult("f", "F", 30, 2, "hetero")
	var m2 := _adult("m2", "M", 30, 3, "homo")
	assert_eq(at.attraction(m, f), 50)
	assert_eq(at.attraction(m, m2), 0)
	assert_eq(at.attraction(m2, m), 50)
	assert_eq(at.attraction(m2, f), 0)


func test_liked_traits_raise_attraction() -> void:
	var at := _attr()
	var a := _adult("a", "F", 30, 1, "hetero")
	var b := _adult("b", "M", 30, 2, "hetero")
	b["appearance"]["eyes"] = "green"
	b["appearance"]["beard"] = "full"
	a["attraction"]["prefs"]["eyes"] = "green"
	a["attraction"]["prefs"]["beard"] = "beard"
	assert_eq(at.attraction(a, b), 74)
	a["attraction"]["prefs"]["eyes"] = "blue"
	assert_eq(at.attraction(a, b), 57, "occhi sbagliati tolgono")
	assert_true(at.describe(a).contains("occhi azzurri"))


## D-065: the body sprite follows BMI, muscle tone and height; minors get 0.
func _body_case(bmi: float, height: float, strength: int, gender := "M") -> Dictionary:
	var a: Dictionary = ap.generate({"gender": gender}, [], _rng(3))
	a["bmi_adult"] = bmi
	a["adult_height_cm"] = height
	return {"age": 25, "appearance": a, "physical": {"strength": strength, "endurance": strength}}


func test_body_sprite_build() -> void:
	assert_eq(ap.body_sprite(_body_case(24.0, 176.0, 50)), 0, "corporatura media")
	assert_eq(ap.body_sprite(_body_case(32.0, 176.0, 50)), 3, "robusto")
	assert_eq(ap.body_sprite(_body_case(18.0, 176.0, 50)), 6, "magro")
	assert_eq(ap.body_sprite(_body_case(24.0, 176.0, 90)), 9, "spalle larghe")
	assert_eq(ap.body_sprite(_body_case(32.0, 176.0, 90)), 3, "il peso conta prima dei muscoli")


func test_body_sprite_height() -> void:
	assert_eq(ap.body_sprite(_body_case(24.0, 165.0, 50)), 1, "basso")
	assert_eq(ap.body_sprite(_body_case(24.0, 188.0, 50)), 2, "alto")
	assert_eq(ap.body_sprite(_body_case(18.0, 188.0, 50)), 8, "magro e alto")


## Women use rows 12-23 of the sheet, height measured against women.
func test_body_sprite_women() -> void:
	assert_eq(ap.body_sprite(_body_case(24.0, 163.0, 50, "F")), 12, "donna media")
	assert_eq(ap.body_sprite(_body_case(32.0, 163.0, 50, "F")), 15, "donna robusta")
	assert_eq(ap.body_sprite(_body_case(18.0, 163.0, 50, "F")), 18, "donna magra")
	assert_eq(ap.body_sprite(_body_case(24.0, 163.0, 90, "F")), 21, "donna atletica")
	assert_eq(ap.body_sprite(_body_case(24.0, 155.0, 50, "F")), 13, "donna bassa")
	assert_eq(ap.body_sprite(_body_case(24.0, 172.0, 50, "F")), 14, "donna alta")


## D-068: women get a hairstyle layer, fixed for life within an age band;
## men and children keep the hair of their body.
func test_hairstyle() -> void:
	var styles := ["lunghi", "corti", "coda", "chignon", "rasata"]
	var seen := {}
	for i in 60:
		var w := _body_case(24.0, 163.0, 50, "F")
		w["appearance"] = ap.generate({"gender": "F"}, [], _rng(500 + i))
		var s: String = ap.hairstyle(w)
		assert_true(s in styles, s)
		assert_eq(ap.hairstyle(w), s, "sempre la stessa")
		seen[s] = true
	assert_true(seen.size() >= 3, "acconciature diverse: %s" % [seen.keys()])
	var old := {}
	for i in 200:
		var w := _body_case(24.0, 163.0, 50, "F")
		w["appearance"] = ap.generate({"gender": "F"}, [], _rng(900 + i))
		w["age"] = 75
		var s: String = ap.hairstyle(w)
		old[s] = int(old.get(s, 0)) + 1
	assert_true(int(old.get("chignon", 0)) > int(old.get("lunghi", 0)), "le anziane: più chignon %s" % [old])
	assert_eq(ap.hairstyle(_body_case(24.0, 176.0, 50)), "", "uomini: capelli del corpo")
	var girl := _body_case(18.0, 150.0, 20, "F")
	girl["age"] = 8
	assert_eq(ap.hairstyle(girl), "", "bambine: capelli del corpo")
	assert_eq(ap.hairstyle({"age": 40}), "")
	var shaved := 0
	for i in 1000:
		var w := _body_case(24.0, 163.0, 50, "F")
		w["appearance"] = ap.generate({"gender": "F"}, [], _rng(3000 + i))
		if ap.hairstyle(w) == "rasata":
			shaved += 1
	assert_true(shaved > 10 and shaved < 100, "rasate rare ma presenti: %d/1000" % shaved)


func test_body_sprite_minors_and_missing() -> void:
	var kid := _body_case(32.0, 188.0, 90)
	kid["age"] = 10
	assert_eq(ap.body_sprite(kid), 24, "bambino")
	var girl := _body_case(18.0, 150.0, 20, "F")
	girl["age"] = 8
	assert_eq(ap.body_sprite(girl), 25, "bambina")
	kid["age"] = 15
	assert_eq(ap.body_sprite(kid), 0, "ragazzo: corpo medio da uomo")
	girl["age"] = 15
	assert_eq(ap.body_sprite(girl), 12, "ragazza: corpo medio da donna")
	assert_eq(ap.body_sprite({"age": 40}), 0)
