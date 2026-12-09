extends RefCounted
## Products made by firms of phase 2 and the wish to buy them (P1,
## docs/FASE_2_P1_PRODOTTI.md). No list of products: a maker combines the
## dimensions of products.json into one, which is kept for good with an id.
## A person gets an interest, may discover products, values them against the
## alternatives and buys only what is worth more to them than its price, out
## of a part of the household's free spending. Money only moves through the
## port. State in `s`: products, lines, interest, known, spent, reserved,
## why_not. Pure, apart from the state it is given.

const Stock := preload("res://scripts/enterprise/stock.gd")
const Crew := preload("res://scripts/enterprise/crew.gd")

var data: Dictionary = {}


func load_default() -> bool:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/definitions/enterprise/products.json"))
	return data is Dictionary and data.has("functions")


## Materials of the service firms are materials of products too.
func bind(caps: RefCounted) -> void:
	caps.products = self
	for m: String in caps.data["materials"]:
		if not data["materials"].has(m):
			data["materials"][m] = caps.data["materials"][m]


# --- what a product is -----------------------------------------------------

## Product ideas a person could make: [{fn, skill, kind, material}].
func ideas(skills: Dictionary, port: RefCounted, floor: float) -> Array:
	var out: Array = []
	var ids: Array = skills.keys()
	ids.sort()
	for sk: String in ids:
		if float(skills[sk]) < floor or not data["makers"].has(sk):
			continue
		var m: String = data["makers"][sk]
		if (data["material_of_food"] as Array).has(m):
			out.append({"fn": "eat", "skill": sk, "kind": "", "material": m})
			continue
		for kind: String in port.kinds():
			var t: Dictionary = port.thing(kind)
			if t.get("movable", true) and str(t.get("field", "")) == sk:
				out.append({"fn": "replace", "skill": sk, "kind": kind, "material": m})
		out.append({"fn": "decorate", "skill": sk, "kind": "", "material": m})
		out.append({"fn": "play", "skill": sk, "kind": "", "material": m})
	return out


## A new product of firm `fid` from an idea; `seed` picks style and size.
func invent(s: Dictionary, fid: String, idea: Dictionary, level: float, port: RefCounted, seed: Variant) -> String:
	var styles: Array = data["styles"].keys()
	styles.sort()
	var sizes: Array = data["sizes"].keys()
	sizes.sort()
	var h := absi(hash([port.seed(), fid, seed, idea["fn"], idea["kind"]]))
	var style: String = idea.get("style", styles[h % styles.size()])
	var size: String = idea.get("size", sizes[(h / 7) % sizes.size()]) if idea["fn"] != "eat" else "piccolo"
	var p := _shape(idea["fn"], idea["kind"], idea["material"], size, port)
	if p.is_empty():
		return ""
	var id := Stock._id(s, "prd")
	p.merge({"id": id, "firm": fid, "skill": idea["skill"], "style": style, "size": size, "fn": idea["fn"], "kind": idea["kind"], "material": idea["material"],
		"level": snappedf(level, 0.1), "made": port.day(), "state": "active", "price": 0, "step": float(data["price_step_max"]), "dir": 0,
		"last_sale": port.day(), "sold": 0, "history": [[port.day(), "nato", 0]], "account": str(idea.get("account", "")), "maker": str(idea.get("maker", ""))})
	p["name"] = _name(p, port)
	# materials and the maker's hours at what they are worth, plus a margin
	# the maker's hours count at what they are worth, owner or not
	p["labour"] = int(float(p["hours"]) * (1.5 - clampf(level, 0.0, 100.0) / 100.0) * float(port.hour_value(idea["skill"], level)))
	# first price: never under cost plus margin; up to a share of what buyers see in it
	var seen: float = float(p["value"]) * port.cpi() * float(data["start_value_share"]) * pow(clampf(level, 1.0, 100.0) / 50.0, float(data["value"]["quality_power"]))
	p["price"] = maxi(int(unit_cost(p, port) * (1.0 + float(data["margin"]))), int(seen))
	(s.get_or_add("products", {}) as Dictionary)[id] = p
	return id


