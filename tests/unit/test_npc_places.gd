extends "res://tests/framework/test_case.gd"
## Who is standing keeps the cell: nobody new is sent there, nor on the player.

class Town extends "res://scripts/world/world.gd":
	var at := {}
	func npc_where(p: Dictionary, _minute: int) -> String:
		return at[p["id"]]

const WorldDataScript := preload("res://scripts/world/world_data.gd")
const PlayerScript := preload("res://scripts/world/player.gd")
const ZoneView := preload("res://scripts/world/zone_view.gd")
const Generator := preload("res://scripts/simulation/population_generator.gd")
const Pathing := preload("res://scripts/npc/pathing.gd")
const NpcPlacement := preload("res://scripts/npc/npc_placement.gd")
const BAR := "bld_bar_campanile"

var w: Node


func before_each() -> void:
	w = Town.new()
	w.data = WorldDataScript.new()
	w.data.load_all()
	w._gen = Generator.new()
	w._gen.load_default()
	w._zone_view = ZoneView.new()
	w._player = PlayerScript.new()
	w.population = {"seed": 1, "people": [], "households": []}


func _done() -> void:
	w._zone_view.free()  # with the villagers in it
	w._player.free()
	w.free()


func _enter(zone: String, place: String, people: int) -> void:
	w.current_zone = w.data.zones[zone]
	w._pathing = Pathing.new(w.current_zone)
	w._anchors = NpcPlacement.home_anchors(w.current_zone)
	for i in people:
		var p := {"id": "npc_%03d" % i, "age": 40, "home": "house_0", "unit": 0, "household": "h%d" % i, "job": "", "surname": "Rossi", "first_name": "Ada"}
		w.population["people"].append(p)
		w.people_by_id[p["id"]] = p
		w.at[p["id"]] = "house_0"
	w.place_player(w.current_zone.spawns.values()[0])
	w._spawn_npcs(w.current_zone, false)


## Everybody walks to the end of the path.
func _arrive() -> void:
	for v in w._views.values():
		if is_instance_valid(v):
			for i in 200:
				v.step(0.5)


func _cells() -> Dictionary:
	var out := {}
	for id: String in w._views:
		if is_instance_valid(w._views[id]) and not w._views[id].is_queued_for_deletion():
			out[id] = w._cell_of(w._views[id])
	return out


func _distinct(c: Dictionary) -> bool:
	var seen := {}
	for id: String in c:
		seen[c[id]] = true
	return seen.size() == c.size()


func _change(who: Dictionary) -> Dictionary:
	w.at.merge(who, true)
	w._spawn_npcs(w.current_zone, true)
	_arrive()
	return _cells()


## The first in the list arrives last: the old count gave away a cell in use.
func test_newcomer_never_takes_a_cell_in_use() -> void:
	for zone: Array in [["int_bar_campanile", BAR], ["ext_borghetto", "piazza"]]:
		_enter(zone[0], zone[1], 6)
		var first := _change({"npc_003": zone[1], "npc_004": zone[1], "npc_005": zone[1]})
		assert_eq(first.size(), 3, "i primi tre sono arrivati")
		var all := _change({"npc_000": zone[1], "npc_001": zone[1], "npc_002": zone[1]})
		assert_eq(all.size(), 6, "c'è posto per tutti")
		assert_true(_distinct(all), "due abitanti fermi sulla stessa casella: %s" % str(all))
		for id: String in first:
			assert_eq(all[id], first[id], "chi era fermo non si è mosso")
		_done()
		before_each()
	_done()


func test_a_cell_left_is_free_again() -> void:
	_enter("ext_borghetto", "piazza", 3)
	var c := _change({"npc_000": "piazza", "npc_001": "piazza"})
	var left: Vector2i = c["npc_000"]
	_change({"npc_000": "house_0"})
	assert_eq(_change({"npc_002": "piazza"})["npc_002"], left)
	_done()


func test_nobody_stops_on_the_player() -> void:
	_enter("ext_borghetto", "piazza", 2)
	var c := _change({"npc_000": "piazza"})
	_change({"npc_000": "house_0"})
	w.place_player(c["npc_000"])
	assert_true(_change({"npc_001": "piazza"})["npc_001"] != w.player_cell(), "fermo sul giocatore")
	_done()


func test_cells_of_several_players_are_kept_free() -> void:
	_enter("ext_borghetto", "piazza", 4)
	var where := {}
	for p: Dictionary in w.population["people"]:
		where[p["id"]] = "piazza"
	var people: Array = w.population["people"]
	var free: Dictionary = NpcPlacement.place(w.current_zone, people, where)
	var taken := [free["npc_000"], free["npc_001"]]
	var cells: Dictionary = NpcPlacement.new().callv("place", [w.current_zone, people, where, {}, taken])
	assert_eq(cells.size(), 4)
	for id: String in cells:
		assert_false(cells[id] in taken)
	assert_eq(NpcPlacement.new().callv("place", [w.current_zone, people, where, {}, []]), free, "senza giocatori né presenti non cambia niente")
	_done()
