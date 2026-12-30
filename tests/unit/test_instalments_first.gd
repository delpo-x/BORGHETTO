extends "res://tests/framework/test_case.gd"
## Loans and mortgages come before spending on other things, like the rent
## (D-187). h1 rents casa#0 and has a loan, h2 pays the mortgage on casa#1,
## h3 owns casa#2 without debts, h4 is a guest of the parish without wages who
## still pays a loan. h5 is the empty home (casa#3) that the adult of h2 kept,
## with its own mortgage. One teacher with three children in h1, h2 and h3.

const World := preload("res://scripts/world/world.gd")
const Generator := preload("res://scripts/simulation/population_generator.gd")
const DAY := 10

var w: Node


func before_each() -> void:
	if is_instance_valid(w):
		w.free()
	w = World.new()
	for part: RefCounted in [w._purse, w._credit, w._housing, w._trade, w._vmoney, w._wear]:
		part.load_default()
	w._gen = Generator.new()
	w._gen.load_default()
	w._gen.pop_cat = {"homes": [{"id": "casa", "units": 6}]}
	w.enterprise = {"firms": []}
	w.home_rent = 9000.0
	w._span_passed = 7.0
	w.economy = {"accounts": {"fuori": 100000000, "banca": 10000000, "comune": 3000000, "parrocchia": 0}, "ledger": []}
	for a: String in ["bld_alimentari", "bld_bar_campanile", "bld_negozi_via_roma", "bld_portici_nord", "bld_portici_sud", "bld_officina", "bld_falegnameria", "bld_autosalone", "bld_casa_media", "bld_palazzo_uffici", "bld_cantina"]:
		w.economy["accounts"][a] = 5000000
	w.population = {"seed": 1, "people": [], "households": []}
	_family("h1", 0, "teacher", true)
	_family("h2", 1, "teacher", false)
	_family("h3", 2, "teacher", false)
	_family("h4", -1, "", true)
	w._household("h4")["guest_of"] = "parrocchia"
	w._household("h4")["home"] = "bld_chiesa"
	for id: String in ["h1", "h2", "h3"]:
		for i in 3:
			_person("c%d_%s" % [i, id], id, 8, "")
	w.population["households"].append({"id": "h5", "kind": "single", "members": [], "home": "casa", "unit": 3, "renter": false, "owner": "p_h2"})
	w.npc_loans = {"h1": w._credit.open(300000, 0.07, 0), "h4": w._credit.open(100000, 0.07, 0)}
	w.mortgages = {"h2": w._credit.open(4500000, 0.04, 0, 520), "h5": w._credit.open(2000000, 0.04, 0, 520)}


func after_each() -> void:
	if is_instance_valid(w):
		w.free()


func _person(id: String, hh: String, age: int, job: String) -> void:
	var p := {"id": id, "first_name": id, "surname": "X", "age": age, "gender": "F", "partner": "", "parents": [], "household": hh, "home": "casa", "unit": 0, "job": job,
		"status": "worker" if job != "" else "unemployed" if age >= 18 else "child"}
	w.people_by_id[id] = p
	w.population["people"].append(p)
	w._household(hh)["members"].append(id)


func _family(id: String, unit: int, job: String, renter: bool) -> void:
	w.economy["accounts"][id] = 0
	w.population["households"].append({"id": id, "kind": "single", "members": [], "home": "casa", "unit": unit, "renter": renter})
	_person("p_" + id, id, 40, job)


func _has(id: String) -> int:
	return int(w.economy["accounts"][id])


func _money() -> int:
	return w.economy["accounts"].values().reduce(func(a: int, b: int) -> int: return a + b, 0)


func _inst(debts: Dictionary, id: String) -> int:
	return int(debts[id]["instalment"])


func _rent() -> int:
	return int(round(w._rent_now(w._live_households())))


## What was kept before this rule: the rent alone.
func _rent_only() -> Dictionary:
	var debts := [w.npc_loans, w.mortgages]
	w.npc_loans = {}
	w.mortgages = {}
	var out: Dictionary = w._home_first()
	w.npc_loans = debts[0]
	w.mortgages = debts[1]
	return out


func _settle(home: Dictionary, extra: Dictionary = {}) -> Dictionary:
	var ctx := extra.duplicate()
	ctx["home"] = home
	var r: Dictionary = w._vmoney.week(w.economy, w.population["people"], w.population["households"], w._gen.jobs_cat, DAY, 200, 1.0, 1.0, 1.0, 1.0, {}, {}, ctx)
	w.economy = r["state"]
	return r["report"]


func _paid(from: String, reason: String) -> Array:
	return w.economy["ledger"].filter(func(l: Dictionary) -> bool: return l["from"] == from and l["reason"] == reason).map(func(l: Dictionary) -> int: return int(l["cents"]))


func test_who_keeps_and_how_much() -> void:
	var home: Dictionary = w._home_first()
	assert_eq(home.keys(), ["h1", "h2", "h4"], "chi non ha debiti ne' affitto non tiene da parte niente")
	assert_eq(home["h1"], 2 * _rent() + 2 * _inst(w.npc_loans, "h1"), "affitto e prestito insieme")
	assert_eq(home["h2"], 2 * _inst(w.mortgages, "h2") + 2 * _inst(w.mortgages, "h5"), "il mutuo della casa lasciata vuota lo paga chi ospita il proprietario")
	assert_eq(home["h4"], 2 * _inst(w.npc_loans, "h4"), "un ospite senza stipendio tiene solo la rata")


