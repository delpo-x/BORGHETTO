extends "res://tests/framework/test_case.gd"
## Leaving the family home in the town: homes, money, debts, minors, news.
## h1: nina (68, retired) with her son ugo (30) and her daughter ada (28).
## h2: olga (66, retired) with her son bo (29). h3: cleo (31) alone, tenant.
## Rent 90 EUR, prices as at the start: food 70 an adult, 50 a minor, bills 60.

const World := preload("res://scripts/world/world.gd")
const Generator := preload("res://scripts/simulation/population_generator.gd")
const Purse := preload("res://scripts/economy/purse.gd")
const Calendar := preload("res://scripts/simulation/calendar.gd")
const EAGER := {"ambition": 90, "assertiveness": 90, "curiosity": 90, "empathy": 50, "prudence": 10}
const SHY := {"ambition": 5, "assertiveness": 5, "curiosity": 5, "empathy": 10, "prudence": 100}

var w: Node


func before_each() -> void:
	Calendar.span = 7  # a played day is a week, whatever the tests before left
	if is_instance_valid(w):
		w.free()
	w = World.new()
	for part: RefCounted in [w._purse, w._couples, w._credit, w._housing, w._vmoney, w._lifecycle, w._homes.rules, w._gossip]:
		part.load_default()
	w._gen = Generator.new()
	w._gen.load_default()
	w._gen.pop_cat = {"homes": [{"id": "casa", "units": 8}], "unit_capacity": 6}
	w.enterprise = {"firms": []}
	w.home_rent = 9000.0
	w.clock.total_minutes = 1440.0 * 100
	w.economy = {"accounts": {"fuori": 100000000, "banca": 10000000}, "ledger": []}
	w.population = {"seed": 1, "people": [], "households": []}
	_home("h1", 0, 1000000, false)
	_home("h2", 1, 1000000, false)
	_home("h3", 2, 1000000, true)
	_live("nina", 68, "h1", 0)
	_live("ugo", 30, "h1", 50000, ["nina"])
	_live("ada", 28, "h1", 50000, ["nina"])
	_live("olga", 66, "h2", 0)
	_live("bo", 29, "h2", 50000, ["olga"])
	_live("cleo", 31, "h3", 50000)
	for id in ["nina", "olga"]:
		w.people_by_id[id]["status"] = "retired"
		w.people_by_id[id]["job"] = ""


func after_each() -> void:
	if is_instance_valid(w):
		w.free()


func _home(id: String, unit: int, cents: int, renter: bool) -> void:
	w.economy["accounts"][id] = cents
	w.population["households"].append({"id": id, "kind": "family", "members": [], "home": "casa", "unit": unit, "renter": renter, "lease": "casa#%d" % unit, "lease_day": 0})


func _live(id: String, age: int, hid: String, pay: int, parents: Array = []) -> void:
	var h: Dictionary = w._household(hid)
	var p := {"id": id, "first_name": id.capitalize(), "surname": "X", "age": age, "gender": "F" if id.ends_with("a") else "M", "partner": "", "parents": parents,
		"household": hid, "home": "casa", "unit": h["unit"], "job": "posto_" + id if pay > 0 else "", "status": "worker" if pay > 0 else "minor", "hired_day": 0, "traits": SHY.duplicate()}
	w.people_by_id[id] = p
	w.population["people"].append(p)
	h["members"].append(id)
	if pay > 0:
		w._estate()["income"][id] = {"paga": pay, "compensi": 0, "utili": 0}


func _p(id: String) -> Dictionary:
	return w.people_by_id[id]


func _at(id: String) -> String:
	return _p(id)["household"]


func _eager(ids: Array) -> void:
	for id: String in ids:
		_p(id)["traits"] = EAGER.duplicate()


## A couple for the last `weeks` weeks.
func _pair(a: String, b: String, weeks: int = 0) -> void:
	_p(a)["partner"] = b
	_p(b)["partner"] = a
	w.couple_since[w.NpcInteractions.key(a, b)] = w.clock.day() - weeks


## A week in which it is the birthday of `ids` only.
func _week(ids: Array = []) -> void:
	w._homes.week(_birthdays(ids))


