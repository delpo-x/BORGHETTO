extends RefCounted
## A small made-up town to try the plans engine on (D-160). It applies the
## ops and checks them on its own, without asking the engine's checker.

const Checker := preload("res://scripts/plans/checker.gd")
const Runner := preload("res://scripts/plans/runner.gd")
const DAY := 1440

var check := Checker.new()
var run: Runner
var view := {}
var plans: Array = []
var rest := {}
var next_id := 1
var faults := PackedStringArray()  # what the independent check found wrong
var total := 0  # money in the world, must never change
var slowest := 0
var times: Array = []


func _init() -> void:
	check.load_default()
	run = Runner.new(check)


static func person(age: int, hh: String) -> Dictionary:
	return {"age": age, "dead": false, "sick": false, "jail": false, "grief": false, "gone": false, "hh": hh, "work": [], "jobless": false, "honesty": 60, "prudence": 50,
		"social": 50, "handy": 30, "born": 300 * DAY, "likes": {}, "broken": "", "items": {}}


static func place(from: int, to: int, sells := {}, venue := -1) -> Dictionary:
	var stock := {}
	for i: String in sells:
		stock[i] = 20
	return {"from": from, "to": to, "venue": venue, "sells": sells, "stock": stock, "jobs": {}}


## Shops, bank and an empty town at eight in the morning.
func blank() -> void:
	view = {"now": 8 * 60, "people": {}, "money": {"banca": 5000000, "fuori": 100000000, "bar": 500000, "risto": 500000, "shop": 500000, "pastry": 500000, "tools": 500000, "gold": 500000, "servizi": 100000},
		"debts": {}, "places": {
			"bar": place(420, 1380, {}, 6000), "risto": place(660, 1380, {}, 12000),
			"shop": place(480, 1200, {"food": 3000, "flour": 400, "present": 2500}), "pastry": place(480, 1170, {"cake": 2500}),
			"tools": place(510, 1140, {"part": 2500}), "gold": place(540, 1140), "bank": place(500, 960)},
		"hands": {"tap": {"account": "servizi", "cents": 5000, "far": 8000, "free": true}}, "held": {"money": {}, "places": {}}}
	view["places"]["bank"]["bank"] = true
	view["places"]["gold"]["pawn"] = true
	plans = []
	rest = {}
	faults.clear()


func add(id: String, p: Dictionary, cents := 100000) -> Dictionary:
	view["people"][id] = p
	if not view["money"].has(p["hh"]):
		view["money"][p["hh"]] = cents
	return p


func both(a: String, b: String, w: int) -> void:
	view["people"][a]["likes"][b] = w
	view["people"][b]["likes"][a] = w


func seal() -> void:
	total = _sum()


func _sum() -> int:
	return view["money"].values().reduce(func(a: int, b: int) -> int: return a + b, 0)


## Four friends, one with a birthday in six days.
func friends() -> void:
	blank()
	for i in 6:
		add("p%d" % i, person(30 + i, "hh%d" % i))
	for i in 6:
		for j in i:
			both("p%d" % i, "p%d" % j, 60)
	view["people"]["p1"]["born"] = 6 * DAY + 600
	seal()


func crowd(n: int, rng: RandomNumberGenerator) -> void:
	blank()
	for i in n:
		var p := person(rng.randi_range(5, 85), "hh%d" % (i / 3))
		for t: String in ["honesty", "prudence", "social", "handy"]:
			p[t] = rng.randi_range(5, 95)
		p["born"] = rng.randi_range(1, 364) * DAY
		if p["age"] >= 18 and p["age"] < 67:
			if rng.randf() < 0.85:
				p["work"] = [[480, 1020], [540, 1080], [840, 1320]][rng.randi() % 3]
			else:
				p["jobless"] = true
		if rng.randf() < 0.1:
			p["items"]["jewel"] = 1
		add("p%d" % i, p, rng.randi_range(0, 400000))
	for i in n:
		for k in 8:
			var j := rng.randi() % n
			if j != i:
				both("p%d" % i, "p%d" % j, rng.randi_range(-70, 95))
	for h in n / 3:
		if rng.randf() < 0.15:
			view["debts"]["hh%d" % h] = rng.randi_range(5000, 150000)
	view["places"]["bar"]["jobs"] = {"waiter": 2}
	view["places"]["shop"]["jobs"] = {"clerk": 2}
	seal()


## Life goes on: illness, deaths, arrests, breakages, empty shelves.
func trouble(rng: RandomNumberGenerator) -> void:
	for id: String in view["people"]:
		var p: Dictionary = view["people"][id]
		if int(p["born"]) < int(view["now"]):
			p["born"] += 365 * DAY
		p["sick"] = rng.randf() < (0.5 if p["sick"] else 0.01)
		p["jail"] = rng.randf() < (0.7 if p["jail"] else 0.001)
		p["grief"] = rng.randf() < (0.85 if p["grief"] else 0.0)
		if rng.randf() < 0.0002:
			p["dead"] = true
			for q: String in p["likes"]:
				if int(p["likes"][q]) > 50:
					view["people"][q]["grief"] = true
		if p["age"] >= 18 and rng.randf() < 0.01:
			for q: String in view["people"]:
				if view["people"][q]["hh"] == p["hh"]:
					view["people"][q]["broken"] = "tap"
		if rng.randf() < 0.01 and not (p["likes"] as Dictionary).is_empty():
			both(id, p["likes"].keys()[rng.randi() % p["likes"].size()], rng.randi_range(-90, -30))
	for s: String in view["places"]:
		for i: String in view["places"][s]["stock"]:
			view["places"][s]["stock"][i] = 0 if rng.randf() < 0.1 else 20
	view["hands"]["tap"]["free"] = rng.randf() < 0.8


