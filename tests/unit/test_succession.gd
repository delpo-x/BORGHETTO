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



func test_a_child_who_left_town_takes_their_money_share() -> void:
	w.people_by_id["kid"]["age"] = 25
	w.people_by_id["kid"]["deceased"] = true
	w.people_by_id["kid"]["moved_away"] = true
	_move("kid", "h3")
	_die("anna")
	var before := _total()
	w._spouse_estate("anna")
	# adults anna + nonna: her part 500000; 1/2 to the player, 1/2 to the child out of town
	assert_eq(_bal("player"), 250000, "il coniuge riceve solo la sua quota")
	assert_eq(_bal("fuori"), 250000, "D4: la parte del figlio partito va fuori paese")
	_funeral("anna")
	assert_eq(_bal("h1"), 1320000 - 320000 - 500000, "la parte della nonna resta intatta in casa")
	assert_eq(_total(), before, "il denaro non si crea né si perde")


func test_with_one_child_here_and_one_gone_each_has_a_head_share() -> void:
	w.people_by_id["kid"]["age"] = 25
	w.people_by_id["kid"]["deceased"] = true
	w.people_by_id["kid"]["moved_away"] = true
	_move("kid", "h3")
	_person("kid2", "h1", 20)
	w.people_by_id["kid2"]["parents"] = ["anna", "zed"]
	_die("anna")
	w._spouse_estate("anna")
	# adults anna, nonna, kid2: her part 333333; 1/3 to the player, the rest per head
	assert_eq(_bal("player"), 111111, "1/3 con due figli")
	assert_eq(_bal("fuori"), 111111, "al figlio partito la sua parte a testa")
	assert_eq(_bal("h1"), 1320000 - 222222, "la parte del figlio rimasto resta in casa")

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
	assert_eq(s["parts"], {"player": 1, "kid": 1}, "D1: la quota è della persona, non della famiglia")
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


## Coheirs (threshold on uncovered arrears): the share kid never pays piles
## up; at max_missed whole instalments the bank takes the whole home.
func test_a_missed_share_ends_with_the_whole_home_seized() -> void:
	_open()
	w.economy["accounts"]["player"] = 10000000
	var inst := int(w.successions["casa#0"]["mortgage"]["instalment"])
	var before := _total()
	var weeks := 0
	while w.successions.has("casa#0") and weeks < 20:
		w._successions_week()
		weeks += 1
	assert_eq(weeks, int(ceil(float(int(w._credit.data["max_missed"]) * inst) / float(inst / 2))), "metà rata scoperta a settimana: soglia a 3 rate intere")
	assert_false(w.successions.has("casa#0"), "la banca si riprende tutta la casa")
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
	assert_false(parts.has("kid"), "D1: la quota era di kid")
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


# --- Coheirs: the share follows the person (D1-D4), the debt is apart (E1-E2) ---

func _hh(id: String, money := 0) -> void:
	w.population["households"].append({"id": id, "kind": "single", "members": [], "home": "casa", "unit": 9, "renter": true})
	w.economy["accounts"][id] = money


func _succ_s() -> Dictionary:
	return w.successions["casa#0"]


func _arrears(id: String) -> int:
	return int(_succ_s().get("arrears", {}).get(id, 0))


func _covered(id: String) -> int:
	return int(_succ_s().get("covered", {}).get(id, 0))


func _inst() -> int:
	return int(_succ_s()["mortgage"]["instalment"])


## Three heirs with equal shares for the division tests: player, b, c.
func _three() -> Dictionary:
	return {"of": "anna", "hh": "h1", "parts": {"player": 1, "b": 1, "c": 1}, "total": 3, "mortgage": {}, "day": 1, "arrears": {}, "covered": {}}


func _sum(d: Dictionary) -> int:
	var t := 0
	for k: String in d:
		t += int(d[k])
	return t


func test_two_children_in_one_home_are_two_heirs() -> void:
	_person("kid2", "h1", 6)
	w.people_by_id["kid2"]["parents"] = ["anna", "zed"]
	_move("kid2", "h3")
	_open()
	var s := _succ_s()
	assert_eq(s["parts"], {"player": 2, "kid": 2, "kid2": 2}, "D1: due figli nella stessa famiglia sono due eredi")
	assert_eq(int(s["total"]), 6, "un terzo a testa")


func test_a_child_who_left_town_is_still_an_heir() -> void:
	w.people_by_id["kid"]["deceased"] = true
	w.people_by_id["kid"]["moved_away"] = true
	w.mortgages["h1"] = _mortgage()
	_move("nonna", "h2")
	_die("anna")
	w._spouse_home("anna")
	assert_false(w.owned_units.has("casa#0"), "D4: chi è partito non perde la sua quota")
	assert_eq(_succ_s()["parts"], {"player": 1, "kid": 1})