func _birthdays(ids: Array) -> Array:
	return ids.map(func(id: String) -> int: return w.Lifecycle.birthday_week(1, id))


func _bal(id: String) -> int:
	return Purse.balance(w.economy, id)


func _money() -> int:
	return w.economy["accounts"].values().reduce(func(a: int, b: int) -> int: return a + b, 0)


func _state() -> String:
	return JSON.stringify([w.economy, w.population["households"], w.mortgages, w.npc_loans, w.arrears])


## Everyone is in one household only, at its address, and no minor is alone.
func _sound() -> void:
	for p: Dictionary in w.living():
		var mine: Array = w.population["households"].filter(func(h: Dictionary) -> bool: return h["members"].has(p["id"]))
		assert_eq(mine.size(), 1, "una sola famiglia: " + p["id"])
		assert_eq([mine[0]["id"], mine[0]["home"], mine[0]["unit"]], [p["household"], p["home"], p["unit"]], "dati d'accordo: " + p["id"])
		assert_true(mine[0]["members"].any(func(m: String) -> bool: return int(_p(m)["age"]) >= 18), "un adulto in casa: " + p["id"])


# --- one person ---

func test_a_son_goes_to_a_free_home_with_the_help_he_needs() -> void:
	_eager(["ugo"])
	var total := _money()
	_week(["ugo"])
	var h: Dictionary = w._household(_at("ugo"))
	assert_ne(h["id"], "h1", "e' uscito")
	assert_eq([h["members"], h["renter"], h["unit"]], [["ugo"], true, 3])
	# contract 18000 + 4 x (food 7000 + bills 6000 + rent 9000)
	assert_eq(_bal(h["id"]), 18000 + 4 * 22000)
	assert_eq(_bal("h1"), 1000000 - 106000)
	assert_eq(_money(), total, "il denaro non cambia")
	assert_eq(w._household("h1")["members"], ["nina", "ada"])
	assert_eq(_p("ugo")["parents"], ["nina"], "resta suo figlio")
	_sound()


func test_the_first_rent_and_the_whole_contract_are_paid_from_the_help() -> void:
	_eager(["ugo"])
	_week(["ugo"])
	w.home_rent = 9000.0
	w._housing_week()
	var mine: Array = w.economy["ledger"].filter(func(l: Dictionary) -> bool: return l["from"] == _at("ugo"))
	assert_eq(mine.map(func(l: Dictionary) -> String: return l["reason"]), ["affitto di casa", "notaio: contratto di affitto"])
	assert_eq(int(mine[1]["cents"]), int(w.home_rent * 2.0), "contratto nuovo, meta' dell'inquilino")
	assert_true(w.arrears.is_empty())


func test_who_cannot_changes_nothing_and_goes_when_they_can() -> void:
	_eager(["ugo"])
	w.economy["accounts"]["h1"] = 100000
	var before := _state()
	_week(["ugo"])
	assert_eq(_state(), before, "nessun conto e nessuna casa")
	assert_eq([_p("ugo")["home_mind"]["go"], _p("ugo")["home_mind"]["why"], _p("ugo")["home_mind"]["stop"]], [true, "vita", "riserva"])
	var since: int = _p("ugo")["home_mind"]["since"]
	w.clock.total_minutes += 1440.0 * 10
	w.economy["accounts"]["h1"] = 1000000
	_week()
	assert_ne(_at("ugo"), "h1", "senza ripensarci")
	assert_eq(since, 101)


func test_a_wish_can_pass() -> void:
	_eager(["ugo"])
	w.economy["accounts"]["h1"] = 100000
	_week(["ugo"])
	_p("ugo")["traits"] = SHY.duplicate()
	w.economy["accounts"]["h1"] = 1000000
	_week(["ugo"])
	assert_eq(_at("ugo"), "h1")
	assert_eq([_p("ugo")["home_mind"]["go"], _p("ugo")["home_mind"]["why"]], [false, "spesa"])


func test_people_think_at_their_birthday_or_when_life_changes() -> void:
	_eager(["ugo"])
	_week()
	assert_eq(_p("ugo")["home_mind"].keys(), ["seen"], "la prima settimana si annota soltanto")
	_week()
	assert_eq(_at("ugo"), "h1", "niente e' cambiato")
	_p("ugo")["job"] = "altro"
	_week()
	assert_ne(_at("ugo"), "h1", "un lavoro nuovo lo fa riflettere")