func start(who: String, goal: String, target := "") -> Dictionary:
	view["held"] = Runner.held(plans, view["people"])
	var t := Time.get_ticks_usec()
	var plan := run.planner.make(view, who, goal, target, next_id)
	times.append(Time.get_ticks_usec() - t)
	if plan.is_empty():
		rest[who + "/" + Runner.Planner.topic(view, who, goal, target)] = int(view["now"]) + int(check.data["limits"]["rest_days"]) * DAY
		return plan
	next_id += 1
	plans.append(plan)
	return plan


func step_plan(plan: Dictionary) -> void:
	if plan["state"] in Runner.OVER:
		return
	view["held"] = Runner.held(plans, view["people"])
	var at := int(plan["at"])
	var doing: Dictionary = plan["steps"][at]
	var t := Time.get_ticks_usec()
	var ops := run.tick(view, plan)
	slowest = maxi(slowest, Time.get_ticks_usec() - t)
	if not (plan["log"] as Array).is_empty() and plan["log"][-1][0] == view["now"] and plan["log"][-1][2] == "ok":
		_audit(plan, doing)
	apply(ops)
	if plan["state"] in Runner.OVER:
		rest[plan["who"] + "/" + Runner.Planner.topic(view, plan["who"], plan["goal"], plan["target"])] = int(view["now"]) + int(check.data["limits"]["rest_days"]) * DAY


func go(days: int, minutes := 60) -> void:
	for i in days * DAY / minutes:
		for p: Dictionary in plans:
			step_plan(p)
		view["now"] += minutes


func fault(text: String) -> void:
	faults.append(text)


## Written apart from the checker on purpose.
func _audit(plan: Dictionary, s: Dictionary) -> void:
	var me: Dictionary = view["people"][plan["who"]]
	var m := int(view["now"]) % DAY
	if me["dead"] or me["jail"] or me["sick"] or me["grief"]:
		fault("%s fatto da chi non poteva" % s["do"])
	if s.has("place"):
		var pl: Dictionary = view["places"][s["place"]]
		if m < int(pl["from"]) or m >= int(pl["to"]):
			fault("%s a negozio chiuso" % s["do"])
	if s.has("target"):
		var t: Dictionary = view["people"][s["target"]]
		if t["dead"] or t["jail"]:
			fault("%s con chi non c'è" % s["do"])
		if s["do"] in ["ask_gift", "odd_job", "steal"] and t["hh"] == me["hh"]:
			fault("%s in famiglia" % s["do"])
	if s["do"] == "steal" and (me["age"] < 18 or me["honesty"] >= 30):
		fault("furto di una persona onesta")
	if s["do"] == "celebrate" and ((plan["guests"] as Array).size() < 2 or int(view["now"]) / DAY != int(plan["day"]) / DAY):
		fault("festa senza invitati o nel giorno sbagliato")


func apply(ops: Array) -> void:
	var people: Dictionary = view["people"]
	for o: Dictionary in ops:
		match str(o["op"]):
			"pay", "crime":
				var from: String = o["from"] if o.has("from") else people[o["victim"]]["hh"]
				var to: String = o["to"] if o.has("to") else people[o["who"]]["hh"]
				if not view["money"].has(to):
					view["money"][to] = 0
				view["money"][from] -= int(o["cents"])
				view["money"][to] += int(o["cents"])
				if int(view["money"][from]) < 0:
					fault("%s sotto zero" % from)
			"item":
				people[o["who"]]["items"][o["item"]] = int(people[o["who"]]["items"].get(o["item"], 0)) + int(o["n"])
				if int(people[o["who"]]["items"][o["item"]]) < 0:
					fault("oggetto dal nulla")
			"stock":
				view["places"][o["place"]]["stock"][o["item"]] += int(o["n"])
				if int(view["places"][o["place"]]["stock"][o["item"]]) < 0:
					fault("scaffale sotto zero")
			"like": people[o["a"]]["likes"][o["b"]] = clampi(int(people[o["a"]]["likes"].get(o["b"], 0)) + int(o["d"]), -100, 100)
			"hire":
				if int(view["places"][o["place"]]["jobs"][o["job"]]) <= 0:
					fault("assunto senza posto")
				view["places"][o["place"]]["jobs"][o["job"]] -= 1
				people[o["who"]]["jobless"] = false
				people[o["who"]]["work"] = [540, 1080]
			"debt":
				view["debts"][o["hh"]] = int(view["debts"].get(o["hh"], 0)) + int(o["cents"])
				if int(view["debts"][o["hh"]]) < 0:
					fault("debito sotto zero")
			"fix":
				for id: String in people:
					if people[id]["hh"] == people[o["who"]]["hh"]:
						people[id]["broken"] = ""
	if _sum() != total:
		fault("soldi creati o persi")
		total = _sum()
	var seen := {}
	for p: Dictionary in plans:
		if not p["state"] in Runner.OVER and not p["venue"] in ["", "home"]:
			if seen.has(Checker.slot(p["venue"], p)):
				fault("doppia prenotazione")
			seen[Checker.slot(p["venue"], p)] = true
