extends "res://tests/framework/test_case.gd"
## D-059: the player's reputation, built from stories villagers hear.

const Reputation := preload("res://scripts/social/reputation.gd")
const Gossip := preload("res://scripts/social/gossip.gd")

var rep: RefCounted


func before_each() -> void:
	rep = Reputation.new()
	rep.load_default()


func test_data_loads() -> void:
	assert_true(rep.errors.is_empty(), ", ".join(rep.errors))


func test_seen_weighs_more_than_heard() -> void:
	var st: Dictionary = rep.learned({}, "a", "ubriaco", true)
	st = rep.learned(st, "b", "ubriaco", false)
	assert_eq(Reputation.opinion(st, "a"), -12)
	assert_eq(Reputation.opinion(st, "b"), -6)
	assert_eq(rep.learned(st, "c", "volo", true), st, "fatti sconosciuti non contano")


func test_town_needs_enough_people() -> void:
	var st: Dictionary = rep.learned({}, "a", "assunto", true)
	assert_eq(rep.label(rep.town(st)).begins_with("nessuna"), true)
	for id in ["b", "c", "d"]:
		st = rep.learned(st, id, "lavora_bene", true)
	var t: Dictionary = rep.town(st)
	assert_eq(int(t["known"]), 4)
	assert_true(int(t["score"]) > 0)
	assert_false(rep.refuses_hire(t))


func test_bad_name_closes_doors_and_fades() -> void:
	var st := {}
	for id in ["a", "b", "c", "d"]:
		st = rep.learned(st, id, "droga", true)
		st = rep.learned(st, id, "ubriaco", true)
		st = rep.learned(st, id, "licenziato", true)
	assert_true(rep.refuses_hire(rep.town(st)), "con un brutto nome nessuno ti assume")
	assert_eq(rep.label(rep.town(st)), "chiacchierata")
	for w in 20:
		st = rep.fade(st)
	assert_false(rep.refuses_hire(rep.town(st)), "col tempo si dimentica")


func test_stories_travel_through_gossip() -> void:
	var g := Gossip.new()
	g.load_default()
	var rec := Reputation.record("ubriaco", "bld_bar_campanile", 3, 600)
	var st := Gossip.learn({}, "a", rec, 3, true)
	var res: Dictionary = g.spread(st, {"id": "a", "traits": {"extraversion": 100}}, {"id": "b"}, "chat", 3, 0)
	assert_eq(res["story"]["kind"], "ubriaco")
	assert_true((res["story"]["who"] as Array).has("player"))


func test_story_text_and_save() -> void:
	assert_eq(rep.story("licenziato", "ieri", " al bar", true), "ieri la nuova arrivata è stata licenziata al bar.")
	var back := Reputation.from_saved(JSON.parse_string(JSON.stringify({"a": -30.5, "b": "x", "c": 500})))
	assert_eq(back.size(), 2)
	assert_eq(Reputation.opinion(back, "c"), 100)
