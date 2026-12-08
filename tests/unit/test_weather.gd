extends "res://tests/framework/test_case.gd"
## D-137: weather and chimneys.

const Weather := preload("res://scripts/simulation/weather.gd")
const StreetView := preload("res://scripts/world/street_view.gd")
const WorldData := preload("res://scripts/world/world_data.gd")

var w: RefCounted


func before_each() -> void:
	w = Weather.new()
	w.load_default()


func _count(kind: String, from: int, to: int) -> int:
	var n := 0
	for year in 20:
		for d in range(from, to):
			if w.at(1, year * 365 + d, 600) == kind:
				n += 1
	return n


func test_data_loads() -> void:
	assert_true(w.errors.is_empty(), ", ".join(w.errors))


func test_weather_follows_the_season_and_is_stable() -> void:
	assert_true(_count(Weather.SNOW, 0, 31) > 0, "a gennaio nevica")
	assert_eq(_count(Weather.SNOW, 151, 243), 0, "d'estate no")
	var rain := _count(Weather.RAIN, 0, 365)
	assert_true(rain > 0 and rain < 20 * 365 / 3, "piove ogni tanto")
	assert_eq(w.at(1, 40, 600), w.at(1, 40, 610), "stesso momento, stesso tempo")


func test_chimneys_smoke_on_cold_mornings_and_evenings() -> void:
	var lit := 0
	for h in 100:
		if w.smokes(1, 10, 1200, h):
			lit += 1
		assert_false(w.smokes(1, 10, 780, h), "di pomeriggio no")
		assert_false(w.smokes(1, 200, 1200, h), "d'estate no")
	assert_true(lit > 40 and lit < 100, "non tutte le case")


func test_chimneys_stand_on_roofs() -> void:
	var data := WorldData.new()
	data.load_all()
	var zone: RefCounted = data.zones["ext_borghetto"]
	var spots: Array[Vector2] = StreetView.chimneys(zone, 16.0)
	assert_true(spots.size() > 5, "ci sono camini")
	for s in spots:
		assert_eq(zone.tile_id_at(Vector2i((s / 16.0).floor())), "house")


## D-139
func test_rain_sends_idle_people_indoors() -> void:
	var n := {}
	for i in 300:
		var p := {"id": "p%d" % i, "age": 40, "home": "house_1"}
		assert_eq(w.shelter(p, "piazza", Weather.CLEAR, true, 1, 10, 600), "piazza")
		assert_eq(w.shelter(p, "bld_chiesa", Weather.RAIN, true, 1, 10, 600), "bld_chiesa")
		var to: String = w.shelter(p, "piazza", Weather.RAIN, true, 1, 10, 600)
		n[to] = int(n.get(to, 0)) + 1
		assert_eq(to, w.shelter(p, "piazza", Weather.RAIN, true, 1, 10, 610), "non cambia idea")
		p["age"] = 10
		assert_true(w.shelter(p, "piazza", Weather.RAIN, true, 1, 10, 600) != "bld_bar_campanile", "bambini non al bar")
		p["tourist"] = true
		assert_true(w.shelter(p, "bar_out", Weather.SNOW, false, 1, 10, 600) in ["bar_out", ""])
	assert_true(n["house_1"] > n["piazza"] and n["bld_bar_campanile"] > n["piazza"], str(n))


func test_wet_weeks_bring_fewer_tourists() -> void:
	var sum := 0.0
	var low := 9.0
	for i in 400:
		var f: float = w.tourist_factor(1, 7 + i * 7, 7)
		sum += f
		low = minf(low, f)
	assert_true(absf(sum / 400.0 - 1.0) < 0.03, "in media non cambia: %f" % (sum / 400.0))
	assert_true(low < 0.9 and low > 0.3, str(low))


func test_harvest_and_chill() -> void:
	assert_eq(w.harvest(1, 100), 1.0, "prima vendemmia non ancora fatta")
	var seen := {}
	for s in 60:
		var h: float = w.harvest(s, 300)
		assert_true(h >= 0.5 and h <= 1.5)
		assert_eq(h, w.harvest(s, 273 + 364), "vale un anno")
		seen[w.harvest_news(s, 275, 7)] = true
	assert_true(seen.size() == 3 and not seen.has(""), "buone, normali e cattive")
	assert_eq(w.harvest_news(1, 290, 7), "")
	assert_eq(w.chill(1, 5, true), 0)
	assert_true(w.chill(1, 5, false) > 0)
	for sky: String in [Weather.CLEAR, Weather.RAIN, Weather.SNOW]:
		for d in [10, 100, 200]:
			assert_true(w.talk(sky, 1, d, "a") != "")
