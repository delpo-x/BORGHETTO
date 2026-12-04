extends "res://tests/framework/test_case.gd"
## The real game data (data/zones, tiles, buildings): valid, linked, reachable.
## Guards Phase 1 acceptance: "explore and enter/leave buildings without errors".

const WorldData := preload("res://scripts/world/world_data.gd")
const ZoneData := preload("res://scripts/world/zone_data.gd")

var world: WorldData


func before_each() -> void:
	world = WorldData.new()
	world.load_all()


func test_all_data_valid() -> void:
	assert_true(world.errors.is_empty(), "\n".join(world.errors))


func test_exterior_and_building_interiors() -> void:
	assert_true(world.zones.has("ext_borghetto"))
	assert_eq(world.buildings.ids().size(), 16, "tre edifici di Fase 1 e 13 luoghi di lavoro (D-045)")
	var ext: ZoneData = world.zones["ext_borghetto"]
	var entries := 0
	for d in ext.doors:
		if not str(d["building"]).is_empty():
			entries += 1
	assert_eq(entries, 16)


func test_every_door_round_trips() -> void:
	# Entering a building and leaving it must put the player back in front of
	# the same door, never on top of it (which would bounce them back inside).
	var ext: ZoneData = world.zones.get("ext_borghetto")
	if ext == null:
		fail("mappa esterna mancante")
		return
	for d in ext.doors:
		var interior: ZoneData = world.zones.get(d["to_zone"])
		if interior == null:
			fail("interno mancante per %s" % d["id"])
			continue
		assert_eq(interior.doors.size(), 1, "%s: un'uscita" % interior.id)
		var exit: Dictionary = interior.doors[0]
		assert_eq(exit["to_zone"], "ext_borghetto", "%s esce sulla mappa esterna" % interior.id)
		var back: Vector2i = ext.spawns.get(exit["to_spawn"], Vector2i(-99, -99))
		var door_cell: Vector2i = d["cell"]
		assert_eq(absi(back.x - door_cell.x) + absi(back.y - door_cell.y), 1,
			"%s: lo spawn di ritorno è accanto alla porta" % d["id"])
		var entrance: Vector2i = interior.spawns[d["to_spawn"]]
		var exit_cell: Vector2i = exit["cell"]
		assert_eq(absi(entrance.x - exit_cell.x) + absi(entrance.y - exit_cell.y), 1,
			"%s: l'ingresso interno è accanto all'uscita" % interior.id)


func test_everything_reachable_on_foot() -> void:
	for zone: ZoneData in world.zones.values():
		var start: Vector2i = zone.spawns.get("start", zone.spawns.values()[0])
		var reach := zone.reachable_from(start)
		for spawn_name: String in zone.spawns:
			assert_true(reach.has(zone.spawns[spawn_name]), "%s: spawn %s raggiungibile" % [zone.id, spawn_name])
		for d in zone.doors:
			assert_true(reach.has(d["cell"]), "%s: porta %s raggiungibile" % [zone.id, d["id"]])
		for it in zone.interactables:
			var ok := false
			for n in ZoneData.NEIGHBOURS_4:
				if reach.has(it["cell"] + n):
					ok = true
			assert_true(ok, "%s: %s avvicinabile" % [zone.id, it["id"]])


func test_exterior_is_compact_and_attributed() -> void:
	# GDD §6.1: one compact map (Borghetto, layout from Torbiato); OSM data needs attribution (ODbL).
	var ext: ZoneData = world.zones.get("ext_borghetto")
	assert_true(ext != null and ext.width <= 96 and ext.height <= 96, "mappa compatta")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/zones/ext_borghetto.json"))
	assert_true(str(raw.get("attribution", "")).contains("OpenStreetMap"))


func test_map_panel_image_and_places() -> void:
	# The full-screen map (scripts/ui/map_panel.gd): one pixel per tile and a
	# label for every named place (the three buildings, activity buildings, lots).
	var MapPanel: GDScript = load("res://scripts/ui/map_panel.gd")
	var ext: ZoneData = world.zones.get("ext_borghetto")
	var img: Image = MapPanel.build_image(ext, world.catalog)
	assert_eq(img.get_width(), ext.width)
	assert_eq(img.get_height(), ext.height)
	var names: Array = MapPanel.collect_places(ext, world.buildings).map(func(p): return p["name"])
	for expected in ["Bar Al Campanile", "Municipio", "Scuola", "Autosalone", "Lotto edificabile"]:
		assert_true(expected in names, "manca sulla mappa: %s" % expected)
	assert_false("Porta di casa" in names, "le case private non hanno etichetta")


# --- Map labels under worst-case data (break-ui method) ----------------------

