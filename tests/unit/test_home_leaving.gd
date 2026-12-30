extends "res://tests/framework/test_case.gd"
## Leaving the family home, the rules alone: who goes, who wants to, who can.
## R1..R18 are the approved rules, one test each at least.

const HomeLeaving := preload("res://scripts/social/home_leaving.gd")

var rules: HomeLeaving
var people := {}


func before_each() -> void:
	rules = HomeLeaving.new()
	assert_true(rules.load_default(), str(rules.errors))
	people = {}


func _p(id: String, age: int, parents: Array = [], partner := "", more := {}) -> void:
	var p := {"id": id, "age": age, "parents": parents, "partner": partner}
	p.merge(more)
	people[id] = p


func _in_family(core: Array, members: Array) -> bool:
	return HomeLeaving.in_family(core, members, people, HomeLeaving.children(people.values()))


func _movers(core: Array, members: Array) -> Array:
	return HomeLeaving.movers(core, members, people)


# --- who (R1, R3, R4) ---

func test_r1_the_old_generation_does_not_leave_the_home_to_its_children() -> void:
	_p("nonna", 70)
	_p("ada", 45, ["nonna"], "bo")
	_p("bo", 46, [], "ada")
	_p("figlio", 20, ["ada", "bo"], "nuora")
	_p("nuora", 21, [], "figlio")
	var all := ["nonna", "ada", "bo", "figlio", "nuora"]
	assert_false(_in_family(["nonna"], all), "la nonna e' a casa sua")
	assert_true(_in_family(["ada", "bo"], all), "vivono con la nonna")
	assert_true(_in_family(["figlio", "nuora"], all))
	assert_false(_in_family(["ada", "bo"], ["ada", "bo", "figlio", "nuora"]), "restano figlio e nuora: e' casa loro")
	assert_false(_in_family(["ada"], ["ada"]), "chi vive solo")


func test_r1_brothers_and_minors() -> void:
	_p("ada", 30)
	_p("ciro", 28)
	_p("mimi", 12)
	assert_true(_in_family(["ada"], ["ada", "ciro"]), "vive con un fratello adulto")
	assert_false(_in_family(["ada"], ["ada", "mimi"]), "resta solo un minorenne: la casa e' di ada")


func test_r3_common_children_go_with_both() -> void:
	_p("nonna", 70)
	_p("ada", 30, ["nonna"], "bo")
	_p("bo", 31, [], "ada")
	_p("k", 3, ["ada", "bo"])
	assert_eq(_movers(["ada", "bo"], ["nonna", "ada", "bo", "k"]), ["ada", "bo", "k"])


func test_r3_a_child_stays_where_the_other_parent_stays() -> void:
	_p("ada", 30, [], "bo")
	_p("ex", 33)
	_p("k", 6, ["ada", "ex"])
	assert_eq(_movers(["ada"], ["ada", "ex", "k"]), ["ada"], "l'altro genitore resta in casa")
	assert_eq(_movers(["ada"], ["ada", "nonna", "k"]), ["ada", "k"], "l'altro genitore vive altrove")
	people["ex"]["deceased"] = true
	assert_eq(_movers(["ada"], ["ada", "ex", "k"]), ["ada", "k"], "l'altro genitore e' morto")


func test_r3_nobody_elsewhere_and_no_other_minor_moves() -> void:
	_p("nonna", 70)
	_p("ada", 30, ["nonna"], "bo")
	_p("altrove", 8, ["ada", "ex"])
	_p("sorellina", 9, ["nonna"])
	_p("nipote", 7, ["ciro"])
	_p("grande", 18, ["ada"])
	assert_eq(_movers(["ada"], ["nonna", "ada", "sorellina", "nipote", "grande"]), ["ada"])


