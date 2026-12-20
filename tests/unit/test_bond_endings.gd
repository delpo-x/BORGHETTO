extends "res://tests/framework/test_case.gd"
## The end of the player's bonds (Complete SP, point 3): a death leaves a
## widow(er) or a lost fiancé(e) or partner, a move out of town an ex, both told
## to the player alone; a break-up leaves the ex cold for four weeks and the
## town talks (P3 A); the steps lived stay in the dream (P4 A).
## anna and bea live in town; carlo is bea's partner and lives with her.

const World := preload("res://scripts/world/world.gd")
const Courtship := preload("res://scripts/social/courtship.gd")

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


func _die(id: String) -> void:
	w._lifecycle.load_default()
	w._lifecycle.die(w.people_by_id[id], w.people_by_id, w.population["households"], w.clock.day())
	w._end_bonds([id], false)


func test_a_wife_dies_the_player_is_a_widower() -> void:
	_rel("anna", "married")
	_die("anna")
	assert_eq(w.relations["anna"]["romance"], "widowed")
	assert_eq(Array(w._bond_news), ["anna X era tua moglie: ora sei vedovo."])
	assert_eq(w._bond_label(w.relations["anna"], w.people_by_id["anna"]), "vedovo")
	w.player["gender"] = "F"
	assert_eq(w._bond_label(w.relations["anna"], w.people_by_id["anna"]), "vedova")
	_done()


func test_a_fiance_or_a_partner_dies() -> void:
	_rel("anna", "couple")
	_rel("carlo", "living")
	_die("anna")
	_die("carlo")
	assert_eq([w.relations["anna"]["romance"], w.relations["carlo"]["romance"]], ["lost_fiance", "lost_partner"])
	assert_eq(w._bond_label(w.relations["anna"], w.people_by_id["anna"]), "era la tua fidanzata")
	assert_eq(w._bond_label(w.relations["carlo"], w.people_by_id["carlo"]), "era il tuo compagno")
	assert_eq(Array(w._bond_news), ["anna X era la tua fidanzata.", "carlo X era il tuo compagno."])
	_done()


func test_no_ex_after_a_death_and_no_steps_with_the_dead() -> void:
	_rel("anna", "married")
	_die("anna")
	assert_ne(w.relations["anna"]["romance"], "ex")
	assert_eq(w._courtship.available(w.people_by_id["anna"], w.relations["anna"]), [], "nessuna tappa da vedovo")
	_done()


func test_dating_closes_at_a_death_without_a_private_line() -> void:
	_rel("anna", "dating")
	_die("anna")
	assert_eq(w.relations["anna"]["romance"], "")
	assert_true(w._bond_news.is_empty(), "basta la notizia del paese")
	assert_eq(w._peak(w.relations["anna"]), 1, "la tappa resta")
	_done()


func test_a_partner_who_moves_away_becomes_an_ex() -> void:
	_rel("bea", "married")
	_rel("carlo", "dating")
	w.economy = {"accounts": {"h2": 0, "fuori": 0}, "ledger": []}
	w._move_away(w.population["households"][1], [w.people_by_id["bea"], w.people_by_id["carlo"]])
	assert_eq([w.relations["bea"]["romance"], w.relations["carlo"]["romance"]], ["ex", "ex"])
	assert_eq(Array(w._bond_news), ["bea X ha lasciato il paese con la sua famiglia. La vostra storia finisce qui.", "carlo X ha lasciato il paese con la sua famiglia."])
	assert_false(w.relations["bea"].has("cold_until"), "non è una rottura")
	_done()


func test_nothing_for_strangers_or_exes() -> void:
	_rel("anna", "ex")
	_die("anna")
	_die("carlo")
	assert_eq(w.relations["anna"]["romance"], "ex")
	assert_false(w.relations.has("carlo"))
	assert_true(w._bond_news.is_empty())
	_done()


func test_a_break_up_leaves_the_ex_cold_for_four_weeks() -> void:
	_rel("anna", "couple")
	_court("anna", "break_up")
	assert_eq(w.relations["anna"]["romance"], "ex")
	var day: int = w.clock.day()
	assert_eq(int(w.relations["anna"]["cold_until"]), day + w.Calendar.played_days(28))
	assert_false(_open("anna").has("invite"), "niente invito mentre è fredda")
	var warm := int(w.relations["anna"]["warmth"])
	_court("anna", "invite")
	assert_eq(w.relations["anna"]["romance"], "ex", "nemmeno forzando")
	assert_eq(int(w.relations["anna"]["warmth"]), warm, "il rifiuto non costa affetto")
	w.clock.total_minutes += 1440 * w.Calendar.played_days(28)
	assert_true(_open("anna").has("invite"), "poi si può di nuovo")
	_done()


func test_the_break_up_is_talked_about() -> void:
	w._gossip.load_default()
	_person("dina", "h1")  # lives with anna
	_rel("anna", "couple")
	_court("anna", "break_up")
	assert_true(JSON.stringify(w.gossip).contains("separazione"), "la voce gira")
	w.data = w.WorldData.new()  # no buildings: no place in the line
	var rec := {"kind": "separazione", "who": ["anna", "player"], "extra": [], "crime_day": w.clock.day(), "place": ""}
	assert_eq(w.story_text(rec), "oggi anna X e te vi siete lasciati.")
	w._rep.load_default()  # as in the game: not a deed of the player, the town's own words
	assert_eq(w.story_text(rec), "oggi anna X e te vi siete lasciati.")
	_done()


func test_a_break_up_breaks_nothing_else() -> void:
	_rel("anna", "couple")
	_rel("bea", "dating")
	_court("anna", "break_up")
	assert_eq(w.relations["bea"]["romance"], "dating")
	assert_eq(w.people_by_id["bea"]["partner"], "carlo")
	_done()


func test_the_steps_lived_stay_in_the_dream() -> void:
	_rel("anna", "dating")
	_court("anna", "declare")
	_court("anna", "break_up")
	assert_eq(w._peak(w.relations["anna"]), 2, "fidanzati, anche dopo la rottura")
	_rel("bea", "married")
	_die("bea")
	assert_eq(w._peak(w.relations["bea"]), 4, "sposati, anche da vedovo")
	_done()


func test_an_old_save_keeps_its_steps_without_conversion() -> void:
	w.relations["anna"] = {"warmth": 50, "familiarity": 50, "romance": "married"}  # no peak, as before
	w.people_by_id["anna"]["deceased"] = true  # died before this version
	assert_eq(w._peak(w.relations["anna"]), 4)
	assert_eq(w.relations["anna"]["romance"], "married", "non si converte")
	assert_eq(w._official_partner(), "", "e non blocca")
	_done()


func test_the_endings_live_in_the_data() -> void:
	var e: Dictionary = w._courtship.data["ended"]
	assert_eq(int(e["cold_weeks"]), 4)
	for k in ["widowed", "lost_fiance", "lost_partner"]:
		assert_eq((e["labels"][k] as Array).size(), 2, k)
	_done()


func test_a_husband_dies_the_player_is_a_widow() -> void:
	w.player["gender"] = "F"
	_rel("carlo", "married")
	_die("carlo")
	assert_eq(Array(w._bond_news), ["carlo X era tuo marito: ora sei vedova."])
	_done()


func test_the_bond_line_never_tells_the_death_again() -> void:
	_rel("anna", "married")
	_rel("carlo", "living")
	_die("anna")
	_die("carlo")
	for line: String in w._bond_news:
		assert_false(line.contains("È mort"), "la morte la annuncia già il paese: " + line)
	_done()
