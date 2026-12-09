extends "res://tests/framework/test_case.gd"
## P2, step 4: the week of study (Lessons.close), sessions left behind when
## the economy stops, the cap of 3 hours a skill a week, one call a source a
## week, and the decisions on cycles. Tests 1-13 of FASE_2_P2_PASSO4_PIANO.md.

const Caps := preload("res://scripts/enterprise/capabilities.gd")
const FakeTown := preload("res://tests/support/fake_town.gd")
const Drive := preload("res://tests/support/services_drive.gd")
const Services := preload("res://scripts/enterprise/services.gd")
const Lessons := preload("res://scripts/enterprise/lessons.gd")
const Hours := preload("res://scripts/enterprise/hours.gd")

const SKILL := "wood"
const PRACTICE := {"id": SKILL, "way": "practice", "by": 100.0}

var caps: RefCounted
var town: RefCounted
var d: RefCounted
var tutor := "t_1"
var fid := ""
var calls: Array = []  # every call of every close in the test


func before_each() -> void:
	Hours.off = false
	caps = Caps.new()
	caps.load_default()
	town = FakeTown.new(12, 5)
	town.now = 0
	d = Drive.new(town, caps)
	calls = []
	town.money["hh_t"] = 400000
	town.people[tutor] = {"account": "hh_t", "age": 45, "skills": {SKILL: 80.0}, "busy": 0.0, "fame": 60.0}


func _firm() -> void:
	var f: Dictionary = d.found([{"title": "Corso di legno", "need": "learn", "steps": [{"do": "teach", "skill": SKILL}]}], [[tutor, 10000, 20.0]], 0)
	fid = f["id"]


func _learner(id: String, money: int = 400000, level: float = 20.0) -> String:
	town.money["hh_" + id] = money
	town.people[id] = {"account": "hh_" + id, "age": 30, "skills": {SKILL: level}, "busy": 0.0, "fame": 50.0}
	return id


func _cycle(who: String) -> String:
	var way := Lessons.choose(d.reg, d.s, caps, town, who, SKILL)
	assert_eq(str(way.get("way", "")), "firm", "sceglie l'impresa: %s" % [way])
	return Lessons.start(d.s, caps, town, who, SKILL, way)


func _c(id: String) -> Dictionary:
	return d.s["lessons"]["cycles"][id]


## One stretch of seven days; without economy Services.week does not run,
## the week of study does (as in world.gd).
func _tick(who: Array, economy: bool = true) -> Array:
	town.next_week()
	if economy:
		Services.week(d.reg, d.s, caps, town)
	var wants := {}
	for w: String in who:
		wants[w] = PRACTICE
	var out := Lessons.close(d.s, town, town.date() - 7, 7, wants, 3.0)
	calls.append_array(out)
	return out


## The cap and the one call: for each person, skill and week, never more
## than 3 hours, never two calls of the same source.
func _cap_ok() -> void:
	var sum := {}
	var seen := {}
	for c: Array in calls:
		var k := "%s|%s|%d" % [c[0], c[2], int(c[1])]
		sum[k] = float(sum.get(k, 0.0)) + float(c[4])
		var ks := k + "|" + str(c[3])
		assert_false(seen.has(ks), "una sola chiamata per fonte e settimana: %s" % [c])
		seen[ks] = true
	for k: String in sum:
		assert_true(float(sum[k]) <= 3.0 + 0.0001, "mai oltre 3 ore: %s %.3f" % [k, sum[k]])


func _of(out: Array, who: String, src: String) -> float:
	return out.filter(func(c: Array) -> bool: return c[0] == who and c[3] == src).reduce(func(a: float, c: Array) -> float: return a + float(c[4]), 0.0)


func _lesson_pays() -> int:
	return town.paid.filter(func(p: Array) -> bool: return str(p[4]).begins_with("lezione")).size()


