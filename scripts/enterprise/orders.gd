extends RefCounted
## Orders of the service firms (FASE_2_SERVIZI.md §5): price, the client's
## choice, the work step by step, delivery and payment. An order:
##   {id, firm, srv, need, client (account), person, piece, kind, state,
##    step, done (hours on the step), need_h, worker, price, made, tries, log}
## States: requested, accepted, collected, working, ready, delivered, paid;
## or refused, cancelled, failed. Every change happens once: a step that is
## done moves `step` on before anything else, money moves only with `paid`
## set in the same call. `s` is the state of stock.gd; `firms` gives the
## service firms {fid: {services: [def], fame_of, owner}}. Pure.

const Stock := preload("res://scripts/enterprise/stock.gd")
const Crew := preload("res://scripts/enterprise/crew.gd")
const Compiler := preload("res://scripts/enterprise/compiler.gd")

const OPEN := ["requested", "accepted", "collected", "working", "ready", "delivered"]
const MAX_TRIES := 3


static func live(s: Dictionary, fid: String = "") -> Array:
	return s["orders"].filter(func(o: Dictionary) -> bool: return fid == "" or o["firm"] == fid)


static func note(o: Dictionary, day: int, what: String) -> void:
	o["log"].append([day, what])
	if o["log"].size() > 16:
		o["log"].remove_at(1)


## Level used for a step: its skill, and for work on a thing also the skill
## that thing asks for.
static func level(port: RefCounted, who: String, step: Dictionary, t: Dictionary) -> float:
	if not step.has("skill"):
		return 50.0
	var a: float = port.skill(who, step["skill"])
	if step["do"] in ["repair", "restore", "make"] and str(t.get("field", "")) not in ["", step["skill"]]:
		return (a + port.skill(who, t["field"])) / 2.0
	return a


## Best level the crew has for every step: [level].
static func levels(s: Dictionary, fid: String, port: RefCounted, def: Dictionary, t: Dictionary) -> Array:
	var out: Array = []
	for step: Dictionary in def["steps"]:
		var best := 0.0
		for who: String in Crew.ids(s, fid):
			best = maxf(best, level(port, who, step, t))
		out.append(best)
	return out


static func _thing(port: RefCounted, def: Dictionary, kind: String) -> Dictionary:
	for step: Dictionary in def["steps"]:
		if step.has("thing"):
			return port.thing(step["thing"])
	return port.thing(kind)


## {hours, cost} of doing `def` on `kind` with the crew of `fid`.
static func cost(s: Dictionary, fid: String, caps: RefCounted, port: RefCounted, def: Dictionary, kind: String) -> Dictionary:
	var t := _thing(port, def, kind)
	return cost_at(caps, port, def, t, levels(s, fid, port, def, t))


## The same at given levels, one a step (P2 step 4b: a would-be firm).
static func cost_at(caps: RefCounted, port: RefCounted, def: Dictionary, t: Dictionary, lv: Array) -> Dictionary:
	var h := 0.0
	var c := 0
	for i in def["steps"].size():
		var step: Dictionary = def["steps"][i]
		var hh: float = caps.hours(step, t, float(lv[i]))
		h += hh
		c += int(hh * port.hour_value(str(step.get("skill", "")), float(lv[i])))
		var m: Dictionary = caps.materials(step, t)
		for k: String in m:
			c += caps.material_price(k, port.cpi()) * int(m[k])
	return {"hours": snappedf(h, 0.01), "cost": c}


## Hours of work the firm still has waiting.
static func backlog(s: Dictionary, fid: String) -> float:
	var h := 0.0
	for o: Dictionary in live(s, fid):
		h += float(o.get("left_h", 0.0))
	return h


## The firm's price: hours and materials, the margin, then demand and supply
## (work waiting against hours a week), never above what the client pays
## out of town. -1 if it cannot do it.
static func quote(s: Dictionary, fid: String, caps: RefCounted, port: RefCounted, def: Dictionary, kind: String, week_hours: float) -> Dictionary:
	return quote_at(caps, port, def, kind, levels(s, fid, port, def, _thing(port, def, kind)), backlog(s, fid), week_hours)


