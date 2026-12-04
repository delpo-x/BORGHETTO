extends "res://tests/framework/test_case.gd"
## ZoneData parsing/validation and TileCatalog, on small synthetic data.

const TileCatalog := preload("res://scripts/world/tile_catalog.gd")
const ZoneData := preload("res://scripts/world/zone_data.gd")

const TILES := """{"schema_version": 1, "tile_size": 16, "tiles": [
	{"id": "floor", "color": "#808080", "solid": false, "pattern": "plain"},
	{"id": "wall", "color": "#ffffff", "solid": true, "pattern": "border"},
	{"id": "door", "color": "#6b4226", "solid": false, "pattern": "border"}
]}"""

var catalog: TileCatalog


func before_each() -> void:
	catalog = TileCatalog.new()
	catalog.load_text(TILES)


func _zone(rows: Array, extra: Dictionary = {}) -> ZoneData:
	var data := {"schema_version": 1, "id": "z", "name": "Zona", "kind": "interior",
		"legend": {"W": "wall", "o": "floor", "D": "door"}, "rows": rows,
		"spawns": {"in": [1, 1]}}
	data.merge(extra, true)
	var z := ZoneData.new()
	z.load_text(JSON.stringify(data), catalog)
	return z


func test_catalog_loads() -> void:
	assert_true(catalog.errors.is_empty(), str(catalog.errors))
	assert_eq(catalog.size(), 3)
	assert_true(catalog.is_solid_index(catalog.index_of("wall")))
	assert_eq(catalog.index_of("nope"), -1)


func test_catalog_rejects_bad_pattern_and_colour() -> void:
	var c := TileCatalog.new()
	c.load_text('{"schema_version":1,"tiles":[{"id":"a","color":"zzz"},{"id":"b","color":"#fff","pattern":"x"}]}')
	assert_contains_text(c.errors, "colore non valido")
	assert_contains_text(c.errors, "pattern sconosciuto")


func test_valid_zone() -> void:
	var z := _zone(["WWWW", "WooW", "WWDW"], {"doors": [{"id": "exit", "at": [2, 2], "to_zone": "x", "to_spawn": "y"}]})
	assert_true(z.errors.is_empty(), str(z.errors))
	assert_eq(z.width, 4)
	assert_eq(z.height, 3)
	assert_true(z.is_walkable(Vector2i(1, 1)))
	assert_false(z.is_walkable(Vector2i(0, 0)))
	assert_false(z.is_walkable(Vector2i(9, 9)), "fuori mappa non calpestabile")
	assert_eq(z.door_at(Vector2i(2, 2))["to_zone"], "x")
	assert_true(z.door_at(Vector2i(1, 1)).is_empty())


func test_ragged_rows_rejected() -> void:
	var z := _zone(["WWWW", "WoW", "WWWW"])
	assert_contains_text(z.errors, "riga 1")


func test_unknown_char_rejected() -> void:
	var z := _zone(["WWWW", "WoxW", "WWWW"])
	assert_contains_text(z.errors, "non in legenda")


func test_unknown_tile_in_legend_rejected() -> void:
	var z := _zone(["WWW", "WoW", "WWW"], {"legend": {"W": "wall", "o": "lava"}})
	assert_contains_text(z.errors, "tile sconosciuta 'lava'")


func test_spawn_on_wall_rejected() -> void:
	var z := _zone(["WWW", "WoW", "WWW"], {"spawns": {"in": [0, 0]}})
	assert_contains_text(z.errors, "spawn 'in'")


func test_door_on_wall_or_without_target_rejected() -> void:
	var z := _zone(["WWWW", "WooW", "WWDW"], {"doors": [
		{"id": "a", "at": [0, 0], "to_zone": "x", "to_spawn": "y"},
		{"id": "b", "at": [2, 2], "to_zone": "", "to_spawn": "y"}]})
	assert_contains_text(z.errors, "porta 'a'")
	assert_contains_text(z.errors, "porta 'b' senza destinazione")


func test_spawn_on_door_rejected() -> void:
	var z := _zone(["WWWW", "WooW", "WWDW"], {"spawns": {"in": [2, 2]},
		"doors": [{"id": "exit", "at": [2, 2], "to_zone": "x", "to_spawn": "y"}]})
	assert_contains_text(z.errors, "sopra una porta")


func test_interactable_needs_text() -> void:
	var z := _zone(["WWWW", "WooW", "WWWW"], {"interactables": [{"id": "i", "at": [0, 1], "verb": "Guarda", "title": "", "text": "x"}]})
	assert_contains_text(z.errors, "senza verbo, titolo o testo")


func test_find_interactable_prefers_faced_cell() -> void:
	var z := _zone(["WWWWW", "WoooW", "WWWWW"], {"interactables": [
		{"id": "left", "at": [0, 1], "verb": "v", "title": "t", "text": "x"},
		{"id": "up", "at": [1, 0], "verb": "v", "title": "t", "text": "x"}]})
	assert_true(z.errors.is_empty(), str(z.errors))
	assert_eq(z.find_interactable(Vector2i(1, 1), Vector2i.UP)["id"], "up")
	assert_eq(z.find_interactable(Vector2i(1, 1), Vector2i.LEFT)["id"], "left")
	assert_true(z.find_interactable(Vector2i(3, 1), Vector2i.RIGHT).is_empty(), "nulla a portata")


func test_reachability_respects_walls() -> void:
	var z := _zone(["WWWWW", "WoWoW", "WWWWW"])
	var r := z.reachable_from(Vector2i(1, 1))
	assert_true(r.has(Vector2i(1, 1)))
	assert_false(r.has(Vector2i(3, 1)), "stanza separata da un muro")
