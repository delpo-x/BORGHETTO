extends RefCounted
## Ideas of villagers (FASE_2_SERVIZI.md §6): a person turns what they are
## good at into services, using only the capabilities, the skills and the
## things of the data. Nobody lists trades: someone good with wiring who also loves
## telling stories may end up with both. Pure.

const Compiler := preload("res://scripts/enterprise/compiler.gd")
const Lessons := preload("res://scripts/enterprise/lessons.gd")


## Services a person could offer. skills: {id: level}. Each is a list of steps
## that the compiler accepts for them.
static func ideas(skills: Dictionary, caps: RefCounted, port: RefCounted) -> Array:
	var out: Array = []
	var floor := float(caps.data["min_level"])
	var fo: Dictionary = caps.data["founding"]
	var things: Dictionary = {}
	for kind: String in _kinds(port, caps):
		things[kind] = port.thing(kind)
	var ids: Array = skills.keys()
	ids.sort()
	for sk: String in ids:
		var lv := float(skills[sk])
		if lv < floor:
			continue
		var mine: Array = things.keys().filter(func(k: String) -> bool: return str(things[k].get("field", "")) == sk)
		if not mine.is_empty():
			out.append({"title": "Riparazioni a domicilio", "need": "broken_thing", "steps": [{"do": "travel", "to": "client"}, {"do": "repair", "on": "piece", "skill": sk}]})
			var bench: Array = mine.filter(func(k: String) -> bool: return things[k].get("movable", true))
			if not bench.is_empty() and lv >= float(fo["teach_min"]):
				var k: String = bench[0]
				out.append({"title": "Fatti a mano", "need": "want_thing", "steps": [{"do": "make", "skill": sk, "thing": k}, {"do": "sell", "on": "piece"}, {"do": "travel", "to": "client"}, {"do": "deliver", "on": "piece", "to": "client"}]})
		if lv >= float(fo["teach_min"]):
			out.append({"title": "Lezioni", "need": "learn", "steps": [{"do": "teach", "skill": sk}]})
		if (fo["entertain"] as Array).has(sk):
			out.append({"title": "Intrattenimento", "need": "leisure", "steps": [{"do": "travel", "to": "client"}, {"do": "entertain", "skill": sk}]})
	var best_fix := _best(skills, ["repair", "handiness"])
	if best_fix != "" and float(skills[best_fix]) >= floor:
		out.append({"title": "Rimesso a nuovo", "need": "want_thing", "steps": [{"do": "acquire", "on": "piece"}, {"do": "travel", "to": "base"}, {"do": "repair", "on": "piece", "skill": best_fix}, {"do": "sell", "on": "piece"}, {"do": "travel", "to": "client"}, {"do": "deliver", "on": "piece", "to": "client"}]})
		out.append({"title": "Cura delle cose", "need": "worn_thing", "steps": [{"do": "travel", "to": "client"}, {"do": "clean", "on": "piece"}, {"do": "repair", "on": "piece", "skill": best_fix}]})
	return out.filter(func(d: Dictionary) -> bool: return Compiler.check(d, caps, port)["status"] == "ready")


## Of `want` services, those whose need is asked most and served least lately.
## demand: {need: asks}, served: {need: firms}. Keeps at most `n`.
## learn (step 4b): {skill: score} for the lessons ideas, in place of asks.
static func pick(ideas_list: Array, demand: Dictionary, served: Dictionary, n: int = 2, learn: Variant = null) -> Array:
	var scored: Array = []
	for d: Dictionary in ideas_list:
		if learn != null and d["need"] == "learn":
			scored.append([float((learn as Dictionary).get(_taught(d), 0.0)), d])
			continue
		scored.append([float(demand.get(d["need"], 0)) / (1.0 + float(served.get(d["need"], 0))), d])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and str(a[1]["title"]) < str(b[1]["title"])))
	var out: Array = []
	var needs := {}
	for x: Array in scored:
		if out.size() < n and x[0] > 0.0 and not needs.has(x[1]["need"]):
			out.append(x[1])
			needs[x[1]["need"]] = true
	return out


static func _taught(d: Dictionary) -> String:
	for st: Dictionary in d["steps"]:
		if st["do"] == "teach":
			return str(st.get("skill", ""))
	return ""


## Step 4b: the score of each lessons idea of `who`: the people who looked
## for a tutor of that skill and would choose the firm of `who` over every
## way they have now (Lessons.demand_for, won). The rivals are already in
## that choice, so the score is not divided by them again (P2 step 4C).
static func learn_scores(reg: Dictionary, s: Dictionary, caps: RefCounted, port: RefCounted, who: String, skills: Dictionary, ideas_list: Array) -> Dictionary:
	var out := {}
	for d: Dictionary in ideas_list:
		if d["need"] != "learn":
			continue
		var k := _taught(d)
		var dm := Lessons.demand_for(s, caps, port, who, k, float(skills.get(k, 0.0)), reg)
		# P2 4C A corrected: won has met every usable rival already, no second cut by serving
		out[k] = float(dm["won"])
	return out


