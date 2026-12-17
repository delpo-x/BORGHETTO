extends "res://tests/framework/test_case.gd"
## Who takes in the minors left alone by a death (D-183).

const World := preload("res://scripts/world/world.gd")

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


func test_the_closest_relative_takes_all_the_children_in() -> void:
	# one relative fewer each time: parent, grown sibling, grandparent, uncle
	for skip in 5:
		before_each()
		_home("h1", 0, 900, [["mum", 40, ["gran"]], ["k1", 9, ["mum", "dad"]], ["k2", 3, ["mum", "dad"]]])
		var kin := [["dad", 41, []], ["sis", 20, ["mum", "dad"]], ["gran", 70, []], ["uncle", 90, ["gran"]]]
		for i in range(skip, 4):
			_home("r%d" % i, i + 1, 100, [kin[i]])
		_die(["mum"])
		var want := "" if skip == 4 else "r%d" % skip
		assert_eq([_at("k1"), _at("k2")], [want, want], "senza i primi %d" % skip)
		assert_eq(w.Purse.balance(w.economy, "h1"), 0, "niente resta nella vecchia casa")
		assert_eq(w.Purse.balance(w.economy, want if want != "" else "fuori"), 1000 if want != "" else 900, "i soldi li seguono")
		assert_eq(_money(), 900 + 100 * (4 - skip), "denaro conservato")
		assert_true(w._household("h1")["moved_away"], "la vecchia casa si libera")
		_sound()
		w.free()


func test_who_cannot_take_them_in_is_passed_over() -> void:
	for why: String in ["deceased", "tourist", "guest", "gone", "minor"]:
		before_each()
		_home("h1", 0, 0, [["mum", 40, []], ["kid", 9, ["mum", "dad"]]])
		_home("h2", 1, 0, [["dad", 41, []]])
		_home("h3", 2, 0, [["sis", 20, ["mum"]]])
		match why:
			"guest":
				w._household("h2")["guest_of"] = "parrocchia"
			"gone":
				w._household("h2")["moved_away"] = true
			"minor":
				w.people_by_id["dad"]["age"] = 17
			_:
				w.people_by_id["dad"][why] = true
		_die(["mum"])
		assert_eq(_at("kid"), "h3", why)
		w.free()


func test_an_adult_at_home_changes_nothing() -> void:
	_home("h1", 0, 500, [["mum", 40, []], ["gran", 80, []], ["kid", 9, ["mum", "dad"]]])
	_home("h2", 1, 0, [["dad", 41, []]])
	_die(["mum"])
	assert_eq([_at("kid"), w.Purse.balance(w.economy, "h1")], ["h1", 500])
	_sound()
	w.free()


func test_deaths_of_the_same_week_count_together() -> void:
	_home("h1", 0, 0, [["mum", 40, []], ["step", 41, []], ["kid", 9, ["mum", "dad"]]])
	_home("h2", 1, 0, [["dad", 41, []]])
	_home("h3", 2, 0, [["sis", 20, ["mum"]]])
	_die(["mum", "step", "dad"])
	assert_eq(_at("kid"), "h3", "il padre è morto la stessa settimana")
	_sound()
	w.free()


func test_the_eldest_of_equals_whatever_the_order() -> void:
	for flip in 2:
		before_each()
		_home("h1", 0, 0, [["mum", 40, []], ["kid", 9, ["mum"]]])
		var kin := [["s1", 20, ["mum"]], ["s2", 22, ["mum"]]]
		if flip == 1:
			kin.reverse()
		_home("a%d" % flip, 1, 0, [kin[0]])
		_home("b%d" % flip, 2, 0, [kin[1]])
		_die(["mum"])
		assert_eq(_at("kid"), _at("s2"))
		w.free()


func test_half_siblings_stay_together_and_strangers_go_their_way() -> void:
	# k1 and k2 share no parent: k3 ties them; k4 is nobody's sibling
	_home("h1", 0, 1001, [["a", 40, []], ["b", 41, []], ["k1", 12, ["a"]], ["k2", 11, ["b", "x"]], ["k4", 9, ["y"]], ["k3", 2, ["a", "b"]]])
	_home("h2", 1, 0, [["x", 42, []]])
	_home("h3", 2, 0, [["y", 43, []]])
	_die(["a", "b"])
	assert_eq([_at("k1"), _at("k2"), _at("k3"), _at("k4")], ["h2", "h2", "h2", "h3"])
	assert_eq([w.Purse.balance(w.economy, "h2") + w.Purse.balance(w.economy, "h3"), _money()], [1001, 1001], "nessun centesimo perso")
	assert_true(absi(w.Purse.balance(w.economy, "h2") - 750) <= 1, "una parte a testa")
	_sound()
	w.free()


func test_some_to_a_relative_and_some_out_of_town() -> void:
	_home("h1", 0, 1000, [["a", 40, []], ["k1", 12, ["a"]], ["k2", 9, ["y"]]])
	_home("h3", 2, 0, [["y", 43, []]])
	_die(["a"])
	assert_eq([_at("k1"), _at("k2")], ["", "h3"])
	assert_eq([w.Purse.balance(w.economy, "fuori"), w.Purse.balance(w.economy, "h3"), _money()], [500, 500, 1000])
	_sound()
	w.free()


func test_the_children_of_the_player_are_left_as_they_are() -> void:
	_home("h1", 0, 900, [["dad", 40, []], ["mine", 2, ["player", "dad"]], ["half", 9, ["dad"]], ["other", 8, ["z"]]])
	_home("h2", 1, 0, [["gran", 70, []]])
	w.people_by_id["dad"]["parents"] = ["gran"]
	_die(["dad"])
	assert_eq([_at("mine"), _at("half")], ["h1", "h1"], "non si tocca, e i fratelli non si separano")
	assert_eq(_at("other"), "", "chi non è suo fratello parte")
	assert_eq([w.Purse.balance(w.economy, "h1"), _money()], [600, 900])
	assert_false(w._household("h1").get("moved_away", false))
	assert_eq(w._household("h1")["members"], ["mine", "half"])
	w.free()


func test_only_the_deaths_of_the_week() -> void:
	_home("h1", 0, 0, [["kid", 9, ["dad"]]])
	_home("h2", 1, 0, [["dad", 41, []]])
	_home("h3", 2, 0, [["old", 90, []]])
	_die(["old"])
	assert_eq(_at("kid"), "h1", "chi era già solo nei vecchi salvataggi aspetta")
	w.free()


func test_taking_children_in_does_not_decide_a_later_break_up() -> void:
	_home("h1", 0, 0, [["mum", 40, []], ["kid", 9, ["mum", "dad"]]])
	_home("h2", 1, 0, [["dad", 41, []], ["new", 39, []]])
	w.people_by_id["dad"]["moved_in"] = true
	_die(["mum"])
	assert_true(w.people_by_id["dad"]["moved_in"])
	assert_false(w.people_by_id["kid"].has("moved_in"))
	w.free()