func test_who_stays_thinks_again_and_can_follow_later() -> void:
	_eager(["ugo", "ada"])
	_week(["ugo"])
	assert_eq(_at("ada"), "h1")
	_week()
	assert_ne(_at("ada"), "h1", "in casa c'e' uno in meno")
	assert_ne(_at("ada"), _at("ugo"))
	assert_eq(w._household("h1")["members"], ["nina"])
	_sound()


func test_debts_stay_with_the_home_and_count_in_its_reserve() -> void:
	_eager(["ugo"])
	w.npc_loans["h1"] = {"principal": 100000, "rate": 0.05, "instalment": 5000, "left": 30, "missed": 0, "day": 1}
	w.mortgages["h1"] = w._credit.open(3000000, 0.05, 0, 520)
	# nina and ada: 2 x 7000 + 6000 + the two instalments
	var costs := 20000 + 5000 + int(w.mortgages["h1"]["instalment"])
	w.economy["accounts"]["h1"] = 106000 + 4 * costs - 1
	_week(["ugo"])
	assert_eq(_p("ugo")["home_mind"]["stop"], "riserva")
	w.economy["accounts"]["h1"] += 1
	_week()
	assert_ne(_at("ugo"), "h1")
	assert_eq([w.npc_loans.keys(), w.mortgages.keys()], [["h1"], ["h1"]], "i debiti non lo seguono")
	assert_eq(_bal("h1"), 4 * costs)


func test_arrears_and_a_lost_income_hold_them() -> void:
	_eager(["ugo"])
	w.arrears["h1"] = 1
	_week(["ugo"])
	assert_eq(_p("ugo")["home_mind"]["stop"], "arretrati")
	w.arrears.clear()
	w._estate()["income"]["ada"]["paga"] = 0
	w.npc_loans["h1"] = {"principal": 100000, "rate": 0.05, "instalment": 9000, "left": 30, "missed": 0, "day": 1}
	_week()  # nina's 28000 do not cover 20000 + 9000
	assert_eq(_p("ugo")["home_mind"]["stop"], "chi resta")
	w.npc_loans.clear()
	w._estate()["income"]["ugo"]["paga"] = 21999
	_week()
	assert_eq(_p("ugo")["home_mind"]["stop"], "reddito")
	assert_eq(_at("ugo"), "h1")


# --- taxes, services, doctors and repairs ---

## Taxes 20, bank account 2 and 2% of bills and tax 1.50: 23.50 a home.
func test_a_home_pays_its_dues_once_and_care_and_repairs_by_head() -> void:
	w._home_service = 3000.0
	assert_eq(w._homes._dues(["ugo"]), 2350 + 3000)
	assert_eq(w._homes._dues(["ugo", "ada", "nina"]), 2350 + 3000, "una volta per casa")
	assert_eq(w._homes._dues([]), 0, "una casa vuota non ne ha")
	w._care.load_default()
	w._quirks.load_default()
	# 2 weeks in 100 ill, else 7 in 100 a visit: 0.0886 x (4% of 900 + 25% of 90 + 71% of 40)
	assert_eq(w._homes._dues(["ugo"]), 5350 + 769)
	assert_eq(w._homes._dues(["ugo", "ada"]), 5350 + 1539)
	w._wear.load_default()
	var one: int = w._homes._dues(["ugo"]) - 6119
	var by_hand := 0.0  # what a year of use breaks, at the price asked today
	for t: Dictionary in w._wear.data["things"].values():
		by_hand += 52.0 * float(t["uses"]) / float(t["life"]) * w._repair_cost(t)
	assert_near(float(one), by_hand / 52.0, 1.0)
	assert_true(one > 0)


func test_who_cannot_pay_them_stays_and_the_wish_and_the_help_are_the_same() -> void:
	_eager(["ugo"])
	w._home_service = 3000.0
	w._estate()["income"]["ugo"]["paga"] = 22000 + 5350 - 1
	var before := _state()
	_week(["ugo"])
	assert_eq([_p("ugo")["home_mind"]["go"], _p("ugo")["home_mind"]["stop"]], [true, "reddito"], "vuole, ma non puo'")
	assert_eq(_state(), before)
	w._estate()["income"]["ugo"]["paga"] += 1
	_week()
	assert_ne(_at("ugo"), "h1")
	assert_eq(_bal(_at("ugo")), 106000, "l'aiuto di sempre")


