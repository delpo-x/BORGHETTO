extends "res://tests/framework/test_case.gd"
## The rent, or a guest's deposit, comes before spending on other things (D-187).
## h1 rents casa#0, h2 owns casa#1, h4 is a guest of the parish: one teacher
## with three children each. h3 rents casa#2 alone, without wages.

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
	_family("h1", 0, 0, "teacher", true)
	_family("h2", 1, 0, "teacher", false)
	_family("h3", 2, 0, "", true)
	_family("h4", -1, 0, "teacher", true)
	for id: String in ["h1", "h2", "h4"]:
		for i in 3:
			_child(id, i)
	w._household("h4")["guest_of"] = "parrocchia"
	w._household("h4")["home"] = "bld_chiesa"


func after_each() -> void:
	if is_instance_valid(w):
		w.free()


func _family(id: String, unit: int, cents: int, job: String, renter: bool) -> void:
	var who := "p_" + id
	var p := {"id": who, "first_name": who, "surname": "X", "age": 40, "gender": "F", "partner": "", "parents": [], "household": id, "home": "casa", "unit": unit, "job": job, "status": "worker" if job != "" else "unemployed"}
	w.people_by_id[who] = p
	w.population["people"].append(p)
	w.economy["accounts"][id] = cents
	w.population["households"].append({"id": id, "kind": "single", "members": [who], "home": "casa", "unit": unit, "renter": renter})


func _child(hh: String, n: int) -> void:
	var who := "c%d_%s" % [n, hh]
	var p := {"id": who, "first_name": who, "surname": "X", "age": 8, "gender": "F", "partner": "", "parents": ["p_" + hh], "household": hh, "home": "casa", "unit": 0, "job": "", "status": "child"}
	w.people_by_id[who] = p
	w.population["people"].append(p)
	w._household(hh)["members"].append(who)


func _has(id: String) -> int:
	return int(w.economy["accounts"][id])


func _money() -> int:
	return w.economy["accounts"].values().reduce(func(a: int, b: int) -> int: return a + b, 0)


## The weekly settlement of the town. Without `home` it is the old one.
func _settle(home: Variant = null, extra: Dictionary = {}) -> Dictionary:
	var ctx := extra.duplicate()
	if home != null:
		ctx["home"] = home
	var r: Dictionary = w._vmoney.week(w.economy, w.population["people"], w.population["households"], w._gen.jobs_cat, DAY, 200, 1.0, 1.0, 1.0, 1.0, {}, {}, ctx)
	w.economy = r["state"]
	return r["report"]


func _rent() -> int:
	return int(round(w._rent_now(w._live_households())))


func test_who_keeps_and_how_much() -> void:
	var home: Dictionary = w._home_first()
	assert_eq(home.keys(), ["h1", "h3", "h4"], "chi e' proprietario non tiene da parte niente")
	assert_eq(home["h1"], _rent() * 2)
	assert_true(absi(int(home["h4"]) - _rent() * 5) <= 2, "caparra di quattro settimane e primo affitto")


func test_the_rent_kept_is_the_rent_asked() -> void:
	var kept := int(w._home_first()["h1"]) / 2
	w.economy["accounts"]["h1"] = 100000
	w._housing_week()
	var paid: Array = w.economy["ledger"].filter(func(l: Dictionary) -> bool: return l["from"] == "h1" and l["reason"] == "affitto di casa")
	assert_eq(int(paid[0]["cents"]), kept)


func test_a_tenant_with_wages_pays_instead_of_shopping() -> void:
	var before: Dictionary = w.economy.duplicate(true)
	var old := _settle()
	assert_true(_has("h1") < _rent(), "il caso da correggere: spende prima di pagare")
	w.economy = before
	var now := _settle(w._home_first())
	assert_true(int(now["free"]) < int(old["free"]), "la spesa si riduce prima di dividerla fra i negozi")
	assert_true(_has("h1") >= _rent(), "prima degli altri acquisti viene la casa")
	w._housing_week()
	assert_false(w.arrears.has("h1"))


