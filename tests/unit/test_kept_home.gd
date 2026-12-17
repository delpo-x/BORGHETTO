extends "res://tests/framework/test_case.gd"
## A home its owner leaves to live with someone stays theirs, debt included (D-185).
## ada owns casa#0 and moves in with bo, who rents casa#1; cleo rents casa#2.

const World := preload("res://scripts/world/world.gd")
const Generator := preload("res://scripts/simulation/population_generator.gd")
const Purse := preload("res://scripts/economy/purse.gd")
const Credit := preload("res://scripts/economy/credit.gd")

var w: Node


func before_each() -> void:
	if is_instance_valid(w):
		w.free()
	w = World.new()
	for part: RefCounted in [w._purse, w._couples, w._credit, w._housing, w._trade, w._vmoney, w._wear, w._lifecycle]:
		part.load_default()
	w._gen = Generator.new()
	w._gen.load_default()
	w._gen.pop_cat = {"homes": [{"id": "casa", "units": 5}]}
	w.enterprise = {"firms": []}
	w.home_rent = 9000.0
	w.economy = {"accounts": {"fuori": 100000000, "banca": 10000000}, "ledger": []}
	w.population = {"seed": 1, "people": [], "households": []}
	_home("h1", 0, 50000, "ada", false)
	_home("h2", 1, 900000, "bo", true)
	_home("h3", 2, 900000, "cleo", true)
	w.mortgages = {"h1": w._credit.open(3000000, 0.05, 0, 520)}
	w.bad_credit = {"h2": true, "h3": true}  # nobody buys a home by chance


func after_each() -> void:
	if is_instance_valid(w):
		w.free()


func _home(id: String, unit: int, cents: int, who: String, renter: bool) -> void:
	var p := {"id": who, "first_name": who, "surname": "X", "age": 40, "gender": "F", "partner": "", "parents": [], "household": id, "home": "casa", "unit": unit, "job": "", "status": "worker"}
	w.people_by_id[who] = p
	w.population["people"].append(p)
	w.economy["accounts"][id] = cents
	w.population["households"].append({"id": id, "kind": "single", "members": [who], "home": "casa", "unit": unit, "renter": renter})


func _p(id: String) -> Dictionary:
	return w.people_by_id[id]


func _join(who: String, host: String) -> void:
	w._join_home(_p(who), _p(host))


func _free() -> Array:
	return w._free_homes(w._live_households())


func _money() -> int:
	return w.economy["accounts"].values().reduce(func(a: int, b: int) -> int: return a + b, 0)


## Instalments in the ledger, by the account that paid.
func _paid() -> Array:
	return w.economy["ledger"].filter(func(l: Dictionary) -> bool: return l["reason"] == "rata del mutuo").map(func(l: Dictionary) -> String: return l["from"])


func test_home_and_debt_stay_with_the_owner() -> void:
	var debt: Dictionary = w.mortgages["h1"].duplicate()
	_join("ada", "bo")
	assert_eq(w._household("h1")["owner"], "ada")
	assert_eq(w.mortgages, {"h1": debt}, "il debito resta sulla casa di ada")
	assert_false(_free().has("casa#0"), "non e' una casa libera")
	assert_eq(_free(), ["casa#3", "casa#4"])
	assert_eq(w._for_sale(), "casa#3")


func test_one_instalment_a_week_from_where_the_owner_lives() -> void:
	_join("ada", "bo")
	var total := _money()
	for i in 4:
		w._mortgage_week()
	assert_eq(_paid(), ["h2", "h2", "h2", "h2"], "una rata a settimana")
	assert_eq(int(w.mortgages["h1"]["left"]), 516)
	assert_eq(w.mortgages.keys(), ["h1"], "chi convive non ha un mutuo a suo nome")
	assert_eq(_money(), total)


func test_the_debt_follows_a_second_move() -> void:
	_join("ada", "bo")
	assert_true(w._leave_home(_p("ada")))
	assert_false(_p("ada")["unit"] == 0, "la regola della separazione non cambia")
	assert_true(w._pays_rent(w._household(_p("ada")["household"])))
	assert_false(_free().has("casa#0"), "la casa resta sua")
	var alone: String = _p("ada")["household"]
	w._mortgage_week()
	_join("ada", "cleo")
	w._mortgage_week()
	assert_eq(_paid(), [alone, "h3"], "bo non paga piu'")
	assert_eq(w._household("h1")["owner"], "ada")
	assert_false(w._household(alone).has("owner"), "era in affitto: non e' sua")