func test_who_pays_is_not_held_back_by_who_does_not() -> void:
	_open()
	w.economy["accounts"]["player"] = 1000000
	var inst := _inst()
	var left := int(_succ_s()["mortgage"]["left"])
	var before := _total()
	var news: PackedStringArray = w._successions_week()
	assert_eq(1000000 - _bal("player"), inst - inst / 2, "il giocatore paga la sua parte")
	assert_eq(_arrears("kid"), inst / 2, "la parte di kid resta come suo arretrato")
	assert_eq(int(_succ_s()["mortgage"]["left"]), left - 1, "il mutuo va avanti: la parte mancante è negli arretrati, non due volte")
	assert_eq(_total(), before)
	assert_true(" ".join(news).contains("kid"), "avviso al primo arretrato")


func test_the_threshold_counts_only_uncovered_arrears() -> void:
	_open()
	w.economy["accounts"]["player"] = 100000000
	var inst := _inst()
	var limit := int(w._credit.data["max_missed"]) * inst
	var weeks := int(ceil(float(limit) / float(inst / 2)))
	for i in weeks - 1:
		w._successions_week()
	assert_true(w.successions.has("casa#0"), "sotto la soglia la casa resta")
	w._heritage_choice("scov:casa#0:kid")
	assert_eq(_arrears("kid"), 0, "coperto: non conta più per la soglia")
	for i in weeks - 1:
		w._successions_week()
	assert_true(w.successions.has("casa#0"), "la soglia riparte da quello che resta scoperto")
	w._successions_week()
	assert_false(w.successions.has("casa#0"), "a 3 rate intere scoperte la banca pignora")


func test_covering_clears_the_arrears_and_records_a_credit() -> void:
	_open()
	w.economy["accounts"]["player"] = 1000000
	w._successions_week()
	w._successions_week()
	var due := _arrears("kid")
	assert_true(due > 0, "due settimane senza la parte di kid")
	var paid := _bal("player")
	var out := _bal("fuori")
	var bank := _bal("banca")
	var before := _total()
	w._heritage_choice("scov:casa#0:kid")
	assert_eq(_arrears("kid"), 0)
	assert_eq(_covered("kid"), due, "un credito del giocatore verso kid")
	assert_eq(paid - _bal("player"), due)
	assert_eq(_bal("fuori") - out, due, "la banca gira tutto alla sede")
	assert_eq(_bal("banca"), bank, "la banca non tiene niente degli arretrati")
	assert_eq(_total(), before, "nessun denaro creato")


func test_weekly_reconciliation_over_six_weeks() -> void:
	_person("kid2", "h1", 30)
	w.people_by_id["kid2"]["parents"] = ["anna", "zed"]
	_hh("h4")
	_move("kid2", "h4")
	w.people_by_id["kid"]["age"] = 30
	_open()
	w.economy["accounts"]["player"] = 100000000
	w.economy["accounts"]["h3"] = 100000000
	for week in 6:
		w.economy["accounts"]["h4"] = 100000000 if week % 2 == 0 else 0
		var s := _succ_s()
		var m: Dictionary = (s["mortgage"] as Dictionary).duplicate()
		var parts: Dictionary = w._split_cents(int(m["instalment"]), s)
		var a0 := _sum(s.get("arrears", {}))
		var pay0 := _bal("player") + _bal("h3") + _bal("h4")
		var flow0 := _bal("banca") + _bal("fuori")
		var total0 := _total()
		var unpaid := 0 if week % 2 == 0 else int(parts["kid2"])
		w._successions_week()
		s = _succ_s()
		var paid := pay0 - (_bal("player") + _bal("h3") + _bal("h4"))
		assert_eq(_sum(s.get("arrears", {})) - a0, unpaid, "settimana %d: gli arretrati crescono delle parti non pagate" % week)
		assert_eq(paid + unpaid, int(m["instalment"]), "settimana %d: pagato più scoperto è una rata" % week)
		assert_eq(_bal("banca") + _bal("fuori") - flow0, paid, "settimana %d: banca e sede ricevono quanto pagato" % week)
		assert_true(absi((Credit.payoff(m) - Credit.payoff(s["mortgage"])) - (int(m["instalment"]) - Credit.interest(m))) <= 2, "settimana %d: il debito scende della quota capitale" % week)
		assert_eq(_total(), total0, "settimana %d: nessun denaro creato" % week)
		if week == 3:
			var due := _arrears("kid2")
			var flow := _bal("banca") + _bal("fuori")
			var t := _total()
			w._heritage_choice("scov:casa#0:kid2")
			assert_eq(_arrears("kid2"), 0)
			assert_eq(_covered("kid2"), due)
			assert_eq(_bal("banca") + _bal("fuori") - flow, due, "la copertura arriva alla banca")
			assert_eq(_total(), t)