static func _best(skills: Dictionary, among: Array) -> String:
	var best := ""
	for sk: String in among:
		if skills.has(sk) and (best == "" or float(skills[sk]) > float(skills[best])):
			best = sk
	return best


static func _kinds(port: RefCounted, caps: RefCounted) -> Array:
	var out: Array = port.kinds()
	out.sort()
	return out


## Once a week some villagers think about their ideas and decide, with the
## same comparison as everyone (career.gd), whether to start. Returns the
## firms founded. Nothing here aims at a number of firms.
static func week(reg: Dictionary, s: Dictionary, caps: RefCounted, port: RefCounted, adults: Array) -> Array:
	const Career := preload("res://scripts/enterprise/career.gd")
	const Registry := preload("res://scripts/enterprise/registry.gd")
	const Manager := preload("res://scripts/enterprise/manager.gd")
	var fo: Dictionary = caps.data["founding"]
	var asks: Dictionary = s.get("asks", {})
	var served := {}
	var crew_of := {}
	for f: Dictionary in reg["firms"]:
		if Registry.by_orders(f) and f["state"] == "open":
			for d: Dictionary in Registry.services_of(reg, f):
				served[d["need"]] = int(served.get(d["need"], 0)) + 1
	for fid: String in s["firms"]:
		for c: Dictionary in s["firms"][fid]["crew"]:
			crew_of[c["who"]] = true
	var made: Array = []
	var wish_on: bool = s.get("lessons", {}).has("wish")
	for who: String in adults:
		if crew_of.has(who) or absi(hash([port.seed(), who, port.day(), "idea"])) % 1000 >= int(fo["pct_week"]):
			continue
		var p: Dictionary = port.person(who)
		if p.is_empty() or int(p.get("age", 0)) < 18:
			continue
		var skills: Dictionary = port.skills_of(who)
		var mine := ideas(skills, caps, port)
		var learn: Variant = learn_scores(reg, s, caps, port, who, skills, mine) if wish_on else null
		var plan := pick(mine, asks, served, 2, learn)
		if plan.is_empty():
			continue
		var main := ""
		for d: Dictionary in plan:
			for st: Dictionary in d["steps"]:
				if st.has("skill") and (main == "" or float(skills.get(st["skill"], 0)) > float(skills.get(main, 0))):
					main = st["skill"]
		var lv := float(skills.get(main, 50.0))
		var share := 0.0
		for d: Dictionary in plan:
			if learn != null and d["need"] == "learn":
				share += float((learn as Dictionary).get(_taught(d), 0.0)) / float(fo["look_weeks"])
				continue
			share += float(asks.get(d["need"], 0)) / float(fo["look_weeks"]) / (1.0 + float(served.get(d["need"], 0)))
		var tools := 0
		for d: Dictionary in plan:
			for st: Dictionary in d["steps"]:
				var tl := str(caps.spec(st["do"]).get("tool", ""))
				if tl in ["kit", "bench"]:
					tools = maxi(tools, caps.tool_price(tl, port.cpi()))
		var room := maxf(48.0 - port.busy(who), 0.0)
		var expected := int(minf(share * 3.0, float(fo["full"])) * port.hour_value(main, lv))
		var r := Career.decide({"now": port.income(who), "expected": expected, "doubt": 0.6 if served.is_empty() else 0.4, "fit": lv / 100.0,
			"costs": tools, "stability": port.stability(who), "wish": port.wish(who), "prudence": port.prudence(who),
			"savings": port.balance(p["account"]), "need": port.need(p["account"]), "can_spare": room >= 4.0})
		var move := {"day": port.day(), "who": who, "go": r["go"], "why": r["why"], "plan": plan.map(func(d: Dictionary) -> String: return d["title"])}
		(s.get_or_add("choices", []) as Array).append(move)
		while s["choices"].size() > 300:
			s["choices"].pop_front()
		if r["go"] == "stay":
			continue
		var hours := float(fo["full"]) if r["go"] == "leave" else minf(float(fo["spare"]), room)
		if r["go"] == "leave":
			port.leave_job(who)
		var f := Registry.open_service(reg, plan, "", "", "", who, port.day(), [{"who": who, "share": 10000}])
		if f.is_empty():
			continue
		Manager.found(s, f, port, {who: hours})
		port.pay(p["account"], f["account"], mini(port.balance(p["account"]) / 4, tools * 2 + 50000), "capitale")
		crew_of[who] = true
		for d: Dictionary in plan:
			served[d["need"]] = int(served.get(d["need"], 0)) + 1
		made.append(f)
	if caps.products != null:  # P1
		made.append_array(caps.products.found_week(reg, s, caps, port, adults, crew_of))
	return made
