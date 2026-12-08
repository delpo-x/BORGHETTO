extends SceneTree
## Bench of the plans engine (D-160, docs/PIANI_LIBERI.md §9).
## godot --headless --path . -s res://tools/plans_eval/run_eval.gd

const Toy := preload("res://tools/plans_eval/toy_town.gd")
const Runner := preload("res://scripts/plans/runner.gd")
const DAY := 1440

var town := Toy.new()


func _initialize() -> void:
	_scenarios()
	for n: int in [150, 220]:
		_crowd(n)
	quit()


func _p(id: String) -> Dictionary:
	return town.view["people"][id]


## name, goal, target, before (setup), later (change after `at` minutes), ends
func _scenarios() -> void:
	var v := func() -> Dictionary: return town.view
	var none := func() -> void: pass
	var feud := func() -> void: town.both("p0", "p1", -50)
	var list: Array = [
		["festa normale", "birthday", "p1", none, 0, none, "done"],
		["bar già preso", "birthday", "p1", func() -> void: v.call()["places"]["bar"]["venue"] = -1, 0, none, "done"],
		["torte finite dopo il piano", "birthday", "p1", none, 0, func() -> void: v.call()["places"]["pastry"]["stock"]["cake"] = 0, "done failed"],
		["torte finite, sa cucinare", "birthday", "p1", func() -> void: _p("p0")["handy"] = 80, 0, func() -> void: v.call()["places"]["pastry"]["stock"]["cake"] = 0, "done"],
		["festeggiato in lutto", "birthday", "p1", none, DAY, func() -> void: _p("p1")["grief"] = true, "dropped"],
		["festeggiato morto", "birthday", "p1", none, DAY, func() -> void: _p("p1")["dead"] = true, "dropped"],
		["amici che dicono no", "birthday", "p1", none, 0, func() -> void: _p("p2")["likes"]["p0"] = 0; _p("p3")["likes"]["p0"] = 0, "done"],
		["tutti dicono no", "birthday", "p1", none, 0, func() -> void:
			for i: String in ["p2", "p3", "p4", "p5"]:
				_p(i)["likes"]["p0"] = 0, "failed"],
		["malato due giorni", "birthday", "p1", none, 0, func() -> void: _p("p0")["sick"] = true, "done", 2 * DAY, func() -> void: _p("p0")["sick"] = false],
		["arrestato fino alla fine", "birthday", "p1", none, 0, func() -> void: _p("p0")["jail"] = true, "failed"],
		["senza soldi, lavoretto", "birthday", "p1", func() -> void: _cash("hh0", 0), 0, none, "done"],
		["artigiano pieno", "repair", "", func() -> void: _p("p0")["broken"] = "tap", 0, func() -> void: v.call()["hands"]["tap"]["free"] = false, "done"],
		["riparato da altri", "repair", "", func() -> void: _p("p0")["broken"] = "tap"; v.call()["hands"]["tap"]["free"] = true, 0, func() -> void: _p("p0")["broken"] = "", "dropped"],
		["posto preso da un altro", "job", "", _jobs, 0, func() -> void: v.call()["places"]["bar"]["jobs"]["waiter"] = 0, "done failed"],
		["nessun posto rimasto", "job", "", _jobs, 0, func() -> void: v.call()["places"]["bar"]["jobs"] = {}; v.call()["places"]["shop"]["jobs"] = {}, "failed"],
		["pace semplice", "peace", "p1", feud, 0, none, "done failed"],
		["odio forte, serve un regalo", "peace", "p1", func() -> void: town.both("p0", "p1", -85), 0, none, "done failed"],
		["amico senza soldi", "help", "p1", func() -> void: _cash("hh1", 0), 0, none, "done"],
		["debito troppo grande", "debt", "", func() -> void: v.call()["debts"]["hh0"] = 150000, 0, none, "done"],
		["disonesto senza alternative", "debt", "", _crook, 0, none, "done"],
	]
	var good := 0
	for s: Array in list:
		town.friends()
		(s[3] as Callable).call()
		town.seal()
		var plan := town.start("p0", s[1], s[2])
		var end := "nessun piano"
		if not plan.is_empty():
			var first := "+".join(plan["steps"].map(func(x: Dictionary) -> String: return x["do"]))
			for m in 70 * DAY / 30:
				if m * 30 >= int(s[4]) and m * 30 - 30 < int(s[4]):
					(s[5] as Callable).call()
				if s.size() > 7 and m * 30 == int(s[7]):
					(s[8] as Callable).call()
				town.step_plan(plan)
				town.view["now"] += 30
			end = plan["state"]
			print("   piano: ", first, " | registro: ", " ".join(plan["log"].map(func(x: Array) -> String: return "%s=%s" % [x[1], x[2]])))
		var ok: bool = end in str(s[6]).split(" ") and town.faults.is_empty()
		good += 1 if ok else 0
		print("%s %s: %s %s" % ["ok  " if ok else "NO  ", s[0], end, town.faults])
	print("SCENARI %d su %d" % [good, list.size()])


