extends "res://tests/framework/test_case.gd"
## P2 step 4C, pass 1 (external copy only): M1, find and book apply the same
## rule to the tutor of a firm (slot_only); M2, pure reads of D-180.
## Tests 9 and 10 of FASE_2_P2_PASSO4C_ORE_PIANO.md.

const Caps := preload("res://scripts/enterprise/capabilities.gd")
const FakeTown := preload("res://tests/support/fake_town.gd")
const Drive := preload("res://tests/support/services_drive.gd")
const Services := preload("res://scripts/enterprise/services.gd")
const Lessons := preload("res://scripts/enterprise/lessons.gd")
const Hours := preload("res://scripts/enterprise/hours.gd")
const Crew := preload("res://scripts/enterprise/crew.gd")

const SKILL := "wood"
const CAP := 48.0

var caps: RefCounted
var town: RefCounted
var d: RefCounted
var tutor := "t_1"


func before_each() -> void:
	Hours.off = false
	caps = Caps.new()
	caps.load_default()
	town = FakeTown.new(12, 5)
	town.now = 0
	d = Drive.new(town, caps)
	town.money["hh_t"] = 400000


## The founder of the diagnosis: a job of 40 hours, 8 for the firm, 6 of art.
func _setup() -> String:
	town.people[tutor] = {"account": "hh_t", "age": 45, "skills": {SKILL: 80.0}, "busy": 40.0, "art": 6.0, "fame": 60.0}
	var f: Dictionary = d.found([{"title": "Corso di legno", "need": "learn", "steps": [{"do": "teach", "skill": SKILL}]}], [[tutor, 10000, 8.0]], 0)
	town.money["hh_a"] = 400000
	town.people["a"] = {"account": "hh_a", "age": 30, "skills": {SKILL: 20.0}, "busy": 0.0, "fame": 50.0}
	var way := Lessons.choose(d.reg, d.s, caps, town, "a", SKILL)
	assert_eq(str(way.get("way", "")), "firm", "sceglie l'impresa")
	return Lessons.start(d.s, caps, town, "a", SKILL, way)


## 9: total_room negative, D-180 room enough, evenings of art taken, a free
## stretch elsewhere: the session is booked there, never on an art evening.
func test_9_tutor_with_art_books_a_free_slot() -> void:
	var id := _setup()
	town.next_week()
	Services.week(d.reg, d.s, caps, town)
	var c: Dictionary = d.s["lessons"]["cycles"][id]
	assert_eq(str(c["state"]), "open", "il ciclo non si ferma: %s" % [c["why"]])
	var booked := ""
	for k: String in c["weeks"]:
		booked = str(c["weeks"][k].get("book", ""))
	assert_true(booked != "", "una sessione prenotata")
	var at := Hours.booking(d.s, booked)
	assert_false(at.is_empty(), "la prenotazione è nel registro")
	if at.is_empty():
		return
	var wk: Dictionary = at["week"]
	assert_true(Hours.total_room(d.s, wk, tutor, CAP, town) < 0.0, "il registro dà al docente ore negative")
	var key := "%d:%d" % [int(at["b"]["day"]), Hours.slot_of(int(at["b"]["from"]))]
	var arts := 0
	for bid: String in wk["books"]:
		var b: Dictionary = wk["books"][bid]
		if b["what"] == "fixed_art" and (b["hours"] as Dictionary).has(tutor):
			arts += 1
			assert_true("%d:%d" % [int(b["day"]), Hours.slot_of(int(b["from"]))] != key, "la lezione non cade su una sera d'arte")
	assert_true(arts > 0, "le sere d'arte sono piazzate")
	assert_eq(at["b"]["slot_only"], [tutor], "book riceve la stessa lista di find")


## 10: each pure read against its ordinary read on two identical copies of
## the same starting state, so no ordinary call can feed the next check.
## The tutor is in two firms; with and without a week in the register.
func _start(with_week: bool) -> Dictionary:
	town.people[tutor] = {"account": "hh_t", "age": 45, "skills": {SKILL: 80.0}, "busy": 24.0, "p1": 4.0, "art": 6.0, "fame": 60.0}
	town.people["b"] = {"account": "hh_t", "age": 40, "skills": {}, "busy": 40.0, "fame": 50.0}
	var s := {"firms": {
		"f1": {"crew": [{"who": tutor, "role": "owner", "hours": 10.0}, {"who": "b", "role": "helper", "hours": 12.0}], "used": {tutor: 3.0}},
		"f2": {"crew": [{"who": tutor, "role": "helper", "hours": 6.0}]},
	}}
	if with_week:
		Hours.advance(s, town)  # the week open, nobody's load in it yet
	return s


func test_10_peek_equals_and_writes_nothing() -> void:
	for with_week: bool in [false, true]:
		var s0 := _start(with_week)
		for fid: String in ["f1", "f2"]:
			for who: String in [tutor, "b"]:
				var a := s0.duplicate(true)
				var b := s0.duplicate(true)
				var h := JSON.stringify(a, "", true, true)
				var pk := Hours.firm_room_peek(a, who, fid, CAP, town)
				assert_eq(JSON.stringify(a, "", true, true), h, "firm_room_peek non scrive (%s, %s, settimana %s)" % [fid, who, with_week])
				# the ordinary D-180 entry: Hours.firm_room with the register, the old formula without
				var ord: float = Crew._room(b, fid, who, town, CAP)
				if with_week:
					assert_eq(ord, Hours.firm_room(s0.duplicate(true), who, fid, CAP, town), "_room passa da firm_room")
				assert_eq(pk, ord, "firm_room_peek = firm_room (%s, %s, settimana %s)" % [fid, who, with_week])
			var a2 := s0.duplicate(true)
			var b2 := s0.duplicate(true)
			var h2 := JSON.stringify(a2, "", true, true)
			var lp := Crew.hours_left_peek(a2, fid, town, CAP)
			assert_eq(JSON.stringify(a2, "", true, true), h2, "hours_left_peek non scrive (%s, settimana %s)" % [fid, with_week])
			assert_false(with_week == false and a2.has("hours"), "nessun registro nato")
			assert_eq(lp, Crew.hours_left(b2, fid, town, CAP), "hours_left_peek = hours_left (%s, settimana %s)" % [fid, with_week])
		assert_eq(JSON.stringify(s0, "", true, true), JSON.stringify(_start(with_week), "", true, true), "lo stato di partenza resta intatto")