func test_who_stays_must_pay_them_too() -> void:
	_eager(["ugo"])
	w._home_service = 3000.0
	w._estate()["income"]["ada"]["paga"] = 0
	w.npc_loans["h1"] = {"principal": 100000, "rate": 0.05, "instalment": 2651, "left": 30, "missed": 0, "day": 1}
	_week(["ugo"])  # nina's 28000 against 20000 + 2651 + 5350
	assert_eq(_p("ugo")["home_mind"]["stop"], "chi resta")
	w.npc_loans["h1"]["instalment"] = 2650
	_week()
	assert_ne(_at("ugo"), "h1")


func test_the_week_of_work_says_what_services_cost_a_home() -> void:
	w._home_service = 9.0
	w._workload_week()
	assert_eq(w._home_service, 0.0, "senza lavoro fatto non si paga niente")
	w._workload.load_default()
	w._wear.load_default()
	w._school.load_default()
	w._skills.load_default()
	_p("ugo")["job"] = "plumber"
	w._count_hands(1.0)
	var had := _bal("h2")
	w._workload_week()
	assert_true(w._home_service > 0.0)
	assert_near(float(had - _bal("h2")), w._home_service, 2.0, "quello che la casa ha pagato")


func test_few_homes_who_has_minors_chooses_first() -> void:
	_live("kim", 4, "h2", 0, ["bo"])
	_eager(["ugo", "bo"])
	w._gen.pop_cat["homes"][0]["units"] = 3
	_week(["ugo"])
	w.clock.total_minutes += 1440.0
	_week(["bo"])
	assert_eq([_p("ugo")["home_mind"]["stop"], _p("bo")["home_mind"]["stop"]], ["casa", "casa"])
	w._gen.pop_cat["homes"][0]["units"] = 4
	_week()
	assert_ne(_at("bo"), "h2", "con un figlio, prima di chi aspetta da piu' tempo")
	assert_eq(_at("kim"), _at("bo"))
	assert_eq(_at("ugo"), "h1")
	_sound()


func test_two_leave_the_same_home_in_a_week_and_the_second_counts_what_is_left() -> void:
	_eager(["ugo", "ada"])
	w.economy["accounts"]["h1"] = 2 * 106000 + 4 * 13000 - 1  # nina alone spends 13000
	_week(["ugo", "ada"])
	assert_ne(_at("ada"), "h1", "ada prima, a parita' di attesa")
	assert_eq([_at("ugo"), _p("ugo")["home_mind"]["stop"]], ["h1", "riserva"], "manca un centesimo")
	w.economy["accounts"]["h1"] += 1
	_week()
	assert_ne(_at("ugo"), "h1")
	assert_eq(_bal("h1"), 4 * 13000)
	_sound()


func test_excluded_people() -> void:
	_eager(["ugo", "ada", "bo"])
	w._household("h2")["guest_of"] = "h1"
	_p("ugo")["leaving"] = "ada"
	w.relations["ada"] = {"romance": "dating"}
	_week(["ugo", "ada", "bo"])
	assert_eq([_at("ugo"), _at("ada"), _at("bo")], ["h1", "h1", "h2"], "chi deve uscire da un ex, chi sta col giocatore, gli ospiti")
	w._household("h2").erase("guest_of")
	w._household("h2")["with_player"] = true
	_week(["bo"])
	assert_eq(_at("bo"), "h2", "chi vive col giocatore")


func test_without_the_rules_nobody_leaves() -> void:
	_eager(["ugo", "ada", "bo"])
	w._homes.rules.data = {}
	var before := JSON.stringify([w.population, w.economy])
	_week(["ugo", "ada", "bo"])
	assert_eq(JSON.stringify([w.population, w.economy]), before)


# --- a couple in the family's home ---

func _bo_at_adas() -> void:
	w._join_home(_p("bo"), _p("ada"))
	_pair("ada", "bo", 60)


