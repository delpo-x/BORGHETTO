extends "res://tests/framework/test_case.gd"
## D-160: rules, planner, runner of the free plans, on a made-up town.

const Toy := preload("res://tools/plans_eval/toy_town.gd")
const DAY := 1440

var town: Toy


func before_each() -> void:
	town = Toy.new()
	town.friends()


func _me() -> Dictionary:
	return town.view["people"]["p0"]


func _plan(goal := "birthday") -> Dictionary:
	return {"id": 1, "who": "p0", "goal": goal, "target": "p1", "softer": 0, "venue": "", "guests": [], "ready": false, "day": 6 * DAY, "held_cents": 0}


func test_rules_name_known_things() -> void:
	var d := town.check.data
	for a: String in d["actions"]:
		for f: String in d["actions"][a]["needs"]:
			assert_true(d["facts"].has(f), "%s: %s" % [a, f])
	for g: String in d["goals"]:
		for m: Array in d["goals"][g]["methods"]:
			for s: Dictionary in m:
				assert_true(d["actions"].has(s["do"]), s["do"])
			assert_true("end" in d["actions"][m[-1]["do"]]["gives"], g)


## Every fact: true in a good case, false in a bad one.
func test_every_fact_both_ways() -> void:
	var v := town.view
	var p1: Dictionary = v["people"]["p1"]
	v["places"]["bar"]["jobs"] = {"waiter": 1}
	var cases := {
		"alive": [func() -> void: _me()["dead"] = true], "adult": [func() -> void: _me()["age"] = 15], "well": [func() -> void: _me()["sick"] = true],
		"at_large": [func() -> void: _me()["jail"] = true], "no_grief": [func() -> void: _me()["grief"] = true], "free": [func() -> void: _me()["work"] = [0, 1440]],
		"awake": [func() -> void: town.view["now"] = 60], "money": [func() -> void: town.view["money"]["hh0"] = 0], "item": [func() -> void: _me()["items"] = {}],
		"jobless": [func() -> void: _me()["jobless"] = false], "owes": [func() -> void: town.view["debts"] = {}], "handy": [func() -> void: _me()["handy"] = 0],
		"crooked": [func() -> void: _me()["honesty"] = 90], "credit": [func() -> void: town.view["debts"]["hh0"] = 5], "broken": [func() -> void: _me()["broken"] = ""],
		"t_alive": [func() -> void: town.view["people"]["p1"]["dead"] = true], "t_here": [func() -> void: town.view["people"]["p1"]["sick"] = true],
		"t_no_grief": [func() -> void: town.view["people"]["p1"]["grief"] = true], "t_free": [func() -> void: town.view["people"]["p1"]["work"] = [0, 1440]],
		"t_fond": [func() -> void: town.both("p0", "p1", 0)], "t_calm": [func() -> void: town.both("p0", "p1", -90)], "t_rich": [func() -> void: town.view["money"]["hh1"] = 0],
		"t_yes": [func() -> void: town.both("p0", "p1", -1000)], "t_adult": [func() -> void: town.view["people"]["p1"]["age"] = 12],
		"open": [func() -> void: town.view["now"] = 60], "room": [func() -> void: town.view["held"]["places"]["bar@6"] = 9], "stock": [func() -> void: town.view["places"]["bar"]["stock"] = {}],
		"till": [func() -> void: town.view["money"]["bar"] = 0], "hands": [func() -> void: town.view["hands"]["tap"]["free"] = false],
		"vacancy": [func() -> void: town.view["places"]["bar"]["jobs"] = {}], "picked": [func() -> void: _me()["social"] = -1000],
		"venue": [], "guests": [], "ready": [], "day": [func() -> void: town.view["now"] = 60]}
	for f: String in town.check.data["facts"]:
		assert_true(cases.has(f), "fatto senza prova: " + f)
		town.friends()
		v = town.view
		v["places"]["bar"]["jobs"] = {"waiter": 1}
		v["places"]["bar"]["stock"] = {"cake": 1}
		_me().merge({"jobless": true, "broken": "tap", "handy": 80, "honesty": 10, "items": {"cake": 1}, "social": 400}, true)
		town.both("p0", "p1", 100)
		if f == "owes":
			v["debts"]["hh0"] = 5000
		var plan := _plan()
		plan["venue"] = "bar"
		plan["guests"] = ["p2", "p3"]
		plan["ready"] = true
		if f == "day":
			v["now"] = 6 * DAY + 18 * 60
		var step := {"do": "buy", "item": "cake", "place": "bar", "cents": 1000, "target": "p1", "job": "waiter"}
		assert_true(town.check.holds(f, v, plan, step), f + " vero")
		if (cases[f] as Array).is_empty():
			plan = _plan()
		else:
			(cases[f][0] as Callable).call()
		assert_true(not town.check.holds(f, v, plan, step), f + " falso")


