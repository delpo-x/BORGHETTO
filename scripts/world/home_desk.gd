extends RefCounted
## Leaving the family home in the world: gathers the facts for the rules of
## social/home_leaving.gd and moves people and money. `w` is the world.
## A person keeps in `home_mind` what they last thought: {seen (the job,
## partner and household they thought about), go, why (the main reason),
## since (the day they first wanted to), stop (what holds them back)}. It is
## optional: saves without it are read as they are.

const HomeLeaving := preload("res://scripts/social/home_leaving.gd")
const Lifecycle := preload("res://scripts/simulation/lifecycle.gd")
const Kinship := preload("res://scripts/simulation/kinship.gd")
const Calendar := preload("res://scripts/simulation/calendar.gd")
const NpcInteractions := preload("res://scripts/social/npc_interactions.gd")
const Purse := preload("res://scripts/economy/purse.gd")

var w: Node
var rules := HomeLeaving.new()
var _kids := {}  # parent -> children, for the week
var _bound := {}  # who is tied to the player, for the week


func _init(world: Node) -> void:
	w = world


## No rules, no money or no rent yet: the game as it was.
func on() -> bool:
	return not (rules.data.is_empty() or w._housing.data.is_empty() or w._vmoney.data.is_empty() or w.economy.is_empty()) and w.home_rent > 0.0


## Is it for week() to say where this couple, ready to live together, goes?
## Yes when one of them lives with their family of origin.
func decides(a: Dictionary, b: Dictionary) -> bool:
	if not on():
		return false
	_look()
	return _free_to_go(a) and _free_to_go(b) and (_in_family([a["id"], b["id"]], a) or _in_family([a["id"], b["id"]], b))


## Once a week, after the separated and the evicted took a home and before
## newcomers do. `weeks`: the weeks of the year that start, for birthdays.
func week(weeks: Array) -> void:
	if not on():
		return
	_look()
	var ready := _ready_pairs()
	var queue: Array = []
	for k: String in ready:
		queue.append({"id": k, "core": Array(k.split("|")), "since": w.clock.day(), "ready": true})
	for p: Dictionary in w.living():
		if int(p["age"]) < 18 or p.get("tourist", false) or ready.any(func(k: String) -> bool: return k.split("|").has(p["id"])):
			continue
		var core := _core(p)
		_think(p, core, weeks)
		if core[0] == p["id"]:
			queue.append({"id": core[0], "core": core, "ready": false})
	queue = queue.filter(func(q: Dictionary) -> bool: return q["ready"] or _agree(q))
	for q: Dictionary in queue:
		q["minors"] = (_plan(q["core"]).get("go", []) as Array).any(func(m: String) -> bool: return int(w.people_by_id[m]["age"]) < 18)
	queue.sort_custom(HomeLeaving.first)
	var events: Array = []
	for q: Dictionary in queue:
		var gone := _try(q["core"], q["ready"], events)
		if not gone and q["ready"]:
			w._live_together(q["core"], w._home_sizes(), events)
	if not events.is_empty():
		w._family_news(events)
		Log.info("World", "case proprie: %s" % ", ".join(events.map(func(e: Dictionary) -> String: return "%s %s" % [e["kind"], "+".join(e["who"])])))


func _look() -> void:
	_kids = HomeLeaving.children(w.population["people"])
	_bound = w._bound_to_player()


## Couples living apart who are ready to live together today and are ours.
func _ready_pairs() -> Array:
	var sizes: Dictionary = w._home_sizes()
	return w.couple_since.keys().filter(func(k: String) -> bool:
		var ids := k.split("|")
		return not w._couple_moves(k, sizes).is_empty() and decides(w.people_by_id[ids[0]], w.people_by_id[ids[1]]))


## `p`, with their partner if they already live together, in a fixed order.
func _core(p: Dictionary) -> Array:
	var q: Dictionary = w.people_by_id.get(str(p.get("partner", "")), {})
	if q.is_empty() or not Lifecycle.is_alive(q) or q.get("household", "") != p["household"]:
		return [p["id"]]
	var out := [p["id"], q["id"]]
	out.sort()
	return out


