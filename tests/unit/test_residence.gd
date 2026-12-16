extends "res://tests/framework/test_case.gd"
## D-182: the home the player lives in.

const World := preload("res://scripts/world/world.gd")
const WorldDataScript := preload("res://scripts/world/world_data.gd")
const Generator := preload("res://scripts/simulation/population_generator.gd")
const Housing := preload("res://scripts/economy/housing.gd")
const Dreams := preload("res://scripts/social/dreams.gd")
const Business := preload("res://scripts/economy/business.gd")
const Registry := preload("res://scripts/enterprise/registry.gd")
const MapPanel := preload("res://scripts/ui/map_panel.gd")
const Trade := preload("res://scripts/economy/trade.gd")

const FLAT := "house_0#2"
const OTHER := "house_3#1"

var w: Node


## A town without people: every dwelling is empty.
func before_each() -> void:
	w = World.new()
	w.data = WorldDataScript.new()
	w.data.load_all()
	w._gen = Generator.new()
	w._gen.load_default()
	w._biz.load_default()
	w.population = {"seed": 1, "people": [], "households": []}


func _done() -> void:
	w.free()


## A family of one that rents `unit`.
func _tenant(unit: String, id: String = "hh_900") -> Dictionary:
	var p := {"id": "npc_" + id, "household": id, "home": unit.get_slice("#", 0), "unit": int(unit.get_slice("#", 1)), "age": 40, "surname": "Rossi", "first_name": "Ada"}
	var h := {"id": id, "members": [p["id"]], "home": p["home"], "unit": p["unit"], "renter": true}
	w.population["people"].append(p)
	w.people_by_id[p["id"]] = p
	w.population["households"].append(h)
	return h


func _shop(unit: String) -> void:
	w.enterprise["firms"].append({"id": "f1", "owner": "player", "sites": [{"place": Business.HOME + unit, "building": w._home_building(Business.HOME + unit, "player")}], "roles": [{"job": ""}], "owners": [{"who": "player", "share": 10000}], "type": "home_sweets"})


func _free() -> Array:
	return w._free_homes(w._live_households())


## What the game keeps after a save and a load.
func _reload() -> void:
	w.residence = Housing.saved_residence(JSON.parse_string(JSON.stringify(w.residence)), w.owned_units)


func _doors(home: String) -> Array:
	return w._flat_options(home).map(func(o: Dictionary) -> String: return o["id"])


# --- the door ---

func test_door_offers_what_the_flat_allows() -> void:
	assert_eq(_doors("house_0"), [], "niente di proprio")
	w.owned_units = {FLAT: true}
	assert_eq(_doors("house_0"), ["flat:move:" + FLAT], "vuoto")
	assert_eq(_doors("house_3"), [], "un altro edificio")
	w.lodgings = [FLAT]
	assert_eq(_doors("house_0"), ["flat:move:" + FLAT], "con i turisti")
	_tenant(FLAT)
	assert_eq(_doors("house_0"), ["flat:wait:" + FLAT], "con una famiglia")
	w.residence["next"] = FLAT
	assert_eq(_doors("house_0"), ["flat:cancel:" + FLAT], "già chiesto")
	w.residence = {"home": FLAT, "next": "", "here": ""}
	assert_eq(_doors("house_0"), ["flat:enter:" + FLAT], "ci abita")
	_done()


func test_door_with_a_business_inside() -> void:
	w.owned_units = {FLAT: true}
	_shop(FLAT)
	assert_eq(_doors("house_0"), ["flat:shop:" + FLAT])
	_done()


# --- the move ---

func test_move_waits_for_the_wake_up() -> void:
	for tourists: Array in [[], [FLAT]]:
		w.owned_units = {FLAT: true}
		w.lodgings = tourists
		w.residence = {"home": "", "next": FLAT, "here": ""}
		assert_eq(w.residence["home"], "", "prima del risveglio")
		assert_false(w._move_home() == "")
		assert_eq(w.residence, {"home": FLAT, "next": "", "here": ""})
		assert_eq(w._move_home(), "", "una volta sola")
	_done()


func test_load_neither_makes_nor_hastens_a_move() -> void:
	w.owned_units = {FLAT: true}
	w.lodgings = [FLAT]
	_reload()
	assert_eq(w.residence, {"home": "", "next": "", "here": ""}, "nessuna richiesta")
	assert_eq(w._move_home(), "")
	assert_eq(w.residence["home"], "")
	w.residence["next"] = FLAT
	w.lodgings = []  # tourists are not saved
	for i in 3:
		_reload()
		assert_eq(w.residence, {"home": "", "next": FLAT, "here": ""}, "caricamento %d" % i)
	assert_false(w._move_home() == "")
	_reload()
	assert_eq(w.residence, {"home": FLAT, "next": "", "here": ""})
	_done()


