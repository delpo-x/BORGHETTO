extends "res://tests/framework/test_case.gd"
## P2, step 4b: the need for lessons nobody meets (lessons.wish), how long it
## lasts, who of it a would-be tutor could serve, and the split of
## Orders.quote into quote_at. FASE_2_P2_PASSO4B_PIANO.md, section F and the
## review before the code.

const Caps := preload("res://scripts/enterprise/capabilities.gd")
const FakeTown := preload("res://tests/support/fake_town.gd")
const Drive := preload("res://tests/support/services_drive.gd")
const Lessons := preload("res://scripts/enterprise/lessons.gd")
const Founder := preload("res://scripts/enterprise/founder.gd")
const Orders := preload("res://scripts/enterprise/orders.gd")
const Registry := preload("res://scripts/enterprise/registry.gd")
const Hours := preload("res://scripts/enterprise/hours.gd")
const QuoteRef := preload("res://tests/support/quote_ref.gd")

const WOOD := "wood"
const SEW := "creativity"
const LOOK := 56

var caps: RefCounted
var town: RefCounted
var d: RefCounted


func before_each() -> void:
	Hours.off = false
	caps = Caps.new()
	caps.load_default()
	town = FakeTown.new(4, 5)
	town.now = 0
	d = Drive.new(town, caps)


func _person(id: String, skills: Dictionary, money: int = 400000, hh: String = "") -> String:
	var acc := hh if hh != "" else "hh_" + id
	if not town.money.has(acc):
		town.money[acc] = money
	town.people[id] = {"account": acc, "age": 30, "skills": skills, "busy": 0.0, "fame": 50.0}
	return id


func _school(tutor: String, skill: String) -> String:
	return d.found([{"title": "Corso", "need": "learn", "steps": [{"do": "teach", "skill": skill}]}], [[tutor, 10000, 20.0]], 0)["id"]


func _wish(skill: String) -> Dictionary:
	return d.s.get("lessons", {}).get("wish", {}).get(skill, {})


func _price(skill: String, lv: float) -> int:
	return int(Orders.quote_at(caps, town, {"title": "Lezioni", "need": "learn", "steps": [{"do": "teach", "skill": skill}]}, "", [lv], 0.0, float(caps.data["founding"]["spare"]))["price"])


## Money so that the lessons budget is `cents` (the fake reserve is 150000).
func _budget(id: String, cents: int) -> void:
	town.money[town.people[id]["account"]] = 150000 + cents


func test_no_offer_is_one_entry_renewed() -> void:
	var a := _person("a", {WOOD: 20.0})
	Lessons.decide(d.reg, d.s, caps, town, a, WOOD, 0)
	assert_eq(str(_wish(WOOD)[a]["why"]), "no_offer", "nessuna impresa: no_offer")
	for i in 9:
		town.next_week()
		Lessons.decide(d.reg, d.s, caps, town, a, WOOD, 0)
	assert_eq(_wish(WOOD).size(), 1, "dieci ricerche, una voce")
	assert_eq(int(_wish(WOOD)[a]["since"]), 0, "since resta il primo giorno")
	assert_eq(int(_wish(WOOD)[a]["last"]), 63, "last segue l'ultima ricerca")


func test_no_money_and_no_budget() -> void:
	var t := _person("t", {WOOD: 80.0})
	var fid: String = _school(t, WOOD)
	var a := _person("a", {WOOD: 20.0})
	var def: Dictionary = Registry.services_of(d.reg, d.reg["firms"][0])[0]
	var q := Orders.quote(d.s, fid, caps, town, def, "", 40.0)
	assert_true(int(q["price"]) > 0, "l'impresa ha un prezzo")
	_budget(a, int(float(q["price"]) * town.weeks()) - 1)
	Lessons.decide(d.reg, d.s, caps, town, a, WOOD, 0)
	assert_eq(str(_wish(WOOD).get(a, {}).get("why", "")), "no_money", "impresa troppo cara: no_money")
	var b := _person("b", {WOOD: 20.0})
	_budget(b, 0)
	Lessons.decide(d.reg, d.s, caps, town, b, WOOD, 0)
	assert_false(_wish(WOOD).has(b), "budget zero: nessuna domanda")