func test_a_couple_needs_two_yeses() -> void:
	_bo_at_adas()
	_eager(["ada"])
	_week(["ada", "bo"])
	assert_eq([_at("ada"), _at("bo")], ["h1", "h1"])
	assert_eq([_p("ada")["home_mind"]["go"], _p("bo")["home_mind"]["go"]], [true, false])
	_eager(["bo"])
	_week(["bo"])
	assert_eq(_at("ada"), _at("bo"))
	assert_ne(_at("ada"), "h1")
	assert_false(_p("bo").has("moved_in") or _p("ada").has("moved_in"), "la casa e' di tutti e due")
	_sound()


func test_a_couple_takes_only_the_children_who_must_follow() -> void:
	_bo_at_adas()
	_eager(["ada", "bo"])
	_live("comune", 2, "h1", 0, ["ada", "bo"])
	_live("suo", 7, "h1", 0, ["ada", "cleo"])  # the other parent lives elsewhere
	_live("diugo", 5, "h1", 0, ["ada", "ugo"])  # and this one's lives here
	_live("lontano", 6, "h2", 0, ["bo"])
	_live("nipote", 9, "h1", 0, ["ugo"])
	_week(["ada", "bo"])
	assert_eq(w._household(_at("ada"))["members"], ["ada", "bo", "comune", "suo"])
	assert_eq([_at("diugo"), _at("nipote"), _at("lontano")], ["h1", "h1", "h2"])
	_sound()


# --- a couple in two homes, ready to live together ---

## They are ready: more weeks than any couple waits.
func _ready_pair(a: String, b: String) -> void:
	_pair(a, b, 200)


## The couples' step of the week, then the homes' one.
func _couples_and_homes() -> void:
	w._gen.attraction = RefCounted.new()
	w._couples.data["affairs"] = {}
	w._couples_week()
	_week()


func test_two_families_help_by_heads() -> void:
	_ready_pair("ada", "bo")
	_eager(["ada", "bo"])
	_live("suo", 7, "h1", 0, ["ada"])
	_couples_and_homes()
	var hid := _at("ada")
	assert_eq([_at("bo"), _at("suo")], [hid, hid])
	assert_false(hid in ["h1", "h2"])
	# contract 18000 + 4 x (2 x 7000 + 5000 + 6000 + 9000) = 154000: two of three from h1
	assert_eq(_bal(hid), 154000)
	assert_eq([_bal("h1"), _bal("h2")], [1000000 - 102666, 1000000 - 51334])
	_sound()


func test_one_family_cannot_and_nothing_is_paid_then_the_old_rule() -> void:
	_ready_pair("ada", "bo")
	_eager(["ada", "bo"])
	w.economy["accounts"]["h2"] = 100000
	_couples_and_homes()
	assert_eq([_bal("h1"), _bal("h2")], [1000000, 100000], "nessun conto toccato")
	assert_eq([_at("ada"), _at("bo")], ["h1", "h1"], "vale la regola di prima: dalla casa piu' piccola alla piu' grande")
	assert_true(_p("bo")["moved_in"])
	_sound()


func test_one_no_and_the_old_rule_the_same_week() -> void:
	_ready_pair("ada", "bo")
	_eager(["ada"])
	_couples_and_homes()
	assert_eq([_at("ada"), _at("bo")], ["h1", "h1"])


func test_a_couple_with_a_guest_or_the_players_partner_follows_the_old_rule_at_once() -> void:
	_ready_pair("ada", "bo")
	_eager(["ada", "bo"])
	w._household("h2")["guest_of"] = "parrocchia"
	assert_false(w._homes.decides(_p("ada"), _p("bo")))
	w._household("h2").erase("guest_of")
	assert_true(w._homes.decides(_p("ada"), _p("bo")))
	w.relations["bo"] = {"romance": "couple"}
	assert_false(w._homes.decides(_p("ada"), _p("bo")))
	w.relations.clear()
	_p("bo")["deceased"] = true
	assert_false(w._homes.decides(_p("ada"), _p("bo")), "ne' chi e' morto")
	_p("bo").erase("deceased")
	w.relations["bo"] = {"romance": "couple"}
	w._gen.attraction = RefCounted.new()
	w._couples.data["affairs"] = {}
	w._couples_week()
	assert_eq(_at("ada"), _at("bo"))