func test_cover_is_recovered_once_from_the_debtor() -> void:
	var s := _three()
	s["covered"] = {"c": 30000}
	var out: Dictionary = w._divide(300000, s, false)
	assert_eq(out, {"player": 130000, "b": 100000, "c": 70000}, "c non ripaga i 300 EUR: il giocatore li recupera dalla sua parte")
	assert_eq(_sum(out), 300000, "la somma delle parti è il netto")
	out = w._divide(60000, s, false)
	assert_eq(out, {"player": 40000, "b": 20000, "c": 0}, "la parte di c non basta: il giocatore perde 100 EUR, gli altri niente")
	assert_eq(_sum(out), 60000)


func test_uncovered_arrears_are_charged_to_the_debtor() -> void:
	var s := _three()
	s["arrears"] = {"c": 30000}
	var out: Dictionary = w._divide(300000, s, false)
	assert_eq(out, {"player": 100000, "b": 100000, "c": 70000}, "la banca prende i 300 EUR una volta, li sopporta c")
	assert_eq(_sum(out), 300000 - 30000, "distribuito: il netto meno gli arretrati pagati alla banca")


func test_a_debtor_share_too_small_for_the_arrears() -> void:
	var s := _three()
	s["arrears"] = {"c": 30000}
	var out: Dictionary = w._divide(60000, s, false)
	assert_eq(out, {"player": 15000, "b": 15000, "c": 0}, "i 100 EUR mancanti li sopportano gli altri per quote")
	assert_eq(_sum(out), 60000 - 30000)


func test_a_negative_net_sale_and_seizure() -> void:
	var s := _three()
	s["parts"] = {"player": 1, "c": 1}
	s["total"] = 2
	s["arrears"] = {"c": 20000}
	s["covered"] = {"c": 5000}
	var out: Dictionary = w._divide(-100000, s, false)
	assert_eq(out, {"player": -50000, "c": -70000}, "vendita in perdita: c paga i suoi arretrati e metà perdita; il credito è perso")
	assert_eq(_sum(out), -120000)
	out = w._divide(-100000, s, true)
	assert_eq(_sum(out), 0, "il pignoramento non lascia debiti")


func test_the_bank_gets_the_arrears_once_at_the_sale() -> void:
	_open()
	w.economy["accounts"]["player"] = 1000000
	w._successions_week()
	w._successions_week()
	var a := _arrears("kid")
	assert_true(a > 0, "kid ha arretrati scoperti")
	var m: Dictionary = _succ_s()["mortgage"]
	var gross := int(w._housing.price(w.home_rent, w._loan_rate()) * float(w._housing.data["market"]["sell_share"])) - Credit.payoff(m)
	w.economy["accounts"]["fuori"] = 1000000000  # the buyer's money, from out of town
	var p0 := _bal("player")
	var before := _total()
	w._heritage_choice("ssell:casa#0")
	assert_eq(_bal("player") - p0 + _bal("h3"), gross - a, "agli eredi il netto meno gli arretrati, pagati una volta")
	assert_eq(_bal("h3"), gross / 2 - a, "li sopporta kid")
	assert_eq(_total(), before)


func test_buying_pays_the_arrears_and_deducts_the_credit() -> void:
	_open()
	w.economy["accounts"]["player"] = 100000000
	_wage(1000000)
	w._successions_week()
	w._heritage_choice("scov:casa#0:kid")
	var cov := _covered("kid")
	w._successions_week()
	var a := _arrears("kid")
	var m: Dictionary = (_succ_s()["mortgage"] as Dictionary).duplicate()
	var net: int = w._housing.price(w.home_rent, w._loan_rate()) - Credit.payoff(m)
	var p0 := _bal("player")
	var out0 := _bal("fuori")
	w._heritage_choice("sbuy:casa#0")
	assert_true(w.owned_units.has("casa#0"))
	assert_eq(_bal("h3"), net / 2 - a - cov, "a kid la sua parte meno arretrati e credito")
	assert_eq(_bal("fuori") - out0, a, "gli arretrati alla banca, una volta")
	assert_eq(p0 - _bal("player"), net / 2 - cov, "il giocatore paga la parte di kid, meno quanto aveva già anticipato")


func test_moving_in_with_a_partner_the_new_family_pays() -> void:
	_open()
	w.people_by_id["kid"]["age"] = 30
	w.economy["accounts"]["player"] = 1000000
	w.economy["accounts"]["h2"] = 1000000
	_move("kid", "h2")
	w._successions_week()
	assert_eq(_arrears("kid"), 0, "paga la famiglia in cui vive adesso")
	assert_eq(1000000 - _bal("h2"), _inst() / 2)


