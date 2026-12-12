extends RefCounted
## Phase 2 in one place (FASE_2_SERVIZI.md): what a household does with a
## broken thing, and the week of every firm that works by orders. Used the
## same way by the game (world/services_port.gd) and by the tests.
## Nothing here knows a firm's kind: only needs, steps and things.

const Stock := preload("res://scripts/enterprise/stock.gd")
const Orders := preload("res://scripts/enterprise/orders.gd")
const Manager := preload("res://scripts/enterprise/manager.gd")
const Crew := preload("res://scripts/enterprise/crew.gd")
const Registry := preload("res://scripts/enterprise/registry.gd")
const Hours := preload("res://scripts/enterprise/hours.gd")
const Lessons := preload("res://scripts/enterprise/lessons.gd")


## The open firms that work by orders, as the client sees them.
static func market(reg: Dictionary, s: Dictionary, port: RefCounted) -> Dictionary:
	var out := {}
	for f: Dictionary in reg["firms"]:
		if Registry.by_orders(f) and f["state"] == "open" and s["firms"].has(f["id"]):
			out[f["id"]] = {"services": Registry.services_of(reg, f), "fame": port.fame(f["owner"]), "open": true}
	return out


static func hours(reg: Dictionary, s: Dictionary, caps: RefCounted, port: RefCounted) -> Dictionary:
	var out := {}
	for fid: String in market(reg, s, port):
		out[fid] = Crew.capacity(s, fid, port, float(caps.data["hours_cap"]))
	return out


static func busy_with(s: Dictionary, client: String, kind: String) -> bool:
	for o: Dictionary in s["orders"]:
		if o["client"] == client and o["kind"] == kind:
			return true
	return false


## A household's thing is broken. What it does:
##   "busy" already in an order, "replaced" bought new and threw it away,
##   "firm" a service firm took it, "used" bought a restored one from a firm,
##   "craft" the town's craftsman (the caller does that repair), "none".
static func broken(reg: Dictionary, s: Dictionary, caps: RefCounted, port: RefCounted, client: String, person: String, kind: String) -> Dictionary:
	if busy_with(s, client, kind):
		return {"by": "busy"}
	var t: Dictionary = port.thing(kind)
	if t.is_empty():
		return {"by": "none"}
	var new_price := int(float(t["new"]) * port.cpi())
	var sc: Dictionary = caps.data["scrap"]
	if t.get("movable", true) and port.balance(client) > int(sc["rich"]) * new_price and absi(hash([port.seed(), client, kind, port.day()])) % 100 < int(sc["pct"]):
		if port.pay(client, port.outside(), new_price, "nuovo: " + str(t.get("label", kind)).to_lower()):
			Stock.scrap(s, client, kind, port.wear(client, kind), port.day())
			port.set_wear(client, kind, 0.0)
			return {"by": "replaced"}
	var m := market(reg, s, port)
	var h := hours(reg, s, caps, port)
	var fix := Orders.ask(s, m, caps, port, client, person, "broken_thing", kind, h, false)
	var used := Orders.ask(s, m, caps, port, client, person, "want_thing", kind, h, false) if t.get("movable", true) else {"by": "none"}
	if used["by"] == "firm" and (fix["by"] == "none" or int(used["price"]) < int(fix.get("price", 1 << 40))):
		var u := Orders.ask(s, m, caps, port, client, person, "want_thing", kind, h)
		if u["by"] == "firm":
			return {"by": "used", "order": u["order"]}
	if fix["by"] == "firm":
		return Orders.ask(s, m, caps, port, client, person, "broken_thing", kind, h)
	var asks: Dictionary = s.get_or_add("asks", {})  # asked, though no firm took it
	asks["broken_thing"] = float(asks.get("broken_thing", 0.0)) + 1.0
	return {"by": fix["by"], "offers": fix.get("offers", []) + used.get("offers", [])}


## Someone wants to learn or to be amused: only firms offer it.
static func want(reg: Dictionary, s: Dictionary, caps: RefCounted, port: RefCounted, client: String, person: String, need: String) -> Dictionary:
	return Orders.ask(s, market(reg, s, port), caps, port, client, person, need, "", hours(reg, s, caps, port))


## A work state of an older version raised to the current one, a step at a
## time. The register of hours is made by Hours.advance, in its place in the
## week. Called by week only while the register is on. Idempotent.
static func migrate(s: Dictionary) -> void:
	to_v3(s)
	if int(s["v"]) < 4:  # P5: the evenings of firms, empty until they are booked
		s["v"] = 4
		s["evenings"] = {"booked": {}, "audience": {}}


## Version 2 to 3: changes only "v" (the register comes after, see migrate).
static func to_v3(s: Dictionary) -> void:
	if int(s.get("v", 2)) < 3:
		s["v"] = 3


## The week of every firm by orders. Returns {closed: [[fid, why]], lines}.
## P5 B2 review (V3): the fixed bookings of the night come before the
## ordinary work. Each open firm starts its stretch (Crew.reset), then the
## sessions of lessons are booked, then `commit` (the caller's fixed
## bookings, as the evenings of artists), then each firm works its orders
## with what is left, and the ordinary hours are given to their weeks.
static func week(reg: Dictionary, s: Dictionary, caps: RefCounted, port: RefCounted, commit: Callable = Callable()) -> Dictionary:
	if not Hours.off:  # P2 step 2: a save of version 2 gets an empty register
		migrate(s)
		Lessons.settle(reg, s, caps, port)  # the weeks that are over, before they go
		Hours.advance(s, port)
	var closed: Array = []
	var lines := {}
	var bought := {}
	if caps.products != null:  # P1: wishes and purchases first, then the firms make and price
		var open := {}
		for f: Dictionary in reg["firms"]:
			if Registry.by_orders(f) and f["state"] == "open":
				open[f["id"]] = true
		bought = caps.products.households_week(s, open, port, port.households())
	var working: Array = []
	for f: Dictionary in reg["firms"].duplicate():
		if not Registry.by_orders(f) or f["state"] != "open":
			continue
		if not s["firms"].has(f["id"]):
			Manager.found(s, f, port, {})
		Crew.reset(s, f["id"])
		working.append(f)
	if not Hours.off:
		Lessons.book(reg, s, caps, port)  # fixed bookings first: lessons, then the caller's
	if commit.is_valid():
		commit.call()
	var cap := float(caps.data["hours_cap"])
	for f: Dictionary in working:
		if f["state"] != "open":
			continue
		if port.person(f["owner"]).is_empty():
			Manager.close(s, f, caps, port, "owner_gone")
			closed.append([f["id"], "owner_gone"])
			continue
		var r := Manager.week(s, f, caps, port, false)
		if not Hours.off:
			Crew.record(s, f["id"], port, cap)
		lines[f["id"]] = r["line"]
		if r["close"]:
			Manager.close(s, f, caps, port, r["why"])
			closed.append([f["id"], r["why"]])
	Stock.clear_scraps(s, port.day())
	var asks: Dictionary = s.get("asks", {})
	for k: String in asks:  # an average over about look_weeks weeks
		asks[k] = snappedf(float(asks[k]) * (1.0 - 1.0 / float(caps.data["founding"]["look_weeks"])), 0.01)
	return {"closed": closed, "lines": lines, "bought": bought}
