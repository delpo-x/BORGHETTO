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


func _with(p: Dictionary, trait_name: String, v: int) -> Dictionary:
	var c := p.duplicate(true)
	c["traits"][trait_name] = v
	return c


func test_threat_always_costs_warmth_and_is_a_deed() -> void:
	for day in range(1, 20):
		var r: Dictionary = ops.resolve("good_word", parent, child, ["threat"], _ctx([], {}, day))
		assert_eq(r["pressure"], "threat")
		assert_eq(r["deed"], "minaccia")
		assert_true(int(r["warmth"].get(parent["id"], 0)) <= -25, "la minaccia costa simpatia")
		assert_eq(r["pay"], 0)


func test_threat_works_less_on_assertive_people() -> void:
	assert_true(ops.pressure_strength("threat", _with(parent, "assertiveness", 10))
		> ops.pressure_strength("threat", _with(parent, "assertiveness", 90)))
	assert_eq(ops.pressure_strength("", parent), 0)


func test_bribe_needs_money_and_pays_only_on_success() -> void:
	var c := _ctx()
	assert_eq(ops.pressure_of(["bribe"], c), "", "senza soldi la mazzetta non conta")
	c["can_pay"] = true
	assert_eq(ops.pressure_of(["bribe"], c), "bribe")
	assert_eq(ops.pressure_of(["bribe", "threat"], c), "threat")
	var seen_ok := false
	for day in range(1, 40):
		c = _ctx([], {}, day)
		c["can_pay"] = true
		var r: Dictionary = ops.resolve("ask_about", _with(parent, "honesty", 10), child, ["bribe"], c)
		assert_eq(r["pay"], ops.bribe_cents() if r["ok"] else 0)
		seen_ok = seen_ok or r["ok"]
	assert_true(seen_ok)


func test_honest_people_are_offended_by_bribes() -> void:
	assert_eq(ops.pressure_strength("bribe", _with(parent, "honesty", 100)), 0)
	var honest := _with(parent, "honesty", 95)
	var offended := false
	for day in range(1, 40):
		var c := _ctx([], {}, day)
		c["can_pay"] = true
		var r: Dictionary = ops.resolve("good_word", honest, child, ["bribe"], c)
		if not r["ok"]:
			offended = true
			assert_true(r["offended"])
			assert_eq(r["deed"], "corruzione")
			assert_eq(int(r["warmth"][honest["id"]]), -12)
	assert_true(offended)


func test_inform_needs_a_new_story() -> void:
	var c := _ctx()
	var r: Dictionary = ops.resolve("inform", parent, child, [], c)
	assert_false(r["valid"], "senza storia non si racconta")
	c["story"] = {"kind": "lite"}
	c["npc_knows_story"] = true
	assert_false(ops.resolve("inform", parent, child, [], c)["valid"], "storia già nota")
	var told := false
	for day in range(1, 40):
		c = _ctx([], {}, day)
		c["story"] = {"kind": "lite"}
		r = ops.resolve("inform", parent, child, [], c)
		assert_true(r["valid"])
		assert_eq(r["tell"], r["ok"])
		told = told or r["ok"]
	assert_true(told)


func test_promise_owes_money_and_needs_trust() -> void:
	var c := _ctx([], {"familiarity": 40})
	assert_eq(ops.pressure_of(["promise"], c), "promise")
	assert_eq(ops.pressure_strength("promise", parent, c), 25)
	c["broke_before"] = true
	assert_eq(ops.pressure_strength("promise", parent, c), 0, "chi ha mancato una promessa non è creduto")
	for day in range(1, 20):
		var r: Dictionary = ops.resolve("good_word", parent, child, ["promise"], _ctx([], {}, day))
		assert_eq(r["promise"], ops.promise_terms()["cents"] if r["ok"] else 0)
		assert_eq(r["pay"], 0)