## Value, hours and materials of a product from its dimensions.
func _shape(fn: String, kind: String, m: String, size: String, port: RefCounted) -> Dictionary:
	var z: Dictionary = data["sizes"][size]
	var value := 0.0
	var hours := 0.0
	var units := 1
	var bulky := false
	if fn == "replace":
		var t: Dictionary = port.thing(kind)
		if t.is_empty():
			return {}
		value = float(t["new"])
		hours = float(t["hours"]) * 1.5
		for k: String in t.get("materials", {}):
			units += int(t["materials"][k])
		units -= 1
		bulky = t.get("bulky", false)
	else:
		var f: Dictionary = data["functions"][fn]
		value = float(f["value"])
		hours = float(f["hours"])
		units = int(f["units"])
	units = maxi(1, units * int(z["units"]))
	var price_m := material_price(m, 1.0)
	return {"value": int(value * float(z["value"])), "hours": snappedf(hours * float(z["hours"]), 0.01), "materials": {m: units},
		"cost": price_m * units, "bulky": bulky or size == "grande" and fn == "replace",
		"perish": int(data["functions"].get(fn, {}).get("perish_weeks", 0))}


func material_price(m: String, cpi: float) -> int:
	return int(float(data["materials"].get(m, 0)) * cpi)


func _name(p: Dictionary, port: RefCounted) -> String:
	var what := str(port.thing(p["kind"]).get("label", p["kind"])) if p["fn"] == "replace" else str(data["functions"][p["fn"]]["label"])
	return "%s %s, %s, %s" % [what.left(1).to_upper() + what.substr(1), "di " + str(data["labels"].get(p["material"], p["material"])), p["style"], p["size"]]


# --- the firm: lines, making, prices, unsold ----------------------------------

## The firm's line of products for one idea; the first product is invented.
func start_line(s: Dictionary, fid: String, idea: Dictionary, level: float, port: RefCounted) -> String:
	var lines: Array = (s.get_or_add("lines", {}) as Dictionary).get_or_add(fid, [])
	lines.append(idea)
	return invent(s, fid, idea, level, port, lines.size())


func of_firm(s: Dictionary, fid: String) -> Array:
	var out: Array = []
	for id: String in s.get("products", {}):
		if s["products"][id]["firm"] == fid:
			out.append(id)
	out.sort()
	return out


func pieces_of(s: Dictionary, pid: String) -> Array:
	var out: Array = []
	for id: String in s["pieces"]:
		if s["pieces"][id].get("prod", "") == pid:
			out.append(id)
	out.sort()
	return out


## Makes what is reserved, then up to a stock that lasts `stock_weeks` of
## recent sales, within space and money. Hours come from `left` and are
## booked; `buy(material, units)` pays for materials. Returns hours used.
func produce(s: Dictionary, firm: Dictionary, caps: RefCounted, port: RefCounted, left: Dictionary, buy: Callable) -> float:
	var fid: String = firm["id"]
	var used := 0.0
	var room := int(data["space"]["site" if not (firm["sites"] as Array).is_empty() else "home"]) - _stocked(s, fid)
	for pid: String in of_firm(s, fid):
		var p: Dictionary = s["products"][pid]
		if p["state"] != "active":
			continue
		var want := _reserved(s, pid).size()
		var have := pieces_of(s, pid).size()
		# stock follows recent sales; a lasting thing keeps one in the window at the
		# start, food is made only for what is asked or what surely sells before
		# it goes off
		var rate: float = float(recent(p, port)) / float(data["recent_weeks"])
		var shown := 1 if int(p["perish"]) == 0 and int(p["sold"]) == 0 and port.day() - int(p["made"]) < 28 else 0
		var target := want + maxi(shown, (floori(rate * minf(float(data["stock_weeks"]), float(p["perish"]))) if int(p["perish"]) > 0 else ceili(rate * float(data["stock_weeks"]))) if rate > 0.0 else 0)
		while have < target and room > 0:
			var who := _maker(s, fid, p, port, left)
			if who == "":
				break
			var h := float(p["hours"]) * (1.5 - clampf(port.skill(who, p["skill"]), 0.0, 100.0) / 100.0)
			if not _buy_all(s, fid, p["materials"], buy):
				_note(p, port, "senza materiali", 0)
				return used
			Stock.use(s, fid, p["materials"])
			left[who] = float(left[who]) - h
			Crew.book(s, fid, who, h)
			port.learn(who, p["skill"], h, port.skill(who, p["skill"]))
			used += h
			var q := clampf(port.skill(who, p["skill"]) + float(absi(hash([port.seed(), pid, have, port.day()])) % 21 - 10), 1.0, 100.0)
			var id := Stock._id(s, "pc")
			s["pieces"][id] = {"kind": p["kind"] if p["kind"] != "" else p["fn"], "owner": fid, "keeper": fid, "wear": 0.0, "quality": snappedf(q / 100.0, 0.01),
				"at": "firm", "since": port.day(), "prod": pid, "cost": material_price(p["material"], port.cpi()) * int(p["materials"].values()[0])}
			have += 1
			room -= 1
			_deliver_reserved(s, pid, port)
	return used


