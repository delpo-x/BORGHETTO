extends "res://tests/framework/test_case.gd"
## P2, step 3: lessons (scripts/enterprise/lessons.gd) in the fake town.
## Proofs 1-8, 13, 16, 22, 23 and 24 of FASE_2_P2_PROPOSTA.md, and the check
## at the end of the week («Una lezione prenotata non è una lezione fatta»).

const Caps := preload("res://scripts/enterprise/capabilities.gd")
const FakeTown := preload("res://tests/support/fake_town.gd")
const Drive := preload("res://tests/support/services_drive.gd")
const Services := preload("res://scripts/enterprise/services.gd")
const Lessons := preload("res://scripts/enterprise/lessons.gd")
const Hours := preload("res://scripts/enterprise/hours.gd")
const Crew := preload("res://scripts/enterprise/crew.gd")
const Products := preload("res://scripts/enterprise/products.gd")

const SKILL := "wood"

var caps: RefCounted
var town: RefCounted
var d: RefCounted
var tutor := "t_1"
var fid := ""


func before_each() -> void:
	Hours.off = false
	caps = Caps.new()
	caps.load_default()
	town = FakeTown.new(12, 5)
	town.now = 0
	d = Drive.new(town, caps)
	town.money["hh_t"] = 400000
	town.people[tutor] = {"account": "hh_t", "age": 45, "skills": {SKILL: 80.0}, "busy": 0.0, "fame": 60.0}


func _firm(group_max: int = 1, hours: float = 20.0) -> void:
	var def := {"title": "Corso di legno", "need": "learn", "steps": [{"do": "teach", "skill": SKILL}]}
	if group_max > 1:
		def["group_max"] = group_max
	var f: Dictionary = d.found([def], [[tutor, 10000, hours]], 0)
	assert_false(f.is_empty(), "impresa aperta")
	fid = f["id"]


func _learner(id: String, money: int = 400000, level: float = 20.0, extra: Dictionary = {}) -> String:
	var hh := "hh_" + id
	town.money[hh] = money
	town.people[id] = {"account": hh, "age": 30, "skills": {SKILL: level}, "busy": 0.0, "fame": 50.0}
	town.people[id].merge(extra, true)
	return id


## One stretch of the game: the week of the firms with the lessons in it,
## then what _skills_week does (lessons done, the rest alone).
func _week(alone: Array = []) -> void:
	town.next_week()
	Services.week(d.reg, d.s, caps, town)
	var taught: Dictionary = d.s.get("lessons", {}).get("taught", {})
	var who_all: Array = taught.keys()
	for a: String in alone:
		if not a in who_all:
			who_all.append(a)
	who_all.sort()
	for who: String in who_all:
		Lessons.study(d.s, town, who, SKILL, town.weeks(), 3.0, "practice")


func _cycle(who: String) -> String:
	var way := Lessons.choose(d.reg, d.s, caps, town, who, SKILL)
	assert_eq(str(way.get("way", "")), "firm", "%s sceglie l'insegnante: %s" % [who, way])
	return Lessons.start(d.s, caps, town, who, SKILL, way)


func _c(id: String) -> Dictionary:
	return d.s["lessons"]["cycles"][id]


## 1 and 6: with lessons, paid, faster than alone; the gain follows the hours.
func test_lessons_teach_faster_than_alone() -> void:
	_firm()
	var a := _learner("a")
	var b := _learner("b")
	var start: int = town.total()
	var cyc := _cycle(a)
	for i in 9:
		_week([b])
	assert_eq(town.total(), start, "nessun soldo creato o perso")
	var c := _c(cyc)
	assert_eq(c["state"], "done", "ciclo finito: %s" % c["why"])
	assert_eq(float(c["h_done"]), 16.0, "otto settimane da due ore")
	assert_true(int(c["spent"]) > 0, "ha pagato")
	assert_eq(int(town.balance("hh_a")), 400000 - int(c["spent"]), "pagato quello che ha fatto")
	assert_true(town.skill(a, SKILL) > town.skill(b, SKILL), "con le lezioni %.2f, da solo %.2f" % [town.skill(a, SKILL), town.skill(b, SKILL)])
	var row: Dictionary = d.s["lessons"]["record"][a].filter(func(r: Dictionary) -> bool: return r["way"] == "firm")[0]
	assert_eq(float(row["hours"]), 16.0, "il registro della formazione ha le ore fatte")
	assert_true(float(row["to"]) > float(row["from"]), "livello più alto alla fine")
	assert_eq(int(row["spent"]), int(c["spent"]), "e la spesa")


