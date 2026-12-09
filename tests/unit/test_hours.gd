extends "res://tests/framework/test_case.gd"
## P2, step 2: the register of hours (scripts/enterprise/hours.gd). Proofs 3,
## 5, 17, 21 and 26 of FASE_2_P2_PROPOSTA.md and the checks of the step 2
## plan. The town is the fake one; week 0 starts on a Monday.

const Hours := preload("res://scripts/enterprise/hours.gd")
const Crew := preload("res://scripts/enterprise/crew.gd")
const FakeTown := preload("res://tests/support/fake_town.gd")

const CAP := 48.0
const EVE := 19 * 60

## A stretch of two weeks, as the game moves with a span of 14 days.
class TwoWeeks extends "res://tests/support/fake_town.gd":
	func weeks() -> float:
		return 2.0


var town: RefCounted
var s: Dictionary


func before_each() -> void:
	Hours.off = false
	town = FakeTown.new(4, 3)
	town.now = 0
	s = {"firms": {}}


func _who(id: String, busy: float = 0.0, extra: Dictionary = {}) -> String:
	town.people[id] = {"account": "hh_00", "age": 40, "skills": {}, "busy": busy, "fame": 50.0}
	town.people[id].merge(extra, true)
	return id


func _week() -> Dictionary:
	Hours.advance(s, town)
	return Hours.week_of(s, town.date())


func _lesson(wk: Dictionary, hours: Dictionary, day: int, from: int, to: int) -> String:
	return Hours.book(s, wk, {"what": "lesson", "of": "o1", "day": day, "from": from, "to": to, "hours": hours}, CAP, town)


## 21: two weeks in a stretch, each opened once; then the old ones go.
func test_two_weeks_each_once() -> void:
	town = TwoWeeks.new(4, 3)
	town.now = 0
	Hours.advance(s, town)
	assert_eq(Hours.weeks(s).map(func(w: Dictionary) -> int: return int(w["start"])), [0, 7], "due settimane, una dopo l'altra")
	var wk: Dictionary = Hours.weeks(s)[1]
	_who("a")
	assert_true(_lesson(wk, {"a": 2.0}, 0, EVE, EVE + 120) != "", "prenotata la seconda settimana")
	Hours.advance(s, town)
	assert_eq(Hours.weeks(s).size(), 2, "una seconda chiamata non apre altre settimane")
	assert_eq((Hours.weeks(s)[1]["books"] as Dictionary).size(), 1, "né rifà quelle aperte")
	town.now = 14
	Hours.advance(s, town)
	assert_eq(Hours.weeks(s).map(func(w: Dictionary) -> int: return int(w["start"])), [14, 21], "le settimane passate se ne vanno")


## 26: at home when it starts, gone before it ends: refused.
func test_free_for_the_whole_stretch() -> void:
	var a := _who("a", 0.0, {"out": [[-1, 600, 780]]})
	var wk := _week()
	assert_true(Hours.can(wk, a, 0, 480, 600, town), "libero dalle 8 alle 10")
	assert_false(Hours.can(wk, a, 0, 480, 630, town), "a casa alle 8, fuori alle 10")
	assert_eq(_lesson(wk, {a: 2.5}, 0, 480, 630), "", "nessuna prenotazione")


func test_two_bookings_in_one_slot() -> void:
	var a := _who("a")
	var wk := _week()
	assert_true(_lesson(wk, {a: 1.0}, 0, EVE, EVE + 60) != "", "19-20")
	assert_eq(_lesson(wk, {a: 1.0}, 0, EVE + 120, EVE + 180), "", "21-22 nella stessa fascia: rifiutata")
	assert_true(_lesson(wk, {a: 1.0}, 1, EVE + 120, EVE + 180) != "", "il giorno dopo sì")


func test_slot_bounds() -> void:
	var a := _who("a")
	var wk := _week()
	assert_false(Hours.can(wk, a, 0, 750, 810, town), "12:30-13:30 passa il confine")
	assert_true(Hours.can(wk, a, 0, 780, 900, town), "13-15 sta nella fascia")
	assert_false(Hours.can(wk, a, 0, 1320, 1440, town), "dopo le 23 no")
	assert_false(Hours.can(wk, a, 0, 420, 480, town), "prima delle 8 no")


func test_cancel_gives_hours_back() -> void:
	var a := _who("a", 40.0)
	var wk := _week()
	var room := Hours.total_room(s, wk, a, CAP, town)
	var id := _lesson(wk, {a: 2.0}, 0, EVE, EVE + 120)
	assert_eq(Hours.total_room(s, wk, a, CAP, town), room - 2.0, "due ore prese")
	assert_true(Hours.close(s, id, "cancelled"), "annullata")
	assert_eq(Hours.total_room(s, wk, a, CAP, town), room, "ore restituite")
	assert_true(Hours.can(wk, a, 0, EVE, EVE + 120, town), "fascia di nuovo libera")
	var done := _lesson(wk, {a: 2.0}, 0, EVE, EVE + 120)
	assert_true(Hours.close(s, done, "done"), "fatta")
	assert_eq(Hours.total_room(s, wk, a, CAP, town), room - 2.0, "una lezione fatta tiene le sue ore")
	assert_false(Hours.close(s, done, "cancelled"), "non si annulla una lezione fatta")


