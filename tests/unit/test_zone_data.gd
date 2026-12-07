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


func test_furniture_only_on_solid_cells() -> void:
	var rows := ["WWWW", "WoWW", "WWWW"]
	var ok := _zone(rows, {"furniture": [{"sprite": "bed", "at": [2, 1], "size": [1, 1], "floor": "floor"}]})
	assert_true(ok.errors.is_empty(), str(ok.errors))
	assert_eq(ok.furniture.size(), 1)
	var bad := _zone(rows, {"furniture": [{"sprite": "bed", "at": [1, 1], "size": [1, 1], "floor": "floor"}]})
	assert_contains_text(bad.errors, "cella calpestabile")

func test_flat_furniture_only_on_walkable_cells() -> void:
	var rows := ["WWWW", "WoWW", "WWWW"]
	var rug := {"sprite": "rug", "at": [1, 1], "size": [1, 1], "floor": "floor", "flat": true}
	var ok := _zone(rows, {"furniture": [rug]})
	assert_true(ok.errors.is_empty(), str(ok.errors))
	rug["at"] = [2, 1]
	assert_contains_text(_zone(rows, {"furniture": [rug]}).errors, "cella non calpestabile")


func test_surfaces_need_all_three_pictures() -> void:
	var rows := ["WWWW", "WoWW", "WWWW"]
	assert_contains_text(_zone(rows, {"surfaces": {"floor": "floor_wood"}}).errors, "surfaces non valido")


## D-123: every interior is furnished, every solid cell inside has a picture.
func test_interiors_are_furnished() -> void:
	var catalog := TileCatalog.new()
	catalog.load_text(FileAccess.get_file_as_string("res://data/definitions/tiles.json"))
	for f in DirAccess.get_files_at("res://data/zones"):
		var z := ZoneData.new()
		assert_true(z.load_text(FileAccess.get_file_as_string("res://data/zones/" + f), catalog), f)
		if z.kind != "interior":
			continue
		var covered := {}
		for e: Dictionary in z.furniture:
			assert_true(ResourceLoader.exists("res://assets/sprites/furniture/%s.png" % e["sprite"]), e["sprite"])
			for y in range(e["rect"].position.y, e["rect"].end.y):
				for x in range(e["rect"].position.x, e["rect"].end.x):
					covered[Vector2i(x, y)] = true
		for y in z.height:
			for x in z.width:
				var c := Vector2i(x, y)
				assert_true(z.is_walkable(c) or z.tile_id_at(c) == "wall" or covered.has(c), "%s %s" % [f, c])


func test_churchgoers_sit_on_the_benches() -> void:
	var catalog := TileCatalog.new()
	catalog.load_text(FileAccess.get_file_as_string("res://data/definitions/tiles.json"))
	var z := ZoneData.new()
	z.load_text(FileAccess.get_file_as_string("res://data/zones/int_chiesa.json"), catalog)
	var people: Array = []
	var where := {}
	for i in 30:
		people.append({"id": "p%d" % i, "home": ""})
		where["p%d" % i] = "bld_chiesa"
	var cells: Dictionary = preload("res://scripts/npc/npc_placement.gd").place(z, people, where)
	var sitting := cells.values().filter(func(c: Vector2i) -> bool: return z.seats.get(c, "") == "back")
	assert_eq(sitting.size(), z.seats.size() - 1)  # one seat is the bench the player can use
	assert_eq(cells.size(), 30)


## D-125: cats and dogs have their pictures and stay near home, off the road.
func test_animals_stay_near_home() -> void:
	var catalog := TileCatalog.new()
	catalog.load_text(FileAccess.get_file_as_string("res://data/definitions/tiles.json"))
	var z := ZoneData.new()
	z.load_text(FileAccess.get_file_as_string("res://data/zones/ext_borghetto.json"), catalog)
	assert_eq(z.animals.size(), 5)
	for a: Dictionary in z.animals:
		var v := preload("res://scripts/world/animal_view.gd").new()
		v.setup(a, z, 16)
		assert_true(v.texture != null and not v.next_cells().is_empty(), str(a))
		for i in 200:
			v.cell = v.next_cells().pick_random()
			var far: Vector2i = (v.cell - a["cell"]).abs()
			assert_true(maxi(far.x, far.y) <= a["range"] and z.is_walkable(v.cell) and z.tile_id_at(v.cell) != "road", str(v.cell))
		v.free()
