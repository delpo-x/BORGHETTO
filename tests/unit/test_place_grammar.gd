extends "res://tests/framework/test_case.gd"
## D6: sentences about places and about the player read as correct Italian.

const World := preload("res://scripts/world/world.gd")
const WorldDataScript := preload("res://scripts/world/world_data.gd")
const BuildingRegistry := preload("res://scripts/world/building_registry.gd")
const Reputation := preload("res://scripts/social/reputation.gd")
const Dreams := preload("res://scripts/social/dreams.gd")

const PREPOSITIONS := ["a ", "al ", "all'", "alla ", "nella ", "nei ", "sotto i ", "in "]
const WRONG := [" a il ", " a la ", " a l'", " di il ", " di la ", " di l'", " a A", " a E", " a I", " a O", " a U"]

var w: Node


func before_each() -> void:
	w = World.new()
	w.data = WorldDataScript.new()
	w.data.load_all()


func _done() -> void:
	w.free()


func _starts_well(at: String) -> bool:
	for p: String in PREPOSITIONS:
		if at.begins_with(p):
			return true
	return false


func _clean(text: String) -> String:
	for bad: String in WRONG:
		if text.contains(bad):
			return bad
	return ""


func test_every_place_says_where_with_its_preposition() -> void:
	var ids: PackedStringArray = w.data.buildings.ids()
	assert_eq(ids.size(), 16)
	for id: String in ids:
		var b: Dictionary = w.data.buildings.get_building(id)
		var at := str(b["at"])
		assert_true(_starts_well(at), "%s: '%s'" % [id, at])
		assert_true(at.to_lower().ends_with(str(b["name"]).to_lower()), "%s: il nome resta '%s'" % [id, at])
		assert_eq(_clean(" " + at + " "), "", "%s: '%s'" % [id, at])
	_done()


func test_the_examples_of_the_guided_game() -> void:
	assert_eq(w.data.buildings.get_building("bld_alimentari")["at"], "all'Alimentari La Dispensa")
	assert_eq(w.data.buildings.get_building("bld_bar_campanile")["at"], "al Bar Al Campanile")
	assert_eq(w.data.buildings.get_building("bld_municipio")["at"], "al Municipio")
	assert_eq(w.data.buildings.get_building("bld_chiesa")["at"], "nella Chiesa parrocchiale")
	_done()


func test_a_place_without_at_keeps_the_old_form() -> void:
	var r := BuildingRegistry.new()
	assert_true(r.load_text('{"schema_version": 1, "buildings": [{"id": "b1", "name": "Forno", "access": "public", "interior_zone": "int_x"}]}'), ", ".join(r.errors))
	assert_eq(r.get_building("b1")["at"], "a Forno")
	_done()


## The villagers' gossip, for every place: the preposition comes from the place.
func test_villagers_stories_use_the_place() -> void:
	for p in [{"id": "npc_1", "first_name": "Mario", "surname": "Rossi", "gender": "M"}, {"id": "npc_2", "first_name": "Luca", "surname": "Bianchi", "gender": "M"}]:
		w.people_by_id[p["id"]] = p
	for id: String in w.data.buildings.ids():
		var b: Dictionary = w.data.buildings.get_building(id)
		var t: String = w.story_text({"kind": "lite", "who": ["npc_1", "npc_2"], "place": id, "crime_day": w.clock.day(), "extra": []})
		assert_eq(t, "oggi Mario Rossi e Luca Bianchi hanno litigato di brutto %s." % b["at"], id)
		assert_eq(_clean(t), "", t)
	assert_eq(w.story_text({"kind": "lite", "who": ["npc_1", "npc_2"], "place": "", "crime_day": w.clock.day(), "extra": []}),
		"oggi Mario Rossi e Luca Bianchi hanno litigato di brutto.", "senza luogo, come prima")
	_done()


## Every story about the player, man or woman, with and without a place.
func test_player_stories_read_well() -> void:
	var rep := Reputation.new()
	assert_true(rep.load_default())
	var shop: Dictionary = w.data.buildings.get_building("bld_alimentari")
	for kind: String in rep.data["deeds"]:
		for fem in [false, true]:
			for where in ["", " " + str(shop["at"])]:
				var t: String = rep.story(kind, "ieri", where, fem)
				assert_false(t.contains("{"), "%s: segnaposto rimasto: %s" % [kind, t])
				assert_eq(_clean(t), "", "%s: %s" % [kind, t])
	assert_eq(rep.story("lavora_bene", "ieri", "", false), "ieri il titolare parlava bene del nuovo arrivato: lavora come si deve.")
	assert_eq(rep.story("lavora_bene", "ieri", "", true), "ieri il titolare parlava bene della nuova arrivata: lavora come si deve.")
	assert_eq(rep.story("assunto", "ieri", " " + str(shop["at"]), false), "ieri il nuovo arrivato ha trovato lavoro all'Alimentari La Dispensa.")
	_done()


func test_gossip_never_opens_with_pare_che() -> void:
	var text := FileAccess.get_file_as_string("res://data/definitions/dialogue/lines.json")
	assert_false(text.contains("Pare che"), "«Pare che» vuole il congiuntivo")
	var news: Dictionary = JSON.parse_string(text)["lines"]["news"]
	assert_eq(news["warm"], ["Hai sentito? Si dice che {story}"])
	assert_eq(news["plain"], ["Si dice che {story}"])
	assert_eq(news["cold"], ["Si dice che {story} Non sono affari miei."])
	_done()


func test_one_step_is_a_passo() -> void:
	var d := Dreams.new()
	assert_true(d.load_default())
	assert_true(d.morning("casa", {}).contains(": 0 passi su 4."), d.morning("casa", {}))
	assert_true(d.morning("casa", {"income": 1}).contains(": 1 passo su 4."), d.morning("casa", {"income": 1}))
	assert_true(d.morning("casa", {"income": 1, "home_down": 100}).contains(": 2 passi su 4."), d.morning("casa", {"income": 1, "home_down": 100}))
	_done()