func test_r3_a_secret_father_does_not_count() -> void:
	_p("nonna", 70)
	_p("ada", 30, ["nonna"], "bo")
	_p("bo", 31, [], "ada")
	_p("amante", 32)
	_p("k", 2, ["ada", "amante"], "", {"secret_father": "amante", "recognized_by": "bo"})
	assert_eq(_movers(["ada", "bo"], ["nonna", "ada", "bo", "amante", "k"]), ["ada", "bo", "k"])
	assert_eq(_movers(["amante"], ["nonna", "ada", "bo", "amante", "k"]), ["amante"])


func test_r4_no_minor_is_left_without_adults() -> void:
	_p("nonna", 70)
	_p("sorellina", 9)
	_p("k", 17)
	assert_false(HomeLeaving.alone(["nonna", "sorellina"], people))
	assert_true(HomeLeaving.alone(["sorellina", "k"], people))
	assert_false(HomeLeaving.alone([], people), "casa vuota")
	people["nonna"]["deceased"] = true
	assert_true(HomeLeaving.alone(["nonna", "sorellina"], people))


# --- do I want to (R5, R6) ---

func _traits(all: int, more := {}) -> Dictionary:
	var t := {}
	for k in ["ambition", "assertiveness", "curiosity", "empathy", "prudence"]:
		t[k] = all
	t.merge(more, true)
	return t


func _wish(traits: Dictionary, facts: Dictionary) -> Dictionary:
	var f := {"job_weeks": 0.0, "pair_weeks": -1.0, "child": false, "home": 3, "costs": 0, "income": 100, "share": 0.0, "kin": false}
	f.merge(facts, true)
	return rules.wish(traits, f)


func test_r5_work_grows_over_a_year() -> void:
	var t := _traits(50)
	assert_near(_wish(t, {"job_weeks": 26.0})["pull"], 0.25)
	assert_near(_wish(t, {"job_weeks": 52.0})["pull"], 0.5)
	assert_near(_wish(t, {"job_weeks": 900.0})["pull"], 0.5)
	assert_near(_wish(_traits(0, {"ambition": 90, "curiosity": 30}), {"job_weeks": 52.0})["pull"], 0.4, 0.0001, "media dei tre tratti")


func test_r5_a_child_makes_the_couple_full_but_is_not_a_second_reason() -> void:
	var t := _traits(60)
	assert_near(_wish(t, {"pair_weeks": 13.0})["pull"], 0.15)
	assert_near(_wish(t, {"pair_weeks": 13.0, "child": true})["pull"], 0.6)
	assert_near(_wish(t, {"pair_weeks": 80.0, "child": true})["pull"], 0.6, 0.0001, "lo stesso con o senza figlio")
	assert_near(_wish(t, {"child": true})["pull"], 0.6, 0.0001, "anche da soli")
	assert_near(_wish(t, {})["pull"], 0.0)


func test_r5_a_crowded_home() -> void:
	assert_near(_wish(_traits(40), {"home": 6})["pull"], 0.0)
	assert_near(_wish(_traits(40), {"home": 7})["pull"], 0.4)


func test_r5_what_holds_back() -> void:
	var t := _traits(0, {"prudence": 80, "empathy": 50})
	assert_near(_wish(t, {"costs": 50, "income": 100})["hold"], 0.4)
	assert_near(_wish(t, {"costs": 500, "income": 100})["hold"], 0.8)
	assert_near(_wish(t, {"costs": 50, "income": 0})["hold"], 0.8, 0.0001, "senza reddito pesa tutto")
	assert_near(_wish(t, {"share": 0.6, "kin": true})["hold"], 0.3)
	assert_near(_wish(t, {"share": 0.6, "kin": false})["hold"], 0.0, 0.0001, "non sono i suoi")
	assert_near(_wish(t, {"costs": 50, "income": 100, "share": 0.6, "kin": true})["hold"], 1.0 - 0.6 * 0.7)


