extends "res://tests/framework/test_case.gd"
## Social operations from the menu: true levers only, deterministic rolls.

const Generator := preload("res://scripts/simulation/population_generator.gd")
const SocialOps := preload("res://scripts/social/social_ops.gd")
const Dialogue := preload("res://scripts/social/dialogue.gd")
const Routine := preload("res://scripts/npc/routine.gd")

var gen: RefCounted
var ops: RefCounted
var by_id: Dictionary = {}
var people: Array = []
var wp: Dictionary = {}
var parent: Dictionary = {}
var child: Dictionary = {}


func before_each() -> void:
	gen = Generator.new()
	gen.load_default()
	ops = SocialOps.new()
	ops.load_default()
	people = gen.generate(20261202)["people"]
	by_id = {}
	for p: Dictionary in people:
		by_id[p["id"]] = p
	wp = Routine.workplaces_from(gen.jobs_cat)
	for p: Dictionary in people:
		if not (p["parents"] as Array).is_empty():
			child = p
			parent = by_id[p["parents"][0]]
			break


func _ctx(known: Array = [], rel: Dictionary = {}, day: int = 1, tried := false) -> Dictionary:
	return {"people_by_id": by_id, "workplaces": wp, "seed": 7, "day": day, "known": known,
		"rel": rel, "tried": tried, "describe_facts": func(_x: Dictionary) -> String: return "FATTI"}


func test_data_loads() -> void:
	assert_true(ops.errors.is_empty(), ", ".join(ops.errors))


func test_only_true_levers_are_offered() -> void:
	assert_eq(ops.levers_for([], {}), [])
	var ids: Array = ops.levers_for(["name", "job"], {"familiarity": 40}).map(func(l: Dictionary) -> String: return l["id"])
	assert_eq(ids, ["name", "job", "close"])


func test_refusals_do_not_roll() -> void:
	var r: Dictionary = ops.resolve("ask_about", parent, parent, [], _ctx())
	assert_false(r["valid"])
	r = ops.resolve("ask_about", parent, child, [], _ctx([], {}, 1, true))
	assert_false(r["valid"])
	assert_true(str(r["text"]).contains("già"))
	var stranger: Dictionary = {}
	for p: Dictionary in people:
		if p["id"] != child["id"] and Dialogue.relation(p, child, by_id, wp).is_empty():
			stranger = p
			break
	r = ops.resolve("ask_about", stranger, child, [], _ctx())
	assert_false(r["valid"])


func test_levers_raise_chance_and_fake_levers_do_nothing() -> void:
	var none: Dictionary = ops.resolve("good_word", parent, child, [], _ctx())
	var fake: Dictionary = ops.resolve("good_word", parent, child, ["name", "job"], _ctx())
	var real: Dictionary = ops.resolve("good_word", parent, child, ["name", "job"], _ctx(["name", "job"]))
	assert_eq(fake["chance"], none["chance"], "leve non vere scartate")
	assert_true(int(real["chance"]) > int(none["chance"]))
	assert_true(int(none["chance"]) >= 5 and int(real["chance"]) <= 95)


func test_same_day_same_outcome() -> void:
	var a: Dictionary = ops.resolve("ask_about", parent, child, ["name"], _ctx(["name"]))
	var b: Dictionary = ops.resolve("ask_about", parent, child, ["name"], _ctx(["name"]))
	assert_eq(a, b)


func test_effects_follow_outcome() -> void:
	var found_ok := false
	var found_no := false
	for day in range(1, 40):
		var r: Dictionary = ops.resolve("ask_about", parent, child, [], _ctx([], {}, day))
		if r["ok"]:
			found_ok = true
			assert_eq(r["learn"], {child["id"]: ["name", "job", "home"]})
			assert_true(str(r["text"]).contains("FATTI"))
		else:
			found_no = true
			assert_eq(r["learn"], {})
		var g: Dictionary = ops.resolve("good_word", parent, child, [], _ctx([], {}, day))
		assert_eq(g["warmth"], {child["id"]: 8} if g["ok"] else {})
	assert_true(found_ok and found_no, "in 39 giorni capitano sia successi sia rifiuti")


func test_a_caught_lie_costs_warmth() -> void:
	var sharp := parent.duplicate(true)
	sharp["social"]["social_insight"] = 100
	var caught := 0
	for day in range(1, 30):
		var r: Dictionary = ops.resolve("good_word", sharp, child, ["lie_sent"], _ctx([], {}, day))
		if r["caught"]:
			caught += 1
			assert_false(r["ok"])
			assert_eq(r["warmth"], {sharp["id"]: -15})
	assert_true(caught > 15, "chi ha molto intuito scopre quasi sempre la bugia: %d/29" % caught)


func test_once_caught_the_villager_watches_for_lies() -> void:
	var c := _ctx()
	var before: Dictionary = ops.resolve("good_word", parent, child, ["lie_sent"], c)
	c["caught_before"] = true
	var after: Dictionary = ops.resolve("good_word", parent, child, ["lie_sent"], c)
	# chance = probability the lie passes unnoticed
	assert_true(int(after["chance"]) < int(before["chance"]) or int(before["chance"]) == 5,
		"%d -> %d" % [int(before["chance"]), int(after["chance"])])