func test_offer_there_no_wish() -> void:
	var a := _person("a", {WOOD: 20.0})
	Lessons.decide(d.reg, d.s, caps, town, a, WOOD, 0)
	assert_true(_wish(WOOD).has(a), "prima nessuna offerta")
	_person("m", {WOOD: 90.0}, 0, "hh_a")  # a better relative
	Lessons.decide(d.reg, d.s, caps, town, a, WOOD, 0)
	assert_false(_wish(WOOD).has(a), "un familiare c'è: la voce sparisce")
	var b := _person("b", {WOOD: 20.0})
	Lessons.decide(d.reg, d.s, caps, town, b, WOOD, 0)
	assert_true(_wish(WOOD).has(b), "b cerca")
	_school(_person("t", {WOOD: 80.0}), WOOD)
	var id := Lessons.decide(d.reg, d.s, caps, town, b, WOOD, 0)
	assert_ne(id, "", "parte un ciclo")
	assert_false(_wish(WOOD).has(b), "ciclo: la voce sparisce")


func test_prune() -> void:
	for p in ["a", "b", "c", "e"]:
		Lessons.decide(d.reg, d.s, caps, town, _person(p, {WOOD: 20.0}), WOOD, 0)
	Lessons.decide(d.reg, d.s, caps, town, _person("f", {WOOD: 20.0}), WOOD, 0)
	town.people.erase("b")
	var wants := {"a": {"id": WOOD}, "c": {"id": SEW}, "e": {"id": WOOD}}
	Lessons.wish_prune(d.s, town, wants, LOOK)
	var left: Array = _wish(WOOD).keys()
	left.sort()
	assert_eq(left, ["a", "e"], "via chi è andato, chi ha cambiato abilità, chi non sceglie più")
	town.now = LOOK
	Lessons.wish_prune(d.s, town, wants, LOOK)
	assert_eq(_wish(WOOD).size(), 2, "56 giorni: ancora valide")
	town.now = LOOK + 1
	Lessons.wish_prune(d.s, town, wants, LOOK)
	assert_true(_wish(WOOD).is_empty(), "57 giorni senza ricerche: scadute")
	Lessons.decide(d.reg, d.s, caps, town, "a", WOOD, 0)
	assert_eq(int(_wish(WOOD)["a"]["since"]), LOOK + 1, "rinasce solo con una nuova ricerca fallita, da capo")


func test_expired_not_counted_before_prune() -> void:
	var t := _person("t", {WOOD: 80.0})
	Lessons.decide(d.reg, d.s, caps, town, _person("a", {WOOD: 20.0}), WOOD, 0)
	assert_eq(int(Lessons.demand_for(d.s, caps, town, t, WOOD, 80.0)["clients"]), 1, "valida")
	town.now = LOOK + 1
	var dm := Lessons.demand_for(d.s, caps, town, t, WOOD, 80.0)
	assert_eq([int(dm["people"]), int(dm["clients"])], [0, 0], "scaduta: non conta anche se non ancora tolta")


## 63-day advances would expire every entry before its renewal: this keeps
## that visible if time.days_per_played_day ever goes past 56.
func test_long_advance_expires_before_renewal() -> void:
	var a := _person("a", {WOOD: 20.0})
	Lessons.decide(d.reg, d.s, caps, town, a, WOOD, 0)
	town.now = 63
	Lessons.wish_prune(d.s, town, {a: {"id": WOOD}}, LOOK)
	assert_true(_wish(WOOD).is_empty(), "con avanzamenti di 63 giorni la domanda scade prima di rinnovarsi")


func test_demand_specific_by_skill() -> void:
	for i in 8:
		Lessons.decide(d.reg, d.s, caps, town, _person("w%d" % i, {WOOD: 20.0, SEW: 20.0}), WOOD, 0)
	for i in 5:
		Lessons.decide(d.reg, d.s, caps, town, _person("s%d" % i, {WOOD: 20.0, SEW: 20.0}), SEW, 0)
	var sewer := _person("x", {SEW: 80.0, WOOD: 10.0})
	var joiner := _person("y", {WOOD: 80.0, SEW: 10.0})
	var sk: Dictionary = town.people[sewer]["skills"]
	var ls := Founder.learn_scores(d.reg, d.s, caps, town, sewer, sk, Founder.ideas(sk, caps, town))
	assert_false(ls.has(WOOD), "chi cuce non vede la domanda di legno")
	assert_eq(float(ls.get(SEW, 0.0)), 5.0, "vede i 5 del cucito")
	sk = town.people[joiner]["skills"]
	ls = Founder.learn_scores(d.reg, d.s, caps, town, joiner, sk, Founder.ideas(sk, caps, town))
	assert_eq(float(ls.get(WOOD, 0.0)), 8.0, "chi lavora il legno vede gli 8")
	assert_false(ls.has(SEW), "e non il cucito")


