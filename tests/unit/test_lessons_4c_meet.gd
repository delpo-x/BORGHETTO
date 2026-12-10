extends "res://tests/framework/test_case.gd"
## P2 step 4C, pass 2 (external copy only): M3 (Hours.next_open), M4
## (Lessons.can_meet in ways and demand_for), P4 (founder_room). Tests 11-15
## of FASE_2_P2_PASSO4C_ORE_PIANO.md.

const Caps := preload("res://scripts/enterprise/capabilities.gd")
const FakeTown := preload("res://tests/support/fake_town.gd")
const Drive := preload("res://tests/support/services_drive.gd")
const Services := preload("res://scripts/enterprise/services.gd")
const Lessons := preload("res://scripts/enterprise/lessons.gd")
const Hours := preload("res://scripts/enterprise/hours.gd")
const Crew := preload("res://scripts/enterprise/crew.gd")

const SKILL := "wood"
const CAP := 48.0

## A stretch of two weeks, as the game moves with a span of 14 days.
class TwoWeeks extends "res://tests/support/fake_town.gd":
	func weeks() -> float:
		return 2.0


var caps: RefCounted
var town: RefCounted
var d: RefCounted
var tutor := "t_1"
var fid := ""


func before_each() -> void:
	Hours.off = false
	caps = Caps.new()
	caps.load_default()
	_town(FakeTown.new(12, 5))


func _town(t: RefCounted) -> void:
	town = t
	town.now = 0
	d = Drive.new(town, caps)
	town.money["hh_t"] = 400000
	town.people[tutor] = {"account": "hh_t", "age": 45, "skills": {SKILL: 80.0}, "busy": 40.0, "fame": 60.0}


func _firm(hours: float = 8.0) -> void:
	var f: Dictionary = d.found([{"title": "Corso di legno", "need": "learn", "steps": [{"do": "teach", "skill": SKILL}]}], [[tutor, 10000, hours]], 0)
	fid = f["id"]


func _learner(id: String, extra: Dictionary = {}) -> String:
	town.money["hh_" + id] = 400000
	town.people[id] = {"account": "hh_" + id, "age": 30, "skills": {SKILL: 20.0}, "busy": 0.0, "fame": 50.0}
	town.people[id].merge(extra, true)
	return id


func _span() -> int:
	return roundi(float(town.weeks()) * 7.0)


## One turn of the game: the date moves by the span, then the firms' week
## (Lessons.settle, Hours.advance, ..., Lessons.book), as in world.gd.
func _turn() -> void:
	town.now += _span()
	Services.week(d.reg, d.s, caps, town)


func _json(x: Variant) -> String:
	return JSON.stringify(x, "", true, true)


func _first_week(id: String) -> int:
	var c: Dictionary = d.s["lessons"]["cycles"][id]
	var first := -1
	for k: String in c["weeks"]:
		first = int(k) if first < 0 else mini(first, int(k))
	return first


## 11: the week next_open gives at the decision is the week where the first
## session lands, one week a turn and two; also when that week is not yet
## in the register (it is made temporary and never stored).
func test_11_next_open_is_the_week_of_the_first_session() -> void:
	for two: bool in [false, true]:
		_town(TwoWeeks.new(12, 5) if two else FakeTown.new(12, 5))
		_firm()
		var a := _learner("a")
		_turn()  # the register is on
		var before := _json(d.s)
		var wk := Hours.next_open(d.s, town)
		assert_eq(_json(d.s), before, "next_open non scrive (span %d)" % _span())
		var in_reg: bool = (d.s["hours"]["weeks"] as Dictionary).has(str(wk["start"]))
		var way := Lessons.choose(d.reg, d.s, caps, town, a, SKILL)
		assert_eq(str(way.get("way", "")), "firm", "sceglie l'impresa (span %d)" % _span())
		var id := Lessons.start(d.s, caps, town, a, SKILL, way)
		_turn()
		assert_eq(_first_week(id), int(wk["start"]), "prima sessione nella settimana prevista (span %d, nel registro: %s)" % [_span(), in_reg])
	# span 7: the week after the next is never in the register before the turn
	_town(FakeTown.new(12, 5))
	_turn()
	var w7 := Hours.next_open(d.s, town)
	assert_true(int(w7["start"]) >= 0, "una settimana")


## 12: the D-180 room predicted for a founder equals hours_left of the new
## firm read just after Manager.found, same week; with a second firm.
func test_12_founder_room_as_after_founding() -> void:
	town.people[tutor]["busy"] = 40.0
	var other := _learner("o", {"busy": 0.0})
	var f2: Dictionary = d.found([{"title": "Altro", "need": "learn", "steps": [{"do": "teach", "skill": SKILL}]}], [[other, 5000, 4.0], [tutor, 5000, 3.0]], 0)
	assert_false(f2.is_empty(), "una prima impresa")
	_turn()
	var predicted := Lessons.founder_room(d.s, caps, town, tutor)
	var fo: Dictionary = caps.data["founding"]
	_firm(minf(float(fo["spare"]), maxf(48.0 - town.busy(tutor), 0.0)))
	var real := float(Crew.hours_left(d.s, fid, town, CAP).get(tutor, -1.0))
	assert_eq(predicted, real, "prevista = hours_left dopo la fondazione")