## 1 and 12: a week with no Services.week, then normal ones. The register
## books the week of the tick: booked at 7, settled and studied at 14.
func test_one_week_without_economy() -> void:
	_firm()
	var a := _learner("a")
	var ca := _cycle(a)
	var start: int = town.total()
	_tick([a])  # day 7: books the week 7
	assert_eq(_tick([a]), [[a, 7, SKILL, "mentor", 2.0, 80.0], [a, 7, SKILL, "practice", 1.0, 100.0]], "day 14: settimana 7 fatta e studiata; prenota la 14")
	var out := _tick([a], false)  # day 21: the week 14 is over and studied without its lesson
	assert_eq(out, [[a, 14, SKILL, "practice", 3.0, 100.0]], "la settimana si chiude lo stesso: 3 ore da solo")
	assert_true(Lessons.studied(d.s, 14), "segnata come studiata")
	out = _tick([a])  # day 28: the session of the week 14 is late
	assert_eq(_c(ca)["weeks"]["14"]["state"], "cancelled_late", "sessione arretrata annullata")
	assert_eq(out, [[a, 21, SKILL, "practice", 3.0, 100.0]], "nessuna ora in più, né per la 14 né per la 21")
	assert_eq(int(_c(ca)["weeks_left"]), 7, "il ciclo perde una sola settimana")
	assert_eq(_c(ca)["state"], "open", "nessuna colpa: il ciclo continua")
	assert_eq(_lesson_pays(), 1, "nessun pagamento arretrato")
	out = _tick([a])  # day 35: the week 28 is settled as always
	assert_eq(_c(ca)["weeks"]["28"]["state"], "done", "si riprende normalmente")
	assert_eq(out, [[a, 28, SKILL, "mentor", 2.0, 80.0], [a, 28, SKILL, "practice", 1.0, 100.0]], "2 + 1")
	assert_eq(_lesson_pays(), 2, "un pagamento per sessione fatta")
	assert_eq(int(_c(ca)["weeks_left"]), 6, "due settimane fatte")
	assert_eq(town.total(), start, "nessun soldo creato o perso")
	_cap_ok()


## 2: two and three weeks in a row without Services.week.
func test_weeks_in_a_row_without_economy() -> void:
	for n in [2, 3]:
		before_each()
		_firm()
		var a := _learner("a")
		var ca := _cycle(a)
		_tick([a])
		_tick([a])
		for i in n:
			assert_eq(_tick([a], false), [[a, 7 + 7 * (i + 1), SKILL, "practice", 3.0, 100.0]], "%d: ogni settimana ferma si chiude da sola" % n)
		_tick([a])
		assert_eq(_c(ca)["weeks"]["14"]["state"], "cancelled_late", "%d: la sessione arretrata annullata" % n)
		assert_eq((_c(ca)["weeks"] as Dictionary).values().filter(func(w: Dictionary) -> bool: return w["state"] == "cancelled_late").size(), 1, "%d: una volta sola" % n)
		assert_eq(_lesson_pays(), 1, "%d: nessun pagamento arretrato" % n)
		assert_eq(float(_c(ca)["h_done"]), 2.0, "%d: solo la lezione della settimana 7" % n)
		assert_eq(calls.filter(func(c: Array) -> bool: return c[3] == "mentor").size(), 1, "%d: nessuna lezione arretrata imparata" % n)
		for wk: Dictionary in Hours.weeks(d.s):  # no slot left behind in the weeks after
			assert_true(int(wk["start"]) > 14, "%d: la settimana 14 non c'è più" % n)
			for who: String in wk["slots"]:
				for k: String in wk["slots"][who]:
					assert_true((wk["books"] as Dictionary).has(str(wk["slots"][who][k])), "%d: fascia della settimana %d senza prenotazione" % [n, int(wk["start"])])
		_tick([a])
		assert_eq(_lesson_pays(), 2, "%d: le lezioni riprendono" % n)
		_cap_ok()


## 3: the economy comes back with several sessions left behind, then normal ones.
func test_restart_with_backlog() -> void:
	_firm()
	var a := _learner("a")
	var b := _learner("b")
	var ca := _cycle(a)
	var cb := _cycle(b)
	_tick([a, b])
	_tick([a, b])
	var paid := _lesson_pays()
	_tick([a, b], false)
	var out := _tick([a, b])
	for c: String in [ca, cb]:
		assert_eq(_c(c)["weeks"]["14"]["state"], "cancelled_late", "arretrata")
	assert_eq(_lesson_pays(), paid, "nessun pagamento per le arretrate")
	assert_true(out.filter(func(c: Array) -> bool: return c[3] in ["mentor", "course"]).is_empty(), "nessuna lezione arretrata imparata")
	out = _tick([a, b])
	var done := [ca, cb].filter(func(c: String) -> bool: return _c(c)["weeks"].get("28", {}).get("state", "") == "done")
	assert_true(done.size() > 0, "le lezioni riprendono")
	assert_eq(_lesson_pays(), paid + done.size(), "un pagamento per sessione fatta")
	for who: String in [a, b]:
		assert_true(out.filter(func(c: Array) -> bool: return c[0] == who and c[3] in ["mentor", "course"]).size() <= 1, "una sola scrittura per settimana")
	assert_false(d.s["lessons"]["taught"].has(a) or d.s["lessons"]["taught"].has(b), "nulla resta da imparare due volte")
	_cap_ok()


