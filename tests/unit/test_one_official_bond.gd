extends "res://tests/framework/test_case.gd"
## One official bond at a time (Complete SP, point 2): engaged, living together
## or married with one person only; dating and nights stay possible (D-032).
## anna and bea live in town; carlo is bea's partner and lives with her.

const World := preload("res://scripts/world/world.gd")
const Courtship := preload("res://scripts/social/courtship.gd")
const LINE := "Hai già una relazione ufficiale. Prima dovrai chiarire la tua situazione sentimentale."

var w: Node
var panel: RefCounted


func _fake(src: String) -> Object:
	var s := GDScript.new()
	s.source_code = src
	s.reload()
	return s.new()


func before_each() -> void:
	if is_instance_valid(w):
		w.free()
	w = World.new()
	w._courtship.load_default()
	w._couples.load_default()
	w._ops.load_default()
	panel = _fake("extends RefCounted\nvar npc_id := \"\"\nvar lines: Array = []\nvar court: Array = []\nfunc add_line(who: String, text: String, mine: bool) -> void:\n\tlines.append([who, text])\nfunc set_courtship(c: Array, _s: String) -> void:\n\tcourt = c.map(func(a: Dictionary) -> String: return a[\"id\"])\nfunc set_actions(_a: Array, _b: Array, _c: Array) -> void:\n\tpass\n")
	var hud := CanvasLayer.new()
	hud.set_script(_load("extends CanvasLayer\nvar dialogue_panel: RefCounted\n"))
	hud.dialogue_panel = panel
	w._hud = hud
	w._gen = _fake("extends RefCounted\nvar attraction := Love.new()\nclass Love:\n\tfunc attraction(_a: Dictionary, _b: Dictionary) -> int:\n\t\treturn 100\n")
	w.player = {"gender": "M", "age": 30}
	w.clock.total_minutes = 1440 * 10 + 600
	w.population = {"seed": 1, "people": [], "households": [{"id": "h1", "members": [], "home": "casa", "unit": 0}, {"id": "h2", "members": [], "home": "casa", "unit": 1}]}
	_person("anna", "h1")
	_person("bea", "h2")
	_person("carlo", "h2")
	w.people_by_id["bea"]["partner"] = "carlo"
	w.people_by_id["carlo"]["partner"] = "bea"
	w.couple_since["bea|carlo"] = 1


func _load(src: String) -> GDScript:
	var s := GDScript.new()
	s.source_code = src
	s.reload()
	return s


func _person(id: String, hh: String) -> void:
	var p := {"id": id, "first_name": id, "surname": "X", "gender": "F" if id != "carlo" else "M", "age": 30, "household": hh, "home": "casa", "unit": 0,
		"partner": "", "parents": [], "traits": {"honesty": 0}, "job": "", "status": "worker"}
	w.people_by_id[id] = p
	w.population["people"].append(p)
	for h: Dictionary in w.population["households"]:
		if h["id"] == hh:
			h["members"].append(id)


func _rel(id: String, stage: String) -> void:
	w.relations[id] = {"warmth": 100, "familiarity": 100, "romance": stage}


func _court(id: String, action: String) -> void:
	panel.npc_id = id
	w._on_courtship_requested(action)


func _open(id: String) -> Array:
	panel.court = []
	w._refresh_actions(id)
	return panel.court


func _notes() -> Array:
	return panel.lines.filter(func(l: Array) -> bool: return l[0] == "Nota").map(func(l: Array) -> String: return l[1])


func _done() -> void:
	w._hud.free()
	w.free()


func test_free_player_can_declare() -> void:
	_rel("anna", "dating")
	assert_true(_open("anna").has("declare"))
	assert_eq(_notes(), [])
	_done()


func test_engaged_living_or_married_blocks_a_second_bond() -> void:
	for stage in ["couple", "living", "married"]:
		_rel("bea", stage)
		_rel("anna", "dating")
		var c := _open("anna")
		assert_false(c.has("declare"), stage)
		for kept in ["date", "night", "break_up", "compliment"]:
			assert_true(c.has(kept), "%s resta con %s" % [kept, stage])
	_done()


func test_the_official_partner_keeps_every_step() -> void:
	_rel("bea", "couple")
	var c := _open("bea")
	assert_true(c.has("move_in") and c.has("propose") and c.has("break_up"))
	assert_eq(_notes(), [])
	_done()