func test_clients_level_household_and_money() -> void:
	var t := _person("t", {WOOD: 60.0})
	var price := _price(WOOD, 60.0)
	assert_true(price > 0, "il candidato ha un prezzo")
	var need := int(ceil(float(price) * town.weeks()))
	for p in ["low", "high", "fam", "poor", "ok"]:
		Lessons.decide(d.reg, d.s, caps, town, _person(p, {WOOD: 20.0}), WOOD, 0)
	town.people["high"]["skills"][WOOD] = 60.0  # as good as the candidate
	town.people["fam"]["account"] = "hh_t"
	_budget("poor", need - 1)
	_budget("ok", need)
	_budget("low", need * 10)
	var dm := Lessons.demand_for(d.s, caps, town, t, WOOD, 60.0)
	assert_eq(int(dm["people"]), 5, "cinque persone interessate")
	assert_eq(int(dm["clients"]), 2, "clienti: low e ok; non chi è bravo uguale, non la famiglia, non chi non può pagare")


## The example of the plan: the family cannot pay the firm there. A
## candidate within its budget gets the client, one above does not; no
## budget, never.
func test_example_cheaper_candidate() -> void:
	var t := _person("t", {WOOD: 60.0})
	var p := float(_price(WOOD, 60.0))
	var a := _person("a", {WOOD: 20.0})
	Lessons.wish_note(d.s, town, a, WOOD, "no_money")
	var w: float = town.weeks()
	_budget(a, int(ceil(p * w * 1.25)))
	assert_eq(int(Lessons.demand_for(d.s, caps, town, t, WOOD, 60.0)["clients"]), 1, "il candidato sta nel budget: conta 1")
	_budget(a, int(ceil(p * w * 0.8)))
	assert_eq(int(Lessons.demand_for(d.s, caps, town, t, WOOD, 60.0)["clients"]), 0, "costa più del budget: conta 0")
	_budget(a, 0)
	assert_eq(int(Lessons.demand_for(d.s, caps, town, t, WOOD, 60.0)["clients"]), 0, "nessun budget: 0")


func test_serving_counts_usable_firms_only() -> void:
	var t := _person("t", {WOOD: 80.0})
	var fid: String = _school(t, WOOD)
	assert_eq(Lessons.serving(d.reg, d.s, caps, town, WOOD), 1, "aperta, con docente, con ore: conta")
	assert_eq(Lessons.serving(d.reg, d.s, caps, town, SEW), 0, "non insegna il cucito")
	town.people[t]["age"] = 15
	assert_eq(Lessons.serving(d.reg, d.s, caps, town, WOOD), 0, "senza docente adulto non conta")
	town.people[t]["age"] = 30
	(d.s["orders"] as Array).append({"firm": fid, "left_h": 10000.0, "log": []})
	assert_eq(Lessons.serving(d.reg, d.s, caps, town, WOOD), 0, "coda piena: non può prendere allievi")
	(d.s["orders"] as Array).pop_back()
	for f: Dictionary in d.reg["firms"]:
		if f["id"] == fid:
			f["state"] = "closed"
	assert_eq(Lessons.serving(d.reg, d.s, caps, town, WOOD), 0, "chiusa: non conta")


func test_saturation_halves() -> void:
	var j := _person("j", {WOOD: 80.0})
	for i in 4:
		Lessons.decide(d.reg, d.s, caps, town, _person("w%d" % i, {WOOD: 20.0}), WOOD, 0)
	var sk: Dictionary = town.people[j]["skills"]
	var ideas := Founder.ideas(sk, caps, town)
	assert_eq(float(Founder.learn_scores(d.reg, d.s, caps, town, j, sk, ideas)[WOOD]), 4.0, "nessuna impresa")
	_school(_person("t", {WOOD: 80.0}), WOOD)
	assert_eq(float(Founder.learn_scores(d.reg, d.s, caps, town, j, sk, ideas)[WOOD]), 2.0, "un'impresa che può servire: la metà")


