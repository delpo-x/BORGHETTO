extends "res://tests/framework/test_case.gd"
## Real cohabitation of the player (Complete SP, point 4, phase 1): the partner
## and the minors who follow them move into the player's flat at the next
## wake-up, as a household marked with_player; the player stays out of the
## population. No rent, no migration; the minors stay with the player if the
## partner dies; a break-up or the loss of the flat sends the household out.
## anna lives in h1 (her own home) with her son kid and her mother nonna;
## bea lives alone in h2, rented. The player lives in flat casa#5.

const World := preload("res://scripts/world/world.gd")
const Courtship := preload("res://scripts/social/courtship.gd")
const Lifecycle := preload("res://scripts/simulation/lifecycle.gd")

var w: Node
var panel: RefCounted


func _fake(src: String) -> Object:
	var s := GDScript.new()
	s.source_code = src
	s.reload()
	return s.new()


func _load(src: String) -> GDScript:
	var s := GDScript.new()
	s.source_code = src
	s.reload()
	return s


func before_each() -> void:
	if is_instance_valid(w):
		w.free()
	w = World.new()
	w._courtship.load_default()
	w._couples.load_default()
	w._ops.load_default()
	w._housing.load_default()
	w._lifecycle.load_default()
	w._purse.load_default()
	w.economy = {"accounts": {"h1": 1000, "h2": 500}, "ledger": []}
	panel = _fake("extends RefCounted\nvar npc_id := \"\"\nvar lines: Array = []\nvar court: Array = []\nfunc add_line(who: String, text: String, mine: bool) -> void:\n\tlines.append([who, text])\nfunc set_courtship(c: Array, _s: String) -> void:\n\tcourt = c.map(func(a: Dictionary) -> String: return a[\"id\"])\nfunc set_actions(_a: Array, _b: Array, _c: Array) -> void:\n\tpass\n")
	var hud := CanvasLayer.new()
	hud.set_script(_load("extends CanvasLayer\nvar dialogue_panel: RefCounted\nvar shown: Array = []\nfunc show_message(t: String, b: String) -> void:\n\tshown.append(b)\n"))
	hud.dialogue_panel = panel
	w._hud = hud
	w._gen = _fake("extends RefCounted\nvar attraction := Love.new()\nclass Love:\n\tfunc attraction(_a: Dictionary, _b: Dictionary) -> int:\n\t\treturn 100\n")
	w.player = {"gender": "M", "age": 30}
	w.clock.total_minutes = 1440 * 10 + 600
	w.population = {"seed": 1, "people": [], "households": [{"id": "h1", "kind": "family", "members": [], "home": "casa", "unit": 0, "renter": false},
		{"id": "h2", "kind": "single", "members": [], "home": "casa", "unit": 1, "renter": true}]}
	w.owned_units = {"casa#5": true}
	w.residence = {"home": "casa#5", "next": "", "here": ""}
	_person("anna", "h1", 30)
	_person("kid", "h1", 8)
	_person("nonna", "h1", 70)
	_person("bea", "h2", 30)
	w.people_by_id["kid"]["parents"] = ["anna", "zed"]