## Never who lives with the player or is tied to them, guests, and who still
## has to leave an ex's home.
func _free_to_go(p: Dictionary) -> bool:
	var h: Dictionary = w._household(str(p.get("household", "")))
	return Lifecycle.is_alive(p) and not h.is_empty() and not h.get("with_player", false) and str(h.get("guest_of", "")) == "" and not p.has("leaving") and not _bound.has(p["id"])


func _alive_in(h: Dictionary) -> Array:
	return (h.get("members", []) as Array).filter(func(m: String) -> bool: return w.people_by_id.has(m) and Lifecycle.is_alive(w.people_by_id[m]))


func _in_family(core: Array, p: Dictionary) -> bool:
	return HomeLeaving.in_family(core, _alive_in(w._household(str(p["household"]))), w.people_by_id, _kids)


# --- do they want to ---

func _seen(p: Dictionary) -> String:
	var home := _alive_in(w._household(str(p["household"])))
	home.sort()
	return "%s|%s|%s" % [p.get("job", ""), p.get("partner", ""), ",".join(home)]


## `p` thinks about it in the week of their birthday or when something changed
## since the last time. The first time they only take note of how they live.
func _think(p: Dictionary, core: Array, weeks: Array) -> void:
	var mind: Dictionary = p.get("home_mind", {})
	var seen := _seen(p)
	var moved := not mind.is_empty() and str(mind["seen"]) != seen
	if not _free_to_go(p) or not _in_family(core, p):
		p["home_mind"] = {"seen": seen}
	elif moved or weeks.has(Lifecycle.birthday_week(int(w.population.get("seed", 0)), p["id"])):
		_decide(p, core)
	elif mind.is_empty():
		p["home_mind"] = {"seen": seen}


func _decide(p: Dictionary, core: Array) -> bool:
	var was: Dictionary = p.get("home_mind", {})
	var r := rules.wish(p.get("traits", {}), _facts(p, core, _plan(core)))
	var mind := {"seen": _seen(p), "go": r["go"], "why": r["why"]}
	if r["go"]:
		mind["since"] = int(was["since"]) if was.get("go", false) else w.clock.day()
	p["home_mind"] = mind
	return r["go"]


func _facts(p: Dictionary, core: Array, plan: Dictionary) -> Dictionary:
	var day: int = w.clock.day()
	var pair := -1.0
	if core.size() == 2:  # a couple older than the game has no first day
		var k := NpcInteractions.key(core[0], core[1])
		pair = (day - int(w.couple_since[k])) * Calendar.weeks() if w.couple_since.has(k) else INF
	var home := _alive_in(w._household(str(p["household"])))
	var from: Dictionary = plan["from"].get(p["household"], {})
	var family := _income(home)
	var kin: Array = Lifecycle.close_family(p["id"], w.people_by_id)
	return {"job_weeks": (day - int(p.get("hired_day", 0))) * Calendar.weeks() if p.get("status", "") == "worker" and str(p.get("job", "")) != "" else 0.0,
		"pair_weeks": pair,
		"child": (plan["family"] as Array).any(func(m: String) -> bool: return int(w.people_by_id[m]["age"]) < 18 and Kinship.official_parents(w.people_by_id[m]).any(func(x: String) -> bool: return core.has(x))),
		"home": home.size(), "room": int(w._gen.pop_cat["unit_capacity"]), "costs": plan["costs"], "income": plan["income"],
		"share": float(_income(from["who"])) / family if not from.is_empty() and family > 0 else 0.0,
		"kin": not from.is_empty() and home.any(func(m: String) -> bool: return not (from["who"] as Array).has(m) and kin.has(m))}


## Did everybody in `q` say yes? Then it gets the day the last one did.
func _agree(q: Dictionary) -> bool:
	q["since"] = 0
	for id: String in q["core"]:
		var p: Dictionary = w.people_by_id[id]
		var mind: Dictionary = p.get("home_mind", {})
		if not mind.get("go", false) or not _free_to_go(p):
			return false
		q["since"] = maxi(q["since"], int(mind["since"]))
	return true


# --- can they ---

