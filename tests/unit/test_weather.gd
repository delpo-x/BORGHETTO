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
