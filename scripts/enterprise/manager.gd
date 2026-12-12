extends RefCounted
## The week of a service firm, run by its owner without any help from the
## player or the tests (FASE_2_SERVIZI.md §6): take or refuse requests, buy
## tools and materials, give out the hours, pay helpers by the hour, keep
## what is left for the owners (even nothing), look for help when work
## piles up, close when nobody wants the work any more. Deterministic, no AI.
## `firm` is the register's entry (enterprise/registry.gd), `s` the state of
## stock.gd. Pure, apart from the state and the port.

const Stock := preload("res://scripts/enterprise/stock.gd")
const Crew := preload("res://scripts/enterprise/crew.gd")
const Orders := preload("res://scripts/enterprise/orders.gd")
const Registry := preload("res://scripts/enterprise/registry.gd")

const IDLE_RELEASE := 4
const BOOK_WEEKS := 60


static func data_of(s: Dictionary, fid: String) -> Dictionary:
	return s["firms"].get_or_add(fid, {"crew": [], "used": {}, "over": 0, "idle": 0, "quiet": 0, "book": [], "refused": {}, "hired": [], "why": ""})


## A new service firm: the founders work in it.
static func found(s: Dictionary, firm: Dictionary, port: RefCounted, hours: Dictionary) -> void:
	var d := data_of(s, firm["id"])
	for o: Dictionary in firm["owners"]:
		d["crew"].append({"who": o["who"], "role": "owner", "hours": float(hours.get(o["who"], 20.0)), "since": port.day()})


static func ctx(s: Dictionary, firm: Dictionary, port: RefCounted, kind: String = "") -> Dictionary:
	return {"crew": Crew.ids(s, firm["id"]), "tools": s["tools"].get(firm["id"], {}), "cash": port.balance(firm["account"]), "space": port.has_space(firm), "kind": kind}


## Buys `n` units of a material (or "tool:<name>") for the firm.
static func buy(s: Dictionary, firm: Dictionary, caps: RefCounted, port: RefCounted, what: String, n: int, spent: Dictionary) -> bool:
	if what.begins_with("tool:"):
		var t := what.substr(5)
		if caps.data["tools"][t]["space"] and not port.has_space(firm):
			return false
		var p: int = caps.tool_price(t, port.cpi())
		if not port.pay(firm["account"], port.outside(), p, "attrezzo: " + t):
			return false
		Stock.give_tool(s, firm["id"], t)
		spent["tools"] = int(spent.get("tools", 0)) + p
		return true
	var c: int = caps.material_price(what, port.cpi()) * n
	if not port.pay(firm["account"], port.seller(), c, "materiali: " + what):
		return false
	Stock.add(s, firm["id"], what, n)
	spent["materials"] = int(spent.get("materials", 0)) + c
	return true


