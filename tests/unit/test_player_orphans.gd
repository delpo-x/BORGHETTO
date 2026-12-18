extends "res://tests/framework/test_case.gd"
## The player's children left without an adult at home by a death follow the
## rule of the town's children (D-183), secret ones too, and the player reads
## where they went in the morning news.

const World := preload("res://scripts/world/world.gd")

var w: Node


func before_each() -> void:
	if is_instance_valid(w):
		w.free()
	w = World.new()
	w._purse.load_default()
	w._lifecycle.load_default()
	w.economy = {"accounts": {"fuori": 0}, "ledger": []}
	w.population = {"seed": 1, "people": [], "households": []}


## Each person is [id, age, gender, parents].
func _home(id: String, unit: int, who: Array) -> void:
	var h := {"id": id, "kind": "family", "members": [], "home": "casa", "unit": unit}
	for d: Array in who:
		var p := {"id": d[0], "first_name": d[0].capitalize(), "surname": "Rossi", "age": d[1], "gender": d[2], "partner": "", "parents": d[3], "household": id, "home": "casa", "unit": unit, "job": "", "status": "worker"}
		w.people_by_id[d[0]] = p
		w.population["people"].append(p)
		h["members"].append(d[0])
	w.economy["accounts"][id] = 0
	w.population["households"].append(h)


func _die(ids: Array) -> PackedStringArray:
	for id: String in ids:
		w._lifecycle.die(w.people_by_id[id], w.people_by_id, w.population["households"], 5)
	return w._place_orphans(ids)


func _at(id: String) -> String:
	return "" if w.people_by_id[id].get("moved_away", false) else w.people_by_id[id]["household"]



func test_a_son_to_his_grandmother() -> void:
	_home("h1", 0, [["anna", 38, "F", ["nonna"]], ["luca", 7, "M", ["anna", "player"]]])
	_home("h2", 1, [["nonna", 66, "F", []]])
	var news := _die(["anna"])
	assert_eq(_at("luca"), "h2")
	assert_eq(Array(news), ["Dopo la morte di Anna Rossi, tuo figlio Luca ora vive con Nonna Rossi, la nonna."])
	w.free()


func test_a_daughter_out_of_town_with_nobody_in_town() -> void:
	_home("h1", 0, [["anna", 38, "F", []], ["sara", 5, "F", ["anna", "player"]]])
	var news := _die(["anna"])
	assert_eq(_at("sara"), "")
	assert_true(w._household("h1").get("moved_away", false), "la casa resta vuota")
	assert_eq(Array(news), ["Dopo la morte di Anna Rossi, tua figlia Sara è partita per vivere con dei parenti fuori paese."])
	w.free()


func test_two_children_named_together_with_their_half_brother() -> void:
	_home("h1", 0, [["marco", 45, "M", ["aldo"]], ["ada", 9, "F", ["marco", "player"]], ["eva", 6, "F", ["marco", "player"]], ["tom", 12, "M", ["marco"]]])
	_home("h2", 1, [["zia", 50, "F", ["aldo"]]])
	_home("h3", 2, [["aldo", 80, "M", []]])
	w.people_by_id["aldo"]["age"] = 80
	var news := _die(["marco"])
	assert_eq([_at("ada"), _at("eva"), _at("tom")], ["h3", "h3", "h3"], "il nonno prima della zia, tutti insieme")
	assert_eq(Array(news), ["Dopo la morte di Marco Rossi, le tue figlie Ada e Eva ora vivono con Aldo Rossi, il nonno."])
	w.free()


func test_a_grown_child_of_the_player_takes_them_in() -> void:
	_home("h1", 0, [["anna", 40, "F", []], ["luca", 7, "M", ["anna", "player"]], ["pia", 4, "F", ["anna", "player"]]])
	_home("h2", 1, [["gio", 24, "M", ["bea", "player"]]])
	_home("h3", 2, [["bea", 50, "F", []]])
	var news := _die(["anna"])
	assert_eq([_at("luca"), _at("pia")], ["h2", "h2"], "il fratello maggiore, figlio del giocatore anche lui")
	assert_eq(Array(news), ["Dopo la morte di Anna Rossi, i tuoi figli Luca e Pia ora vivono con Gio Rossi, il fratello maggiore."])
	w.free()