## Pieces sold in the last recent_weeks.
func recent(p: Dictionary, port: RefCounted) -> int:
	var n := 0
	for h: Array in p["history"]:
		if h[1] == "venduto" and port.day() - int(h[0]) < int(data["recent_weeks"]) * 7:
			n += 1
	return n


func _buy_all(s: Dictionary, fid: String, need: Dictionary, buy: Callable) -> bool:
	for m: String in need:
		var short := int(need[m]) - Stock.units(s, fid, m)
		if short > 0 and not buy.call(m, short):
			return false
	return true


func _maker(s: Dictionary, fid: String, p: Dictionary, port: RefCounted, left: Dictionary) -> String:
	var best := ""
	for who: String in left:
		var h := float(p["hours"]) * (1.5 - clampf(port.skill(who, p["skill"]), 0.0, 100.0) / 100.0)
		if float(left[who]) >= h and (best == "" or port.skill(who, p["skill"]) > port.skill(best, p["skill"])):
			best = who
	return best


func _stocked(s: Dictionary, fid: String) -> int:
	var n := 0
	for id: String in s["pieces"]:
		if s["pieces"][id].get("prod", "") != "" and s["pieces"][id]["owner"] == fid:
			n += 1
	return n


func _reserved(s: Dictionary, pid: String) -> Array:
	return (s.get("reserved", []) as Array).filter(func(r: Dictionary) -> bool: return r["prod"] == pid)


## A made piece goes to the first who reserved it, if they can still pay.
func _deliver_reserved(s: Dictionary, pid: String, port: RefCounted) -> void:
	for r: Dictionary in _reserved(s, pid):
		var pieces := pieces_of(s, pid)
		if pieces.is_empty():
			return
		s["reserved"].erase(r)
		if port.balance(r["hh"]) >= int(r["price"]):
			_sell(s, pid, pieces[0], r["hh"], r["who"], int(r["price"]), port)
		else:
			_why_not(s, "could_not_pay_reserved")


## Prices and the unsold, once a town week. Returns cents written off.
func firm_week(s: Dictionary, fid: String, port: RefCounted, caps: RefCounted, level: float) -> int:
	var lost := 0
	for pid: String in of_firm(s, fid):
		var p: Dictionary = s["products"][pid]
		var stock := pieces_of(s, pid)
		# perishables thrown away when old
		if int(p["perish"]) > 0:
			for id: String in stock.duplicate():
				if port.day() - int(s["pieces"][id]["since"]) >= int(p["perish"]) * 7:
					lost += _dispose(s, pid, id, port, "scaduto")
					stock.erase(id)
		var quiet: int = (port.day() - int(p["last_sale"])) / 7
		match str(p["state"]):
			"active":
				if quiet >= int(data["withdraw_weeks"]):
					p["state"] = "liquidating" if not stock.is_empty() else "withdrawn"
					p["since_state"] = port.day()
					_note(p, port, "ritirato" if stock.is_empty() else "in liquidazione", 0)
					for r: Dictionary in _reserved(s, pid):
						s["reserved"].erase(r)
					_replace_line(s, fid, p, level, port)
				else:
					_price(p, stock.size(), port)
			"liquidating":
				p["price"] = maxi(1, int(float(p["price"]) * (1.0 - float(data["liquidate_step"]))))
				if stock.is_empty():
					p["state"] = "withdrawn"
					_note(p, port, "ritirato", 0)
				elif (port.day() - int(p["since_state"])) / 7 >= int(data["liquidate_weeks"]):
					for id: String in stock:
						lost += _dispose(s, pid, id, port, "smaltito")
					p["state"] = "withdrawn"
					_note(p, port, "ritirato", 0)
	return lost


