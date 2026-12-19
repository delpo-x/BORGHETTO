extends "res://tests/framework/test_case.gd"
## The player's inheritance when their spouse dies (Complete SP, marriage
## chapter 2: M2, M3, C2, C3, E1-E3, succession.json). anna is the player's
## wife; she lives in h1 (her own home, casa#0); kid is her son (8), nonna
## (70) lives with them, bea lives alone in h2. The funeral costs 3200 EUR.

const World := preload("res://scripts/world/world.gd")
const Credit := preload("res://scripts/economy/credit.gd")

var w: Node


func _load(src: String) -> GDScript:
	var s := GDScript.new()
	s.source_code = src
	s.reload()
	return s


func before_each() -> void:
	if is_instance_valid(w):
		w.free()
	w = World.new()
	w._housing.load_default()
	w._credit.load_default()
	w._purse.load_default()
	w._funerals.load_default()
	w._lifecycle.load_default()
	var hud := CanvasLayer.new()
	hud.set_script(_load("extends CanvasLayer\nvar shown: Array = []\nfunc show_message(t: String, b: String) -> void:\n\tshown.append(b)\n"))
	w._hud = hud
	w.home_rent = 20000.0
	w.clock.total_minutes = 1440 * 10 + 600
	w.economy = {"accounts": {"player": 0, "h1": 1320000, "h2": 0, "h3": 0, "fuori": 0, "parrocchia": 0, "banca": 0}, "ledger": []}
	w.population = {"seed": 1, "people": [], "households": [
		{"id": "h1", "kind": "family", "members": [], "home": "casa", "unit": 0, "renter": false},
		{"id": "h2", "kind": "single", "members": [], "home": "casa", "unit": 1, "renter": true},
		{"id": "h3", "kind": "single", "members": [], "home": "casa", "unit": 2, "renter": true}]}
	w.residence = {"home": "casa#5", "next": "", "here": ""}
	w.owned_units = {"casa#5": true}
	_person("anna", "h1", 40)
	_person("kid", "h1", 8)
	_person("nonna", "h1", 70)
	_person("bea", "h2", 30)
	w.people_by_id["kid"]["parents"] = ["anna", "zed"]
	w.relations["anna"] = {"warmth": 100, "familiarity": 100, "romance": "married"}


func after_all() -> void:
	if is_instance_valid(w):
		w.free()


func _person(id: String, hh: String, age: int) -> void:
	var p := {"id": id, "first_name": id, "surname": "X", "gender": "F", "age": age, "household": hh, "home": "casa", "unit": 0,
		"partner": "", "parents": [], "traits": {"honesty": 0}, "job": "", "status": "worker"}
	w.people_by_id[id] = p
	w.population["people"].append(p)
	for h: Dictionary in w.population["households"]:
		if h["id"] == hh:
			h["members"].append(id)


func _move(id: String, hh: String) -> void:
	for h: Dictionary in w.population["households"]:
		(h["members"] as Array).erase(id)
		if h["id"] == hh:
			h["members"].append(id)
	w.people_by_id[id]["household"] = hh


## Death as the week does it: out of the household, then the funeral.
func _die(id: String) -> void:
	w.people_by_id[id]["deceased"] = true
	for h: Dictionary in w.population["households"]:
		(h["members"] as Array).erase(id)


func _total() -> int:
	var t := 0
	for a: String in w.economy["accounts"]:
		t += int(w.economy["accounts"][a])
	return t


func _bal(acc: String) -> int:
	return int(w.economy["accounts"].get(acc, 0))


func _mortgage(debt := 1000000) -> Dictionary:
	return w._credit.open(debt, 0.04, 1, 1040)


func _funeral(id: String) -> void:
	w.economy = w._funerals.settle(w.economy, id, w.people_by_id, w.population["households"], w.clock.day())["state"]


# --- E1: the estate and the shares (art. 581-583) ---

func test_one_child_half_of_her_part_with_the_grandmother() -> void:
	_die("anna")
	var before := _total()
	w._spouse_estate("anna")
	# after the funeral 1000000; adults anna + nonna: her part 500000; 1/2 to the player
	assert_eq(_bal("player"), 250000, "1/2 della sua parte del conto")
	_funeral("anna")
	assert_eq(_bal("h1"), 1320000 - 320000 - 250000, "il resto resta in casa, la parte della nonna intatta")
	assert_eq(_total(), before, "il denaro non si crea né si perde")