func test_cancelled_move_never_happens() -> void:
	w.owned_units = {FLAT: true}
	w.residence["next"] = FLAT
	w._ask_move("")
	_reload()
	assert_eq(w._move_home(), "")
	assert_eq(w.residence["home"], "")
	_done()


func test_move_waits_for_the_tenants_without_evicting() -> void:
	w.owned_units = {FLAT: true}
	var h := _tenant(FLAT)
	var before: Dictionary = h.duplicate(true)
	w.residence["next"] = FLAT
	for i in 5:
		assert_eq(w._move_home(), "")
		_reload()
		assert_eq(w.residence, {"home": "", "next": FLAT, "here": ""}, "risveglio %d" % i)
		assert_eq(h, before, "la famiglia resta")
	w.people_by_id["npc_hh_900"]["deceased"] = true  # they are gone
	assert_false(FLAT in _free(), "riservato: nessun altro entra")
	assert_false(w._move_home() == "")
	assert_eq(w.residence["home"], FLAT)
	_done()


func test_move_back_to_the_first_home() -> void:
	w.owned_units = {FLAT: true}
	w.residence = {"home": FLAT, "next": Housing.FIRST, "here": ""}
	_reload()
	assert_eq(w.residence["home"], FLAT, "fino al risveglio")
	assert_false(w._move_home() == "")
	assert_eq(w.residence, {"home": "", "next": "", "here": ""})
	assert_true(FLAT in _free(), "l'appartamento torna sul mercato")
	_done()


func test_move_to_a_flat_no_longer_owned() -> void:
	w.residence["next"] = FLAT
	assert_false(w._move_home() == "", "il gioco lo dice")
	assert_eq(w.residence, {"home": "", "next": "", "here": ""})
	_done()


# --- nobody else in the player's home ---

func test_home_is_off_the_market_and_the_others_are_not() -> void:
	w.owned_units = {FLAT: true, OTHER: true}
	assert_true(FLAT in _free() and OTHER in _free(), "senza scelta tutto come prima")
	var all := _free().size()
	w.residence["home"] = FLAT
	var free := _free()
	assert_false(FLAT in free)
	assert_true(OTHER in free)
	assert_eq(free.size(), all - 1)
	var t := Trade.new()
	t.load_default()
	var booked: Array = t.lodging(1000, free, 10000.0)["booked"]
	assert_false(FLAT in booked, "nessun turista in casa")
	assert_true(OTHER in booked, "l'altro si affitta")
	_done()


# --- losing the flat ---

func test_losing_the_home_brings_back_to_the_first() -> void:
	w.owned_units = {FLAT: true, OTHER: true}
	w.residence = {"home": FLAT, "next": OTHER, "here": FLAT}
	w._lose_flat(OTHER)
	assert_eq(w.residence, {"home": FLAT, "next": "", "here": FLAT}, "perso quello prenotato")
	w._lose_flat(FLAT)
	assert_eq(w.residence, {"home": "", "next": "", "here": ""})
	assert_true(w.owned_units.is_empty())
	w.owned_units[FLAT] = true
	assert_eq(w._flat_options("house_0")[0]["id"], "flat:move:" + FLAT, "ricomprarlo non basta per abitarci")
	_done()


func test_home_is_the_last_to_go() -> void:
	w.owned_units = {FLAT: true, OTHER: true, "house_5#0": true}
	assert_eq(w._flats_to_lose(), [FLAT, OTHER, "house_5#0"], "senza scelta l'ordine è quello di prima")
	w.residence = {"home": FLAT, "next": OTHER, "here": ""}
	assert_eq(w._flats_to_lose(), ["house_5#0", OTHER, FLAT])
	_done()


func test_mortgage_does_not_change_with_the_move() -> void:
	w.owned_units = {FLAT: true}
	var m := {"principal": 5000000, "rate": 0.02, "instalment": 11327, "left": 519, "missed": 0, "day": 89}
	w.mortgages = {FLAT: m.duplicate()}
	w.residence["next"] = FLAT
	w._move_home()
	assert_eq(w.mortgages, {FLAT: m})
	_done()


# --- saves ---

func test_old_and_broken_saves_start_from_the_first_home() -> void:
	var none := {"home": "", "next": "", "here": ""}
	for v: Variant in [null, [], "x", {}, {"home": 3, "next": [], "here": null}, {"home": "house_9#9", "next": "house_9#9", "here": "house_9#9"}, {"home": "", "next": "", "here": FLAT}]:
		assert_eq(Housing.saved_residence(v, {FLAT: true}), none, str(v))
	assert_eq(Housing.saved_residence({"home": FLAT, "next": Housing.FIRST, "here": ""}, {FLAT: true}), {"home": FLAT, "next": Housing.FIRST, "here": ""})
	assert_eq(Housing.saved_residence({"home": "", "next": Housing.FIRST, "here": ""}, {}), none, "nella prima casa ci abita già")
	assert_eq(Housing.saved_residence({"home": FLAT, "next": FLAT, "here": FLAT}, {FLAT: true}), {"home": FLAT, "next": "", "here": FLAT})
	_done()