## One week. Returns {close: bool, why, book line}.
## P5 B2 review (V3): `fresh` false when the stretch was already reset by
## Services.week before the fixed bookings of the night (Crew.reset).
static func week(s: Dictionary, firm: Dictionary, caps: RefCounted, port: RefCounted, fresh: bool = true) -> Dictionary:
	var fid: String = firm["id"]
	var d := data_of(s, fid)
	var cap := float(caps.data["hours_cap"])
	if fresh:
		Crew.reset(s, fid)
	var refused := 0
	for o: Dictionary in Orders.live(s, fid).duplicate():
		if o["state"] == "requested":
			var why := Orders.decide(s, o, caps, port, ctx(s, firm, port, o["kind"]))
			if why != "":
				refused += 1
				d["refused"][why] = int(d["refused"].get(why, 0)) + 1
	var spent := {}
	var paid_before := _paid(s, fid)
	var left := Crew.hours_left(s, fid, port, cap)
	var week_hours := 0.0
	for who: String in left:
		week_hours += float(left[who])
	var used := 0.0
	for o: Dictionary in Orders.live(s, fid).duplicate():
		if o["state"] in ["accepted", "collected", "working", "ready"]:
			used += Orders.work(s, o, caps, port, left, func(what: String, n: int) -> bool: return buy(s, firm, caps, port, what, n, spent))
	var lost := 0
	if caps.products != null and not caps.products.of_firm(s, fid).is_empty():  # P1
		used += caps.products.produce(s, firm, caps, port, left, func(what: String, n: int) -> bool: return buy(s, firm, caps, port, what, n, spent))
		lost = caps.products.firm_week(s, fid, port, caps, 0.0)
	if used > 0.0:
		Stock.wear_tools(s, fid, s["tools"].get(fid, {}).duplicate(), caps.data["tools"])
	var sales := _paid(s, fid) - paid_before + int(d.get("lessons_in", 0)) + int(d.get("evenings_in", 0))  # P2: lessons settled before this loop; P5 B3: evenings played since the last week
	d.erase("lessons_in")
	d.erase("evenings_in")
	var wages := _wages(s, firm, caps, port)
	var waiting := Orders.backlog(s, fid)
	# help when work piles up, release when there is none
	d["over"] = int(d["over"]) + 1 if waiting > week_hours * 1.5 or int(d.get("turned", 0)) > 0 else 0
	d["turned"] = 0
	if int(d["over"]) >= int(caps.data["hire_after"]):
		var skill := _short_skill(s, fid, port)
		var c := Crew.hire(s, fid, port, skill, waiting - week_hours, cap, float(caps.data["min_level"]))
		if not c.is_empty():
			d["hired"].append([port.day(), c["who"], c["role"], skill])
			Registry.note(firm, port.day(), "hired:" + c["who"])
			d["over"] = 0
	d["quiet"] = int(d["quiet"]) + 1 if waiting <= 0.0 else 0
	if int(d["quiet"]) >= IDLE_RELEASE:
		for who: String in Crew.release(s, fid):
			Registry.note(firm, port.day(), "left:" + who)
	d["profit"] = int(d.get("profit", 0)) + sales - int(spent.get("materials", 0)) - int(spent.get("tools", 0)) - wages
	var out := _owners_take(s, firm, caps, port)
	d["idle"] = int(d["idle"]) + 1 if sales <= 0 else 0
	var line := {"day": port.day(), "sales": sales, "materials": int(spent.get("materials", 0)), "tools": int(spent.get("tools", 0)), "wages": wages,
		"owners": out, "cash": port.balance(firm["account"]), "waiting": snappedf(waiting, 0.1), "hours": snappedf(used, 0.1), "refused": refused, "crew": Crew.ids(s, fid).size()}
	if lost > 0:
		line["written_off"] = lost
	d["book"].append(line)
	if d["book"].size() > BOOK_WEEKS:
		d["book"].pop_front()
	var why := ""
	if caps.products != null and not caps.products.of_firm(s, fid).is_empty() and Orders.live(s, fid).is_empty():
		why = caps.products.closing(s, firm, port, d)  # P1 fix: makers live by their money and stock
	elif int(d["idle"]) >= int(caps.data["close_after"]) and Orders.live(s, fid).is_empty():
		why = "no_clients"
	elif port.balance(firm["account"]) <= 0 and not Orders.live(s, fid).is_empty() and int(d["idle"]) >= int(caps.data["close_after"]) / 2:
		why = "no_money"
	d["why"] = why
	return {"close": why != "", "why": why, "line": line}


static func _paid(s: Dictionary, fid: String) -> int:
	return int(s["firms"][fid].get("sales", 0))


## Helpers and apprentices are paid their ordinary hours ("used" less the
## fixed bookings of lessons and evenings) at market value; owners are
## not, they share what is left.
static func _wages(s: Dictionary, firm: Dictionary, caps: RefCounted, port: RefCounted) -> int:
	var d: Dictionary = s["firms"][firm["id"]]
	var total := 0
	for c: Dictionary in Crew.members(s, firm["id"]):
		var h := float(d["used"].get(c["who"], 0.0)) - float(d.get("fixed", {}).get(c["who"], 0.0))  # V3: fixed hours are not paid
		if c["role"] == "owner" or h <= 0.0:
			continue
		var who: Dictionary = port.person(c["who"])
		if who.is_empty():
			continue
		var skill := _main_skill(s, firm["id"], port, c["who"])
		var pay := int(h * port.hour_value(skill, port.skill(c["who"], skill)) * (float(caps.data["apprentice_rate"]) if c["role"] == "apprentice" else 1.0))
		pay = mini(pay, port.balance(firm["account"]))
		if pay > 0 and port.pay(firm["account"], who["account"], pay, "ore di lavoro"):
			total += pay
	return total