func test_json_round_trip() -> void:
	var t := _person("t", {WOOD: 80.0})
	for i in 3:
		Lessons.decide(d.reg, d.s, caps, town, _person("w%d" % i, {WOOD: 20.0}), WOOD, 0)
	var before := Lessons.demand_for(d.s, caps, town, t, WOOD, 80.0)
	d.s = JSON.parse_string(JSON.stringify(d.s))
	town.now = 14
	Lessons.wish_prune(d.s, town, {"w0": {"id": WOOD}, "w1": {"id": WOOD}, "w2": {"id": WOOD}}, LOOK)
	assert_eq(Lessons.demand_for(d.s, caps, town, t, WOOD, 80.0), before, "stesso conteggio dopo il salvataggio")
	var old: Dictionary = JSON.parse_string(JSON.stringify(d.s))
	(old["lessons"] as Dictionary).erase("wish")
	Lessons.wish_prune(old, town, {}, LOOK)
	assert_eq(int(Lessons.demand_for(old, caps, town, t, WOOD, 80.0)["people"]), 0, "salvataggio senza wish: nessun errore")
	assert_false(old["lessons"].has("wish"), "la pulizia non crea la chiave")


func test_founder_without_wish_uses_asks() -> void:
	var ideas := [{"title": "Lezioni", "need": "learn", "steps": [{"do": "teach", "skill": WOOD}]}]
	assert_eq(Founder.pick(ideas, {"learn": 2.0}, {}).size(), 1, "senza wish: asks come prima")
	assert_eq(Founder.pick(ideas, {"learn": 2.0}, {}, 2, {}).size(), 0, "con wish: conta solo la domanda per abilità")
	assert_eq(Founder.pick(ideas, {}, {}, 2, {WOOD: 1.0}).size(), 1, "una sola persona basta")


func test_no_money_made() -> void:
	_school(_person("t", {WOOD: 80.0}), WOOD)
	for i in 3:
		_person("w%d" % i, {WOOD: 20.0}, 150001)
	var start: int = town.total()
	var paid: int = town.paid.size()
	for i in 3:
		Lessons.decide(d.reg, d.s, caps, town, "w%d" % i, WOOD, 0)
		Lessons.demand_for(d.s, caps, town, "t", WOOD, 80.0)
	Lessons.wish_prune(d.s, town, {}, LOOK)
	assert_eq(town.total(), start, "la domanda non crea né toglie denaro")
	assert_eq(town.paid.size(), paid, "nessun pagamento")


## quote_at must give exactly what the quote of 32dca31 gave: every service
## of the proofs and of the ideas, levels, queues, hours, things.
func test_quote_at_same_as_frozen() -> void:
	var defs: Array = []
	for sk: String in [WOOD, SEW, "repair", "handiness", "communication"]:
		defs.append_array(Founder.ideas({sk: 90.0, "repair": 90.0}, caps, town))
	var proof: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/support/proof_b.json"))
	for f: Dictionary in proof["activities"]:
		defs.append_array(f["services"])
	assert_true(defs.size() > 8, "abbastanza servizi: %d" % defs.size())
	var n := 0
	var cpis := {}
	var sums := {}
	for cpi in [1.0, 1.37]:
		for def: Dictionary in defs:
			for lv in [0.0, 19.99, 20.0, 55.0, 77.3, 100.0]:
				before_each()
				town.cpi_value = cpi
				cpis[cpi] = true
				var t := _person("t", {})
				for st: Dictionary in def["steps"]:
					if st.has("skill"):
						town.people[t]["skills"][st["skill"]] = lv
				var f: Dictionary = d.found([def], [[t, 10000, 20.0]], 0)
				if f.is_empty():
					continue
				for bl in [0.0, 3.5, 40.0, 200.0]:
					if bl > 0.0:
						(d.s["orders"] as Array).append({"firm": f["id"], "left_h": bl, "log": []})
					for wh in [0.0, 1.0, 12.0, 40.0]:
						for kind in ["", "chair", "lamp", "fridge"]:
							var a: Dictionary = QuoteRef.quote(d.s, f["id"], caps, town, def, kind, wh)
							var b: Dictionary = Orders.quote(d.s, f["id"], caps, town, def, kind, wh)
							if a != b:
								assert_eq(b, a, "stesso preventivo: %s lv %s coda %s ore %s %s" % [def["title"], lv, bl, wh, kind])
							if Orders.cost(d.s, f["id"], caps, town, def, kind) != QuoteRef.cost(d.s, f["id"], caps, town, def, kind):
								assert_true(false, "stesso costo: %s %s" % [def["title"], kind])
							n += 1
							sums[cpi] = int(sums.get(cpi, 0)) + int(a["price"])
	assert_eq(cpis.keys(), [1.0, 1.37], "due livelli di prezzi")
	assert_ne(sums[1.0], sums[1.37], "il cpi cambia davvero i prezzi")
	assert_true(n > 2000, "griglia: %d casi" % n)