## The same price for given levels (one a step) and hours waiting: what a
## would-be firm would ask (P2 step 4b). Same arithmetic as quote().
static func quote_at(caps: RefCounted, port: RefCounted, def: Dictionary, kind: String, lv: Array, backlog_h: float, week_hours: float) -> Dictionary:
	var t := _thing(port, def, kind)
	for i in def["steps"].size():
		if def["steps"][i].has("skill") and float(lv[i]) < float(caps.data["min_level"]):
			return {"price": -1, "cause": "skill:" + str(def["steps"][i]["skill"])}
	var c := cost_at(caps, port, def, t, lv)
	var weeks := (backlog_h + float(c["hours"])) / maxf(week_hours, 1.0)
	var pressure := clampf(1.0 + 0.15 * (weeks - 1.0), 0.85, 1.4)
	var price := int(float(c["cost"]) * (1.0 + float(caps.data["margin"])) * pressure)
	if def["need"] == "want_thing" and not t.is_empty():
		var used: Array = caps.data["used"]
		var share := float(used[1]) if def["steps"].any(func(x: Dictionary) -> bool: return x["do"] in ["restore", "make"]) else float(used[0])
		price = maxi(price, int(float(t["new"]) * port.cpi() * share))
		if price >= int(float(t["new"]) * port.cpi()):
			return {"price": -1, "cause": "dearer_than_new"}
	if weeks > float(caps.data["queue_weeks"]):
		return {"price": -1, "cause": "no_hours"}
	return {"price": price, "hours": c["hours"], "wait": int(ceil(weeks * 7.0)), "cause": ""}


## How the client weighs an offer: lower is better.
static func score(caps: RefCounted, price: int, wait: int, lv: float, fame: float) -> float:
	var w: Dictionary = caps.data["choice"]
	return float(price) * float(w["price"]) * (1.0 + float(w["wait_day"]) * wait) / maxf(1.0 + float(w["skill"]) * (lv / 100.0 - 0.5) + float(w["fame"]) * (fame / 100.0 - 0.5), 0.2)


## The person has an open cycle of lessons for a skill this service teaches.
static func _in_cycle(s: Dictionary, person: String, def: Dictionary) -> bool:
	for c: Dictionary in s.get("lessons", {}).get("cycles", {}).values():
		if c["who"] == person and c["state"] == "open" and def["steps"].any(func(x: Dictionary) -> bool: return x["do"] == "teach" and x.get("skill", "") == c["skill"]):
			return true
	return false


## A piece the firm can sell for `kind`: one of its own, else a scrap.
static func _supply(s: Dictionary, fid: String, kind: String) -> String:
	for id: String in s["pieces"]:
		var p: Dictionary = s["pieces"][id]
		if p["at"] == "firm" and p["owner"] == fid and p["kind"] == kind and not p.has("for"):
			return id
	var scraps := Stock.scraps(s, kind)
	return scraps[0] if not scraps.is_empty() else ""