func test_food_and_bills_come_first() -> void:
	var before: Dictionary = w.economy.duplicate(true)
	var old := _settle()
	w.economy = before
	var now := _settle({"h1": 9999999, "h3": 9999999, "h4": 9999999})
	assert_eq(now["billed_by"], old["billed_by"], "bollette e tasse come prima")
	assert_eq(now["short"], old["short"])
	assert_true(int(now["spent_by"]["h1"]) >= int(w._vmoney.data["food_adult"]) * 9 / 10, "si mangia lo stesso")
	assert_eq(now["spent_by"]["h2"], old["spent_by"]["h2"], "chi ha casa sua spende come prima")


## It is an order of spending, not money taken away.
func test_what_is_kept_stays_in_the_account() -> void:
	var total := _money()
	_settle(w._home_first())
	assert_eq(_money(), total)
	var had := _has("h1")
	assert_true(w._care_pay("h1", "doctor", had, "operazione") == 0, "la famiglia puo' usarlo tutto")
	assert_eq(_has("h1"), 0)
	w.people_by_id["p_h1"]["job"] = ""
	w.economy["accounts"]["h1"] = 20000
	var r := _settle(w._home_first())
	assert_true(_has("h1") < int(w._home_first()["h1"]) + 20000 and not "h1" in r["short"], "anche per mangiare")


func test_with_savings_nothing_changes() -> void:
	for id: String in ["h1", "h2", "h3", "h4"]:
		w.economy["accounts"][id] = 2000000
	var before: Dictionary = w.economy.duplicate(true)
	var old := _settle()
	var after: Dictionary = w.economy["accounts"]
	w.economy = before
	var now := _settle(w._home_first())
	assert_eq(w.economy["accounts"], after)
	assert_eq(now, old)


## A good season raises what is bought: it must not eat into the rent.
func test_a_good_season_does_not_eat_the_rent() -> void:
	var boost := {}
	for s: String in w._vmoney.chains.data["sellers"]:
		boost[s] = 3.0
	var kept: Dictionary = w._home_first()
	w.economy["accounts"]["h1"] = 10000
	_settle(kept, {"boost": boost})
	assert_true(_has("h1") >= int(kept["h1"]), "%d" % _has("h1"))


func test_who_cannot_pay_is_evicted_as_before() -> void:
	for i in 4:
		assert_eq(str(w._household("h3").get("guest_of", "")), "")
		_settle(w._home_first())
		w.economy["accounts"]["h3"] = mini(_has("h3"), 100)
		w._housing_week()
	assert_eq(w._household("h3")["guest_of"], "parrocchia")


func test_a_guest_without_enough_wages_keeps_nothing() -> void:
	w.people_by_id["p_h4"]["job"] = ""
	assert_false(w._home_first().has("h4"))
	w.people_by_id["p_h4"]["job"] = "teacher"
	w.home_rent = 60000.0
	assert_false(w._home_first().has("h4"), "affitto troppo alto per lo stipendio")


func test_a_guest_saves_the_deposit_and_goes_back() -> void:
	var weeks := 0
	while weeks < 12 and str(w._household("h4").get("guest_of", "")) != "":
		_settle(w._home_first())
		w._housing_week()
		weeks += 1
	assert_true(weeks > 1 and weeks < 12, "settimane: %d" % weeks)
	assert_eq(w._household("h4")["home"], "casa")
	assert_true(_has("h4") >= int(w.home_rent * 4), "la caparra resta alla famiglia")


## With a loan to pay back too: the instalment is not hidden or forgiven.
func test_debts_are_still_paid() -> void:
	w.npc_loans = {"h1": w._credit.open(100000, 0.05, 0)}
	_settle(w._home_first())
	w._housing_week()
	w._npc_credit_week()
	assert_false(w.arrears.has("h1"))
	assert_eq(int(w.npc_loans["h1"]["missed"]), 0)


func test_the_world_passes_it_to_the_settlement() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/world/world.gd")
	assert_true('var ctx := {"home": _home_first(),' in src)