## What it would mean if `core` left: {from {household: {who, n, balance,
## costs, income, before, late}}, to (the home of theirs they go to, "" = one
## to rent), go (who moves), family (the new household), ...}. {} if none of
## them lives with their family. They go where one of them already lives on
## their own, else to an empty home one of them owns (D-185), else rent.
func _plan(core: Array) -> Dictionary:
	var out := {"from": {}, "to": "", "go": [], "alone": false}
	for id: String in core:
		var h: Dictionary = w._household(str(w.people_by_id[id]["household"]))
		if not _in_family(core, w.people_by_id[id]):
			out["to"] = h["id"]
		elif not out["from"].has(h["id"]):
			var home := _alive_in(h)
			var who := HomeLeaving.movers(core, home, w.people_by_id)
			var stay: Array = home.filter(func(m: String) -> bool: return not who.has(m))
			var rents: bool = w._pays_rent(h)
			out["from"][h["id"]] = {"who": who, "n": who.size(), "balance": Purse.balance(w.economy, h["id"]), "late": w.arrears.has(h["id"]),
				"costs": _costs(stay, rents, h["id"]), "dues": _dues(stay), "income": _income(stay), "before": _income(home) - _costs(home, rents, h["id"]) - _dues(home)}
			out["go"].append_array(who)
			out["alone"] = out["alone"] or HomeLeaving.alone(stay, w.people_by_id)
	if (out["from"] as Dictionary).is_empty():
		return {}
	if out["to"] == "":
		for k: Dictionary in w._kept_homes():
			if core.has(str(k["owner"])):
				out["to"] = k["id"]
				break
	var to: Dictionary = w._household(out["to"])
	var family: Array = _alive_in(to) + out["go"]
	out.merge({"family": family, "heads": family.size(), "own": Purse.balance(w.economy, out["to"]), "late": w.arrears.has(out["to"]),
		"contract": int(w.home_rent * float(w._housing.data["lease"]["new_weeks"]) / 2.0) if to.is_empty() else 0,
		"costs": _costs(family, to.is_empty() or w._pays_rent(to), out["to"]), "dues": _dues(family), "income": _income(family)})
	return out


## What `who` spend in a week in household `hid`: food, bills, rent, and the
## instalments of its debts and of the empty homes they own.
func _costs(who: Array, rents: bool, hid: String) -> int:
	var d: Dictionary = w._vmoney.data
	var food := 0
	for m: String in who:
		food += int(d["food_adult" if int(w.people_by_id[m]["age"]) >= 18 else "food_minor"])
	var market: bool = not w._market.data.is_empty()
	var out := int(food * (w._market.food_index(w.market) if market else 1.0)) + int(float(d["bills"]) * (w._market.index_of(w.market, "energy") if market else 1.0))
	out += int(round(w.home_rent)) if rents else 0
	out += int(w.mortgages.get(hid, {}).get("instalment", 0)) + int(w.npc_loans.get(hid, {}).get("instalment", 0))
	for k: Dictionary in w._kept_homes():
		if k["id"] != hid and who.has(str(k["owner"])):
			out += int(w.mortgages.get(k["id"], {}).get("instalment", 0))
	return out


## What a home of `who` also pays in a week, on average, at today's prices.
## Once a home: local tax, church offering, bank account, services. For each
## person: doctors and the repair of what they wear out. Not shopping, works
## on the home or what a craftsman buys for the job.
func _dues(who: Array) -> int:
	if who.is_empty():
		return 0
	var d: Dictionary = w._vmoney.data
	var cpi: float = w._cpi()
	var tax := int(float(d["local_tax"]) * cpi)
	var bills := int(float(d["bills"]) * (w._market.index_of(w.market, "energy") if not w._market.data.is_empty() else 1.0))
	var out: float = tax + int(float(d["church_offering"]) * cpi) + w._home_service
	if w._credit.data.has("bank"):
		out += int(float(w._credit.data["bank"]["household_fee"]) * cpi) + w._credit.cut("bill", bills + tax)
	var visit := _visit()
	var wear := 0.0
	for thing: String in w._wear.data.get("things", {}):
		var t: Dictionary = w._wear.data["things"][thing]
		wear += w._wear.used(thing, float(t["uses"]), 1.0) * w._repair_cost(t)
	for m: String in who:
		out += _visits(w.people_by_id[m]) * visit + wear
	return int(out)


