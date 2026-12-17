extends "res://tests/framework/test_case.gd"
## The father by blood, the one by name and the one at home (D-184).
## The usual family: mum, dad and their daughter bea; ivo is mum's by leo,
## who lives with his own family and whose son is teo.

const World := preload("res://scripts/world/world.gd")
const Generator := preload("res://scripts/simulation/population_generator.gd")
const Kinship := preload("res://scripts/simulation/kinship.gd")
const Dialogue := preload("res://scripts/social/dialogue.gd")
const Funerals := preload("res://scripts/simulation/funerals.gd")
const NpcCard := preload("res://scripts/ui/npc_card.gd")

var w: Node


func before_each() -> void:
	if is_instance_valid(w):
		w.free()  # some tests build a town more than once
	w = World.new()
	w._purse.load_default()
	w._lifecycle.load_default()
	w.economy = {"accounts": {"fuori": 0}, "ledger": []}
	w.population = {"seed": 1, "people": [], "households": []}


## A household in unit `unit` with `cents`: each person is [id, age, parents].
func _home(id: String, unit: int, cents: int, who: Array) -> void:
	var h := {"id": id, "kind": "family", "members": [], "home": "casa", "unit": unit}
	for d: Array in who:
		var p := {"id": d[0], "first_name": d[0], "surname": "X", "age": d[1], "gender": "F", "partner": "", "parents": d[2], "household": id, "home": "casa", "unit": unit, "job": "", "status": "worker"}
		w.people_by_id[d[0]] = p
		w.population["people"].append(p)
		h["members"].append(d[0])
	w.economy["accounts"][id] = cents
	w.population["households"].append(h)


func _die(ids: Array) -> void:
	for id: String in ids:
		w._lifecycle.die(w.people_by_id[id], w.people_by_id, w.population["households"], 5)
	w._place_orphans(ids)


func _at(id: String) -> String:
	return "" if w.people_by_id[id].get("moved_away", false) else w.people_by_id[id]["household"]


func _money() -> int:
	var n := 0
	for c: int in w.economy["accounts"].values():
		n += c
	return n


## Everyone is in one household, at its address, and no minor is alone.
func _sound() -> void:
	for p: Dictionary in w.living():
		var mine: Array = w.population["households"].filter(func(h: Dictionary) -> bool: return h["members"].has(p["id"]))
		assert_eq(mine.size(), 1, "una sola famiglia: " + p["id"])
		assert_eq([mine[0]["id"], mine[0]["home"], mine[0]["unit"]], [p["household"], p["home"], p["unit"]], "dati d'accordo: " + p["id"])
		assert_true(mine[0]["members"].any(func(m: String) -> bool: return w.Lifecycle.is_alive(w.people_by_id[m]) and int(w.people_by_id[m]["age"]) >= 18), "un adulto in casa: " + p["id"])


func _family(known := false) -> void:
	before_each()
	w._couples.load_default()
	w._gen = Generator.new()
	w._gen.pop_cat = {"homes": [{"id": "casa", "units": 12}]}
	w.enterprise = {"firms": []}
	_home("h1", 0, 900, [["mum", 35, []], ["dad", 36, []], ["bea", 9, ["mum", "dad"]], ["ivo", 3, ["mum", "leo"]]])
	_home("h2", 1, 500, [["leo", 40, []], ["teo", 12, ["eva", "leo"]]])
	for id: String in ["dad", "leo", "ivo", "teo"]:
		w.people_by_id[id]["gender"] = "M"
	w.people_by_id["mum"]["partner"] = "dad"
	w.people_by_id["dad"]["partner"] = "mum"
	w.people_by_id["ivo"]["recognized_by"] = "dad"
	if not known:
		w.people_by_id["ivo"]["secret_father"] = "leo"


func _p(id: String) -> Dictionary:
	return w.people_by_id[id]


func test_only_these_children_have_other_official_parents() -> void:
	_family()
	assert_eq(Kinship.official_parents(_p("ivo")), ["mum", "dad"], "madre e padre riconosciuto")
	assert_eq(_p("ivo")["parents"], ["mum", "leo"], "il sangue non cambia")
	assert_eq(Kinship.official_parents(_p("bea")), ["mum", "dad"], "figlia comune")
	assert_eq(Kinship.official_parents({}), [], "nessun dato")
	for d: Dictionary in [{"parents": ["mum", "player"], "secret_father": "player"}, {"parents": ["player", "dad"]}]:
		assert_eq(Kinship.official_parents(d), d["parents"], "i figli del giocatore restano come prima")