func test_r5_reasons_add_up_and_decide() -> void:
	var t := _traits(50)
	var w := _wish(t, {"job_weeks": 52.0, "pair_weeks": 52.0, "home": 8, "costs": 100, "income": 100})
	assert_near(w["pull"], 0.875)
	assert_near(w["hold"], 0.5)
	assert_true(w["go"])
	assert_false(_wish(t, {"job_weeks": 52.0, "costs": 100, "income": 100})["go"], "a parita' si resta")


func test_r5_the_same_life_two_characters() -> void:
	var f := {"job_weeks": 200.0, "costs": 30, "income": 50, "share": 0.5, "kin": true}
	assert_true(_wish(_traits(50, {"ambition": 90, "curiosity": 80, "prudence": 20, "empathy": 30}), f)["go"])
	assert_false(_wish(_traits(50, {"ambition": 20, "curiosity": 30, "prudence": 90, "empathy": 80}), f)["go"])


func test_r6_the_main_reason() -> void:
	assert_eq(_wish(_traits(50, {"empathy": 70}), {"job_weeks": 52.0, "pair_weeks": 52.0})["why"], "nucleo")
	assert_eq(_wish(_traits(50, {"assertiveness": 90}), {"job_weeks": 26.0, "home": 9})["why"], "spazio")
	assert_eq(_wish(_traits(50), {"job_weeks": 52.0})["why"], "vita")
	assert_eq(_wish(_traits(50, {"prudence": 90}), {"job_weeks": 26.0, "costs": 100})["why"], "spesa")
	assert_eq(_wish(_traits(50, {"empathy": 90}), {"share": 1.0, "kin": true})["why"], "famiglia")
	assert_eq(_wish(_traits(50), {})["why"], "", "niente spinge e niente trattiene")


# --- can we (R10..R17) ---

## One family of origin: `more` changes its figures.
func _family(n: int, balance: int, costs: int, more := {}) -> Dictionary:
	var f := {"n": n, "balance": balance, "costs": costs, "income": costs, "before": 0, "late": false}
	f.merge(more, true)
	return f


func _plan(from: Dictionary, more := {}) -> Dictionary:
	var heads := 0
	for id: String in from:
		heads += int(from[id]["n"])
	var p := {"from": from, "heads": heads, "own": 0, "contract": 24000, "costs": 37000, "income": 50000, "late": false, "alone": false}
	p.merge(more, true)
	return p


func test_r12_two_families_pay_by_heads_children_included() -> void:
	var r := rules.money(_plan({"h2": _family(1, 1000000, 10000), "h1": _family(2, 1000000, 10000)}))
	assert_eq(r["stop"], "")
	assert_eq(r["need"], 172000)
	assert_eq(r["pay"], {"h1": 114666, "h2": 57334}, "i centesimi avanzati alla seconda")


func test_r11_one_family_pays_all() -> void:
	assert_eq(rules.money(_plan({"h1": _family(1, 1000000, 10000)}))["pay"], {"h1": 172000})
	assert_eq(rules.money(_plan({"h1": _family(1, 1000000, 10000)}, {"contract": 0}))["pay"], {"h1": 148000}, "senza affitto nuovo")


func test_r14_the_reserve_is_counted_after_the_help() -> void:
	assert_eq(rules.money(_plan({"h1": _family(1, 172000 + 40000, 10000)}))["stop"], "")
	assert_eq(rules.money(_plan({"h1": _family(1, 172000 + 39999, 10000)}))["stop"], "riserva")


func test_r14_one_family_cannot_and_the_other_does_not_cover() -> void:
	var r := rules.money(_plan({"h1": _family(1, 100000000, 10000), "h2": _family(1, 86000 + 39999, 10000)}))
	assert_eq(r["stop"], "riserva")
	assert_eq(r["pay"], {}, "nessuno paga")