func _person(id: String, hh: String, age: int) -> void:
	var p := {"id": id, "first_name": id, "surname": "X", "gender": "F", "age": age, "household": hh, "home": "casa", "unit": 0,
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


func _home_of(id: String) -> Dictionary:
	return w._household(str(w.people_by_id[id]["household"]))


## anna says yes and moves in at the wake-up.
func _move_anna() -> String:
	_rel("anna", "couple")
	_court("anna", "move_in")
	return w._cohabit_wake()


func _done() -> void:
	w.free()


func test_the_partner_moves_in_with_her_son_at_the_wake_up() -> void:
	_rel("anna", "couple")
	_court("anna", "move_in")
	assert_eq(Courtship.stage(w.relations["anna"]), "living")
	assert_eq(str(w.people_by_id["anna"]["household"]), "h1", "nobody moves before the wake-up")
	var line: String = w._cohabit_wake()
	var h: Dictionary = _home_of("anna")
	assert_true(h.get("with_player", false), "the household that lives with the player is marked")
	assert_eq("%s#%d" % [h["home"], int(h["unit"])], "casa#5", "it lives in the player's flat")
	assert_eq(h["members"], ["anna", "kid"], "her son follows her, the player is not a member")
	assert_eq(str(w.people_by_id["kid"]["home"]), "casa")
	assert_eq(int(w.people_by_id["kid"]["unit"]), 5)
	assert_eq(line, "Da oggi anna vive con te, con kid.")
	assert_false(w.relations["anna"].has("moving_in"))
	_done()


func test_the_other_adults_of_her_family_stay_in_their_home() -> void:
	_move_anna()
	assert_eq(str(w.people_by_id["nonna"]["household"]), "h1", "her mother stays where she lives")
	assert_false(w._household("h1").get("moved_away", false))
	_done()


func test_the_partners_own_home_is_kept_and_a_rented_one_is_not() -> void:
	_move_anna()
	_rel("bea", "couple")
	w.relations.erase("anna")
	_court("bea", "move_in")
	w._cohabit_wake()
	assert_eq(_home_of("bea")["id"], _home_of("anna")["id"], "a second partner joins the same household")
	var h2: Dictionary = w._household("h2")
	assert_true(h2.get("moved_away", false))
	assert_false(h2.has("owner"), "B1: a rented home is not kept")
	_done()


func test_an_owned_home_left_empty_stays_the_partners() -> void:
	(w._household("h1")["members"] as Array).erase("nonna")
	w.people_by_id["nonna"]["household"] = "h2"
	(w._household("h2")["members"] as Array).append("nonna")
	_move_anna()
	var h1: Dictionary = w._household("h1")
	assert_true(h1.get("moved_away", false))
	assert_eq(str(h1.get("owner", "")), "anna", "D-185: her home stays hers")
	assert_true(w._is_kept(h1), "nobody else gets it")
	_done()


func test_in_the_first_home_the_step_is_refused_with_a_reason() -> void:
	w.residence = {"home": "", "next": "", "here": ""}
	_rel("anna", "couple")
	_court("anna", "move_in")
	assert_eq(Courtship.stage(w.relations["anna"]), "couple", "no step")
	assert_eq(int(w.relations["anna"]["warmth"]), 100, "it costs nothing")
	assert_false(w.relations["anna"].has("moving_in"))
	assert_eq(panel.lines[-1][1], "Dove andremmo a vivere? Prima trova una casa in paese.")
	_done()


func test_old_bonds_get_come_and_live_with_me_once() -> void:
	_rel("anna", "married")
	assert_true(_open("anna").has("come_live"), "offered to who is married but lives apart")
	assert_eq(w._cohabit_wake(), "", "an old save: nobody moves by itself")
	_court("anna", "come_live")
	assert_false(_open("anna").has("come_live"), "not twice while waiting")
	w._cohabit_wake()
	assert_true(_home_of("anna").get("with_player", false))
	assert_false(_open("anna").has("come_live"), "nor once living together")
	w.residence = {"home": "", "next": "", "here": ""}
	_rel("bea", "living")
	_court("bea", "come_live")
	assert_false(w.relations["bea"].has("moving_in"), "refused in the first home")
	_done()


func test_the_household_with_the_player_pays_no_rent() -> void:
	_move_anna()
	var h: Dictionary = _home_of("anna")
	h["renter"] = true
	assert_false(w._pays_rent(h), "no rent to the player who owns the flat")
	h.erase("with_player")
	assert_true(w._pays_rent(h), "the flag alone makes the difference")
	_done()


func test_the_minors_stay_with_the_player_when_the_partner_dies() -> void:
	_move_anna()
	var h: Dictionary = _home_of("anna")
	w._lifecycle.die(w.people_by_id["anna"], w.people_by_id, w.population["households"], w.clock.day())
	assert_eq(w._place_orphans(["anna"]).size(), 0, "D-183 does not apply")
	assert_eq(str(w.people_by_id["kid"]["household"]), h["id"], "the boy stays in the player's flat")
	assert_true(h.get("with_player", false), "the mark stays while he lives there")
	assert_eq(w._with_player(), h)
	assert_true(w._cares(h))
	w.residence["home"] = "casa#6"
	assert_false(w._cares(h), "only in the flat the player lives in")
	_done()


func test_a_break_up_sends_the_whole_family_back_to_her_own_home() -> void:
	(w._household("h1")["members"] as Array).erase("nonna")
	w.people_by_id["nonna"]["household"] = "h2"
	(w._household("h2")["members"] as Array).append("nonna")
	_move_anna()
	var h: Dictionary = _home_of("anna")
	_court("anna", "break_up")
	assert_eq(Courtship.stage(w.relations["anna"]), "ex")
	var h1: Dictionary = w._household("h1")
	assert_eq(h1["members"], ["anna", "kid"], "back home, her son with her")
	assert_false(h1.get("moved_away", false))
	assert_false(h1.has("owner"))
	assert_false(h.get("with_player", false), "the mark goes when they leave")
	assert_true(h.get("moved_away", false))
	assert_true(w._with_player().is_empty())
	_done()


func test_with_nowhere_to_go_she_waits_in_the_flat() -> void:
	_move_anna()
	var h: Dictionary = _home_of("anna")
	w._gen = _fake("extends RefCounted\nvar pop_cat := {\"homes\": []}\nvar attraction := Love.new()\nclass Love:\n\tfunc attraction(_a: Dictionary, _b: Dictionary) -> int:\n\t\treturn 100\n")
	_court("anna", "break_up")
	assert_true(h.get("leaving", false), "she leaves as soon as a home is free")
	assert_true(h.get("with_player", false), "until then she still lives there, without rent")
	w._families_out()
	assert_true(h.get("leaving", false))
	_done()


func test_the_children_born_together_leave_with_her_after_a_break_up() -> void:
	(w._household("h1")["members"] as Array).erase("nonna")
	w.people_by_id["nonna"]["household"] = "h2"
	(w._household("h2")["members"] as Array).append("nonna")
	_move_anna()
	var h: Dictionary = _home_of("anna")
	_person("baby", h["id"], 0)
	w.people_by_id["baby"]["parents"] = ["anna", "player"]
	_court("anna", "break_up")
	assert_eq(w._household("h1")["members"], ["anna", "kid", "baby"], "D: every child of the family goes with her")
	_done()


func test_back_to_the_first_home_is_blocked_while_living_together() -> void:
	_move_anna()
	w.residence["next"] = w.Housing.FIRST
	assert_eq(w._move_home(), "Con te vive la tua famiglia: nella prima casa non c'è posto per tutti.")
	assert_eq(w.residence["home"], "casa#5")
	assert_eq(w.residence["next"], "")
	_done()


func test_when_the_flat_is_lost_the_family_has_to_go() -> void:
	(w._household("h1")["members"] as Array).erase("nonna")
	w.people_by_id["nonna"]["household"] = "h2"
	(w._household("h2")["members"] as Array).append("nonna")
	_move_anna()
	var text: String = w._lose_flat("casa#5")
	assert_true(text.contains("anna ha lasciato la tua casa."), text)
	assert_eq(str(w.people_by_id["kid"]["household"]), "h1", "back to her own home")
	assert_true(w._with_player().is_empty())
	_done()


func test_losing_the_flat_ends_living_together_not_the_engagement() -> void:
	w._gen = _fake("extends RefCounted\nvar pop_cat := {\"homes\": []}\nvar attraction := Love.new()\nclass Love:\n\tfunc attraction(_a: Dictionary, _b: Dictionary) -> int:\n\t\treturn 100\n")
	_rel("bea", "living")
	_court("bea", "come_live")
	w._cohabit_wake()
	w._lose_flat("casa#5")
	assert_eq(Courtship.stage(w.relations["bea"]), "couple", "PA: living together ends, the engagement stays")
	assert_eq(int(w.relations["bea"]["peak"]), 3, "P4: the step reached stays in the dream")
	assert_false(w.relations["bea"].has("cold_until"), "no break-up")
	assert_true(w._with_player().is_empty())
	w.residence["home"] = "casa#5"
	assert_true(_open("bea").has("move_in"), "with a flat again they can live together again")
	_done()


func test_losing_the_flat_leaves_a_marriage_as_it_is() -> void:
	w._gen = _fake("extends RefCounted\nvar pop_cat := {\"homes\": []}\nvar attraction := Love.new()\nclass Love:\n\tfunc attraction(_a: Dictionary, _b: Dictionary) -> int:\n\t\treturn 100\n")
	_rel("anna", "married")
	_court("anna", "come_live")
	w._cohabit_wake()
	w._lose_flat("casa#5")
	assert_eq(Courtship.stage(w.relations["anna"]), "married", "a marriage does not depend on the flat")
	assert_true(w._with_player().is_empty())
	_done()


func test_nobody_else_comes_to_live_in_the_players_flat() -> void:
	_move_anna()
	assert_false(w._can_host(w.people_by_id["anna"]), "who lives with the player takes in no orphan (D-183)")
	assert_true(w._can_host(w.people_by_id["nonna"]))
	w.people_by_id["bea"]["parents"] = ["zia"]
	w.people_by_id["anna"]["parents"] = ["zia"]
	w._lodge(w._household("h2"))
	assert_eq(str(w._household("h2")["guest_of"]), "parrocchia", "an evicted sister is not taken in at the player's")
	_done()


func test_an_old_save_has_no_household_with_the_player() -> void:
	_rel("anna", "living")
	assert_true(w._with_player().is_empty())
	assert_false(w._cares(w._household("h1")))
	assert_eq(w._cohabit_wake(), "")
	assert_eq(str(w.people_by_id["anna"]["household"]), "h1", "no conversion")
	_done()


func test_the_texts_live_in_the_data() -> void:
	for k: String in ["moved", "moved_kids", "follows", "blocked_first", "blocked_sell", "left", "born_here"]:
		assert_ne(w._courtship.cohabit_text(k), "", k)
	_done()