func test_nobody_gives_the_secret_away() -> void:
	_family()
	assert_eq(Dialogue.family_text(_p("ivo"), w.people_by_id), "Mia madre è mum. Mio padre è dad.", "il figlio")
	assert_true("2 figli: bea e ivo" in Dialogue.family_text(_p("dad"), w.people_by_id), "chi lo cresce")
	assert_false("ivo" in Dialogue.family_text(_p("leo"), w.people_by_id), "il padre segreto")
	assert_eq(Dialogue.relation(_p("dad"), _p("ivo"), w.people_by_id, {}), "mio figlio", "chi lo cresce, di lui")
	assert_eq(Dialogue.relation(_p("bea"), _p("ivo"), w.people_by_id, {}), "mio fratello", "la sorella")
	for pair: Array in [["ivo", "leo"], ["leo", "ivo"], ["teo", "ivo"]]:
		assert_false(Dialogue.relation(_p(pair[0]), _p(pair[1]), w.people_by_id, {}) in ["mio padre", "mio figlio", "mio fratello"], "%s di %s" % pair)


func _card(id: String) -> String:
	for p: Dictionary in w.people_by_id.values():
		p.merge({"role": "member", "traits": {}, "social": {}, "appearance": {}, "body": {}})
	var gen: RefCounted = Generator.new()
	gen.load_default()
	return NpcCard.section(NpcCard.describe(_p(id), w.people_by_id, gen, "casa", false), "Famiglia")


func test_the_card_names_the_natural_father_only_once_known() -> void:
	_family()
	assert_true("Genitore: dad" in _card("ivo") and not "leo" in _card("ivo"), "segreto: " + _card("ivo"))
	assert_true("Figlio: ivo" in _card("dad"), "fra i figli di chi lo cresce")
	assert_false("ivo" in _card("leo"), "non fra quelli del padre segreto")
	_family(true)
	assert_true("Genitore: dad" in _card("ivo") and "Padre naturale: leo" in _card("ivo"), "noto: " + _card("ivo"))
	assert_true("Figlio naturale: ivo" in _card("leo"), "anche da lui")


func test_the_affair_coming_out_does_not_change_the_official_father() -> void:
	_family()
	w._affair_found({"key": "leo|mum", "partner": "dad", "cheater": "mum", "lover": "leo"}, [])
	assert_false(_p("ivo").has("secret_father"), "non e' piu' un segreto")
	assert_eq(Kinship.official_parents(_p("ivo")), ["mum", "dad"], "il padre ufficiale resta")
	assert_eq(Kinship.natural_father(_p("ivo")), "leo", "il sangue e' noto")
	_family()
	w._affair_found({"key": "leo|mum", "partner": "eva", "cheater": "leo", "lover": "mum"}, [])
	assert_eq(_p("ivo").get("secret_father", ""), "leo", "chi scopre lui non sa del bambino")


func test_the_recognized_father_takes_the_child_back() -> void:
	for known: bool in [false, true]:
		_family(known)
		var out := {"id": "h3", "kind": "family", "members": ["mum", "ivo"], "home": "casa", "unit": 2}
		w._move_in([_p("mum"), _p("ivo")], w._household("h1"), out)
		w.population["households"].append(out)
		w.economy["accounts"]["h3"] = 300
		var before := _money()
		_die(["mum"])
		assert_eq(_at("ivo"), "h1", "da chi lo ha riconosciuto, noto %s" % known)
		assert_eq(_money(), before, "soldi conservati")
		_sound()


func test_the_natural_father_only_if_he_is_known_and_nobody_official_is_left() -> void:
	_family()
	_die(["mum", "dad"])
	assert_eq([_at("ivo"), _at("bea")], ["", ""], "segreto: partono insieme")
	_family(true)
	_die(["mum", "dad"])
	assert_eq([_at("ivo"), _at("bea")], ["h2", "h2"], "noto: li accoglie insieme")
	assert_eq(Kinship.official_parents(_p("ivo")), ["mum", "dad"], "e non diventa il padre ufficiale")
	_sound()
	_family(true)
	_p("leo")["deceased"] = true
	_home("h4", 4, 0, [["zia", 50, ["nonna"]]])
	_p("dad")["parents"] = ["nonna"]
	_die(["mum", "dad"])
	assert_eq([_at("ivo"), _at("bea")], ["h4", "h4"], "poi i parenti del padre ufficiale")


