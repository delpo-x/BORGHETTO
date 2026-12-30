extends "res://tests/framework/test_case.gd"
## Who breaks up and still owns an empty home (D-185) goes back there.
## ada owned casa#0 and moved in with bo, who rents casa#1; cleo rents casa#2.

const World := preload("res://scripts/world/world.gd")
const Couples := preload("res://scripts/social/couples.gd")
const Generator := preload("res://scripts/simulation/population_generator.gd")

var w: Node


## Nobody is attracted to anybody: no new couple gets in the way.
class NoAttraction:
	extends RefCounted
	func attraction(_a: Dictionary, _b: Dictionary) -> int:
		return 0


func before_each() -> void:
	if is_instance_valid(w):
		w.free()
	w = World.new()
	for part: RefCounted in [w._purse, w._couples, w._credit, w._housing, w._trade, w._vmoney, w._wear, w._lifecycle, w._homes.rules]:
		part.load_default()
	w._gen = Generator.new()
	w._gen.load_default()
	w._gen.attraction = NoAttraction.new()
	w._gen.pop_cat = {"homes": [{"id": "casa", "units": 6}], "unit_capacity": 6}
	w.enterprise = {"firms": []}
	w.home_rent = 9000.0
	w.economy = {"accounts": {"fuori": 100000000, "banca": 10000000}, "ledger": []}
	w.population = {"seed": 1, "people": [], "households": []}
	_home("h1", 0, 50000, false)
	_home("h2", 1, 850000, true)
	_home("h3", 2, 900000, true)
	_live("ada", 40, "h1")
	_live("bo", 41, "h2")
	_live("cleo", 42, "h3")
	w.mortgages = {"h1": w._credit.open(3000000, 0.05, 0, 520)}
	w.bad_credit = {"h2": true, "h3": true}  # nobody buys a home by chance
	_join("ada", "bo")


func after_each() -> void:
	if is_instance_valid(w):
		w.free()


func _home(id: String, unit: int, cents: int, renter: bool) -> void:
	w.economy["accounts"][id] = cents
	w.population["households"].append({"id": id, "kind": "single", "members": [], "home": "casa", "unit": unit, "renter": renter})


func _live(id: String, age: int, hid: String, parents: Array = []) -> void:
	var h: Dictionary = w._household(hid)
	var p := {"id": id, "first_name": id, "surname": "X", "age": age, "gender": "F", "partner": "", "parents": parents, "household": hid, "home": "casa", "unit": h["unit"], "job": "", "status": "worker" if age >= 18 else "minor", "traits": {}}
	w.people_by_id[id] = p
	w.population["people"].append(p)
	h["members"].append(id)


func _p(id: String) -> Dictionary:
	return w.people_by_id[id]


func _at(id: String) -> String:
	return _p(id)["household"]


## `who` and `host` live together as a couple, happily or not.
func _join(who: String, host: String, warmth := 60) -> void:
	w._join_home(_p(who), _p(host))
	_p(who)["partner"] = host
	_p(host)["partner"] = who
	w.links[w.NpcInteractions.key(who, host)] = {"familiarity": 60, "warmth": {who: warmth, host: warmth}}


## They break up in the town's weekly round, and who has to leave tries.
func _split(a: String, b: String) -> void:
	w.links[w.NpcInteractions.key(a, b)]["warmth"] = {a: -50, b: -50}
	w._couples_week()


func _free() -> Array:
	return w._free_homes(w._live_households())


func _fill(from: int) -> void:
	for unit in range(from, 6):
		_home("x%d" % unit, unit, 0, true)
		_live("x%d_who" % unit, 50, "x%d" % unit)


func _money() -> int:
	return w.economy["accounts"].values().reduce(func(a: int, b: int) -> int: return a + b, 0)


func _bal(id: String) -> int:
	return int(w.economy["accounts"][id])


func _paid(reason: String) -> Array:
	return w.economy["ledger"].filter(func(l: Dictionary) -> bool: return l["reason"] == reason).map(func(l: Dictionary) -> String: return l["from"])