# --- where things are ---

func test_every_building_has_an_address_and_a_place_on_the_map() -> void:
	var town: RefCounted = w.data.zones["ext_borghetto"]
	var reach: Dictionary = town.reachable_from(town.spawns["casa_out"])
	var names := {}
	for h: Dictionary in w._gen.pop_cat["homes"]:
		var id: String = h["id"]
		var cell: Vector2i = w._door_cell(id)
		assert_true(reach.has(cell), "%s non si raggiunge" % id)
		assert_true(town.door_at(cell).is_empty(), "%s: si resta davanti alla porta" % id)
		var text: String = w._address(id + "#0")
		assert_false("house_" in text or "bld_" in text, text)
		assert_true("interno 1" in text and "del paese" in text, text)
		names[w._building_name(id)] = true
		w.residence["home"] = ""
		w.owned_units = {id + "#0": true}
		var own: Array = w._own_places()
		assert_eq(own.size(), 1)
		assert_true(str(own[0]["name"]).contains(w._building_name(id)), own[0]["name"])
		var places: Array = MapPanel.collect_places(town, w.data.buildings, own)
		assert_eq(places[0], own[0], "la casa del giocatore viene prima")
		for screen: Vector2 in [Vector2(1280, 720), Vector2(812, 375), Vector2(640, 360)]:
			var lay: Dictionary = MapPanel.compute_layout(screen, Vector2i(town.width, town.height), places, Vector2i(16, 13))
			assert_true(lay["rects"][0].has_area(), "%s senza etichetta a %s" % [id, screen])
	assert_eq(names.size(), w._gen.pop_cat["homes"].size(), "nomi diversi")
	assert_eq(w._address(FLAT), "Casa n. 1, interno 3, nella parte nord-ovest del paese")
	_done()


func test_map_tells_home_from_first_home() -> void:
	var town: RefCounted = w.data.zones["ext_borghetto"]
	var names := func() -> Array: return MapPanel.collect_places(town, w.data.buildings, w._own_places(), w._renamed()).map(func(p: Dictionary) -> String: return p["name"])
	assert_true("Casa tua" in names.call())
	assert_eq(names.call(), MapPanel.collect_places(town, w.data.buildings).map(func(p: Dictionary) -> String: return p["name"]), "senza case proprie la mappa non cambia")
	w.owned_units = {FLAT: true}
	w.residence["home"] = FLAT
	var now: Array = names.call()
	assert_eq(now.count("Casa tua"), 0)
	assert_true("La tua prima casa" in now)
	assert_true(str(now[0]).begins_with("Casa tua"), now[0])
	_done()


func test_taxi_and_home_business_follow_the_home() -> void:
	var town: RefCounted = w.data.zones["ext_borghetto"]
	assert_eq(w._stop_cell("casa_out"), town.spawns["casa_out"])
	assert_eq(w._home_building(Business.HOME + "player", "player"), "bld_casa_giocatore")
	w.owned_units = {FLAT: true}
	w.residence["home"] = FLAT
	assert_eq(w._stop_cell("casa_out"), w._door_cell("house_0"))
	assert_eq(w._stop_cell("bar_out"), town.spawns["bar_out"])
	assert_eq(w._home_building(Business.HOME + "player", "player"), "house_0")
	_done()


# --- the dream ---

func test_the_dream_needs_the_move() -> void:
	var d := Dreams.new()
	assert_true(d.load_default(), ", ".join(d.errors))
	var facts := {"income": 1, "home_down": 100, "homes": 1, "residence": 0}
	var p: Dictionary = d.progress("casa", facts)
	assert_false(p["true"], "comprare non basta")
	assert_eq(p["met"], 3)
	assert_eq(p["next"]["fact"], "residence")
	facts["residence"] = 1
	assert_true(d.progress("casa", facts)["true"])
	assert_eq(d.from_saved({"id": "", "done": ["casa"]}), {"id": "", "done": ["casa"]}, "chi l'ha realizzato lo conserva")
	_done()


## At 100% text size the name of a home fits the action button on one line.
func test_door_names_fit_the_action_button() -> void:
	var margins: float = preload("res://scripts/ui/a11y.gd").panel_style().get_minimum_size().x
	for home: String in w._gen.pop_cat["homes"].map(func(h: Dictionary) -> String: return h["id"]):
		w.owned_units = {home + "#0": true}
		var id := home if home.begins_with("house_") else "bells_" + home.trim_prefix("bld_")
		var it: Dictionary = w._door_named({"id": id, "title": "Campanelli"})
		assert_true(str(it["title"]).contains("tu"), "%s: si riconosce la propria casa" % home)
		var wide := ThemeDB.fallback_font.get_string_size(it["title"], HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + margins
		assert_true(wide > margins and wide <= 284.0, "«%s» sta nello schermo (%d)" % [it["title"], int(wide)])
	_done()