## 2: under the reserve, alone and for free.
func test_under_reserve_learns_alone() -> void:
	_firm()
	var a := _learner("a", 100000)
	assert_eq(str(Lessons.choose(d.reg, d.s, caps, town, a, SKILL)["way"]), "self", "sotto la riserva: da solo")
	assert_eq(Lessons.start(d.s, caps, town, a, SKILL, {"way": "self"}), "", "nessun ciclo da solo")
	var before: int = town.balance("hh_a")
	_week([a])
	assert_eq(town.balance("hh_a"), before, "non paga niente")


## 3: a tutor with no free time teaches nothing.
func test_tutor_without_time() -> void:
	_firm()
	var a := _learner("a")
	var cyc := _cycle(a)
	town.people[tutor]["out"] = [[-1, 7 * 60, 22 * 60]]
	_week()
	assert_eq(_c(cyc)["state"], "stopped", "ciclo fermo")
	assert_eq(_c(cyc)["why"], "tutor_time", "per il tempo dell'insegnante")
	assert_eq(float(_c(cyc)["h_done"]), 0.0, "nessuna lezione")


## 4: a good tutor nobody knows still finds some learners.
func test_unknown_tutor_finds_learners() -> void:
	_firm()
	var n := 0
	for i in 8:
		var who := _learner("u%d" % i, 300000 + i * 20000, 10.0 + i * 3.0)
		assert_eq(Lessons.trust(d.s, town, who, tutor), 0.0, "sconosciuto: fiducia neutra")
		if str(Lessons.choose(d.reg, d.s, caps, town, who, SKILL).get("way", "")) == "firm":
			n += 1
	assert_true(n > 0, "%d allievi su 8" % n)


## 5: much asked for, never more hours than the firm has from the tutor.
func test_busy_tutor_never_over() -> void:
	_firm(1, 6.0)
	var cycles: Array = []
	for i in 6:
		cycles.append(_cycle(_learner("m%d" % i)))
	_week()
	var booked := 0
	for id: String in cycles:
		if (_c(id)["weeks"] as Dictionary).size() > 0:
			booked += 1
	assert_eq(booked, 3, "6 ore: tre lezioni da due, non sei")
	var used: Dictionary = d.s["firms"][fid].get("used", {})
	assert_true(float(used.get(tutor, 0.0)) <= 6.0 * town.weeks(), "ore dell'insegnante %s" % used)


## 7 and 8: lessons hire nobody and open nothing; D-180 decides as always.
func test_no_automatic_jobs_or_firms() -> void:
	_firm()
	var a := _learner("a", 400000, 40.0)
	var firms: int = d.reg["firms"].size()
	_cycle(a)
	for i in 9:
		_week()
	assert_false(a in Crew.ids(d.s, fid), "nessun posto regalato")
	assert_eq(d.reg["firms"].size(), firms, "nessuna impresa aperta per l'allievo")


## 16: two hours of lesson and one alone, never five; a missed lesson leaves
## three alone.
func test_three_hours_a_week_at_most() -> void:
	var a := _learner("a")
	Lessons.taught(d.s, a, SKILL, {"source": "mentor", "hours": 2.0, "by": 80.0, "way": "firm", "tutor": tutor, "firm": "f", "spent": 100})
	var calls := Lessons.study(d.s, town, a, SKILL, 1.0, 3.0, "practice")
	assert_eq(calls, [["mentor", 2.0, 80.0], ["practice", 1.0, 100.0]], "2 ore di lezione e 1 da solo")
	assert_eq(Lessons.study(d.s, town, a, SKILL, 1.0, 3.0, "practice"), [["practice", 3.0, 100.0]], "senza lezione: 3 da solo")
	Lessons.taught(d.s, a, SKILL, {"source": "mentor", "hours": 5.0, "by": 80.0, "way": "firm", "tutor": tutor, "firm": "f", "spent": 0})
	assert_eq(Lessons.study(d.s, town, a, SKILL, 1.0, 3.0, "practice"), [["mentor", 3.0, 80.0]], "mai più di 3")
	Lessons.taught(d.s, a, SKILL, {"source": "mentor", "hours": 4.0, "by": 80.0, "way": "firm", "tutor": tutor, "firm": "f", "spent": 0})
	assert_eq(Lessons.study(d.s, town, a, SKILL, 2.0, 3.0, "practice"), [["mentor", 4.0, 80.0], ["practice", 2.0, 100.0]], "due settimane: 6 ore")


## 22: no occasional lesson of a skill while a cycle of it is open.
func test_no_occasional_lesson_in_a_cycle() -> void:
	_firm()
	var a := _learner("a")
	var b := _learner("b")
	_cycle(a)
	town.next_week()
	Services.week(d.reg, d.s, caps, town)
	assert_ne(Services.want(d.reg, d.s, caps, town, "hh_a", a, "learn")["by"], "firm", "con un ciclo aperto no")
	assert_eq(Services.want(d.reg, d.s, caps, town, "hh_b", b, "learn")["by"], "firm", "senza ciclo sì")