## Every action can be carried out and leaves the books in order.
func test_every_action_works() -> void:
	for a: String in town.check.data["actions"]:
		town.friends()
		var act: Dictionary = town.check.data["actions"][a]
		_me().merge({"jobless": true, "broken": "tap", "handy": 80, "honesty": 10, "social": 400, "items": {"cake": 1, "flour": 1, "jewel": 1, "part": 1, "present": 1, "food": 1}}, true)
		town.both("p0", "p1", 100)
		town.view["places"]["bar"]["jobs"] = {"waiter": 1}
		town.view["now"] = 10 * 60
		if "owes" in act["needs"]:
			town.view["debts"]["hh0"] = 5000
		var step := {"do": a, "target": "p1", "cents": 1000, "item": act.get("item", {"buy": "cake", "fix_it": "part", "give_present": "present", "bring_food": "food"}.get(a, "cake")), "job": "waiter",
			"place": {"buy": "pastry", "ask_bank": "bank", "pay_debt": "bank", "pay_part": "bank", "sell": "gold"}.get(a, "bar")}
		var plan := _plan()
		plan.merge({"state": "active", "steps": [step, step], "at": 0, "until": 0, "waits": 0, "replans": 0, "tried": [], "due": 99 * DAY, "why": "", "log": []})
		if a in ["set_up", "celebrate"]:
			plan["venue"] = "home"
		if a == "celebrate":
			town.view["now"] = 6 * DAY + 18 * 60
			plan["guests"] = ["p2", "p3"]
			plan["ready"] = true
		town.plans = [plan]
		town.step_plan(plan)
		assert_eq(plan["log"][-1][2] if not (plan["log"] as Array).is_empty() else town.check.problem(town.view, plan, step), "ok", a)
		assert_eq(town.faults.size(), 0, "%s: %s" % [a, town.faults])


func test_poor_person_earns_before_the_party() -> void:
	town.view["money"]["hh0"] = 0
	town.seal()
	var plan := town.start("p0", "birthday", "p1")
	assert_true(plan["steps"].any(func(s: Dictionary) -> bool: return "money" in town.check.data["actions"][s["do"]]["gives"]))
	town.go(8)
	assert_eq(plan["state"], "done")


func test_honest_people_never_steal() -> void:
	town.view["debts"]["hh0"] = 60000
	town.view["money"]["hh0"] = 0
	for i in range(1, 6):
		_me()["likes"]["p%d" % i] = 0
	assert_true(town.start("p0", "debt").is_empty())
	_me()["honesty"] = 10
	assert_eq(town.start("p0", "debt")["steps"][0]["do"], "steal")
	_me()["age"] = 16
	town.plans = []
	assert_true(town.start("p0", "debt").is_empty(), "mai un minorenne")


## Saved and read back after every step, the story goes on the same way.
func test_saving_changes_nothing() -> void:
	var ends: Array = []
	for save: bool in [false, true]:
		town = Toy.new()
		town.friends()
		town.view["people"]["p2"]["likes"]["p0"] = 0
		town.start("p0", "birthday", "p1")
		town.both("p0", "p3", -50)
		town.start("p0", "peace", "p3")
		for i in 8 * 24:
			for p: Dictionary in town.plans:
				town.step_plan(p)
			town.view["now"] += 60
			if save:
				town.plans = JSON.parse_string(JSON.stringify(town.plans))
		ends.append(JSON.stringify(JSON.parse_string(JSON.stringify(town.plans))))
	assert_eq(ends[0], ends[1])


func test_a_plan_never_runs_forever() -> void:
	var plan := town.start("p0", "birthday", "p1")
	for i in range(2, 6):
		town.view["people"]["p%d" % i]["likes"]["p0"] = 0
	town.go(10)
	assert_eq(plan["state"], "failed")
	assert_true(int(plan["replans"]) <= 5)
	assert_eq(plan["held_cents"], 0)