## Everyone is in one household only, at its address; one household a home; no
## minor alone.
func _sound() -> void:
	var units := {}
	for h: Dictionary in w.population["households"]:
		if w._alive_in(h) or w._is_kept(h):
			var key := "%s#%d" % [h["home"], int(h["unit"])]
			assert_false(units.has(key), "una sola famiglia per casa: " + key)
			units[key] = true
	for p: Dictionary in w.living():
		var mine: Array = w.population["households"].filter(func(h: Dictionary) -> bool: return h["members"].has(p["id"]))
		assert_eq(mine.size(), 1, "una sola famiglia: " + p["id"])
		assert_eq([mine[0]["id"], mine[0]["home"], int(mine[0]["unit"])], [p["household"], p["home"], int(p["unit"])], "dati d'accordo: " + p["id"])
		assert_true(mine[0]["members"].any(func(m: String) -> bool: return w.Lifecycle.is_alive(_p(m)) and int(_p(m)["age"]) >= 18), "un adulto in casa: " + p["id"])


# --- they go home ---

func test_the_owner_goes_back_the_same_week() -> void:
	var total := _money()
	var free := _free()
	var homes: int = w.population["households"].size()
	_split("ada", "bo")
	assert_eq([_at("ada"), _at("bo")], ["h1", "h2"])
	assert_eq([_p("ada")["home"], _p("ada")["unit"]], ["casa", 0], "a casa sua")
	assert_false(_p("ada").has("leaving"), "non aspetta")
	var h: Dictionary = w._household("h1")
	assert_false(h.has("owner") or h.has("moved_away"), "la casa e' di nuovo abitata")
	assert_false(w._pays_rent(h), "non paga affitto")
	assert_eq(w.population["households"].size(), homes, "nessuna famiglia in piu'")
	assert_eq(_free(), free, "nessun alloggio tolto agli altri")
	assert_eq(_money(), total)
	_sound()


func test_with_no_free_home_the_owner_does_not_wait() -> void:
	_fill(3)
	assert_eq(_free(), [])
	_split("ada", "bo")
	assert_eq(_at("ada"), "h1")
	assert_false(_p("ada").has("leaving"))
	_sound()


func test_the_money_is_a_third_as_for_everybody() -> void:
	assert_eq([_bal("h1"), _bal("h2")], [0, 900000], "i soldi l'avevano seguita")
	_split("ada", "bo")
	assert_eq([_bal("h1"), _bal("h2")], [300000, 600000])
	assert_eq(_paid("separazione"), ["h2"])


func test_the_minors_follow_the_usual_rule() -> void:
	_live("mia", 8, "h2", ["ada"])
	_live("leo", 9, "h2", ["bo"])
	_live("noi", 5, "h2", ["ada", "bo"])
	_split("ada", "bo")
	assert_eq([_at("mia"), _at("leo"), _at("noi")], ["h1", "h2", "h2"])
	assert_eq(w._household("h1")["kind"], "family")
	_sound()


# --- the home must be theirs and empty ---

func test_nobody_takes_the_empty_home_of_somebody_else() -> void:
	_fill(3)
	_join("cleo", "x3_who")  # cleo rented: casa#2 is free again
	_join("x4_who", "x5_who")  # and so did they
	w._household("x4")["owner"] = "x4_who"  # but this one is still theirs
	w._household("h3")["owner"] = "x3_who"  # and this one of cleo's partner
	assert_eq(_free(), [])
	_split("cleo", "x3_who")
	assert_eq(_at("cleo"), "x3", "la casa vuota e' dell'ex, non sua")
	assert_eq(_p("cleo")["leaving"], "x3_who", "aspetta, come prima")
	assert_eq([w._household("x4")["owner"], w._household("h3")["owner"], w._household("h1")["owner"]], ["x4_who", "x3_who", "ada"])
	_sound()


func test_who_owns_nothing_rents_as_before() -> void:
	_home("h4", 3, 0, true)
	_live("dora", 39, "h4")
	_join("cleo", "dora")
	_split("cleo", "dora")
	assert_eq([_p("cleo")["home"], _p("cleo")["unit"]], ["casa", 2], "il primo alloggio libero")
	assert_true(w._pays_rent(w._household(_at("cleo"))))
	assert_eq(w._household("h1")["owner"], "ada", "la casa di ada resta sua")
	_sound()


func test_a_home_with_somebody_inside_is_not_empty() -> void:
	_live("eva", 30, "h1")
	_split("ada", "bo")
	assert_true(_at("ada") != "h1", "non e' vuota")
	assert_eq(_at("eva"), "h1")


func test_a_repossessed_home_is_no_longer_theirs() -> void:
	w.economy["accounts"]["h2"] = 0
	for i in 3:
		w._mortgage_week()
	assert_false(w._household("h1").has("owner"), "la banca l'ha presa")
	_split("ada", "bo")
	assert_true(_at("ada") != "h1")
	assert_true(w._pays_rent(w._household(_at("ada"))), "in affitto come tutti")