## 4: settling the same week twice changes nothing the second time.
func test_settle_twice() -> void:
	_firm()
	var a := _learner("a")
	_cycle(a)
	_tick([a])
	town.next_week()
	town.next_week()  # day 21: the week 14 is over
	Lessons.settle(d.reg, d.s, caps, town)
	var money: Dictionary = town.money.duplicate()
	var taught: Dictionary = d.s["lessons"]["taught"].duplicate(true)
	var used := float(d.s["firms"][fid]["used"].get(tutor, 0.0))
	Lessons.settle(d.reg, d.s, caps, town)
	assert_eq(town.money, money, "nessun secondo pagamento")
	assert_eq(d.s["lessons"]["taught"], taught, "nessuna seconda ora")
	assert_eq(float(d.s["firms"][fid]["used"].get(tutor, 0.0)), used, "ore del docente invariate")


## 5: the cap holds for every week of a long run with stops and restarts.
func test_cap_during_recovery() -> void:
	_firm()
	var a := _learner("a")
	var b := _learner("b", 400000, 50.0)
	_cycle(a)
	_cycle(b)
	for i in 14:
		_tick([a, b], i % 4 != 2)
	_cap_ok()
	var t: Dictionary = d.s["lessons"]["tally"]
	assert_true(float(t["max_h"]) <= 3.0 + 0.0001, "registro: mai oltre 3 ore")


## 6: hours done and not yet studied survive the end of the cycle.
func test_hours_survive_the_cycle() -> void:
	_firm()
	var a := _learner("a")
	var ca := _cycle(a)
	Lessons.taught(d.s, a, SKILL, {"source": "mentor", "hours": 2.0, "week": 0, "by": 80.0, "way": "firm", "tutor": tutor, "firm": fid, "spent": 100})
	Lessons.stop(d.s, ca, "no_money", town)
	calls = Lessons.close(d.s, town, 0, 7, {}, 3.0)
	assert_eq(calls, [[a, 0, SKILL, "mentor", 2.0, 80.0]], "applicate una volta, anche a ciclo fermo")
	assert_eq(Lessons.close(d.s, town, 7, 7, {}, 3.0), [], "e non di nuovo")


## 7: booked, never settled: nothing grows.
func test_booked_teaches_nothing() -> void:
	_firm()
	var a := _learner("a")
	_cycle(a)
	_tick([])
	var before: float = town.skill(a, SKILL)
	for i in 4:
		_tick([], false)
	assert_eq(town.skill(a, SKILL), before, "prenotare non insegna")
	assert_true(calls.is_empty(), "nessuna chiamata")


## 8: fourteen days, lessons not even between the weeks.
func test_fourteen_days_uneven() -> void:
	var a := _learner("a")
	Lessons.taught(d.s, a, SKILL, {"source": "mentor", "hours": 2.0, "week": 0, "by": 80.0, "way": "firm", "tutor": tutor, "firm": "f", "spent": 0})
	Lessons.taught(d.s, a, SKILL, {"source": "mentor", "hours": 2.0, "week": 0, "by": 80.0, "way": "firm", "tutor": tutor, "firm": "f", "spent": 0})
	calls = Lessons.close(d.s, town, 0, 14, {a: PRACTICE}, 3.0)
	assert_eq(calls, [[a, 0, SKILL, "mentor", 3.0, 80.0], [a, 7, SKILL, "practice", 3.0, 100.0]], "W1 3 di lezione, W2 3 da solo, mai 4 in W1")
	assert_eq(float(d.s["lessons"]["tally"]["lost_h"]), 1.0, "l'ora oltre il tetto si scarta")
	before_each()
	Lessons.taught(d.s, a, SKILL, {"source": "mentor", "hours": 2.0, "week": 0, "by": 80.0, "way": "firm", "tutor": tutor, "firm": "f", "spent": 0})
	Lessons.taught(d.s, a, SKILL, {"source": "mentor", "hours": 2.0, "week": 7, "by": 80.0, "way": "firm", "tutor": tutor, "firm": "f", "spent": 0})
	_learner("a")
	calls = Lessons.close(d.s, town, 0, 14, {a: PRACTICE}, 3.0)
	assert_eq(calls, [[a, 0, SKILL, "mentor", 2.0, 80.0], [a, 0, SKILL, "practice", 1.0, 100.0], [a, 7, SKILL, "mentor", 2.0, 80.0], [a, 7, SKILL, "practice", 1.0, 100.0]], "2 + 1 in ogni settimana")
	_cap_ok()