## What the owners take: half of the profit not yet taken, if the cash stays
## above a reserve for the work in hand; split by share. The capital stays.
static func _owners_take(s: Dictionary, firm: Dictionary, caps: RefCounted, port: RefCounted) -> int:
	var reserve := int(30000.0 * port.cpi())
	for o: Dictionary in Orders.live(s, firm["id"]):
		reserve += int(o["price"]) / 2
	var d: Dictionary = s["firms"][firm["id"]]
	var extra: int = mini(port.balance(firm["account"]) - reserve, int(d.get("profit", 0)) / 2)
	if extra <= 0:
		return 0
	var out := 0
	for pair: Array in Registry.split(firm, extra):
		var who: Dictionary = port.person(pair[0])
		if not who.is_empty() and int(pair[1]) > 0 and port.pay(firm["account"], who["account"], int(pair[1]), "utili"):
			out += int(pair[1])
	d["profit"] = int(d["profit"]) - out
	return out


## The skill with the most hours waiting.
static func _short_skill(s: Dictionary, fid: String, port: RefCounted) -> String:
	var waiting := {}
	for o: Dictionary in Orders.live(s, fid):
		for i in range(int(o["step"]), o["srv"]["steps"].size()):
			var step: Dictionary = o["srv"]["steps"][i]
			if step.has("skill"):
				waiting[step["skill"]] = float(waiting.get(step["skill"], 0.0)) + 1.0
	var best := ""
	for k: String in waiting:
		var weak: float = Crew.ids(s, fid).map(func(w: String) -> float: return port.skill(w, k)).max() if not Crew.ids(s, fid).is_empty() else 0.0
		if best == "" or float(waiting[k]) / (1.0 + weak) > float(waiting[best]) / (1.0 + float(Crew.ids(s, fid).map(func(w: String) -> float: return port.skill(w, best)).max())):
			best = k
	return best


static func _main_skill(s: Dictionary, fid: String, port: RefCounted, who: String) -> String:
	var best := ""
	for o: Dictionary in Orders.live(s, fid) + []:
		for step: Dictionary in o["srv"]["steps"]:
			if step.has("skill") and (best == "" or port.skill(who, step["skill"]) > port.skill(who, best)):
				best = step["skill"]
	return best


## Closing: clients' things go home as they are, materials and tools are
## sold, the firm's own pieces go to the owner, the cash to the owners.
static func close(s: Dictionary, firm: Dictionary, caps: RefCounted, port: RefCounted, why: String) -> void:
	var fid: String = firm["id"]
	for o: Dictionary in Orders.live(s, fid).duplicate():
		Orders.end(s, o, "cancelled", "closed", port)
	for m: String in s["stock"].get(fid, {}).keys():
		var n := Stock.units(s, fid, m)
		if port.pay(port.outside(), firm["account"], caps.material_price(m, port.cpi()) * n / 2, "materiali venduti"):
			Stock.add(s, fid, m, -n)
	s["stock"].erase(fid)
	for t: String in s["tools"].get(fid, {}):
		port.pay(port.outside(), firm["account"], int(caps.tool_price(t, port.cpi()) * (1.0 - float(s["tools"][fid][t])) / 2.0), "attrezzi venduti")
	s["tools"].erase(fid)
	if caps.products != null:  # P1: unsold stock is written off with a line
		caps.products.close_firm(s, fid, port)
	for id: String in s["pieces"].keys():
		var p: Dictionary = s["pieces"][id]
		if p["owner"] == fid:
			p["owner"] = firm["owner"]
			p["keeper"] = firm["owner"]
			p["at"] = "scrap"
			p.erase("for")
	var cash: int = port.balance(firm["account"])
	if cash > 0:
		for pair: Array in Registry.split(firm, cash):
			var who: Dictionary = port.person(pair[0])
			if not who.is_empty() and int(pair[1]) > 0:
				port.pay(firm["account"], who["account"], int(pair[1]), "chiusura")
	var d: Dictionary = s["firms"][fid]
	s["moves"].append({"day": port.day(), "firm": fid, "closed": why, "weeks": d["book"].size(), "crew": Crew.ids(s, fid)})
	s["firms"].erase(fid)