func test_with_two_empty_homes_the_other_stays_theirs() -> void:
	_home("h4", 3, 0, false)
	w._household("h4").merge({"owner": "ada", "moved_away": true})
	_split("ada", "bo")
	assert_eq(_at("ada"), "h1", "la prima, sempre la stessa")
	assert_eq(w._household("h4")["owner"], "ada")
	assert_false(_free().has("casa#3"))
	_sound()


## A household is a tenant by its kind and its number: an old widow's home,
## owned, must not turn into a rented one when she comes back alone.
func test_the_home_of_an_elderly_owner_is_still_owned() -> void:
	var share := int(w._housing.data["renter_share_elderly"])
	var id := ""
	for i in 1000:
		var x := absi(hash([1, "k%d" % i, "affitto"])) % 100
		if x >= share and x < int(w._housing.data["renter_share"]):
			id = "k%d" % i
			break
	_home(id, 3, 0, false)
	w._household(id).erase("renter")
	w._household(id)["kind"] = "elderly"
	_live("zia", 70, id)
	assert_false(w._pays_rent(w._household(id)), "e' sua")
	_join("zia", "cleo")
	assert_eq(w._household(id)["owner"], "zia")
	_split("zia", "cleo")
	assert_eq(_at("zia"), id)
	assert_false(w._pays_rent(w._household(id)), "e resta sua")


# --- debts ---

func test_the_mortgage_goes_on_from_her_account() -> void:
	var debt: Dictionary = w.mortgages["h1"].duplicate()
	var total := _money()
	_split("ada", "bo")
	assert_eq(w.mortgages, {"h1": debt}, "stesso mutuo")
	assert_eq([w._instalments("h1"), w._instalments("h2")], [int(debt["instalment"]), 0])
	w._mortgage_week()
	assert_eq(_paid("rata del mutuo"), ["h1"], "una volta sola, e non bo")
	assert_eq(int(w.mortgages["h1"]["left"]), 519)
	assert_eq(_money(), total)


func test_going_back_does_not_forgive_missed_instalments() -> void:
	w.economy["accounts"]["h2"] = 0
	for i in 2:
		w._mortgage_week()
	_split("ada", "bo")
	assert_eq(_at("ada"), "h1")
	w._mortgage_week()
	assert_false(w.mortgages.has("h1"), "alla terza di fila la casa e' persa, come sempre")
	assert_true(w._pays_rent(w._household("h1")), "e ci resta in affitto (D-114)")
	assert_true(w.bad_credit.has("h1"))
	_sound()


func test_the_loan_of_the_home_left_stays_there() -> void:
	w.npc_loans["h2"] = w._credit.open(200000, 0.1, 0)
	_split("ada", "bo")
	assert_eq(w.npc_loans.keys(), ["h2"])


# --- saves, version 7, and after ---

func test_who_was_already_waiting_goes_home_after_an_update() -> void:
	_fill(3)
	w.links = {}
	_p("ada")["partner"] = ""
	_p("bo")["partner"] = ""
	_p("ada")["leaving"] = "bo"
	_reload()
	assert_eq(_at("ada"), "h2", "caricare non sposta nessuno")
	w._couples_week()
	assert_eq(_at("ada"), "h1")
	assert_false(_p("ada").has("leaving"))
	_reload()
	assert_eq(_at("ada"), "h1")
	assert_false(w._pays_rent(w._household("h1")))
	_sound()


## The population as a save gives it back: whole numbers are floats.
func _reload() -> void:
	w.population = JSON.parse_string(JSON.stringify(w.population))
	w.people_by_id = {}
	for p: Dictionary in w.population["people"]:
		w.people_by_id[p["id"]] = p


func test_an_old_save_gets_nothing_back() -> void:
	w._household("h1").erase("owner")
	_split("ada", "bo")
	assert_true(_at("ada") != "h1" and w._pays_rent(w._household(_at("ada"))))


func test_without_the_rules_it_is_as_in_version_7() -> void:
	w._homes.rules.data = {}
	_split("ada", "bo")
	assert_eq([_p("ada")["home"], _p("ada")["unit"]], ["casa", 3])
	assert_true(w._pays_rent(w._household(_at("ada"))))
	assert_eq(w._household("h1")["owner"], "ada")


func test_the_home_can_be_left_and_found_again() -> void:
	_split("ada", "bo")
	_join("ada", "cleo")
	assert_eq(w._household("h1")["owner"], "ada")
	assert_false(_free().has("casa#0"))
	_split("ada", "cleo")
	assert_eq(_at("ada"), "h1")
	_sound()