## The client chooses among the service firms and the town's craftsmen.
## firms: {fid: {services: [def], fame, open}}; week_hours: {fid: hours}.
## Returns {by: "firm" | "craft" | "none", order, offers}.
static func ask(s: Dictionary, firms: Dictionary, caps: RefCounted, port: RefCounted, client: String, person: String, need: String, kind: String, week_hours: Dictionary, commit: bool = true) -> Dictionary:
	var best := {}
	var offers: Array = []
	var t: Dictionary = port.thing(kind)
	if commit:  # what the town asks for, seen by villagers with ideas
		var asks: Dictionary = s.get_or_add("asks", {})
		asks[need] = float(asks.get(need, 0.0)) + 1.0
	for fid: String in firms:
		if not firms[fid].get("open", true) or not s["firms"].has(fid):
			continue
		for def: Dictionary in firms[fid]["services"]:
			if def["need"] != need:
				continue
			if need == "learn" and _in_cycle(s, person, def):
				continue  # one tutor per skill and week: not while a cycle is open
			if need == "want_thing" and _supply(s, fid, kind) == "" and not def["steps"].any(func(x: Dictionary) -> bool: return x["do"] == "make" and x.get("thing", "") == kind):
				continue
			if need in ["broken_thing", "worn_thing", "want_thing"] and def["steps"].any(func(x: Dictionary) -> bool: return x["do"] == "make" and x.get("thing", "") != kind):
				continue
			if need in ["broken_thing", "worn_thing"] and not t.get("movable", true) and def["steps"].any(func(x: Dictionary) -> bool: return x["do"] in ["collect", "acquire"]):
				continue
			var q := quote(s, fid, caps, port, def, kind, float(week_hours.get(fid, 0.0)))
			if int(q["price"]) < 0:
				offers.append({"by": fid, "cause": q["cause"]})
				if q["cause"] == "no_hours":
					s["firms"][fid]["turned"] = int(s["firms"][fid].get("turned", 0)) + 1
				continue
			var lv: float = levels(s, fid, port, def, t).max()
			var sc := score(caps, int(q["price"]), int(q["wait"]), lv, float(firms[fid].get("fame", 50.0)))
			offers.append({"by": fid, "price": q["price"], "wait": q["wait"], "score": sc})
			if best.is_empty() or sc < float(best["score"]):
				best = {"by": fid, "def": def, "price": q["price"], "hours": q["hours"], "score": sc}
	if need in ["broken_thing", "worn_thing"]:
		var craft: Dictionary = port.craft_offer(client, kind)
		var cap := int(float(craft.get("outside", 0)))
		if not best.is_empty() and cap > 0 and int(best["price"]) > cap:
			best = {}
		if int(craft.get("price", 0)) > 0:
			var sc := score(caps, int(craft["price"]), int(craft.get("wait", 0)), float(craft.get("level", 50.0)), float(craft.get("fame", 50.0)))
			offers.append({"by": "craft", "price": craft["price"], "score": sc})
			if best.is_empty() or sc <= float(best["score"]):
				return {"by": "craft", "price": craft["price"], "offers": offers}
	if best.is_empty():
		return {"by": "none", "offers": offers}
	if port.balance(client) < int(best["price"]):
		return {"by": "none", "offers": offers, "cause": "client_money"}
	if not commit:
		return {"by": "firm", "price": best["price"], "offers": offers}
	var o := open(s, best["by"], best["def"], client, person, need, kind, int(best["price"]), float(best["hours"]), port)
	return {"by": "firm", "order": o, "offers": offers}


static func open(s: Dictionary, fid: String, def: Dictionary, client: String, person: String, need: String, kind: String, price: int, hours: float, port: RefCounted) -> Dictionary:
	var piece := ""
	if need in ["broken_thing", "worn_thing"]:
		piece = Stock.piece_of(s, client, kind, port.wear(client, kind), port.day())
	elif need == "want_thing":
		piece = _supply(s, fid, kind)
		if piece != "":
			s["pieces"][piece]["for"] = ""
	var o := {"id": Stock._id(s, "ord"), "firm": fid, "srv": def, "need": need, "client": client, "person": person, "piece": piece, "kind": kind,
		"state": "requested", "step": 0, "done": 0.0, "need_h": 0.0, "worker": "", "price": price, "left_h": hours, "made": port.day(), "tries": 0, "log": [[port.day(), "requested"]]}
	if piece != "":
		s["pieces"][piece]["for"] = o["id"]
	s["orders"].append(o)
	return o


## The firm takes or refuses a request; the definition is checked again.
static func decide(s: Dictionary, o: Dictionary, caps: RefCounted, port: RefCounted, ctx: Dictionary) -> String:
	if o["state"] != "requested":
		return ""
	var r := Compiler.check(o["srv"], caps, port, ctx)
	if r["status"] != Compiler.READY:
		end(s, o, "refused", r["status"] + ":" + str(r["cause"]), port)
		return str(r["cause"])
	o["state"] = "accepted"
	note(o, port.day(), "accepted")
	return ""


## Hands back what is not the firm's and closes the order.
static func end(s: Dictionary, o: Dictionary, state: String, why: String, port: RefCounted) -> void:
	if not o["state"] in OPEN:
		return
	var pc: Dictionary = s["pieces"].get(o["piece"], {})
	if not pc.is_empty():
		pc.erase("for")
		if pc["owner"] == o["client"]:
			port.set_wear(o["client"], pc["kind"], float(pc["wear"]))  # the thing goes home as it is now
			s["pieces"].erase(o["piece"])
		elif pc["at"] == "scrap":
			pass
	o["state"] = state
	o["why"] = why
	note(o, port.day(), state + (":" + why if why != "" else ""))
	_archive(s, o)