func test_a_second_bond_cannot_be_forced() -> void:
	_rel("bea", "married")
	_rel("anna", "dating")
	_court("anna", "declare")
	assert_eq(w.relations["anna"]["romance"], "dating")
	assert_eq(w.relations["bea"]["romance"], "married", "nessuna rottura automatica")
	assert_eq(int(w.relations["anna"]["warmth"]), 100, "nessun effetto sull'affetto")
	_done()


func test_dating_and_inviting_stay_possible() -> void:
	_rel("bea", "married")
	_rel("anna", "")
	assert_true(_open("anna").has("invite"))
	_court("anna", "invite")
	assert_eq(w.relations["anna"]["romance"], "dating")
	_done()


func test_a_dead_or_departed_partner_binds_no_more() -> void:
	_rel("bea", "married")
	_rel("anna", "dating")
	w.people_by_id["bea"]["deceased"] = true
	assert_eq(w._official_partner(), "")
	assert_true(_open("anna").has("declare"))
	w.people_by_id["bea"].erase("deceased")
	w.people_by_id["bea"]["moved_away"] = true
	assert_eq(w._official_partner(), "")
	assert_true(_open("anna").has("declare"))
	_done()


func test_the_line_once_a_day_per_person() -> void:
	_rel("bea", "couple")
	_rel("anna", "dating")
	var diary: int = w.diary.size()
	_open("anna")
	_open("anna")
	assert_eq(_notes(), [LINE], "una volta sola nello stesso giorno")
	w.clock.total_minutes += 1440
	_open("anna")
	assert_eq(_notes(), [LINE, LINE], "di nuovo il giorno dopo")
	assert_eq(w.diary.size(), diary, "non va nel diario")
	_done()


func test_no_line_where_no_step_is_held_back() -> void:
	_rel("bea", "couple")
	_rel("anna", "")
	_open("anna")
	_rel("anna", "ex")
	_open("anna")
	assert_eq(_notes(), [], "invito libero: niente da spiegare")
	_done()


func test_a_villager_with_a_partner_leaves_them_for_the_player() -> void:
	_rel("bea", "dating")
	_court("bea", "declare")
	assert_eq(w.relations["bea"]["romance"], "couple")
	assert_eq([w.people_by_id["bea"]["partner"], w.people_by_id["carlo"]["partner"]], ["", ""])
	assert_false(w.couple_since.has("bea|carlo"))
	assert_true(w.people_by_id["bea"].has("leaving") or w.people_by_id["carlo"].has("leaving"), "vivevano insieme: uno esce")
	_done()


func test_the_breakup_is_told() -> void:
	w._gossip.load_default()
	_person("dino", "h2")  # lives with them and hears it
	_rel("bea", "dating")
	var before := JSON.stringify(w.gossip)
	_court("bea", "declare")
	assert_ne(JSON.stringify(w.gossip), before, "la separazione diventa una voce")
	_done()


func test_apart_no_one_has_to_leave() -> void:
	w.people_by_id["carlo"]["household"] = "h1"
	_rel("bea", "dating")
	_court("bea", "declare")
	assert_eq(w.people_by_id["bea"]["partner"], "")
	assert_false(w.people_by_id["bea"].has("leaving") or w.people_by_id["carlo"].has("leaving"))
	_done()


func test_an_old_save_with_two_bonds_is_left_as_it_is() -> void:
	_rel("anna", "couple")
	_rel("bea", "married")
	w._refresh_actions("anna")
	assert_eq([w.relations["anna"]["romance"], w.relations["bea"]["romance"]], ["couple", "married"])
	assert_eq(w._official_partner(), "anna", "conta il primo")
	assert_false(_open("bea").has("propose"), "nessun legame in più")
	_done()


func test_the_rule_lives_in_the_data() -> void:
	var c := Courtship.new()
	c.load_default()
	assert_eq(c.data["official"]["stages"], ["couple", "living", "married", "separated"])
	assert_eq(c.official_line(), LINE)
	var npc := {"id": "anna", "age": 30}
	assert_eq(c.available(npc, {"romance": "dating"}, "bea").map(func(a: Dictionary) -> String: return a["id"]).has("declare"), false)
	assert_true(c.held_back(npc, {"romance": "dating"}, "bea"))
	assert_false(c.held_back(npc, {"romance": "dating"}, ""))