func test_after_a_break_up_the_ex_pays_nothing() -> void:
	_open()
	w.people_by_id["kid"]["age"] = 30
	_person("ex", "h3", 30)
	w.economy["accounts"]["player"] = 1000000
	w.economy["accounts"]["h3"] = 1000000
	_hh("h4", 1000000)
	_move("kid", "h4")
	w._successions_week()
	assert_eq(_bal("h3"), 1000000, "l'ex non è erede")
	assert_eq(1000000 - _bal("h4"), _inst() / 2, "paga la famiglia nuova di kid")
	assert_eq(_arrears("kid"), 0)


func test_who_left_town_keeps_the_share_and_runs_arrears() -> void:
	_open()
	w.economy["accounts"]["player"] = 1000000
	w.economy["accounts"]["h3"] = 1000000
	w.people_by_id["kid"]["deceased"] = true
	w.people_by_id["kid"]["moved_away"] = true
	w._successions_week()
	assert_eq(_succ_s()["parts"], {"player": 1, "kid": 1}, "la quota resta sua: non è una morte")
	assert_eq(_arrears("kid"), _inst() / 2, "non ha un conto in paese: la sua parte va in arretrato")
	assert_eq(_bal("h3"), 1000000, "la vecchia famiglia non paga")


func test_a_minor_in_foster_care_the_host_pays_the_share_stays_theirs() -> void:
	_open()
	w.economy["accounts"]["player"] = 1000000
	w.economy["accounts"]["h2"] = 1000000
	_move("kid", "h2")
	w._successions_week()
	assert_eq(1000000 - _bal("h2"), _inst() / 2, "D2: paga la famiglia affidataria")
	assert_true(_succ_s()["parts"].has("kid"), "la quota resta del minore")
	assert_false(_succ_s()["parts"].has("h2"), "nessuna proprietà alla famiglia affidataria")


func test_a_dead_co_heir_share_goes_to_the_heirs_by_law_with_the_debt() -> void:
	_open()
	w.people_by_id["kid"]["age"] = 30
	_person("mate", "h3", 30)
	_person("gk", "h2", 5)
	w.people_by_id["gk"]["parents"] = ["kid", "mate"]
	w.successions["casa#0"]["arrears"] = {"kid": 1000}
	w.successions["casa#0"]["covered"] = {"kid": 400}
	_die("kid")
	w._shares_follow("kid")
	var s := _succ_s()
	assert_eq(s["parts"], {"player": 1, "gk": 1}, "D3: al figlio, anche se nella famiglia di kid resta qualcuno")
	assert_eq(_arrears("gk"), 1000, "gli arretrati seguono la quota")
	assert_eq(_covered("gk"), 400, "e anche il credito del giocatore")


func test_an_old_save_gets_the_shares_by_person() -> void:
	_person("kid2", "h1", 6)
	w.people_by_id["kid2"]["parents"] = ["anna", "zed"]
	_move("kid", "h3")
	_move("kid2", "h3")
	_move("nonna", "h2")
	_die("anna")
	w.successions["casa#0"] = {"of": "anna", "hh": "h1", "parts": {"player": 1.0, "h3": 2.0}, "total": 3.0, "mortgage": _mortgage(), "day": 1}
	w._upgrade_successions()
	var s := _succ_s()
	assert_eq(s["parts"], {"player": 2, "kid": 2, "kid2": 2}, "la quota della famiglia divisa fra gli eredi che ci vivono")
	assert_eq(int(s["total"]), 6)


func test_arrears_outlive_the_last_instalment() -> void:
	_open()
	w.economy["accounts"]["player"] = 1000000
	var m: Dictionary = _succ_s()["mortgage"]
	m["left"] = 1
	w._successions_week()
	var a := _arrears("kid")
	assert_true(a > 0)
	assert_true((_succ_s()["mortgage"] as Dictionary).is_empty(), "il mutuo è finito")
	w._successions_week()
	assert_eq(_arrears("kid"), a, "gli arretrati restano da pagare")
	assert_true(w.successions.has("casa#0"))


func test_a_warning_before_the_threshold() -> void:
	_open()
	w.economy["accounts"]["player"] = 100000000
	var told := PackedStringArray()
	for i in 5:
		told.append_array(w._successions_week())
	assert_true(" ".join(told).contains("la banca si riprende la casa"), "avviso prima della soglia")
	assert_true(w.successions.has("casa#0"))


func test_the_counter_shows_each_heir() -> void:
	_open()
	w.economy["accounts"]["player"] = 1000000
	w._successions_week()
	var c: Dictionary = w._heirs_lines("casa#0")
	assert_true(str(c["text"]).contains("kid"), "coeredi per nome")
	assert_true(str(c["text"]).contains("arretrati"), "chi non paga e quanto")
	assert_true(c["options"].any(func(o: Dictionary) -> bool: return str(o["id"]) == "scov:casa#0:kid"), "si possono coprire gli arretrati")