## What a visit costs on average: an operation, a specialist or the doctor.
func _visit() -> float:
	var c: Dictionary = w._care.data
	if c.is_empty():
		return 0.0
	var operation := float(c["operation_pct"]) / 100.0
	var specialist := float(c["specialist_pct"]) / 100.0
	return operation * w._care_price("operation") + specialist * w._care_price("specialist") + (1.0 - operation - specialist) * w._care_price("visit")


## Visits `p` needs in a week on average: who is ill, else the ordinary ones.
func _visits(p: Dictionary) -> float:
	if w._care.data.is_empty():
		return 0.0
	var ill := 0.0
	for q: Dictionary in w._quirks.data.get("quirks", []):
		if q["id"] == "sick":
			ill = w._quirks.rate(q, p) / 100.0
	return ill + (1.0 - ill) * float(w._care.data["routine_pct"]) / 100.0


## What `who` earn in a week: work and pensions, not benefits.
func _income(who: Array) -> int:
	var out := 0
	for m: String in who:
		var p: Dictionary = w.people_by_id[m]
		if str(p.get("job", "")) != "":
			for part: Variant in (w._estate()["income"].get(m, {}) as Dictionary).values():
				out += int(part)
		elif p.get("status", "") == "retired":
			out += int(float(w._vmoney.data["pension"]) * w._cpi())
	return out


# --- they go ---

## `core` leave if they can. `ready`: a couple about to live together, asked
## here if they want a home of their own. Returns whether they went.
func _try(core: Array, ready: bool, events: Array) -> bool:
	var plan := _plan(core)
	if plan.is_empty():
		return false
	var people: Array = core.map(func(id: String) -> Dictionary: return w.people_by_id[id])
	if ready:
		var yes := people.map(func(p: Dictionary) -> bool: return _decide(p, core))
		if yes.has(false):
			return false
	var r := rules.money(plan)
	var free: Array = w._free_homes(w._live_households()) if plan["to"] == "" else []
	if r["stop"] == "" and plan["to"] == "" and free.is_empty():
		r["stop"] = "casa"
	if r["stop"] != "":
		for p: Dictionary in people:
			p["home_mind"]["stop"] = r["stop"]
		return false
	var why := rules.told(people.map(func(p: Dictionary) -> String: return p["home_mind"]["why"]))
	var to: Dictionary = w._household(plan["to"])
	var host := ""
	if to.is_empty():
		to = _new_home(free)
	elif w._is_kept(to):  # its owner comes back (D-185)
		host = str(to["owner"])
		to.erase("moved_away")
		to.erase("owner")
	else:
		host = core[0] if w.people_by_id[core[0]]["household"] == to["id"] else core[1]
	for hid: String in r["pay"]:
		w.economy = w._purse.pay(w.economy, hid, to["id"], r["pay"][hid], "aiuto per andare a vivere da soli", w.clock.day(), 0)["state"]
	var joins: bool = not _alive_in(to).is_empty()
	for hid: String in plan["from"]:
		w._move_in(plan["from"][hid]["who"].map(func(m: String) -> Dictionary: return w.people_by_id[m]), w._household(hid), to)
	for p: Dictionary in people:
		p.erase("moved_in")
		if host != "" and p["id"] != host:
			p["moved_in"] = true  # who leaves if they break up
		p["home_mind"] = {"seen": _seen(p)}
	if joins:
		events.append({"kind": "convivenza", "who": [core[0] if core[1] == host else core[1], host], "extra": []})
		return true
	to["kind"] = "family" if (plan["family"] as Array).size() > 1 else "single"
	var e := {"kind": "casa propria", "who": core, "extra": []}
	if why != "":
		e["why"] = why
	events.append(e)
	return true


## A household with nobody in it yet, tenant of a free home: the player's
## first. The empty lease makes the notary ask for the whole contract.
func _new_home(free: Array) -> Dictionary:
	var pick: String = free[0]
	for k: String in free:
		if w.owned_units.has(k):
			pick = k
			break
	var hid := "hh_%03d" % ((w.population["households"] as Array).size() + 1)
	while w._hh_exists(hid):
		hid += "b"
	var h := {"id": hid, "kind": "single", "members": [], "home": pick.get_slice("#", 0), "unit": int(pick.get_slice("#", 1)), "renter": true, "lease": ""}
	(w.population["households"] as Array).append(h)
	w.economy = Purse.endow(w.economy, hid, 0, w.clock.day())
	return h