func test_the_rent_kept_does_not_change() -> void:
	assert_eq(_rent_only(), {"h1": 2 * _rent()})


func test_a_guest_who_can_go_back_keeps_deposit_and_instalment() -> void:
	w.people_by_id["p_h4"]["job"] = "teacher"
	w.people_by_id["p_h4"]["status"] = "worker"
	var alone := int(_rent_only()["h4"])
	assert_true(alone > 4 * _rent())
	assert_eq(int(w._home_first()["h4"]), alone + 2 * _inst(w.npc_loans, "h4"))


func test_the_last_instalment_is_kept_once() -> void:
	w.npc_loans["h1"]["left"] = 1
	assert_eq(int(w._home_first()["h1"]), 2 * _rent() + _inst(w.npc_loans, "h1"))
	w.npc_loans.erase("h1")
	assert_eq(int(w._home_first()["h1"]), 2 * _rent(), "finito il debito resta solo l'affitto")


func test_the_kept_home_of_someone_who_died_costs_nothing() -> void:
	w.people_by_id["p_h2"]["deceased"] = true
	assert_eq(int(w._home_first()["h2"]), 2 * _inst(w.mortgages, "h2"), "resta solo il mutuo della casa dove vivono i figli")


## The case of the proposal: the family shops, then misses the instalment.
func test_a_mortgage_is_paid_instead_of_shopping() -> void:
	w.mortgages.erase("h5")
	var before: Dictionary = w.economy.duplicate(true)
	var old := _settle(_rent_only())
	assert_true(_has("h2") < _inst(w.mortgages, "h2"), "il caso da correggere: compra e poi non ha la rata")
	w.economy = before
	var now := _settle(w._home_first())
	assert_true(int(now["free"]) < int(old["free"]))
	assert_true(_has("h2") >= _inst(w.mortgages, "h2"))
	w._mortgage_week()
	assert_eq(int(w.mortgages["h2"]["missed"]), 0)
	assert_eq(_paid("h2", "rata del mutuo"), [_inst(w.mortgages, "h2")])


func test_a_loan_is_paid_after_the_rent() -> void:
	w.npc_loans["h1"] = w._credit.open(100000, 0.07, 0)
	w.economy["accounts"]["h1"] = 3000
	_settle(w._home_first())
	w._housing_week()
	w._npc_credit_week()
	assert_false(w.arrears.has("h1"))
	assert_eq([int(w.npc_loans["h1"]["missed"]), int(w.npc_loans["h1"]["left"])], [0, 51])


func test_food_and_bills_come_first() -> void:
	var before: Dictionary = w.economy.duplicate(true)
	var old := _settle(_rent_only())
	w.economy = before
	var now := _settle(w._home_first())
	assert_eq(now["billed_by"], old["billed_by"])
	assert_eq(now["short"], old["short"])
	assert_true(int(now["spent_by"]["h2"]) >= int(w._vmoney.data["food_adult"]) * 9 / 10, "si mangia lo stesso")


## The shares of the spending are the old ones: with enough money nothing moves.
func test_with_savings_nothing_changes() -> void:
	for id: String in ["h1", "h2", "h3", "h4"]:
		w.economy["accounts"][id] = 2000000
	var before: Dictionary = w.economy.duplicate(true)
	var old := _settle(_rent_only())
	var after: Dictionary = w.economy["accounts"]
	w.economy = before
	assert_eq(_settle(w._home_first()), old)
	assert_eq(w.economy["accounts"], after)


func test_without_debts_nothing_changes() -> void:
	var before: Dictionary = w.economy.duplicate(true)
	var old := _settle(_rent_only())
	w.economy = before
	var now := _settle(w._home_first())
	assert_eq(now["spent_by"]["h3"], old["spent_by"]["h3"], "chi non ha debiti compra come prima")


## It is an order of spending, not money taken away or put out of reach.
func test_what_is_kept_stays_in_the_account() -> void:
	var total := _money()
	_settle(w._home_first())
	assert_eq(_money(), total)
	var had := _has("h2")
	assert_true(had > 0)
	assert_eq(w._care_pay("h2", "doctor", had, "operazione"), 0, "per il medico si puo' usare tutto")
	assert_eq(_has("h2"), 0)


func test_a_good_season_does_not_eat_the_instalment() -> void:
	var boost := {}
	for s: String in w._vmoney.chains.data["sellers"]:
		boost[s] = 3.0
	var kept: Dictionary = w._home_first()
	w.economy["accounts"]["h2"] = 30000
	_settle(kept, {"boost": boost})
	assert_true(_has("h2") >= int(kept["h2"]), "%d" % _has("h2"))


## Seizures and lost homes keep their rules: three missed instalments.
func test_who_cannot_pay_loses_as_before() -> void:
	w.bad_credit = {"h2": true}  # no new loan to pay the mortgage with
	for i in 3:
		assert_true(w.npc_loans.has("h4") and w.mortgages.has("h2"), "settimana %d" % i)
		_settle(w._home_first())
		for id: String in ["h2", "h4"]:
			w.economy["accounts"][id] = mini(_has(id), 100)
		w._npc_credit_week()
		w._mortgage_week()
	assert_false(w.npc_loans.has("h4"))
	assert_false(w.mortgages.has("h2"))
	assert_true(w._household("h2")["renter"], "la casa e' della banca")
	assert_true(w.bad_credit.has("h4"))