func test_r15_weekly_books() -> void:
	assert_eq(rules.money(_plan({"h1": _family(1, 1000000, 10000)}, {"income": 37000}))["stop"], "")
	assert_eq(rules.money(_plan({"h1": _family(1, 1000000, 10000)}, {"income": 36999}))["stop"], "reddito")
	assert_eq(rules.money(_plan({"h1": _family(1, 1000000, 10000, {"income": 9000, "before": 500})}))["stop"], "chi resta")
	assert_eq(rules.money(_plan({"h1": _family(1, 1000000, 10000, {"income": 9000, "before": -1000})}))["stop"], "", "non peggiora")


func test_r15_taxes_services_doctors_and_repairs_are_in_the_weekly_books() -> void:
	var rich := {"h1": _family(1, 1000000, 10000, {"income": 60000})}
	assert_eq(rules.money(_plan(rich, {"dues": 7000, "income": 44000}))["stop"], "")
	assert_eq(rules.money(_plan(rich, {"dues": 7000, "income": 43999}))["stop"], "reddito", "manca un centesimo")
	assert_eq(rules.money(_plan({"h1": _family(1, 1000000, 10000, {"income": 17000, "dues": 7000, "before": 500})}))["stop"], "")
	assert_eq(rules.money(_plan({"h1": _family(1, 1000000, 10000, {"income": 16999, "dues": 7000, "before": 500})}))["stop"], "chi resta")


func test_r11_r14_the_help_and_the_reserve_do_not_change_with_them() -> void:
	var r := rules.money(_plan({"h1": _family(1, 172000 + 40000, 10000, {"income": 60000, "dues": 7000})}, {"dues": 7000}))
	assert_eq([r["stop"], r["need"], r["pay"]], ["", 172000, {"h1": 172000}])


func test_r16_r4_arrears_and_minors_stop() -> void:
	assert_eq(rules.money(_plan({"h1": _family(1, 1000000, 10000, {"late": true})}))["stop"], "arretrati")
	assert_eq(rules.money(_plan({"h1": _family(1, 1000000, 10000)}, {"late": true}))["stop"], "arretrati", "anche di chi ospita")
	assert_eq(rules.money(_plan({"h1": _family(1, 1000000, 10000)}, {"alone": true}))["stop"], "minorenni")


func test_r13_the_home_they_go_to_pays_first() -> void:
	var one := {"h1": _family(1, 1000000, 10000)}
	var host := {"heads": 2, "contract": 0}  # ada's home, bo goes there: 148000 needed, bo's quota 74000
	assert_eq(rules.money(_plan(one, host.merged({"own": 500000})))["pay"], {}, "basta il suo conto")
	assert_eq(rules.money(_plan(one, host.merged({"own": 100000})))["pay"], {"h1": 48000}, "solo cio' che manca")
	assert_eq(rules.money(_plan(one, host.merged({"own": 74000})))["pay"], {"h1": 74000}, "fino alla sua quota")
	var r := rules.money(_plan(one, host.merged({"own": 73999})))
	assert_eq([r["stop"], r["pay"]], ["riserva", {}], "mai piu' della sua quota")
	assert_eq(rules.money(_plan(one, host.merged({"own": -5000})))["stop"], "riserva", "un conto in rosso non aiuta")


func test_r13_two_families_towards_a_kept_home_with_some_money() -> void:
	var r := rules.money(_plan({"h1": _family(2, 1000000, 10000), "h2": _family(1, 1000000, 10000)}, {"own": 22000}))
	assert_eq(r["pay"], {"h1": 100000, "h2": 50000}, "in proporzione su cio' che manca")


# --- when (R7, R21) ---

func test_r21_the_queue() -> void:
	var q := [{"id": "c", "since": 5, "minors": false}, {"id": "b", "since": 9, "minors": true}, {"id": "a", "since": 5, "minors": false}, {"id": "d", "since": 2, "minors": false}]
	q.sort_custom(HomeLeaving.first)
	assert_eq(q.map(func(x: Dictionary) -> String: return x["id"]), ["b", "d", "a", "c"])
