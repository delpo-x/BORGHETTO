extends "res://tests/framework/test_case.gd"
## The dead and who left town in dialogues, actions and cards (D-186).
## ada (widow of ugo) has three children: bea here, noe dead, leo away. Her
## mother ines is dead. rita works with ada, sits next door and knows them all.

const World := preload("res://scripts/world/world.gd")
const Generator := preload("res://scripts/simulation/population_generator.gd")
const Dialogue := preload("res://scripts/social/dialogue.gd")
const SocialOps := preload("res://scripts/social/social_ops.gd")
const NpcCard := preload("res://scripts/ui/npc_card.gd")
const DialoguePanel := preload("res://scripts/ui/dialogue_panel.gd")

const WORK := {"maestra": "scuola", "bidello": "scuola"}

var by_id: Dictionary = {}
var dlg: RefCounted
var ops: RefCounted


func before_each() -> void:
	by_id = {}
	dlg = Dialogue.new()
	dlg.load_default()
	ops = SocialOps.new()
	ops.load_default()
	_person("ada", "F", 50, "h1", "via1", "maestra", ["ines"])
	_person("ugo", "M", 52, "h1", "via1", "bidello", [])
	_person("bea", "F", 20, "h1", "via1", "", ["ada", "ugo"])
	_person("noe", "M", 10, "h1", "via1", "", ["ada", "ugo"])
	_person("leo", "M", 25, "h2", "via2", "", ["ada", "ugo"])
	_person("ines", "F", 80, "h3", "via3", "", [])
	_person("rita", "F", 40, "h4", "via3", "bidello", [])
	by_id["ada"]["partner"] = "ugo"
	by_id["ugo"]["partner"] = "ada"


func _person(id: String, gender: String, age: int, hh: String, home: String, job: String, parents: Array) -> void:
	by_id[id] = {"id": id, "first_name": id, "surname": "X", "gender": gender, "age": age, "household": hh, "home": home, "unit": 0,
		"job": job, "status": "worker", "partner": "", "parents": parents, "role": "member",
		"traits": {"extraversion": 50, "honesty": 0, "agreeableness": 50}, "social": {"social_insight": 50}, "appearance": {}, "body": {}}


## The real death, so the marks are the ones the game leaves.
func _die(id: String, day := 100) -> void:
	var w: Node = World.new()
	w._lifecycle.load_default()
	var h := {"id": by_id[id]["household"], "members": [id, "other"]}
	w._lifecycle.die(by_id[id], by_id, [h], day)
	w.free()


func _leave(id: String, day := 100) -> void:
	by_id[id].merge({"deceased": true, "moved_away": true, "moved_day": day, "job": ""}, true)


func _ask(npc: String, about: String, arrived := 0) -> String:
	return dlg.reply(by_id[npc], "other", {"people_by_id": by_id, "workplaces": WORK, "text": "Conosci %s X?" % about, "tone": "plain", "arrived": arrived})["text"]


func _family(npc: String) -> String:
	return Dialogue.family_text(by_id[npc], by_id)


func test_nothing_changes_among_the_living() -> void:
	assert_eq(_family("ada"), "Il mio compagno si chiama ugo. Ho 3 figli: bea, leo e noe. Mia madre è ines.")
	assert_eq(_family("bea"), "Mia madre è ada. Mio padre è ugo.")
	assert_eq(_ask("ada", "ugo"), "ugo X è il mio compagno.")
	assert_eq(_ask("rita", "ines"), "ines X è una vicina di casa.")
	assert_eq(_ask("rita", "ada"), "ada X è una collega.")


func test_the_dead_are_named_in_the_past() -> void:
	for id: String in ["ugo", "noe", "ines"]:
		_die(id)
	assert_eq(_family("ada"), "Ho perso il mio compagno, ugo. Ho 2 figli: bea e leo. Mio figlio noe è morto. Mia madre si chiamava ines.")
	assert_eq(_family("bea"), "Mia madre è ada. Mio padre si chiamava ugo.")
	assert_eq(_ask("ada", "ugo"), "ugo X era il mio compagno. È morto.")
	assert_eq(_ask("ada", "noe"), "noe X era mio figlio. È morto.")
	assert_eq(_ask("bea", "noe"), "noe X era mio fratello. È morto.")
	assert_eq(_ask("ada", "ines"), "ines X era mia madre. È morta.")
	assert_eq(_ask("rita", "ines"), "ines X era una vicina di casa. È morta.")


func test_an_only_child_dead_is_not_among_the_living() -> void:
	_die("bea")
	_die("noe")
	_die("leo")
	var t := _family("ada")
	assert_false("Ho " in t, "nessun figlio vivo: " + t)
	for s: String in ["Mia figlia bea è morta.", "Mio figlio noe è morto.", "Mio figlio leo è morto."]:
		assert_true(s in t, s)


func test_a_new_partner_takes_the_first_place() -> void:
	_die("ugo")
	by_id["ada"]["partner"] = "rita"
	assert_true(_family("ada").begins_with("La mia compagna si chiama rita. Ho 3"), _family("ada"))
	assert_eq(_ask("ada", "ugo"), "ugo X era il mio compagno. È morto.")


func test_colleagues_remember_the_dead() -> void:
	_die("ada")
	assert_eq(by_id["ada"]["job"], "", "non lavora più")
	assert_eq(_ask("rita", "ada"), "ada X era una collega. È morta.")
	by_id["rita"]["hired_day"] = 200
	assert_eq(_ask("rita", "ada"), "Non conosco nessuno con quel nome.", "assunta dopo")