func test_a_secret_child_to_the_man_who_recognized_him() -> void:
	_home("h1", 0, [["anna", 38, "F", []], ["luca", 7, "M", ["anna", "player"]]])
	_home("h2", 1, [["piero", 41, "M", []]])
	w.people_by_id["luca"]["secret_father"] = "player"
	w.people_by_id["luca"]["recognized_by"] = "piero"
	var news := _die(["anna"])
	assert_eq(_at("luca"), "h2")
	assert_eq(Array(news), ["Dopo la morte di Anna Rossi, tuo figlio Luca ora vive con Piero Rossi, il padre."])
	assert_eq(str(w.people_by_id["luca"]["secret_father"]), "player", "il segreto resta")
	w.free()


func test_a_secret_child_without_recognition_goes_to_his_mothers_family() -> void:
	_home("h1", 0, [["anna", 38, "F", ["nonno"]], ["luca", 7, "M", ["anna", "player"]]])
	_home("h2", 1, [["nonno", 70, "M", []]])
	w.people_by_id["luca"]["secret_father"] = "player"
	var news := _die(["anna"])
	assert_eq(_at("luca"), "h2")
	assert_eq(Array(news), ["Dopo la morte di Anna Rossi, tuo figlio Luca ora vive con Nonno Rossi, il nonno."])
	w.free()


func test_the_player_is_never_the_guardian() -> void:
	_home("h1", 0, [["anna", 38, "F", []], ["luca", 7, "M", ["anna", "player"]]])
	for p: Dictionary in w.population["people"]:
		assert_ne(p["id"], "player")
	assert_eq(w.Lifecycle.guardian(["luca"], w.people_by_id, func(p: Dictionary) -> bool: return p["id"] != "anna"), "", "nessuno, e mai il giocatore")
	var news := _die(["anna"])
	assert_eq(_at("luca"), "", "parte: il giocatore non accoglie, per ora")
	assert_eq(news.size(), 1)
	w.free()


func test_no_news_for_children_who_are_not_the_players() -> void:
	_home("h1", 0, [["anna", 38, "F", ["nonna"]], ["luca", 7, "M", ["anna", "x"]]])
	_home("h2", 1, [["nonna", 66, "F", []]])
	var news := _die(["anna"])
	assert_eq(_at("luca"), "h2")
	assert_true(news.is_empty())
	w.free()


func test_an_adult_at_home_changes_nothing() -> void:
	_home("h1", 0, [["anna", 38, "F", []], ["ugo", 19, "M", ["anna"]], ["luca", 7, "M", ["anna", "player"]]])
	var news := _die(["anna"])
	assert_eq(_at("luca"), "h1")
	assert_true(news.is_empty())
	w.free()


func test_both_parents_named_when_both_die() -> void:
	_home("h1", 0, [["anna", 38, "F", []], ["piero", 40, "M", []], ["luca", 7, "M", ["anna", "player"]]])
	w.people_by_id["luca"]["recognized_by"] = "piero"
	w.people_by_id["luca"]["secret_father"] = "player"
	var news := _die(["anna", "piero"])
	assert_eq(Array(news), ["Dopo la morte di Anna Rossi e Piero Rossi, tuo figlio Luca è partito per vivere con dei parenti fuori paese."])
	w.free()


func test_the_texts_have_every_role() -> void:
	var d: Dictionary = w._lifecycle.data["player_children"]
	for r in ["parent", "natural", "sibling", "grand", "uncle"]:
		assert_eq((d["roles"][r] as Array).size(), 2, r)
	for k in ["taken", "away"]:
		assert_true(str(d[k]).begins_with("Dopo la morte di {dead}, {kids} "))
	w.free()