func test_brothers_and_sisters_stay_together_when_the_parents_part() -> void:
	_family()
	w._end_couple(_p("mum"), _p("dad"))
	assert_true(w._leave_home(_p("mum")), "una casa c'e'")
	assert_eq([_p("ivo")["household"], _p("bea")["household"]], ["h1", "h1"], "restano con il padre")
	_sound()
	_family()
	_die(["mum"])
	_home("h5", 5, 0, [["zoe", 30, []]])
	w._join_home(_p("dad"), _p("zoe"))
	assert_true(w._leave_home(_p("dad")), "si lascia anche con lei")
	assert_eq([_p("ivo")["household"], _p("bea")["household"]], [_p("dad")["household"], _p("dad")["household"]], "lo seguono tutti e due")
	_sound()


func test_money_mourning_and_shelter_follow_the_official_family() -> void:
	for known: bool in [false, true]:
		_family(known)
		w._household("h2")["members"] = ["leo"]
		_die(["leo"])
		assert_false("h1" in Funerals.heirs("leo", w.people_by_id, w.population["households"]), "niente dal padre naturale")
		assert_false(_p("ivo").has("mourning_until"), "nessun lutto che lo riveli")
	_family()
	_home("h6", 6, 0, [])
	w._move_in([_p("dad")], w._household("h1"), w._household("h6"))
	w._move_in([_p("bea")], w._household("h1"), w._household("h2"))
	_die(["dad"])
	assert_eq(Funerals.heirs("dad", w.people_by_id, w.population["households"]), ["h1", "h2"], "eredita dal padre riconosciuto")
	assert_true(_p("ivo").has("mourning_until"), "e lo piange")
	_family()
	w._evict(w._household("h1"))
	assert_eq(w._household("h1")["guest_of"], "parrocchia", "non a casa dell'amante")


func test_never_a_couple_with_either_father_or_their_children() -> void:
	_family()
	for id: String in ["mum", "dad", "leo", "bea", "teo"]:
		assert_true(w.NpcInteractions.close_family(_p("ivo"), _p(id), w.people_by_id) and w.NpcInteractions.close_family(_p(id), _p("ivo"), w.people_by_id), "parente stretto: " + id)
	assert_false(w.NpcInteractions.known_family(_p("ivo"), _p("leo"), w.people_by_id), "ma nessuno lo tratta da padre")


func test_old_saves_recall_the_father_only_when_sure() -> void:
	# tie to the mother, then: expected father
	for c: Array in [["partner", "dad"], ["late", "dad"], ["sister", "dad"], ["nobody", ""], ["two", ""], ["surname", ""], ["young", ""]]:
		_family()
		var ivo := _p("ivo")
		ivo.erase("recognized_by")
		if c[0] != "sister" and c[0] != "two":
			_p("bea")["parents"] = []
		if c[0] != "partner" and c[0] != "surname" and c[0] != "young":
			_p("mum")["partner"] = ""
		if c[0] == "late":
			_p("mum")["late_partner"] = "dad"
		if c[0] == "two":
			_p("mum")["partner"] = "teo"
			_p("teo")["age"] = 30
		if c[0] == "surname":
			ivo["surname"] = "Y"
		if c[0] == "young":
			_p("dad")["age"] = 20
		Kinship.recall(w.population["people"], w.people_by_id)
		assert_eq(ivo["recognized_by"], c[1], "caso " + c[0])
		assert_false(Kinship.official_parents(ivo).has("leo"), "mai il padre segreto: " + c[0])
		_p("mum")["partner"] = "dad"  # a later load never guesses again
		_p("dad")["age"] = 36
		var before := JSON.stringify(w.population)
		Kinship.recall(w.population["people"], w.people_by_id)
		assert_eq(JSON.stringify(w.population), before, "seconda apertura uguale: " + c[0])


func test_old_saves_leave_the_others_alone() -> void:
	_family()
	_p("ivo").erase("recognized_by")
	_p("ivo")["secret_father"] = "player"
	_p("ivo")["parents"] = ["mum", "player"]
	var before := JSON.stringify(w.population)
	Kinship.recall(w.population["people"], w.people_by_id)
	assert_eq(JSON.stringify(w.population), before, "figlio del giocatore e figli comuni uguali")
