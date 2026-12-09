extends "res://tests/framework/test_case.gd"
## P2, step 1: what the port gives the lessons of phase 2 (FASE_2_P2_PROPOSTA.md):
## free hours for a whole stretch, liking among villagers, the source of learning.

const Port := preload("res://scripts/enterprise/port.gd")
const FakeTown := preload("res://tests/support/fake_town.gd")

var town: RefCounted


func before_each() -> void:
	town = FakeTown.new()


func _with_busy(h: float) -> String:
	for id: String in town.people:
		if float(town.people[id]["busy"]) == h:
			return id
	return ""


func test_empty_port_has_nobody_free() -> void:
	var p := Port.new()
	assert_false(p.free_for("x", 0, 600, 720), "nessuno libero in un mondo vuoto")
	assert_eq(p.liking("x", "y"), 0, "nessuna simpatia in un mondo vuoto")


func test_free_needs_the_whole_stretch() -> void:
	var w := _with_busy(38.0)
	assert_true(w != "", "c'è chi lavora a tempo pieno")
	assert_true(town.free_for(w, 1, 7 * 60, 8 * 60), "libero prima del lavoro")
	assert_false(town.free_for(w, 1, 7 * 60, 9 * 60), "a casa all'inizio ma al lavoro prima della fine")
	assert_true(town.free_for(w, 1, 19 * 60, 21 * 60), "libero la sera")
	assert_false(town.free_for(w, 5, 9 * 60, 11 * 60), "il sabato si lavora, come nel gioco")
	assert_true(town.free_for(w, 6, 9 * 60, 11 * 60), "libero la domenica")
	assert_false(town.free_for(w, 1, 21 * 60, 21 * 60), "intervallo vuoto")
	assert_false(town.free_for(w, 1, 22 * 60, 24 * 60), "di notte no")


func test_part_time_free_in_the_afternoon() -> void:
	var w := _with_busy(20.0)
	assert_true(w != "", "c'è chi lavora part time")
	assert_false(town.free_for(w, 2, 12 * 60, 14 * 60), "occupato fino alle 13")
	assert_true(town.free_for(w, 2, 15 * 60, 17 * 60), "libero il pomeriggio")


func test_liking_is_symmetric_and_bounded() -> void:
	var ids: Array = town.people.keys()
	for i in range(mini(ids.size() - 1, 20)):
		var a: String = ids[i]
		var b: String = ids[i + 1]
		var v: int = town.liking(a, b)
		assert_eq(v, town.liking(b, a), "simpatia uguale nei due versi")
		assert_true(v >= -100 and v <= 100, "simpatia tra -100 e 100")
	assert_eq(town.liking(ids[0], ids[0]), 0, "nessuna simpatia verso se stessi")
	assert_eq(town.liking(ids[0], "nessuno"), 0, "nessuna simpatia verso chi non esiste")


func test_learn_keeps_the_source() -> void:
	var a: String = town.people.keys()[0]
	town.learn(a, "wood", 2.0, 80.0, "mentor")
	town.learn(a, "wood", 2.0, 80.0, "course")
	town.learn(a, "wood", 1.0, 80.0)
	var sources: Array = town.learned.map(func(x: Array) -> String: return x[3])
	assert_eq(sources, ["mentor", "course", "work"], "la fonte arriva com'è, work se non detta")