## 23: four in a group: each pays group_share, the firm gets the sum, the
## tutor's hours count once.
func test_group_of_four() -> void:
	_firm(4)
	var cycles: Array = []
	for i in 4:
		cycles.append(_cycle(_learner("g%d" % i)))
	var start: int = town.total()
	var firm_before: int = town.balance(fid)
	_week()
	var wk_start := str(Hours.weeks(d.s)[0]["start"])
	var price := int(_c(cycles[0])["price"])
	for id: String in cycles:
		var w: Dictionary = _c(id)["weeks"][wk_start]
		assert_eq(int(w["n"]), 4, "lezione di gruppo")
		assert_eq(int(w["share"]), int(price * 0.5), "ognuno paga metà del prezzo")
	assert_eq(float(d.s["firms"][fid]["used"][tutor]), 2.0 * town.weeks(), "l'insegnante usa due ore a settimana, una volta sola")
	_week()
	assert_eq(town.total(), start, "nessun soldo creato o perso")
	var paid := 0
	for id: String in cycles:
		paid += int(_c(id)["spent"])
	assert_eq(town.balance(fid) - firm_before, paid, "l'impresa incassa la somma delle quote")
	assert_eq(paid, 4 * int(price * 0.5) * int(town.weeks()), "quattro quote")
	var lessons: Array = town.learned.filter(func(x: Array) -> bool: return str(x[0]).begins_with("g") and x[3] != "practice")
	assert_false(lessons.is_empty(), "gli allievi hanno imparato")
	assert_true(lessons.all(func(x: Array) -> bool: return x[3] == "course"), "in gruppo si impara con course")


## 24: what the household spent on products leaves nothing for lessons: the
## firm's way is not even open any more. Whatever the weights.
func test_budget_shared_with_products() -> void:
	_firm()
	var pr := Products.new()
	pr.load_default()
	caps.products = pr
	var a := _learner("a")
	var has_firm := func() -> bool: return Lessons.ways(d.reg, d.s, caps, town, a, SKILL).any(func(w: Dictionary) -> bool: return w["way"] == "firm")
	assert_true(has_firm.call(), "con il bilancio libero l'insegnante è una via")
	d.s["spent"] = {"hh_a": [[town.day(), 10000000]]}
	assert_eq(Lessons.budget(d.s, caps, town, "hh_a"), 0, "quota dell'anno spesa")
	assert_false(has_firm.call(), "niente lezioni oltre la quota")
	assert_eq(str(Lessons.choose(d.reg, d.s, caps, town, a, SKILL)["way"]), "self", "resta lo studio da solo")
	caps.products = null


## A booked lesson is done only if both were there for the whole stretch and
## the learner can pay; otherwise missed: no money, no learning.
func test_booked_is_not_done() -> void:
	_firm()
	var a := _learner("a")
	var b := _learner("b")
	var ca := _cycle(a)
	var cb := _cycle(b)
	_week()
	var wk: Dictionary = Hours.weeks(d.s)[0]
	var ws := str(wk["start"])
	var ba: Dictionary = Hours.booking(d.s, _c(ca)["weeks"][ws]["book"])["b"]
	town.people[a]["out"] = [[int(wk["start"]) + int(ba["day"]), int(ba["from"]) + 60, int(ba["from"]) + 90]]  # gone for half an hour of it
	town.money["hh_b"] = 0  # cannot pay any more
	var start: int = town.total()
	_week()
	assert_eq(_c(ca)["weeks"][ws]["state"], "missed", "non c'era per tutta la lezione")
	assert_eq(int(_c(ca)["spent"]), 0, "niente pagato")
	assert_eq(_c(cb)["weeks"][ws]["state"], "missed", "non può pagare")
	assert_eq(_c(cb)["why"], "no_money", "il ciclo si ferma")
	assert_eq(int(_c(cb)["spent"]), 0, "niente pagato")
	assert_eq(town.total(), start, "nessun soldo creato o perso")
	assert_true(town.learned.filter(func(x: Array) -> bool: return x[0] in [a, b] and x[3] == "mentor").is_empty(), "nessuna lezione imparata")


## A slot taken by another booking makes the lesson missed.
func test_slot_taken_is_missed() -> void:
	_firm()
	var a := _learner("a")
	var ca := _cycle(a)
	_week()
	var wk: Dictionary = Hours.weeks(d.s)[0]
	var ws := str(wk["start"])
	var ba: Dictionary = Hours.booking(d.s, _c(ca)["weeks"][ws]["book"])["b"]
	wk["slots"][a]["%d:%d" % [int(ba["day"]), Hours.slot_of(int(ba["from"]))]] = "b999"
	_week()
	assert_eq(_c(ca)["weeks"][ws]["state"], "missed", "la fascia non è più sua")
	assert_eq(int(_c(ca)["spent"]), 0, "niente pagato")