func test_who_already_has_a_home_is_joined_there() -> void:
	_ready_pair("cleo", "bo")
	_eager(["cleo", "bo"])
	w.npc_loans["h3"] = {"principal": 100000, "rate": 0.05, "instalment": 3000, "left": 30, "missed": 0, "day": 1}
	_couples_and_homes()
	assert_eq([_at("cleo"), _at("bo")], ["h3", "h3"], "non cleo dalla famiglia di bo")
	assert_eq([_bal("h3"), _bal("h2")], [1000000, 1000000], "il suo conto basta: nessun aiuto")
	assert_eq(w.npc_loans.keys(), ["h3"])
	assert_true(_p("bo")["moved_in"])
	assert_eq(w._household("h3")["lease"], "casa#2", "nessun contratto nuovo")
	_sound()


func test_a_poor_host_gets_only_the_quota() -> void:
	_ready_pair("cleo", "bo")
	_eager(["cleo", "bo"])
	w.economy["accounts"]["h3"] = 60000  # 4 x (14000 + 6000 + 9000) = 116000: bo's part is 58000
	_couples_and_homes()
	assert_eq([_at("bo"), _bal("h3"), _bal("h2")], ["h3", 116000, 944000])


func test_two_people_on_their_own_follow_the_old_rule() -> void:
	_home("h4", 3, 1000, true)
	_live("dino", 35, "h4", 50000)
	_ready_pair("cleo", "dino")
	_eager(["cleo", "dino"])
	w._gen.attraction = RefCounted.new()
	w._couples.data["affairs"] = {}
	w._couples_week()
	assert_eq(_at("cleo"), _at("dino"), "subito, come prima")
	assert_false(_p("cleo").has("home_mind"))


func test_the_owner_of_an_empty_home_goes_back_there() -> void:
	_home("h4", 3, 0, false)
	_live("ivo", 30, "h4", 50000)
	w.mortgages["h4"] = w._credit.open(1000000, 0.05, 0, 520)
	var rate := int(w.mortgages["h4"]["instalment"])
	w._join_home(_p("ivo"), _p("ada"))
	_pair("ada", "ivo", 60)
	assert_eq(w._household("h4")["owner"], "ivo")
	_eager(["ada", "ivo"])
	var total := _money()
	_week(["ada", "ivo"])
	assert_eq([_at("ada"), _at("ivo")], ["h4", "h4"])
	var h: Dictionary = w._household("h4")
	assert_false(h.has("owner") or h.has("moved_away"))
	assert_false(w._pays_rent(h), "a casa sua")
	assert_eq(_bal("h4"), 4 * (14000 + 6000 + rate), "nessun contratto, il mutuo nelle spese")
	assert_eq(w.mortgages.keys(), ["h4"])
	assert_eq(w._instalments("h1"), 0, "la famiglia di ada non lo paga piu'")
	assert_eq(_money(), total)
	_sound()


# --- saves and news ---

func test_a_save_keeps_the_wish() -> void:
	_eager(["ugo"])
	w.economy["accounts"]["h1"] = 100000
	_week(["ugo"])
	var back: Dictionary = JSON.parse_string(JSON.stringify(_p("ugo")))
	for k: String in back:
		_p("ugo")[k] = back[k]
	w.economy["accounts"]["h1"] = 1000000
	_week()
	assert_ne(_at("ugo"), "h1")


func test_the_town_hears_why() -> void:
	_eager(["ugo"])
	_week(["ugo"])
	var s: Dictionary = w.Gossip.freshest(w.gossip, "nina")
	assert_eq([s["kind"], s["who"], s["why"]], ["casa propria", ["ugo"], "voleva una vita sua"])
	w.data = w.WorldData.new()  # no buildings: no place in the line
	assert_eq(w.story_text(s), "oggi Ugo X è andato a vivere per conto suo: voleva una vita sua.")
	s["who"] = ["ada", "bo"]
	s.erase("why")
	assert_eq(w.story_text(s), "oggi Ada X e Bo X sono andati a vivere per conto loro.")