func test_more_children_a_third() -> void:
	_person("kid2", "h1", 6)
	w.people_by_id["kid2"]["parents"] = ["anna", "zed"]
	_die("anna")
	w._spouse_estate("anna")
	assert_eq(_bal("player"), 500000 / 3, "1/3 con più figli")


func test_a_parent_two_thirds() -> void:
	w.people_by_id["kid"]["parents"] = []
	_move("kid", "h3")
	_move("nonna", "h2")
	w.people_by_id["anna"]["parents"] = ["bea"]
	_die("anna")
	w._spouse_estate("anna")
	assert_eq(_bal("player"), 1000000 * 2 / 3, "2/3 con un genitore; unica adulta: tutto il saldo dopo il funerale")


func test_alone_all_to_the_spouse() -> void:
	w.people_by_id["kid"]["parents"] = []
	_move("kid", "h3")
	_move("nonna", "h2")
	_die("anna")
	var before := _total()
	w._spouse_estate("anna")
	_funeral("anna")
	assert_eq(_bal("player"), 1000000, "senza figli, genitori o fratelli: tutto al coniuge")
	assert_eq(_bal("fuori"), 300000, "allo Stato solo il funerale")
	assert_eq(_total(), before)


func test_children_living_elsewhere_share_the_rest() -> void:
	_move("kid", "h3")
	_move("nonna", "h2")
	_die("anna")
	var before := _total()
	w._spouse_estate("anna")
	_funeral("anna")
	assert_eq(_bal("player"), 500000, "1/2 al coniuge")
	assert_eq(_bal("h3") + _bal("parrocchia") - 20000, 500000, "il resto al figlio che vive altrove (salvo un lascito)")
	assert_eq(_bal("h1"), 0)
	assert_eq(_total(), before)


# --- M3, C2: the home ---

func test_home_with_heirs_inside_records_only_the_share() -> void:
	var m := _mortgage()
	w.mortgages["h1"] = m.duplicate()
	_die("anna")
	w._spouse_home("anna")
	assert_eq(w.player_shares["h1"], {"n": 1, "d": 2, "of": "anna"})
	assert_false(w.owned_units.has("casa#0"), "la casa resta della famiglia")
	assert_eq(w.mortgages["h1"], m, "il mutuo resta suo, intero")
	assert_eq(w._player_commitments(), int(m["instalment"]) / 2, "la sua parte di rata conta per la banca")
	w.economy["accounts"]["h1"] = 10000000
	w._mortgage_pay("h1", "h1")
	assert_eq(_bal("player"), 0, "la rata la paga solo la famiglia, una volta")


func test_family_seized_gives_the_player_their_share() -> void:
	w.player_shares["h1"] = {"n": 1, "d": 3, "of": "anna"}
	w.economy["accounts"]["h1"] = 900000
	w._share_seized("h1", 900000)
	assert_eq(_bal("player"), 300000, "1/3 di quanto resta")
	assert_false(w.player_shares.has("h1"))
	assert_false(w.bad_credit.has("player"), "nessun segno per il giocatore")


func test_empty_home_sole_heir_takes_home_and_mortgage() -> void:
	var m := _mortgage()
	w.mortgages["h1"] = m.duplicate()
	w.people_by_id["kid"]["parents"] = []
	_move("kid", "h3")
	_move("nonna", "h2")
	_die("anna")
	w._spouse_home("anna")
	assert_true(w.owned_units.has("casa#0"), "la casa è sua")
	assert_eq(w.mortgages["casa#0"], m, "stesso debito, stesse rate")
	assert_false(w.mortgages.has("h1"), "non resta sotto la vecchia famiglia")
	assert_true(w.successions.is_empty())
	assert_true(w._player_mortgages().has("casa#0"))