## 9: fourteen days from a Thursday: the week in course is closed whole, the
## next stays open; only the first week of the town has a lower cap.
func test_fourteen_days_not_on_monday() -> void:
	var a := _learner("a")
	calls = Lessons.close(d.s, town, 3, 14, {a: PRACTICE}, 3.0)
	assert_eq(calls.size(), 2, "chiude le settimane 0 e 7")
	assert_true(absf(float(calls[0][4]) - 3.0 * 4.0 / 7.0) < 0.0001, "prima settimana del paese: 4 giorni")
	assert_eq(float(calls[1][4]), 3.0, "settimana intera")
	assert_eq(int(d.s["lessons"]["days"]["14"]), 3, "la settimana 14 resta aperta, 3 giorni")
	var more := Lessons.close(d.s, town, 17, 14, {a: PRACTICE}, 3.0)
	assert_eq(more, [[a, 14, SKILL, "practice", 3.0, 100.0], [a, 21, SKILL, "practice", 3.0, 100.0]], "poi tutte intere")


## 10: a save in the middle: one week studied, one not.
func test_save_between_weeks() -> void:
	var a := _learner("a")
	Lessons.close(d.s, town, 0, 7, {}, 3.0)  # the week 0 is studied
	Lessons.taught(d.s, a, SKILL, {"source": "mentor", "hours": 2.0, "week": 0, "by": 80.0, "way": "firm", "tutor": tutor, "firm": "f", "spent": 100})
	Lessons.taught(d.s, a, SKILL, {"source": "mentor", "hours": 2.0, "week": 7, "by": 80.0, "way": "firm", "tutor": tutor, "firm": "f", "spent": 100})
	Lessons.taught(d.s, a, SKILL, {"source": "mentor", "hours": 1.0, "by": 80.0, "way": "firm", "tutor": tutor, "firm": "f", "spent": 0})  # no week: before step 4
	d.s = JSON.parse_string(JSON.stringify(d.s))
	calls = Lessons.close(d.s, town, 7, 7, {a: PRACTICE}, 3.0)
	assert_eq(calls, [[a, 7, SKILL, "mentor", 2.0, 80.0], [a, 7, SKILL, "practice", 1.0, 100.0]], "solo la settimana non studiata")
	assert_eq(float(d.s["lessons"]["tally"]["stale_h"]), 3.0, "scartate e contate: 2 già studiate, 1 senza settimana")
	assert_false(d.s["lessons"]["taught"].has(a), "nulla resta")


## 11: one week in three stretches (3, 2, 2 days), with a save between.
func test_one_week_three_stretches() -> void:
	for lesson in [true, false]:
		before_each()
		var a := _learner("a")
		assert_eq(Lessons.close(d.s, town, 0, 3, {a: PRACTICE}, 3.0), [], "primo tratto: nessuna chiamata")
		assert_eq(Lessons.close(d.s, town, 3, 2, {a: PRACTICE}, 3.0), [], "secondo tratto: nessuna chiamata")
		assert_eq(town.skill(a, SKILL), 20.0, "nessuna crescita a metà settimana")
		d.s = JSON.parse_string(JSON.stringify(d.s))
		if lesson:  # settled when the week is over, before its study
			Lessons.taught(d.s, a, SKILL, {"source": "mentor", "hours": 2.0, "week": 0, "by": 80.0, "way": "firm", "tutor": tutor, "firm": "f", "spent": 100})
		calls = Lessons.close(d.s, town, 5, 2, {a: PRACTICE}, 3.0)
		if lesson:
			assert_eq(calls, [[a, 0, SKILL, "mentor", 2.0, 80.0], [a, 0, SKILL, "practice", 1.0, 100.0]], "3 ore esatte alla chiusura")
		else:
			assert_eq(calls, [[a, 0, SKILL, "practice", 3.0, 100.0]], "lezione saltata: 3 da solo in una chiamata")
		assert_false(d.s["lessons"]["taught"].has(a), "taught vuoto")
		_cap_ok()