static func _archive(s: Dictionary, o: Dictionary) -> void:
	s["orders"].erase(o)
	s["done"].append({"id": o["id"], "firm": o["firm"], "need": o["need"], "kind": o["kind"], "state": o["state"], "why": o.get("why", ""), "price": o["price"], "made": o["made"], "end": o["log"][-1][0]})
	if s["done"].size() > Stock.KEEP_DONE:
		s["done"].pop_front()


## Work on an order with the hours left this week. `left` {who: hours} is
## used up; `buy` Callable(material: String, units: int) -> bool buys
## materials for the firm. Returns the hours used.
static func work(s: Dictionary, o: Dictionary, caps: RefCounted, port: RefCounted, left: Dictionary, buy: Callable) -> float:
	var used := 0.0
	var steps: Array = o["srv"]["steps"]
	var guard := 0
	while o["state"] in ["accepted", "collected", "working", "ready"] and o["step"] < steps.size() and guard < 40:
		guard += 1
		var step: Dictionary = steps[o["step"]]
		var t := _thing(port, o["srv"], o["kind"])
		if o["piece"] != "" and s["pieces"].has(o["piece"]):
			t = port.thing(s["pieces"][o["piece"]]["kind"]) if not step.has("thing") else t
		var who := Crew.pick(s, o["firm"], port, str(step.get("skill", "")), left, float(caps.data["min_level"]), float(caps.data["apprentice_rate"]))
		if who.is_empty():
			break
		if float(o["need_h"]) <= 0.0:
			if not _ready_for(s, o, step, caps, port, t, buy):
				break
			o["need_h"] = caps.hours(step, t, level(port, who["who"], step, t))
		var h := minf(float(left[who["who"]]), (float(o["need_h"]) - float(o["done"])) / float(who["rate"]))
		left[who["who"]] = float(left[who["who"]]) - h
		Crew.book(s, o["firm"], who["who"], h)
		used += h
		o["done"] = float(o["done"]) + h * float(who["rate"])
		if step.has("skill"):
			port.learn(who["who"], step["skill"], h, float(levels(s, o["firm"], port, o["srv"], t).max()))
		if float(o["done"]) + 0.001 < float(o["need_h"]):
			continue
		var lv := level(port, who["who"], step, t)
		o["done"] = 0.0
		o["need_h"] = 0.0
		if not _apply(s, o, step, caps, port, lv, t):
			continue  # failed try: the step starts again
		o["step"] = int(o["step"]) + 1
		o["left_h"] = maxf(float(o["left_h"]) - caps.hours(step, t, lv), 0.0)
		if o["state"] in OPEN and o["step"] >= steps.size():
			finish(s, o, port)
	return used


## Tools and materials in place before a step starts.
static func _ready_for(s: Dictionary, o: Dictionary, step: Dictionary, caps: RefCounted, port: RefCounted, t: Dictionary, buy: Callable) -> bool:
	var tool: String = caps.tool(step, t)
	if not Stock.has_tool(s, o["firm"], tool) and not buy.call("tool:" + tool, 1):
		note(o, port.day(), "waits:tool:" + tool)
		return false
	var m: Dictionary = caps.materials(step, t)
	for k: String in m:
		var short := int(m[k]) - Stock.units(s, o["firm"], k)
		if short > 0 and not buy.call(k, short):
			note(o, port.day(), "waits:" + k)
			return false
	return true


