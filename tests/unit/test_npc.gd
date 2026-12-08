extends "res://tests/framework/test_case.gd"
## Villagers in the world: placement near home and the villager card.

const WorldData := preload("res://scripts/world/world_data.gd")
const Generator := preload("res://scripts/simulation/population_generator.gd")
const NpcPlacement := preload("res://scripts/npc/npc_placement.gd")
const NpcCard := preload("res://scripts/ui/npc_card.gd")

var world: RefCounted
var gen: RefCounted
var pop: Dictionary


func before_each() -> void:
	world = WorldData.new()
	world.load_all()
	gen = Generator.new()
	gen.load_default()
	pop = gen.generate(20261202)


func test_every_home_has_a_door_in_the_village() -> void:
	var anchors := NpcPlacement.home_anchors(world.zones[WorldData.START_ZONE])
	for home: Dictionary in gen.pop_cat["homes"]:
		assert_true(anchors.has(home["id"]), "porta mancante per " + str(home["id"]))


func test_everyone_placed_on_free_walkable_cells() -> void:
	var zone = world.zones[WorldData.START_ZONE]
	var cells := NpcPlacement.place(zone, pop["people"])
	assert_eq(cells.size(), (pop["people"] as Array).size(), "qualcuno non ha trovato posto")
	var used: Dictionary = {}
	for npc_id: String in cells:
		var c: Vector2i = cells[npc_id]
		assert_true(zone.is_walkable(c))
		assert_true(zone.door_at(c).is_empty(), "PNG su una porta")
		assert_true(zone.interactable_at(c).is_empty(), "PNG su un oggetto")
		assert_false(used.has(c), "due PNG sulla stessa cella")
		used[c] = true
	for s: String in zone.spawns:
		assert_false(used.has(zone.spawns[s]), "PNG sul punto di partenza")


func test_who_is_indoors() -> void:
	assert_true(NpcPlacement.is_indoors("bld_bar_campanile") and NpcPlacement.is_indoors("house_3"))
	for place in ["piazza", "cantina", "portici_nord_out", ""]:
		assert_false(NpcPlacement.is_indoors(place))


func test_placement_is_stable() -> void:
	var zone = world.zones[WorldData.START_ZONE]
	assert_eq(NpcPlacement.place(zone, pop["people"]), NpcPlacement.place(zone, pop["people"]))


func test_card_hides_internal_values_outside_debug() -> void:
	var by_id: Dictionary = {}
	for p: Dictionary in pop["people"]:
		by_id[p["id"]] = p
	var p: Dictionary = pop["people"][0]
	var plain := NpcCard.describe(p, by_id, gen, "Casa n. 1", false)
	var headings := PackedStringArray(plain.map(func(s: Array) -> String: return s[0]))
	assert_eq(headings, PackedStringArray(["Età", "Aspetto", "Occupazione", "Famiglia", "Abita"]), "l'aspetto lo vede chiunque")
	for s: Array in plain:
		assert_ne(str(s[1]), "", "sezione vuota: " + str(s[0]))
	assert_eq(NpcCard.describe(p, by_id, gen, "Casa n. 1", true).size(), 10)


func test_card_lists_children_of_a_parent() -> void:
	var by_id: Dictionary = {}
	for p: Dictionary in pop["people"]:
		by_id[p["id"]] = p
	for p: Dictionary in pop["people"]:
		if (p["parents"] as Array).is_empty():
			continue
		var parent: Dictionary = by_id[p["parents"][0]]
		var family: String = NpcCard.section(NpcCard.describe(parent, by_id, gen, "", false), "Famiglia")
		assert_true(family.contains(p["first_name"] + " " + p["surname"]))
		return
	assert_true(false, "nessun figlio nel mondo di prova")


func test_every_school_is_in_town() -> void:
	var r := preload("res://scripts/npc/routine.gd")
	for c: Array in [[2, ""], [3, "asilo"], [5, "asilo"], [6, "elementari"], [11, "medie"], [14, "superiori"], [18, "superiori"], [19, ""]]:
		assert_eq(r.grade(c[0]), c[1])
		var p := {"home": "casa", "age": c[0], "job": "", "status": "child" if int(c[0]) < 6 else "student"}
		assert_eq(r.where(p, 600, {}), "casa" if c[1] == "" else r.SCHOOL)