func _cash(hh: String, cents: int) -> void:
	town.view["money"][hh] = cents


func _jobs() -> void:
	_p("p0")["jobless"] = true
	town.view["places"]["bar"]["jobs"] = {"waiter": 1}
	town.view["places"]["shop"]["jobs"] = {"clerk": 1}


func _crook() -> void:
	town.view["debts"]["hh0"] = 60000
	_cash("hh0", 0)
	_p("p0")["honesty"] = 10
	for i in range(1, 6):
		_p("p0")["likes"]["p%d" % i] = 0


## Ten played days of a week each, everybody planning, things going wrong.
func _crowd(n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	town.crowd(n, rng)
	town.times = []
	town.slowest = 0
	var ids: Array = town.view["people"].keys()
	var frame := 0
	var all: Array = []
	for d in 70:
		for h in 24:
			var t := Time.get_ticks_usec()
			if h >= 8 and h < 22:
				for i in ids.size():
					if i % 14 == h - 8:
						var w := town.run.planner.wishes(town.view, ids[i], town.plans, town.rest)
						if not w.is_empty():
							town.start(ids[i], w[0][0], w[0][1])
			frame = maxi(frame, Time.get_ticks_usec() - t)
			for p: Dictionary in town.plans:
				town.step_plan(p)
			town.view["now"] += 60
		for p: Dictionary in town.plans:
			if p["state"] in Runner.OVER:
				all.append(p)
		town.plans = town.plans.filter(func(p: Dictionary) -> bool: return not p["state"] in Runner.OVER)
		town.trouble(rng)
		town.seal()
	var by := {}
	var ways := {}
	var why := {}
	var did := {}
	var replans := 0
	var loops := 0
	for p: Dictionary in all:
		by[p["state"]] = int(by.get(p["state"], 0)) + 1
		replans += int(p["replans"])
		var seen := {}
		for l: Array in p["log"]:
			if l[2] != "ok" and not l[1] in Runner.OVER:
				seen[str(l[1]) + l[2]] = int(seen.get(str(l[1]) + l[2], 0)) + 1
		for t: Array in p["tried"]:
			loops += 1 if (p["tried"] as Array).count(t) > 1 else 0
		if p["state"] == "done":
			did[p["who"]] = true
			var w := "+".join(p["log"].map(func(x: Array) -> String: return x[1] if x[2] == "ok" and x[1] != "invite" else "").filter(func(x: String) -> bool: return x != ""))
			ways.get_or_add(p["goal"], {})[w] = int(ways.get(p["goal"], {}).get(w, 0)) + 1
		else:
			why[p["goal"] + ": " + town.check.cause(p["why"])] = int(why.get(p["goal"] + ": " + town.check.cause(p["why"]), 0)) + 1
	var adults := ids.filter(func(i: String) -> bool: return int(_p(i)["age"]) >= 18)
	town.times.sort()
	print("\nPAESE di %d: piani chiusi %s, aperti %d" % [n, by, town.plans.size()])
	print("  completamento %d%%  autonomia %d%%  ripianificazioni %.2f per piano  cicli %d" % [100 * int(by.get("done", 0)) / maxi(all.size(), 1),
		100 * adults.filter(func(i: String) -> bool: return did.has(i)).size() / adults.size(), float(replans) / maxi(all.size(), 1), loops])
	print("  errori di validità e coerenza: %d %s" % [town.faults.size(), town.faults.slice(0, 5)])
	print("  costruire un piano: mediana %.2f ms, peggiore %.2f ms; passo peggiore %.2f ms; scelta peggiore %.2f ms per %d persone" % [town.times[town.times.size() / 2] / 1000.0, town.times[-1] / 1000.0,
		town.slowest / 1000.0, frame / 1000.0, ceili(n / 14.0)])
	for g: String in ways:
		print("  %s: %d modi %s" % [g, ways[g].size(), ways[g]])
	print("  cause: ", why)