## The effect of a finished step. False when the try failed.
static func _apply(s: Dictionary, o: Dictionary, step: Dictionary, caps: RefCounted, port: RefCounted, lv: float, t: Dictionary) -> bool:
	var pc: Dictionary = s["pieces"].get(o["piece"], {})
	var day: int = port.day()
	if step["do"] in ["clean", "repair", "restore", "make"] and not Stock.use(s, o["firm"], caps.materials(step, t)):
		note(o, day, "no_materials")
		return false
	match str(step["do"]):
		"collect":
			pc["keeper"] = o["firm"]
			pc["at"] = "firm"
			o["state"] = "collected"
		"acquire":
			if pc["at"] == "scrap" or pc["owner"] == o["client"]:
				pc["owner"] = o["firm"]
			pc["keeper"] = o["firm"]
			pc["at"] = "firm"
			o["state"] = "collected"
		"inspect":
			o["known"] = true
			o["state"] = "working"
		"clean":
			pc["quality"] = snappedf(minf(float(pc["quality"]) + 0.05, 1.0), 0.01)
			o["state"] = "working"
		"repair":
			var chance := 50 + int(lv / 2.0)
			o["tries"] = int(o["tries"]) + 1
			if absi(hash([port.seed(), o["id"], o["tries"]])) % 100 >= chance:
				note(o, day, "repair_failed")
				if int(o["tries"]) >= MAX_TRIES:
					end(s, o, "failed", "repair_failed", port)
				return false
			pc["wear"] = snappedf(maxf(0.05, 0.3 * (1.0 - lv / 100.0)), 0.0001)
			o["state"] = "working"
		"restore":
			pc["quality"] = snappedf(minf(float(pc["quality"]) + 0.05 + 0.25 * lv / 100.0, 1.0), 0.01)
			o["state"] = "working"
		"make":
			var id := Stock.piece_of(s, o["firm"], str(step["thing"]), 0.0, day)
			s["pieces"][id].merge({"keeper": o["firm"], "at": "firm", "quality": snappedf(0.3 + 0.5 * lv / 100.0, 0.01), "for": o["id"]}, true)
			o["piece"] = id
			o["state"] = "working"
		"teach":  # P2: the hours are marked, and learnt once a week in Lessons.study
			if o["person"] != "":
				var tt: Dictionary = (s.get_or_add("lessons", {"next": 1, "cycles": {}, "taught": {}, "record": {}, "trust": {}, "results": {}})["taught"] as Dictionary).get_or_add(o["person"], {})
				(tt.get_or_add(step["skill"], []) as Array).append({"source": "mentor", "hours": caps.hours(step, t, lv), "week": port.date() - posmod(port.date(), 7), "by": lv, "way": "firm", "tutor": "", "firm": o["firm"], "spent": int(o["price"])})
			o["taught"] = true
		"entertain":
			o["amused"] = true
		"sell":
			o["sold"] = true
			o["state"] = "ready"
		"deliver":
			if pc["owner"] == o["firm"]:
				if not _pay(s, o, port):
					end(s, o, "failed", "client_money", port)
					return false
				var old: float = port.wear(o["client"], pc["kind"])
				if old > 0.0:
					Stock.scrap(s, o["client"], pc["kind"], old, day)
				port.set_wear(o["client"], pc["kind"], float(pc["wear"]))
			else:
				port.set_wear(o["client"], pc["kind"], float(pc["wear"]))
			s["pieces"].erase(o["piece"])
			o["piece"] = ""
			o["state"] = "delivered"
	note(o, day, str(step["do"]))
	return true


## Last step done: the client pays once.
static func finish(s: Dictionary, o: Dictionary, port: RefCounted) -> void:
	if o["piece"] != "" and s["pieces"].has(o["piece"]):
		var pc: Dictionary = s["pieces"][o["piece"]]
		if pc["owner"] == o["client"]:  # worked at the client's: the thing never left
			port.set_wear(o["client"], pc["kind"], float(pc["wear"]))
			s["pieces"].erase(o["piece"])
			o["piece"] = ""
	o["state"] = "delivered"
	if not _pay(s, o, port):
		o["state"] = "failed"
		o["why"] = "client_money"
	else:
		o["state"] = "paid"
	note(o, port.day(), o["state"])
	_archive(s, o)


static func _pay(s: Dictionary, o: Dictionary, port: RefCounted) -> bool:
	if o.get("paid", false):
		return true
	if not port.pay(o["client"], o["firm"], int(o["price"]), "servizio: " + str(o["srv"].get("title", ""))):
		return false
	o["paid"] = true
	if s["firms"].has(o["firm"]):
		s["firms"][o["firm"]]["sales"] = int(s["firms"][o["firm"]].get("sales", 0)) + int(o["price"])
		s["firms"][o["firm"]]["paid_n"] = int(s["firms"][o["firm"]].get("paid_n", 0)) + 1
	return true