## 17: a group with someone who cannot leaves no trace at all.
func test_group_all_or_nothing() -> void:
	var t := _who("t")
	var people := [t, _who("s1"), _who("s2"), _who("s3", 0.0, {"out": [[0, EVE, 23 * 60]]})]
	var wk := _week()
	for who: String in people:
		Hours.total_room(s, wk, who, CAP, town)  # loads made before the copy
	var before: Dictionary = s.duplicate(true)
	var hours := {}
	for who: String in people:
		hours[who] = 2.0
	assert_eq(_lesson(wk, hours, 0, EVE, EVE + 120), "", "un allievo occupato: nessuno prenotato")
	assert_true(s == before, "il registro è identico a prima")
	assert_eq(Hours.find(s, wk, people, 120, hours, CAP, town).get("day", -1), 0, "lunedì mattina sono liberi tutti")
	assert_eq(Hours.find(s, wk, people, 120, hours, CAP, town).get("slot", -1), 0, "nella prima fascia")


func test_teacher_counts_once() -> void:
	var t := _who("t")
	var hours := {t: 2.0}
	for i in 4:
		hours[_who("s%d" % i)] = 2.0
	var wk := _week()
	assert_true(_lesson(wk, hours, 0, EVE, EVE + 120) != "", "lezione di gruppo")
	for who: String in hours:
		assert_eq(float(wk["load"][who]["lessons"]), 2.0, "%s: due ore, una volta sola" % who)


## 5: much asked for, never over the cap.
func test_teacher_never_over_cap() -> void:
	var t := _who("t", 40.0)
	var wk := _week()
	var n := 0
	for day in 7:
		if _lesson(wk, {t: 2.0}, day, EVE, EVE + 120) != "":
			n += 1
	assert_eq(n, 4, "8 ore libere: quattro lezioni da due")
	assert_true(Hours.total_room(s, wk, t, CAP, town) >= 0.0, "mai sotto zero")


## 3: a teacher with no free time: no stretch, nothing written.
func test_teacher_without_time() -> void:
	var t := _who("t", 0.0, {"out": [[-1, 420, 1380]]})
	var a := _who("a")
	var wk := _week()
	Hours.total_room(s, wk, t, CAP, town)
	Hours.total_room(s, wk, a, CAP, town)
	var before: Dictionary = s.duplicate(true)
	assert_true(Hours.find(s, wk, [t, a], 120, {t: 2.0, a: 2.0}, CAP, town).is_empty(), "nessun intervallo")
	assert_true(s == before, "niente scritto")


## Phase 1 first, then art: evenings from Monday, from 19:00 until 22.
func test_fixed_hours_take_the_evenings() -> void:
	var a := _who("a", 6.0, {"p1": 6.0, "art": 5.0})
	var wk := _week()
	Hours.person(s, wk, a, town)
	var where := {}
	for id: String in wk["books"]:
		var b: Dictionary = wk["books"][id]
		where["%d:%d" % [int(b["day"]), Hours.slot_of(int(b["from"]))]] = [b["what"], int(b["to"]) - int(b["from"])]
	assert_eq(where, {"0:3": ["fixed_p1", 180], "1:3": ["fixed_p1", 180], "2:3": ["fixed_art", 180], "3:3": ["fixed_art", 120]}, "lunedì e martedì fase 1, mercoledì e giovedì arte; a casa fino alle 22")
	assert_false(Hours.can(wk, a, 0, EVE, EVE + 60, town), "la sera di lunedì è presa")
	assert_eq(float(wk["load"][a]["art"]), 5.0, "l'arte nel monte ore")
	assert_eq(Hours.total_room(s, wk, a, CAP, town), CAP - 6.0 - 5.0, "busy (con la fase 1) e arte contati una volta")


func test_unplaced_stays_unplaced() -> void:
	var a := _who("a", 3.0, {"p1": 3.0, "out": [[-1, 420, 1380]]})
	var wk := _week()
	Hours.person(s, wk, a, town)
	assert_eq(wk["unplaced"].get(a, {}), {"fixed_p1": 3.0}, "nessuno spazio: ore non collocate")
	assert_true((wk["books"] as Dictionary).is_empty(), "nessuna fascia inventata")
	assert_eq(float(wk["load"][a]["p1"]), 3.0, "ma restano nel monte ore")


## D-180 reads the register and gets what it always got: two firms, phase 1,
## hours already used, two weeks, art and a lesson that D-180 does not count.
func test_firm_room_as_before() -> void:
	town = TwoWeeks.new(4, 3)
	town.now = 0
	var a := _who("a", 24.0, {"p1": 4.0, "art": 6.0})
	var b := _who("b", 40.0)
	s["firms"] = {
		"f1": {"crew": [{"who": a, "role": "owner", "hours": 10.0}, {"who": b, "role": "helper", "hours": 12.0}], "used": {a: 3.0}},
		"f2": {"crew": [{"who": a, "role": "helper", "hours": 6.0}]},
	}
	Hours.advance(s, town)
	assert_true(_lesson(Hours.weeks(s)[1], {a: 2.0}, 4, EVE, EVE + 120) != "", "una lezione nella seconda settimana")
	for fid: String in ["f1", "f2"]:
		var with_reg := Crew.hours_left(s, fid, town, CAP)
		Hours.off = true
		var old := Crew.hours_left(s, fid, town, CAP)
		Hours.off = false
		assert_eq(with_reg, old, "%s: stesse ore con e senza registro" % fid)
	assert_eq(Crew.hours_left(s, "f1", town, CAP), {a: 10.0 * 2.0 - 3.0, b: 8.0 * 2.0}, "a: 10 h × 2 − 3 usate; b: 48 − 40 = 8 × 2")
	assert_eq(Hours.firm_room(s, a, "f1", CAP, town), CAP - 24.0 - 6.0, "f1 vede busy e f2, non l'arte né la lezione")


func test_off_without_register() -> void:
	assert_false(Hours.on(s), "senza registro: spento")
	Hours.off = true
	Hours.advance(s, town)
	assert_false(s.has("hours"), "spento: non nasce niente")
	Hours.off = false