func test_kept_home_of_a_spouse_who_lived_with_the_player() -> void:
	var m := _mortgage()
	w.mortgages["h1"] = m.duplicate()
	w.people_by_id["kid"]["parents"] = []
	_move("kid", "h3")
	_move("nonna", "h2")
	w.population["households"].append({"id": "hp", "kind": "single", "members": [], "home": "casa", "unit": 5, "with_player": true})
	_move("anna", "hp")
	w.population["households"][0]["owner"] = "anna"
	w.population["households"][0]["moved_away"] = true
	_die("anna")
	w._spouse_home("anna")
	assert_true(w.owned_units.has("casa#0"), "la casa lasciata vuota (D-185) passa al coniuge")
	assert_eq(w.mortgages["casa#0"], m)
	assert_false(w.population["households"][0].has("owner"))


func _open(debt := 1000000) -> void:
	w.mortgages["h1"] = _mortgage(debt)
	_move("kid", "h3")
	_move("nonna", "h2")
	_die("anna")
	w._spouse_home("anna")


func test_empty_home_with_other_heirs_opens_a_succession() -> void:
	_open()
	assert_false(w.owned_units.has("casa#0"))
	var s: Dictionary = w.successions["casa#0"]
	assert_eq(s["parts"], {"player": 1, "h3": 1})
	assert_eq(int(s["total"]), 2)
	assert_false(w.mortgages.has("h1"), "il mutuo segue la successione")
	assert_false((s["mortgage"] as Dictionary).is_empty())


func test_open_succession_instalment_split_by_shares() -> void:
	_open()
	w.economy["accounts"]["player"] = 1000000
	w.economy["accounts"]["h3"] = 1000000
	var inst := int(w.successions["casa#0"]["mortgage"]["instalment"])
	var before := _total()
	w._successions_week()
	assert_eq(2000000 - _bal("player") - _bal("h3"), inst, "una rata intera, una volta")
	assert_true(absi(_bal("player") - _bal("h3")) <= 1, "metà ciascuno")
	assert_eq(_total(), before)


func test_a_missed_share_ends_with_the_whole_home_seized() -> void:
	_open()
	w.economy["accounts"]["player"] = 10000000
	var before := _total()
	for i in int(w._credit.data["max_missed"]):
		w._successions_week()
	assert_false(w.successions.has("casa#0"), "la banca si riprende tutta la casa")
	assert_eq(_bal("player") - 10000000, _bal("h3"), "il netto diviso a metà")
	assert_eq(_total(), before, "il netto viene dalla vendita (fuori)")


func test_buy_the_other_shares() -> void:
	_open()
	var m: Dictionary = (w.successions["casa#0"]["mortgage"] as Dictionary).duplicate()
	var net: int = w._housing.price(w.home_rent, w._loan_rate()) - Credit.payoff(m)
	w.economy["accounts"]["player"] = 100000000
	_wage(1000000)
	w._heritage_choice("sbuy:casa#0")
	assert_true(w.owned_units.has("casa#0"))
	assert_eq(w.mortgages["casa#0"], m, "il mutuo passa intero al giocatore")
	assert_eq(_bal("h3"), net / 2, "l'altro erede riceve la sua quota del netto")
	assert_eq(_bal("player"), 100000000 - net / 2)
	assert_true(w.successions.is_empty())


func test_buy_refused_without_money_keeps_the_succession() -> void:
	_open()
	assert_true(w._housing.price(w.home_rent, w._loan_rate()) > 1000000, "netto positivo: le quote costano")
	w._heritage_choice("sbuy:casa#0")
	assert_true(w.successions.has("casa#0"), "nessuna vendita obbligata")
	assert_false(w.owned_units.has("casa#0"))


func test_sell_and_split_also_at_a_loss() -> void:
	_open(100000000)
	var before := _total()
	var m: Dictionary = w.successions["casa#0"]["mortgage"]
	var net := int(w._housing.price(w.home_rent, w._loan_rate()) * float(w._housing.data["market"]["sell_share"])) - Credit.payoff(m)
	w._heritage_choice("ssell:casa#0")
	assert_true(w.successions.is_empty())
	assert_true(net < 0, "vendita in perdita")
	assert_eq(_bal("player") + _bal("h3"), net, "il netto diviso fra gli eredi, anche se negativo")
	assert_eq(_total(), before)


func test_a_dead_co_heir_share_goes_to_their_heirs_not_to_the_player() -> void:
	_open()
	_die("kid")
	w._shares_follow("kid")
	var parts: Dictionary = w.successions["casa#0"]["parts"]
	assert_false(parts.has("h3"))
	assert_eq(parts, {"player": 1, "fuori": 1}, "senza eredi allo Stato, non al giocatore")
	assert_false(w.owned_units.has("casa#0"))