## Materials and the hours of work in one piece, at today's prices.
func unit_cost(p: Dictionary, port: RefCounted) -> float:
	return float(p["cost"]) * port.cpi() + float(p.get("labour", 0))


## A gradual move: half way to the target, never more than the step, the
## step halved when the direction turns; never under cost and the minimum
## margin. A firm may still guess wrong.
## Food made to order has no window: weeks without orders count as unsold.
func _price(p: Dictionary, stock: int, port: RefCounted) -> void:
	var sold_week := int(p.get("week_sold", 0))
	p["week_sold"] = 0
	var dir := 0
	if (stock > 0 or int(p["perish"]) > 0) and sold_week == 0 and port.day() - int(p["made"]) >= 14:
		dir = -1
	elif stock == 0 and sold_week > 0:
		dir = 1
	if dir == 0:
		return
	if int(p["dir"]) != 0 and dir != int(p["dir"]):
		p["step"] = float(p["step"]) / 2.0
	p["dir"] = dir
	var floor: int = int(unit_cost(p, port) * (1.0 + float(data["margin_min"])))
	p["price"] = maxi(floor, int(float(p["price"]) * (1.0 + dir * minf(float(p["step"]), float(data["price_step_max"])))))


func _dispose(s: Dictionary, pid: String, piece: String, port: RefCounted, why: String) -> int:
	var c := int(s["pieces"][piece].get("cost", 0))
	s["pieces"].erase(piece)
	_note(s["products"][pid], port, why, c)
	return c


## A withdrawn product gives way to a variant of the same idea.
func _replace_line(s: Dictionary, fid: String, p: Dictionary, level: float, port: RefCounted) -> void:
	var live := of_firm(s, fid).filter(func(x: String) -> bool: return s["products"][x]["state"] == "active")
	if live.size() >= int(data["max_lines"]):
		return
	var idea := {"fn": p["fn"], "skill": p["skill"], "kind": p["kind"], "material": p["material"], "account": p["account"], "maker": p["maker"]}
	invent(s, fid, idea, port.skill(p["maker"], p["skill"]) if p["maker"] != "" else level, port, [p["id"], "variante"])


func _note(p: Dictionary, port: RefCounted, what: String, cents: int) -> void:
	(p["history"] as Array).append([port.day(), what, cents])
	while p["history"].size() > 40:
		p["history"].pop_front()


# --- people: interest, discovery, value, purchase -----------------------------

## One town week of wishes and purchases for every household.
func households_week(s: Dictionary, firms: Dictionary, port: RefCounted, hhs: Array) -> Dictionary:
	var bought := {}
	for hh: String in hhs:
		var adults: Array = port.members(hh)
		for who: String in adults:
			_interests(s, hh, who, port)
		_discover(s, hh, adults, firms, port)
		var c := _shop(s, hh, adults, firms, port)
		if c > 0:
			bought[hh] = c
	return bought