func test_who_came_later_never_met_the_neighbour() -> void:
	_die("ines", 100)
	assert_eq(_ask("rita", "ines", 99), "ines X era una vicina di casa. È morta.")
	assert_eq(_ask("rita", "ines", 101), "Non conosco nessuno con quel nome.")


func test_who_left_is_away_not_dead() -> void:
	_leave("leo")
	_leave("ines")
	assert_eq(_family("ada"), "Il mio compagno si chiama ugo. Ho 2 figli: bea e noe. Mio figlio leo vive fuori paese. Mia madre, ines, vive fuori paese.")
	assert_eq(_ask("ada", "leo"), "leo X è mio figlio. Ora vive fuori paese.")
	assert_eq(_ask("rita", "ines"), "ines X era una vicina di casa. Ora vive fuori paese.")
	assert_false("mort" in _family("ada") + _ask("ada", "leo"))


func test_no_cheer_next_to_a_loss() -> void:
	var said := {}
	for dead: bool in [false, true]:
		if dead:
			_die("ines")
		for turn in 40:
			var r: String = dlg.reply(by_id["ada"], "family", {"people_by_id": by_id, "tone": "warm", "turn": turn})["text"]
			if "bella famiglia" in r:
				said[dead] = true
	assert_true(said.has(false), "da vivi si può dire")
	assert_false(said.has(true), "dopo un lutto no")


func _op(op: String, target: String, levers: Array = [], day := 1) -> Dictionary:
	return ops.resolve(op, by_id["bea"], by_id[target], levers, {"people_by_id": by_id, "workplaces": WORK, "seed": 7, "day": day,
		"known": ["name"], "rel": {}, "can_pay": true, "story": {"kind": "morte"}, "describe_facts": func(_x: Dictionary) -> String: return "FATTI"})


func test_nothing_to_ask_of_the_dead_or_the_departed() -> void:
	var pay: Array = [ops.data["pressure"]["bribe"]["id"]]
	var paid := 0
	for day in 40:
		paid += int(_op("good_word", "ugo", pay, day)["pay"])
	assert_true(paid > 0, "da vivo l'offerta può passare")
	_die("ugo")
	_leave("leo")
	for id: String in ["ugo", "leo"]:
		for op: String in ["ask_about", "good_word"]:
			for day in 40:
				var r := _op(op, id, pay, day)
				assert_eq([r["valid"], r["ok"], r["pay"], r["promise"], r["learn"], r["warmth"], r["deed"]], [false, false, 0, 0, {}, {}, ""], "%s su %s" % [op, id])
	assert_eq(_op("ask_about", "ugo")["text"], "ugo X non c'è più. Lasciamo stare.")
	assert_eq(_op("ask_about", "leo")["text"], "leo X non vive più in paese.")
	assert_true(_op("inform", "ugo")["valid"], "di un morto si può raccontare")
	assert_true(_op("ask_about", "ada")["valid"], "i vivi restano come prima")


func test_the_menu_offers_the_gone_only_to_tell_about() -> void:
	var p: Control = DialoguePanel.new()
	p._ready()
	p.set_actions([{"id": "ask_about", "label": "a"}, {"id": "good_word", "label": "b"}, {"id": "inform", "label": "c"}],
		[{"id": "ugo", "label": "ugo X (defunto)", "gone": true}, {"id": "ada", "label": "ada X"}, {"id": "bea", "label": "bea X"}], [])
	var sent: Array = []
	p.action_requested.connect(func(op: String, id: String, _l: Array) -> void: sent.append([op, id]))
	assert_eq(p._target.item_count, 2, "chiedi di")
	p._target.select(1)
	for op: int in [1, 2]:
		p._op.select(op)
		p._op.item_selected.emit(op)
		p._send_action()
	assert_eq(sent, [["good_word", "bea"], ["inform", "bea"]], "chi era scelto resta scelto")
	assert_eq(p._target.item_count, 3, "racconta")
	p.set_actions([{"id": "ask_about", "label": "a"}], [{"id": "ugo", "label": "ugo X", "gone": true}], [])
	assert_true(p._do.disabled, "nessuno a cui pensare")
	p.free()


func test_the_card_says_who_is_gone() -> void:
	var gen: RefCounted = Generator.new()
	gen.load_default()
	var alive := NpcCard.describe(by_id["ines"], by_id, gen, "Casa 3", false)
	assert_eq([NpcCard.section(alive, "Stato"), NpcCard.section(alive, "Abita")], ["", "Casa 3"])
	assert_ne(NpcCard.section(alive, "Età"), "")
	_die("ines")
	_leave("leo")
	var dead := NpcCard.describe(by_id["ines"], by_id, gen, "Casa 3", false)
	assert_eq(NpcCard.section(dead, "Stato"), "È morta a 80 anni.")
	assert_eq(NpcCard.section(dead, "Abitava"), "Casa 3")
	for s: String in ["Età", "Occupazione", "Abita"]:
		assert_eq(NpcCard.section(dead, s), "", s)
	assert_eq(NpcCard.section(NpcCard.describe(by_id["leo"], by_id, gen, "Casa 2", false), "Stato"), "Non vive più in paese.")
	assert_eq(NpcCard.full_name(by_id["ines"]), "ines X (defunta)")
	by_id["noe"]["age"] = 1
	_die("noe")
	assert_eq(NpcCard.section(NpcCard.describe(by_id["noe"], by_id, gen, "", false), "Stato"), "È morto a 1 anno.")