func test_home_with_a_share_left_empty_passes_on() -> void:
	w.mortgages["h1"] = _mortgage()
	w.player_shares["h1"] = {"n": 1, "d": 2, "of": "anna"}
	w.people_by_id["kid"]["parents"] = []
	_die("anna")
	_die("kid")
	_die("nonna")
	w._share_home_empties(w.population["households"][0])
	assert_true(w.owned_units.has("casa#0"), "nessun altro erede: al giocatore, con il mutuo")
	assert_true(w.mortgages.has("casa#0"))
	assert_false(w.player_shares.has("h1"))


# --- C3: more mortgages ---

func test_the_bank_counts_every_instalment() -> void:
	w.loan = {"instalment": 1000}
	w.mortgages["casa#5"] = {"instalment": 2000, "left": 10}
	w.mortgages["casa#7"] = {"instalment": 3000, "left": 10}
	w.mortgages["h2"] = {"instalment": 9999, "left": 10}
	assert_eq(w._player_commitments(), 6000, "prestito e due mutui, non quelli delle famiglie")
	assert_eq(w._player_mortgages().size(), 2)
	assert_false(w._credit.mortgage_fits(2000, w._player_commitments(), 15000), "oltre la soglia: rifiutato")


func _wage(cents: int) -> void:
	w._work.offers = {"impiegato": {"weekly_net": cents}}
	w.work_state["job"] = "impiegato"


func _unchanged(money: int) -> void:
	assert_true(w.successions.has("casa#0"), "la successione resta aperta")
	assert_false(w.owned_units.has("casa#0"))
	assert_false(w.mortgages.has("casa#0"), "nessun debito preso")
	assert_eq(_bal("player"), money, "nessun soldo speso")


func test_no_buy_when_the_debt_exceeds_the_value() -> void:
	_open(100000000)
	w.economy["accounts"]["player"] = 100000000
	_wage(100000000)
	w._heritage_choice("sbuy:casa#0")
	_unchanged(100000000)
	assert_eq(_bal("h3"), 0)
	assert_true(str(w._hud.shown.back()).contains("supera il valore"), "spiega il perché")


func test_no_buy_at_exactly_zero_net() -> void:
	_open()
	var m: Dictionary = w.successions["casa#0"]["mortgage"]
	var hp: int = w._housing.price(w.home_rent, w._loan_rate())
	m["rate"] = 0.0
	m["left"] = 1
	m["instalment"] = hp
	assert_eq(Credit.payoff(m), hp, "netto esattamente zero")
	w.economy["accounts"]["player"] = 100000000
	_wage(100000000)
	w._heritage_choice("sbuy:casa#0")
	_unchanged(100000000)


func test_bank_refuses_the_whole_mortgage_without_a_wage() -> void:
	_open()
	w.economy["accounts"]["player"] = 100000000
	w._heritage_choice("sbuy:casa#0")
	_unchanged(100000000)
	assert_eq(_bal("h3"), 0)
	assert_true(str(w._hud.shown.back()).contains("direttore"))


func test_bank_counts_the_other_mortgages_of_the_player() -> void:
	_open()
	var inst := int(w.successions["casa#0"]["mortgage"]["instalment"])
	w.economy["accounts"]["player"] = 100000000
	_wage(int(ceil(inst / 0.4)))
	w.mortgages["casa#5"] = {"instalment": 1, "left": 10}
	w._heritage_choice("sbuy:casa#0")
	_unchanged(100000000)
	w.mortgages.erase("casa#5")
	w._heritage_choice("sbuy:casa#0")
	assert_true(w.owned_units.has("casa#0"), "senza l'altro mutuo la rata ci sta")


func test_own_share_of_the_instalment_is_not_counted_twice() -> void:
	_open()
	var inst := int(w.successions["casa#0"]["mortgage"]["instalment"])
	w.economy["accounts"]["player"] = 100000000
	_wage(int(ceil(inst / 0.4)))
	w._heritage_choice("sbuy:casa#0")
	assert_true(w.owned_units.has("casa#0"), "la propria quota della rata non si conta due volte")