func _interests(s: Dictionary, hh: String, who: String, port: RefCounted) -> void:
	var ins: Dictionary = (s.get_or_add("interest", {}) as Dictionary).get_or_add(who, {})
	var cfg: Dictionary = data["interest"]
	var w := float(port.weeks())
	for k: String in ins.keys():
		ins[k] = snappedf(float(ins[k]) * pow(1.0 - float(cfg["fade"]), w), 0.01)
		if float(ins[k]) < float(cfg["drop"]):
			ins.erase(k)
	for kind: String in port.kinds():
		if port.thing(kind).get("movable", true) and port.wear(hh, kind) >= float(cfg["worn"]):
			ins["replace:" + kind] = maxf(float(ins.get("replace:" + kind, 0.0)), snappedf(port.wear(hh, kind), 0.01))
	var roll := absi(hash([port.seed(), who, port.day(), "voglia"])) % 1000
	var fond := absi(hash([port.seed(), who, "gola"])) % 100
	if fond < int(cfg["eat_pct"]) and roll < int(300 * w):
		ins["eat"] = 0.6
	if port.balance(hh) > int(float(cfg["rich_reserves"]) * port.reserve(hh)) and absi(hash([port.seed(), who, "casa"])) % 100 < int(cfg["decorate_pct"]) * 4 and roll < int(150 * w):
		ins["decorate"] = 0.5
	if port.has_kids(hh) and absi(hash([port.seed(), who, "figli"])) % 100 < int(cfg["play_pct"]) * 4 and roll < int(150 * w):
		ins["play"] = 0.5
	if ins.is_empty():
		s["interest"].erase(who)


func _discover(s: Dictionary, hh: String, adults: Array, firms: Dictionary, port: RefCounted) -> void:
	var pool: Array = []
	for pid: String in s.get("products", {}):
		var p: Dictionary = s["products"][pid]
		if p["state"] in ["active", "liquidating"] and firms.has(p["firm"]):
			pool.append(pid)
	if pool.is_empty():
		return
	pool.sort()
	var known: Dictionary = (s.get_or_add("known", {}) as Dictionary).get_or_add(hh, {})
	var d: Dictionary = data["discover"]
	for who: String in adults:
		var cur := float(port.trait_of(who, "curiosity"))
		var chance := (float(d["base"]) + float(d["curiosity"]) * cur) * float(port.weeks())
		var wants: Dictionary = s.get("interest", {}).get(who, {})
		if not wants.is_empty():
			chance += float(d["search"])  # someone who wants something asks around
		var h := absi(hash([port.seed(), who, port.day(), "scopre"]))
		if float(h % 1000) / 1000.0 >= minf(chance, 0.95):
			continue
		# what they come across: something a friend has, or a shop window
		var friends: Array = port.acquainted(hh)
		var seen := ""
		for f: String in friends:
			for pid: String in s.get("owned", {}).get(f, {}):
				if pool.has(pid) and not known.has(pid):
					seen = pid
					break
			if seen != "":
				break
		if seen == "":
			var pick: Array = pool.filter(func(x: String) -> bool: return not known.has(x) and (wants.is_empty() or _matches(s["products"][x], wants)))
			if pick.is_empty():
				continue
			seen = pick[(h / 1000) % pick.size()]
		known[seen] = port.day()


func _matches(p: Dictionary, wants: Dictionary) -> bool:
	return wants.has(p["fn"]) or wants.has("replace:" + str(p["kind"]))


## Free money this week: a share of the free spending, never below the reserve,
## and no more than a share a year of what is above it.
func budget(s: Dictionary, hh: String, port: RefCounted) -> int:
	var above: int = port.balance(hh) - port.reserve(hh)
	if above <= 0:
		return 0
	var spent := 0
	var keep: Array = []
	for x: Array in s.get("spent", {}).get(hh, []):
		if port.day() - int(x[0]) < 364:
			spent += int(x[1])
			keep.append(x)
	if s.get("spent", {}).has(hh):
		s["spent"][hh] = keep
	var week := int(float(port.free_spend(hh)) * float(data["max_share"]) * float(port.weeks()))
	var year := int(float(above) * float(data["year_share"])) - spent
	return maxi(0, mini(mini(week, year), above))