func _assert_no_overlap(lay: Dictionary, what: String) -> int:
	var rects: Array[Rect2] = lay["rects"]
	var bounds: Rect2 = lay["bounds"]
	var placed := 0
	for i in rects.size():
		if not rects[i].has_area():
			continue
		placed += 1
		assert_true(bounds.encloses(rects[i]), "%s: etichetta %d fuori schermo" % [what, i])
		for j in range(i + 1, rects.size()):
			if rects[j].has_area():
				assert_false(rects[i].intersects(rects[j]), "%s: etichette %d e %d sovrapposte" % [what, i, j])
	return placed


func test_map_labels_real_data_desktop_and_phone() -> void:
	var MapPanel: GDScript = load("res://scripts/ui/map_panel.gd")
	var ext: ZoneData = world.zones.get("ext_borghetto")
	var places: Array = MapPanel.collect_places(ext, world.buildings)
	var desk: Dictionary = MapPanel.compute_layout(Vector2(1280, 720), Vector2i(ext.width, ext.height), places, Vector2i(16, 13))
	assert_eq(_assert_no_overlap(desk, "1280x720"), places.size(), "su desktop ogni luogo ha la sua etichetta")
	for screen in [Vector2(812, 375), Vector2(375, 812), Vector2(640, 360)]:
		_assert_no_overlap(MapPanel.compute_layout(screen, Vector2i(ext.width, ext.height), places, Vector2i(16, 13)), str(screen))


func test_map_labels_worst_case_never_overlap() -> void:
	var MapPanel: GDScript = load("res://scripts/ui/map_panel.gd")
	var crowd: Array = []
	for i in 40:   # 40 places crammed into a 3x3 corner, with long and odd names
		var n := "Ferramenta e Colori di Giovanni Battista Bertoletti %d" % i if i % 3 == 0 else ("Ü" if i % 3 == 1 else "Bar 😀 %d" % i)
		crowd.append({"cell": Vector2i(i % 3, i / 13), "name": n})
	crowd.append({"cell": Vector2i(30, 30), "name": "x".repeat(400)})   # wider than any screen
	var lay: Dictionary = MapPanel.compute_layout(Vector2(375, 812), Vector2i(64, 64), crowd, Vector2i(1, 1))
	var placed := _assert_no_overlap(lay, "affollato")
	assert_true(placed > 0, "almeno qualche etichetta trova posto")
	var rects: Array[Rect2] = lay["rects"]
	assert_false(rects[-1].has_area(), "un nome più largo dello schermo resta senza etichetta, non esce dallo schermo")
	assert_eq((lay["anchors"] as Array).size(), crowd.size(), "ogni luogo conserva il suo punto sulla mappa")


## D-045: everyone working in a building has a spot inside it.
func test_workers_have_a_place_inside() -> void:
	var NpcPlacement := load("res://scripts/npc/npc_placement.gd")
	var Custody := load("res://scripts/social/custody.gd")
	for b_id: String in world.buildings.ids():
		var z: ZoneData = world.zones[world.buildings.get_building(b_id)["interior_zone"]]
		if b_id == "bld_casa_giocatore":
			continue
		assert_true(NpcPlacement.home_anchors(z).has(b_id), "%s: nessun posto per chi ci lavora" % z.id)
	var town: Dictionary = NpcPlacement.home_anchors(world.zones["ext_borghetto"])
	assert_true(NpcPlacement.home_anchors(world.zones["int_municipio"]).has(Custody.CELLS), "celle visibili nel Municipio")
	assert_false(town.has(Custody.CELLS), "da fuori chi è in cella non si vede")


## D-046: every job of a building has its own workstation inside.
func test_each_shop_has_its_workers() -> void:
	var NpcPlacement := load("res://scripts/npc/npc_placement.gd")
	var jobs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/definitions/procgen/jobs.json"))
	for j: Dictionary in jobs["jobs"]:
		var b_id := str(j.get("workplace", ""))
		if not world.buildings.ids().has(b_id):
			continue
		var z: ZoneData = world.zones[world.buildings.get_building(b_id)["interior_zone"]]
		assert_true(NpcPlacement.job_spots(z).has(j["id"]), "%s senza postazione in %s" % [j["id"], z.id])
	var z: ZoneData = world.zones["int_portici_nord"]
	var people := [{"id": "a", "job": "butcher", "home": "h"}, {"id": "b", "job": "newsagent", "home": "h"}, {"id": "c", "job": "", "home": "h"}]
	var where := {"a": "bld_portici_nord", "b": "bld_portici_nord", "c": "bld_portici_nord"}
	var out: Dictionary = NpcPlacement.at_workstations(z, people, where)
	assert_eq(out, {"a": "nord_macelleria", "b": "nord_edicola", "c": "bld_portici_nord"}, "chi lavora va al suo banco, i clienti no")
	var cells: Dictionary = NpcPlacement.place(z, people, out)
	assert_true(absi(cells["a"].x - cells["b"].x) >= 4, "botteghe diverse, posti lontani")