## 13: no money, hours or presence out of nothing over many weeks, with
## lessons running; nobody over the cap.
func test_nothing_from_nothing() -> void:
	_firm(4)
	for i in 6:
		_cycle(_learner("n%d" % i, 250000 + i * 50000))
	var start: int = town.total()
	for i in 10:
		_week()
		assert_eq(town.total(), start, "settimana %d: soldi conservati" % i)
		for wk: Dictionary in Hours.weeks(d.s):
			for who: String in wk["load"]:
				assert_true(Hours.total_room(d.s, wk, who, float(caps.data["hours_cap"]), town) >= 0.0, "%s sotto il tetto" % who)
	var done := 0.0
	for c: Dictionary in d.s["lessons"]["cycles"].values():
		done += float(c["h_done"])
	var learnt := 0.0
	for x: Array in town.learned:
		if x[3] in ["mentor", "course"]:
			learnt += float(x[2])
	assert_true(done > 0.0, "lezioni fatte")
	assert_true(learnt <= done + 0.001, "si impara solo dalle ore fatte: %.2f su %.2f" % [learnt, done])


## The tutor's hours, booked with the session: a session done keeps them, a
## session missed gives them back to the firm. Read right after the check at
## the end of the week, before the manager starts the next one.
func _settle_next() -> float:
	town.next_week()
	Lessons.settle(d.reg, d.s, caps, town)
	return float(d.s["firms"][fid].get("used", {}).get(tutor, 0.0))


func _booked(cycles: Array) -> Dictionary:
	var wk: Dictionary = Hours.weeks(d.s)[0]
	return Hours.booking(d.s, _c(cycles[0])["weeks"][str(wk["start"])]["book"])["b"]


func test_tutor_hours_kept_when_done() -> void:
	_firm()
	var ca := _cycle(_learner("a"))
	_week()
	assert_eq(float(d.s["firms"][fid]["used"][tutor]), 2.0, "prenotate")
	assert_eq(_settle_next(), 2.0, "lezione fatta: le ore restano usate")
	assert_eq(float(_c(ca)["h_done"]), 2.0, "fatta")


func test_tutor_hours_released_when_tutor_away() -> void:
	_firm()
	var ca := _cycle(_learner("a"))
	_week()
	var wk: Dictionary = Hours.weeks(d.s)[0]
	var b := _booked([ca])
	town.people[tutor]["out"] = [[int(wk["start"]) + int(b["day"]), int(b["from"]), int(b["to"])]]
	assert_eq(float(d.s["firms"][fid]["used"][tutor]), 2.0, "prima del saldo: due ore prenotate")
	assert_eq(_settle_next(), 0.0, "l'insegnante non c'era: ore restituite")
	assert_eq(_c(ca)["why"], "tutor_away", "ciclo fermo")


func test_tutor_hours_released_when_no_learner_comes() -> void:
	_firm()
	var ca := _cycle(_learner("a"))
	_week()
	var wk: Dictionary = Hours.weeks(d.s)[0]
	var b := _booked([ca])
	town.people["a"]["out"] = [[int(wk["start"]) + int(b["day"]), int(b["from"]), int(b["to"])]]
	assert_eq(float(d.s["firms"][fid]["used"][tutor]), 2.0, "prima del saldo: due ore prenotate")
	assert_eq(_settle_next(), 0.0, "l'allievo non c'era: ore restituite")


func test_group_all_missing_releases_tutor_once() -> void:
	_firm(4)
	var cycles: Array = []
	for i in 4:
		cycles.append(_cycle(_learner("g%d" % i)))
	_week()
	var wk: Dictionary = Hours.weeks(d.s)[0]
	var b := _booked(cycles)
	assert_eq(float(d.s["firms"][fid]["used"][tutor]), 2.0, "una sessione di gruppo: due ore una volta")
	for i in 4:
		town.people["g%d" % i]["out"] = [[int(wk["start"]) + int(b["day"]), int(b["from"]), int(b["to"])]]
	assert_eq(_settle_next(), 0.0, "nessuno è venuto: ore restituite, una volta")
	for id: String in cycles:
		assert_eq(_c(id)["weeks"][str(wk["start"])]["state"], "missed", "mancata")


func test_group_partly_missing_keeps_tutor_hours() -> void:
	_firm(4)
	var cycles: Array = []
	for i in 4:
		cycles.append(_cycle(_learner("g%d" % i)))
	_week()
	var wk: Dictionary = Hours.weeks(d.s)[0]
	var b := _booked(cycles)
	town.people["g0"]["out"] = [[int(wk["start"]) + int(b["day"]), int(b["from"]), int(b["to"])]]
	assert_eq(_settle_next(), 2.0, "la lezione si è tenuta per tre: le ore restano")