## The most `who` would give for product `p`, piece quality `q` (0..1).
func worth(s: Dictionary, p: Dictionary, q: float, who: String, hh: String, port: RefCounted) -> int:
	var v: Dictionary = data["value"]
	var wants: Dictionary = s.get("interest", {}).get(who, {})
	var want := float(wants.get(p["fn"], wants.get("replace:" + str(p["kind"]), 0.0)))
	if want <= 0.0:
		if p["fn"] in ["eat", "decorate"]:
			want = float(v["no_interest"])
		else:
			return 0
	var f: String = data["functions"][p["fn"]]["for"]
	if f == "kids" and not port.has_kids(hh) or f == "adult" and int(port.person(who).get("age", 0)) < 18:
		return 0
	var like := 0.5 * (taste(who, p["style"], port) + taste(who, p["material"], port))
	var owned := int(s.get("owned", {}).get(hh, {}).get(p["id"], 0))
	if p["fn"] == "eat":
		owned = 0
	var cents: float = float(p["value"]) * port.cpi() * want * pow(q / 0.5, float(v["quality_power"])) * maxf(0.0, 1.0 + float(v["taste"]) * like) \
		* (0.6 + port.fame(_owner_of(p, port)) / 125.0) / (1.0 + float(v["owned_cut"]) * owned)
	return int(cents)


func _owner_of(p: Dictionary, port: RefCounted) -> String:
	return str(p.get("maker", ""))


## Own taste of a person, -1..1, older people lean to the old styles.
func taste(who: String, kind: String, port: RefCounted) -> float:
	var t := float(absi(hash([port.seed(), who, kind, "gusto"])) % 201 - 100)
	var old := float((data["styles"].get(kind, {}) as Dictionary).get("old", 0))
	return clampf((t + old * clampf((int(port.person(who).get("age", 40)) - 45) / 15.0, -1.0, 1.0) * 20.0) / 100.0, -1.0, 1.0)


## At most one purchase a week per household: the one worth most over its price.
func _shop(s: Dictionary, hh: String, adults: Array, firms: Dictionary, port: RefCounted) -> int:
	var known: Dictionary = s.get("known", {}).get(hh, {})
	if known.is_empty():
		return 0
	var money := budget(s, hh, port)
	if money <= 0:
		_why_not(s, "below_reserve" if port.balance(hh) <= port.reserve(hh) else "budget_used")
		return 0
	var best := {}
	var seen_reason := ""
	for pid: String in known.keys():
		if not s.get("products", {}).has(pid):
			known.erase(pid)
			continue
		var p: Dictionary = s["products"][pid]
		if not p["state"] in ["active", "liquidating"] or not firms.has(p["firm"]):
			continue
		var stock := pieces_of(s, pid)
		var q := float(s["pieces"][stock[0]]["quality"]) if not stock.is_empty() else float(p["level"]) / 100.0
		for who: String in adults:
			var w := worth(s, p, q, who, hh, port)
			if w <= 0:
				seen_reason = seen_reason if seen_reason != "" else "not_interested"
				continue
			if w < int(p["price"]):
				seen_reason = "too_dear"
				continue
			if int(p["price"]) > money:
				seen_reason = "over_budget"
				continue
			if p["fn"] == "replace" and _outside_better(p, w, port):
				seen_reason = "better_outside"
				continue
			if stock.is_empty() and p["state"] != "active":
				continue
			var gain := w - int(p["price"])
			if best.is_empty() or gain > int(best["gain"]):
				best = {"pid": pid, "who": who, "gain": gain, "piece": stock[0] if not stock.is_empty() else ""}
	if best.is_empty():
		_why_not(s, seen_reason if seen_reason != "" else "nothing_for_them")
		return 0
	var p: Dictionary = s["products"][best["pid"]]
	var price := int(p["price"])
	if best["piece"] == "":
		(s.get_or_add("reserved", []) as Array).append({"prod": best["pid"], "hh": hh, "who": best["who"], "price": price, "day": port.day()})
		return 0
	return price if _sell(s, best["pid"], best["piece"], hh, best["who"], price, port) else 0


## New from out of town is the alternative for things of the house.
func _outside_better(p: Dictionary, w: int, port: RefCounted) -> bool:
	var t: Dictionary = port.thing(p["kind"])
	var out := int(float(t.get("new", 0)) * port.cpi())
	if out <= 0:
		return false
	# what a plain new one from out of town is worth to them, same want, average make
	var out_worth := int(float(w) * float(t["new"]) / maxf(float(p["value"]), 1.0))
	return out_worth - out > w - int(p["price"])