func test_unpaid_it_is_repossessed_by_the_usual_rule() -> void:
	_join("ada", "bo")
	w.economy["accounts"]["h2"] = 0
	for i in 2:
		w._mortgage_week()
	assert_true(w.mortgages.has("h1") and not _free().has("casa#0"), "due rate saltate non bastano")
	w.bad_credit.erase("h2")
	w._mortgage_week()
	assert_false(w.mortgages.has("h1"))
	assert_true(_free().has("casa#0"), "la banca l'ha presa")
	assert_false(w._household("h1").has("owner"))
	assert_false(w.bad_credit.has("h2"), "chi convive non ha firmato: nessun segno")
	assert_true(Purse.balance(w.economy, "h2") > 0, "il resto, tolto il debito")
	assert_eq([_p("bo")["unit"], _p("ada")["unit"]], [1, 1], "nessuno perde la casa dove vive")


func test_moving_does_not_stop_the_repossession() -> void:
	_join("ada", "bo")
	w.bad_credit = {}
	var lived: Array = []
	for i in 3:
		assert_true(w.mortgages.has("h1"), "non ancora")
		if i == 1:
			w._leave_home(_p("ada"))
		elif i == 2:
			_join("ada", "cleo")
		lived.append(_p("ada")["household"])
		for id: String in w._live_households():  # nobody can pay, nor buy a home by chance
			w.economy["accounts"][id] = 0
		w._mortgage_week()
	assert_eq(lived.size(), 3)
	assert_true(lived[0] != lived[1] and lived[1] != lived[2], "tre famiglie in tre settimane")
	assert_false(w.mortgages.has("h1") or w._household("h1").has("owner"), "pignorata alla terza")
	assert_eq(w.bad_credit, {}, "nessuna delle tre resta segnata")


func test_the_partner_gets_neither_home_nor_debt() -> void:
	_join("ada", "bo")
	w._leave_home(_p("ada"))
	assert_eq(w._instalments("h2"), 0, "bo non deve niente")
	assert_true(w._pays_rent(w._household("h2")))
	assert_eq(w._instalments(_p("ada")["household"]), int(w.mortgages["h1"]["instalment"]))


func test_death_and_departure_end_as_before() -> void:
	for leaves: bool in [true, false]:
		before_each()
		_join("ada", "bo")
		if leaves:
			w._move_away(w._household("h2"), [_p("ada"), _p("bo")])
		else:
			w._lifecycle.die(_p("ada"), w.people_by_id, w.population["households"], 5)
		assert_true(_free().has("casa#0"), "torna libera")
		w._mortgage_week()
		assert_eq(w.mortgages, {}, "mutuo chiuso")
		assert_eq(_paid(), [], "nessuno paga per lei")
		assert_false(w._household("h1").has("owner"))


func test_tenants_guests_and_old_saves_own_nothing() -> void:
	_join("cleo", "bo")
	assert_false(w._household("h3").has("owner"), "era in affitto")
	before_each()
	w._household("h1")["guest_of"] = "h3"
	_join("ada", "bo")
	assert_false(w._household("h1").has("owner"), "era ospite")
	before_each()
	_join("ada", "bo")
	w._household("h1").erase("owner")  # as an old save has it
	assert_true(_free().has("casa#0"))
	w._mortgage_week()
	assert_eq(w.mortgages, {}, "niente viene ricostruito")


func test_the_home_without_debt_is_kept_too_and_survives_a_save() -> void:
	w.mortgages = {}
	_join("ada", "bo")
	w._mortgage_week()
	assert_false(_free().has("casa#0"))
	w.population = JSON.parse_string(JSON.stringify(w.population))
	for h: Dictionary in w.population["households"]:
		h["unit"] = int(h["unit"])
	assert_false(_free().has("casa#0"), "anche dopo il salvataggio")
	assert_eq(_paid(), [])


func test_the_bank_counts_the_instalments_of_kept_homes() -> void:
	w.mortgages["h2"] = w._credit.open(1000000, 0.05, 0, 520)
	_join("ada", "bo")
	assert_eq(w._instalments("h2"), int(w.mortgages["h1"]["instalment"]) + int(w.mortgages["h2"]["instalment"]))
	w._mortgage_week()
	assert_eq(_paid(), ["h2", "h2"], "la sua e quella di ada, una volta ciascuna")
	assert_eq([int(w.mortgages["h1"]["left"]), int(w.mortgages["h2"]["left"])], [519, 519])