## 13: ways, can_meet, demand_for and next_open change nothing: the whole
## state as JSON before and after, with people not yet in the week.
func test_13_reads_change_nothing() -> void:
	_firm()
	var a := _learner("a")
	var b := _learner("b", {"busy": 40.0, "art": 5.0, "p1": 3.0})
	town.people["m"] = {"account": "hh_a", "age": 50, "skills": {SKILL: 90.0}, "busy": 20.0, "art": 4.0, "fame": 50.0}
	_turn()
	for w: String in [a, b]:
		Lessons.wish_note(d.s, town, w, SKILL, "test")
	var before := _json(d.s)
	for w: String in [a, b]:
		Lessons.ways(d.reg, d.s, caps, town, w, SKILL)
		Lessons.can_meet(d.s, caps, town, tutor, w, true, 8.0)
		Lessons.can_meet(d.s, caps, town, "m", w, false)
	Lessons.demand_for(d.s, caps, town, "m", SKILL, 90.0)
	Lessons.founder_room(d.s, caps, town, "m")
	Hours.next_open(d.s, town)
	assert_eq(_json(d.s), before, "nessuna scrittura")


## 14: tutor and learner both need the common stretch: each missing piece
## alone says no; with all there, yes.
func test_14_both_need_a_common_stretch() -> void:
	_firm()
	var ok := _learner("ok")
	var full := _learner("full", {"busy": 47.0})  # 1 hour left in the week
	var eve := _learner("eve", {"busy": 0.0, "out": [[-1, 420, 1140]]})  # free only from 19
	_turn()
	assert_true(Lessons.can_meet(d.s, caps, town, tutor, ok, true, 8.0), "docente e allievo liberi")
	assert_false(Lessons.can_meet(d.s, caps, town, tutor, ok, true, 1.0), "docente senza ore D-180")
	assert_false(Lessons.can_meet(d.s, caps, town, tutor, full, true, 8.0), "allievo senza 2 ore")
	town.people[tutor]["out"] = [[-1, 1140, 1320]]  # the tutor never free in the evening
	assert_false(Lessons.can_meet(d.s, caps, town, tutor, eve, true, 8.0), "nessuna finestra comune")
	assert_true(Lessons.can_meet(d.s, caps, town, tutor, ok, true, 8.0), "con l'allievo libero di giorno sì")
	town.people[tutor]["out"] = [[-1, 420, 1320]]  # the tutor never free
	assert_false(Lessons.can_meet(d.s, caps, town, tutor, ok, true, 8.0), "docente senza slot")
	town.people[tutor].erase("out")
	var w := Lessons.ways(d.reg, d.s, caps, town, full, SKILL)
	assert_false(w.any(func(o: Dictionary) -> bool: return o["way"] == "firm"), "ways scarta l'impresa per chi non ha tempo")


## 15: book checks again: what can_meet saw can change before the booking;
## then book refuses, the cycle stops for time and no lesson is written.
func test_15_book_checks_again() -> void:
	_firm()
	var a := _learner("a")
	_turn()
	assert_true(Lessons.can_meet(d.s, caps, town, tutor, a, true, 8.0), "prima sì")
	var id := Lessons.start(d.s, caps, town, a, SKILL, Lessons.choose(d.reg, d.s, caps, town, a, SKILL))
	town.people[a]["out"] = [[-1, 420, 1320]]  # then the learner is never free
	_turn()
	var c: Dictionary = d.s["lessons"]["cycles"][id]
	assert_eq(str(c["state"]), "stopped", "il ciclo si ferma")
	assert_eq(str(c["why"]), "no_time", "per il tempo dell'allievo")
	var lessons := 0
	for wk: Dictionary in Hours.weeks(d.s):
		for bid: String in wk["books"]:
			if wk["books"][bid]["what"] == "lesson":
				lessons += 1
	assert_eq(lessons, 0, "nessuna lezione scritta")


## 16 (variant A): a person counts as a client of the would-be firm only if
## that firm would be their choice; the count changes nothing.
func test_16_variant_a_counts_who_would_choose() -> void:
	var a := _learner("a")
	town.people["m"] = {"account": "hh_m", "age": 50, "skills": {SKILL: 90.0}, "busy": 40.0, "fame": 50.0}
	town.money["hh_m"] = 400000
	_turn()
	Lessons.wish_note(d.s, town, a, SKILL, "test")
	var before := _json(d.s)
	var plain := Lessons.demand_for(d.s, caps, town, "m", SKILL, 90.0)
	var with_a := Lessons.demand_for(d.s, caps, town, "m", SKILL, 90.0, d.reg)
	assert_eq(_json(d.s), before, "demand_for con A non scrive")
	assert_eq(int(plain["clients"]), 1, "senza A: cliente")
	assert_eq(int(with_a["won"]), 1, "con A: lo sceglierebbe, nessuna impresa c'è")
	town.people[tutor]["skills"][SKILL] = 100.0  # a better firm already there
	_firm()
	_turn()
	var best := Lessons.choose(d.reg, d.s, caps, town, a, SKILL)
	assert_eq(str(best.get("firm", "")), fid, "oggi sceglie l'impresa esistente")
	assert_eq(int(Lessons.demand_for(d.s, caps, town, "m", SKILL, 90.0, d.reg)["won"]), 0, "con A: non è un cliente della nuova")
	assert_eq(int(Lessons.demand_for(d.s, caps, town, "m", SKILL, 90.0)["clients"]), 1, "senza A lo conterebbe")