func _sell(s: Dictionary, pid: String, piece: String, hh: String, who: String, price: int, port: RefCounted) -> bool:
	var p: Dictionary = s["products"][pid]
	if not port.pay(hh, _account(p, port), price, "acquisto: " + str(p["name"]).to_lower()):
		return false
	_spend(s, hh, price, port)
	var under: int = int(unit_cost(p, port)) - price
	if under > 0:  # only in liquidation: the loss is written down
		_note(p, port, "sotto costo", under)
	var fd: Dictionary = s["firms"].get(p["firm"], {})
	fd["sales"] = int(fd.get("sales", 0)) + price
	fd["sold_n"] = int(fd.get("sold_n", 0)) + 1
	p["sold"] = int(p["sold"]) + 1
	p["week_sold"] = int(p.get("week_sold", 0)) + 1
	p["last_sale"] = port.day()
	_note(p, port, "venduto", price)
	s["pieces"].erase(piece)
	if p["fn"] == "replace":
		if port.wear(hh, p["kind"]) > 0.0:
			Stock.scrap(s, hh, p["kind"], port.wear(hh, p["kind"]), port.day())
		port.set_wear(hh, p["kind"], 0.0)
	if p["fn"] != "eat":
		var o: Dictionary = (s.get_or_add("owned", {}) as Dictionary).get_or_add(hh, {})
		o[pid] = int(o.get(pid, 0)) + 1
	var ins: Dictionary = s.get("interest", {}).get(who, {})
	ins.erase(p["fn"])
	ins.erase("replace:" + str(p["kind"]))
	return true


func _account(p: Dictionary, _port: RefCounted) -> String:
	return str(p.get("account", ""))


func _spend(s: Dictionary, hh: String, cents: int, port: RefCounted) -> void:
	((s.get_or_add("spent", {}) as Dictionary).get_or_add(hh, []) as Array).append([port.day(), cents])


func _why_not(s: Dictionary, why: String) -> void:
	var w: Dictionary = s.get_or_add("why_not", {})
	w[why] = int(w.get(why, 0)) + 1


# --- makers: who starts making things -----------------------------------------

## Wishes nobody can answer yet, by what they are for: {fn or replace:kind: people}.
func unmet(s: Dictionary) -> Dictionary:
	var out := {}
	for who: String in s.get("interest", {}):
		for k: String in s["interest"][who]:
			out[k] = int(out.get(k, 0)) + 1
	for pid: String in s.get("products", {}):
		var p: Dictionary = s["products"][pid]
		if p["state"] == "active":
			var k: String = "replace:" + str(p["kind"]) if p["fn"] == "replace" else str(p["fn"])
			out[k] = maxi(0, int(out.get(k, 0)) - 6)
	return out


