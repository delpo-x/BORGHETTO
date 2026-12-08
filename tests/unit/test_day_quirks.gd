extends "res://tests/framework/test_case.gd"
## D-037: days out of the ordinary.

const DayQuirks := preload("res://scripts/npc/day_quirks.gd")

var q: RefCounted


func before_each() -> void:
	q = DayQuirks.new()
	q.load_default()


func _p(id: String, job: String = "baker", age: int = 40, extra: Dictionary = {}) -> Dictionary:
	var p := {"id": id, "job": job, "age": age, "home": "house_0", "traits": {"impulsiveness": 50, "prudence": 50}}
	p.merge(extra, true)
	return p


func _count(p: Dictionary, days: int) -> Dictionary:
	var out := {}
	for d in days:
		var k: String = q.quirk(p, d, 7)
		out[k] = int(out.get(k, 0)) + 1
	return out


func test_data_loads() -> void:
	assert_true(q.errors.is_empty(), ", ".join(q.errors))


func test_most_days_are_ordinary() -> void:
	var c := _count(_p("npc_001"), 2000)
	assert_true(int(c[""]) > 1700, "giornate normali %d/2000" % int(c[""]))
	assert_true(int(c.get("sick", 0)) > 15, "malattie %d" % int(c.get("sick", 0)))
	assert_eq(q.quirk(_p("npc_001"), 5, 7), q.quirk(_p("npc_001"), 5, 7))


func test_hard_work_makes_ill() -> void:
	q.classes = {"notary": "office", "bricklayer": "heavy"}
	assert_true(q.strain("bricklayer", 40) > 3.0 * q.strain("notary", 40))
	assert_true(q.strain("bricklayer", 60) > q.strain("bricklayer", 40))
	assert_eq(q.strain("", 40), 1.0)
	assert_true(q.strain("garage_help", 30, "heavy") > 1.0, "anche i lavori del giocatore")
	assert_true(int(_count(_p("npc_001", "bricklayer"), 4000).get("sick", 0)) > int(_count(_p("npc_001", "notary"), 4000).get("sick", 0)))


func test_wildcard_has_more_odd_days() -> void:
	var calm := 0
	var wild := 0
	for i in 40:
		calm += 100 - int(_count(_p("npc_%03d" % i), 100).get("", 0))
		wild += 100 - int(_count(_p("npc_%03d" % i, "baker", 40, {"exceptional": "wildcard"}), 100).get("", 0))
	assert_true(wild > calm * 2, "imprevedibili %d contro %d" % [wild, calm])


func test_no_skip_work_without_a_job() -> void:
	assert_eq(int(_count(_p("npc_002", ""), 3000).get("skip_work", 0)), 0)


func test_where_follows_the_quirk() -> void:
	var p := _p("npc_003")
	assert_eq(q.where(p, "bld_forno", 11 * 60, "skip_work", "bld_forno"), "bld_bar_campanile")
	assert_eq(q.where(p, "house_0", 14 * 60, "skip_work", "bld_forno"), "house_0", "fuori orario resta la routine")
	assert_eq(q.where(p, "bld_forno", 9 * 60 + 30, "sick", "bld_forno"), "bld_poliambulatorio")
	assert_eq(q.where(p, "bld_forno", 11 * 60, "sick", "bld_forno"), "house_0")
	assert_eq(q.where(p, "", 23 * 60, "sick", "bld_forno"), "", "la notte non cambia")
	assert_eq(q.where(p, "bld_forno", 11 * 60, "", "bld_forno"), "bld_forno")


func test_mood_shifts_tone() -> void:
	assert_eq(DayQuirks.shifted_tone("plain", "bad_day"), "cold")
	assert_eq(DayQuirks.shifted_tone("warm", "good_day"), "warm")
	assert_eq(DayQuirks.shifted_tone("plain", ""), "plain")


func test_house_calls() -> void:
	var dq: RefCounted = load("res://scripts/npc/day_quirks.gd").new()
	dq.load_default()
	var old := {"id": "npc_002", "age": 80, "home": "casa_2"}
	var young := {"id": "npc_001", "age": 30, "home": "casa_1"}
	assert_eq(dq.house_calls([old], false, 1, 5), [], "senza medico niente visite")
	var calls: Array = dq.house_calls([old], true, 1, 5)
	assert_eq(calls.size(), 1, "l'anziano chiama sempre il medico")
	var start := int(dq.data["house_calls"]["start"])
	assert_eq(dq.doctor_at(calls, start + 5), "casa_2")
	assert_eq(dq.doctor_at(calls, start - 5), "")
	var some := 0
	for d in 200:
		some += dq.house_calls([young], true, 1, d).size()
	assert_true(some > 40 and some < 120, "i giovani a volte")