## 13: a lesson of a firm and a relative, both mentor: one call, the lower level.
func test_mentor_joined() -> void:
	var a := _learner("a", 400000, 30.0)
	var fam := {a: {"id": SKILL, "way": "mentor", "by": 60.0}}
	Lessons.taught(d.s, a, SKILL, {"source": "mentor", "hours": 2.0, "week": 0, "by": 80.0, "way": "firm", "tutor": tutor, "firm": "f", "spent": 100})
	calls = Lessons.close(d.s, town, 0, 7, fam, 3.0)
	assert_eq(calls, [[a, 0, SKILL, "mentor", 3.0, 60.0]], "una sola chiamata mentor, 3 ore, livello 60")
	assert_true(town.skill(a, SKILL) <= 60.0, "mai oltre il familiare")
	Lessons.taught(d.s, a, SKILL, {"source": "course", "hours": 2.0, "week": 7, "by": 80.0, "way": "firm", "tutor": tutor, "firm": "f", "spent": 100})
	assert_eq(Lessons.close(d.s, town, 7, 7, fam, 3.0), [[a, 7, SKILL, "course", 2.0, 80.0], [a, 7, SKILL, "mentor", 1.0, 60.0]], "gruppo e familiare: due chiamate")


## A2: a cycle starts only from a decision with a firm; a complete cycle
## asks once whether to renew; a refusal or a stop pauses until the year changes.
func test_decide_start_and_renew() -> void:
	_firm()
	var a := _learner("a")
	var c1 := Lessons.decide(d.reg, d.s, caps, town, a, SKILL, 0)
	assert_ne(c1, "", "parte un ciclo con l'impresa")
	assert_eq(Lessons.decide(d.reg, d.s, caps, town, a, SKILL, 0), "", "uno solo alla volta")
	for i in 10:
		_tick([a])
	assert_eq(_c(c1)["state"], "done", "concluso: %s" % _c(c1)["why"])
	var c2 := Lessons.decide(d.reg, d.s, caps, town, a, SKILL, 0)
	assert_ne(c2, "", "rinnovo deciso")
	assert_eq(str(_c(c2).get("renew_of", "")), c1, "segnato come rinnovo")
	assert_eq(_c(c2)["weeks"], {}, "un ciclo nuovo")
	for i in 10:
		_tick([a])
	town.money["hh_a"] = 0  # the firm costs too much now: back to studying alone
	assert_eq(Lessons.decide(d.reg, d.s, caps, town, a, SKILL, 0), "", "rinuncia")
	town.money["hh_a"] = 400000
	assert_eq(Lessons.decide(d.reg, d.s, caps, town, a, SKILL, 0), "", "non ci ripensa nello stesso anno")
	var c3 := Lessons.decide(d.reg, d.s, caps, town, a, SKILL, 1)
	assert_ne(c3, "", "all'anno nuovo può decidere di nuovo")
	assert_false(_c(c3).has("renew_of"), "non è un rinnovo")


func test_decide_after_stop_and_player() -> void:
	_firm()
	var a := _learner("a")
	var c1 := Lessons.decide(d.reg, d.s, caps, town, a, SKILL, 0)
	Lessons.stop(d.s, c1, "tutor_away", town)
	assert_eq(Lessons.decide(d.reg, d.s, caps, town, a, SKILL, 0), "", "interrotto: niente ciclo nuovo nello stesso anno")
	assert_ne(Lessons.decide(d.reg, d.s, caps, town, a, SKILL, 1), "", "all'anno nuovo sì")
	var p := _learner("p")
	town.me = p
	assert_eq(Lessons.decide(d.reg, d.s, caps, town, p, SKILL, 0), "", "il giocatore non entra nei cicli")
	assert_eq(Lessons.start(d.s, caps, town, p, SKILL, Lessons.choose(d.reg, d.s, caps, town, p, SKILL)), "", "né da start")
	town.me = tutor
	assert_eq(Lessons.tutor(d.s, fid, SKILL, caps, town), "", "né come docente")