## Once a town week some villagers think of making things to sell, with the
## same comparison of jobs as everyone (career.gd). What they look at is the
## wishes they hear around them, never a target of firms. Returns the firms.
func found_week(reg: Dictionary, s: Dictionary, caps: RefCounted, port: RefCounted, adults: Array, busy: Dictionary) -> Array:
	const Career := preload("res://scripts/enterprise/career.gd")
	const Registry := preload("res://scripts/enterprise/registry.gd")
	const Manager := preload("res://scripts/enterprise/manager.gd")
	var fo: Dictionary = caps.data["founding"]
	var wants := unmet(s)
	var made: Array = []
	for who: String in adults:
		if busy.has(who) or absi(hash([port.seed(), who, port.day(), "bottega"])) % 1000 >= int(float(fo["pct_week"]) * port.weeks()):
			continue
		var p: Dictionary = port.person(who)
		if p.is_empty() or int(p.get("age", 0)) < 18:
			continue
		var skills: Dictionary = port.skills_of(who)
		var best := {}
		var best_n := 0
		for idea: Dictionary in ideas(skills, port, float(fo["teach_min"])):
			var k: String = "replace:" + str(idea["kind"]) if idea["fn"] == "replace" else str(idea["fn"])
			var n := int(wants.get(k, 0))
			if n > best_n:
				best_n = n
				best = idea
		if best.is_empty():
			continue
		var lv := float(skills.get(best["skill"], 0.0))
		var shape := _shape(best["fn"], best["kind"], best["material"], "medio", port)
		var room := maxf(48.0 - port.busy(who), 0.0)
		# a few of those who want it would buy in a month, at a modest margin
		var expected := int(minf(float(best_n) * 0.25, 8.0) * float(shape["value"]) * port.cpi() * float(data["margin"]) * 4.33 / 4.0)
		var tools: int = caps.tool_price("bench", port.cpi()) if best["fn"] != "eat" else 0
		var r := Career.decide({"now": port.income(who), "expected": expected, "doubt": 0.6, "fit": lv / 100.0, "costs": tools,
			"stability": port.stability(who), "wish": port.wish(who), "prudence": port.prudence(who),
			"savings": port.balance(p["account"]), "need": port.need(p["account"]), "can_spare": room >= 4.0})
		(s.get_or_add("choices", []) as Array).append({"day": port.day(), "who": who, "go": r["go"], "why": r["why"], "plan": ["prodotti: " + str(best["fn"])]})
		while s["choices"].size() > 300:
			s["choices"].pop_front()
		if r["go"] == "stay":
			continue
		var hours := float(fo["full"]) if r["go"] == "leave" else minf(float(fo["spare"]), room)
		if r["go"] == "leave":
			port.leave_job(who)
		var plan := [{"title": "Fatti a mano", "need": "want_thing", "steps": [{"do": "make", "skill": best["skill"]}, {"do": "sell", "on": "piece"}]}]
		var f := Registry.open_service(reg, plan, "", "", "", who, port.day(), [{"who": who, "share": 10000}])
		if f.is_empty():
			continue
		Manager.found(s, f, port, {who: hours})
		port.pay(p["account"], f["account"], mini(port.balance(p["account"]) / 4, tools * 2 + 50000), "capitale")
		var idea: Dictionary = best.duplicate()
		idea["account"] = f["account"]
		idea["maker"] = who
		start_line(s, f["id"], idea, lv, port)
		busy[who] = true
		wants[str("replace:" + str(best["kind"])) if best["fn"] == "replace" else str(best["fn"])] = 0
		made.append(f)
	return made


## A firm closes: its products are withdrawn, stock thrown away with a line.
func close_firm(s: Dictionary, fid: String, port: RefCounted) -> void:
	for pid: String in of_firm(s, fid):
		for id: String in pieces_of(s, pid):
			_dispose(s, pid, id, port, "smaltito alla chiusura")
		if s["products"][pid]["state"] != "withdrawn":
			s["products"][pid]["state"] = "withdrawn"
			_note(s["products"][pid], port, "ritirato", 0)
		for r: Dictionary in _reserved(s, pid):
			s["reserved"].erase(r)


## Whether a firm that makes products closes this week, and why ("" if not).
## Weeks without sales alone are no reason: it may still sell its stock or
## sit idle on its own money. It closes when it cannot pay for anything and
## has nothing to sell, or when over patience_weeks its sales did not even
## pay its materials. d["status"] says where it stands.
func closing(s: Dictionary, firm: Dictionary, port: RefCounted, d: Dictionary) -> String:
	var fid: String = firm["id"]
	var stock := _stocked(s, fid)
	var cash: int = port.balance(firm["account"])
	var batch := 1 << 40
	var waiting := 0
	for pid: String in of_firm(s, fid):
		var p: Dictionary = s["products"][pid]
		waiting += _reserved(s, pid).size()
		if p["state"] == "active":
			batch = mini(batch, int(float(p["cost"]) * port.cpi()))
	var sold := int(d["idle"]) == 0
	d["status"] = "vende" if sold else ("magazzino" if stock > 0 else ("fermo" if cash >= batch else "senza cassa"))
	if cash < batch and stock == 0 and waiting == 0:
		return "no_money"
	var book: Array = d["book"]
	var n := int(data["patience_weeks"])
	if book.size() >= n:
		var sales := 0
		var spent := 0
		for l: Dictionary in book.slice(book.size() - n):
			sales += int(l["sales"])
			spent += int(l["materials"]) + int(l["tools"])
		if sales < spent:
			return "not_sustainable"
	return ""
