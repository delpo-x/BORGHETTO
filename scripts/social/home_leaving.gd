extends RefCounted
## Leaving the family home: who goes, who wants to, who can. Pure: the world
## gathers the facts and moves people and money. Rules in home_leaving.json.

const Kinship := preload("res://scripts/simulation/kinship.gd")
const PATH := "res://data/definitions/social/home_leaving.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	errors.clear()
	if typeof(v) != TYPE_DICTIONARY or int(v.get("schema_version", -1)) != 1:
		errors.append("uscite di casa: JSON non valido")
		return false
	data = v
	return true


## parent id -> ids of their children, as the town knows them.
static func children(all: Array) -> Dictionary:
	var out := {}
	for p: Dictionary in all:
		for x: String in Kinship.official_parents(p):
			(out.get_or_add(x, []) as Array).append(p["id"])
	return out


static func _here(id: String, people: Dictionary) -> bool:
	return people.has(id) and not people[id].get("deceased", false)


static func _adult(id: String, people: Dictionary) -> bool:
	return _here(id, people) and int(people[id].get("age", 0)) >= 18


## Do `core` (one adult, or a couple) live in somebody else's home? Yes when an
## adult who is not one of their descendants, nor the partner of one, lives
## there too: parents never leave the home to their children.
static func in_family(core: Array, members: Array, people: Dictionary, kids: Dictionary) -> bool:
	var mine := {}
	var todo := core.duplicate()
	while not todo.is_empty():
		var x: String = todo.pop_back()
		if not mine.has(x):
			mine[x] = true
			todo.append_array(kids.get(x, []))
	return members.any(func(m: String) -> bool:
		return _adult(m, people) and not mine.has(m) and not mine.has(str(people[m].get("partner", ""))))


## Who of `members` goes with `core`: those of them who live there and the
## minors with a parent among them and no other parent who stays there.
static func movers(core: Array, members: Array, people: Dictionary) -> Array:
	var stay: Array = members.filter(func(m: String) -> bool: return _here(m, people) and not core.has(m))
	var out: Array = core.filter(func(m: String) -> bool: return members.has(m))
	for m: String in stay:
		var parents := Kinship.official_parents(people[m])
		if int(people[m].get("age", 0)) < 18 and parents.any(func(x: String) -> bool: return core.has(x)) and not parents.any(func(x: String) -> bool: return stay.has(x)):
			out.append(m)
	return out


## Would `stay` be minors without an adult?
static func alone(stay: Array, people: Dictionary) -> bool:
	var left: Array = stay.filter(func(m: String) -> bool: return _here(m, people))
	return not left.is_empty() and not left.any(func(m: String) -> bool: return _adult(m, people))


## Does somebody with these `traits` want to go? facts: {job_weeks, pair_weeks
## (-1 = no couple), child, home (people), room (people a home is made for),
## costs and income a week of the new household, share of the family's income
## that would go with them, kin (does close family stay)}.
## Returns {go, why (the heaviest reason of the side that won), pull, hold}.
func wish(traits: Dictionary, facts: Dictionary) -> Dictionary:
	var t := func(k: String) -> float: return float(traits.get(k, 50)) / 100.0
	var full := float(data["full_weeks"])
	var pull := {
		"vita": minf(1.0, float(facts["job_weeks"]) / full) * (t.call("ambition") + t.call("assertiveness") + t.call("curiosity")) / 3.0,
		"nucleo": (1.0 if facts["child"] else clampf(float(facts["pair_weeks"]) / full, 0.0, 1.0)) * t.call("empathy"),
		"spazio": t.call("assertiveness") if int(facts["home"]) > int(facts.get("room", 6)) else 0.0}
	var hold := {
		"spesa": (minf(1.0, float(facts["costs"]) / float(facts["income"])) if int(facts["income"]) > 0 else 1.0) * t.call("prudence"),
		"famiglia": float(facts["share"]) * t.call("empathy") if facts["kin"] else 0.0}
	var go := _sum(pull) > _sum(hold)
	return {"go": go, "why": _heaviest(pull if go else hold), "pull": _sum(pull), "hold": _sum(hold)}


static func _sum(reasons: Dictionary) -> float:
	return 1.0 - reasons.values().reduce(func(a: float, r: float) -> float: return a * (1.0 - r), 1.0)


static func _heaviest(reasons: Dictionary) -> String:
	var out := ""
	for k: String in reasons:
		if reasons[k] > float(reasons.get(out, 0.0)):
			out = k
	return out


## Can they? plan: {from: {household: {n (people who leave it), balance, costs,
## dues, income (a week, of who stays), before (its weekly balance today), late}},
## heads (people of the new household), own (money of the household they go to),
## contract, costs, dues, income, late, alone}. `costs` are food, bills, rent
## and instalments; `dues` taxes, services, doctors and repairs: they count in
## the weekly balance, not in the help nor in the reserve.
## Returns {stop ("" = they can), need, pay {household: cents}}: `own` pays
## first, the homes they leave share what is missing by the number of people
## who leave them, and no one pays more than its part.
func money(plan: Dictionary) -> Dictionary:
	var need := int(plan["contract"]) + int(data["start_weeks"]) * int(plan["costs"])
	var from: Dictionary = plan["from"]
	var stop := func(why: String) -> Dictionary: return {"stop": why, "need": need, "pay": {}}
	if plan["alone"]:
		return stop.call("minorenni")
	if plan["late"] or from.values().any(func(f: Dictionary) -> bool: return f["late"]):
		return stop.call("arretrati")
	if int(plan["income"]) < int(plan["costs"]) + int(plan.get("dues", 0)):
		return stop.call("reddito")
	var ids := from.keys()
	ids.sort()
	var people: int = ids.reduce(func(a: int, id: String) -> int: return a + int(from[id]["n"]), 0)
	var missing := maxi(0, need - int(plan["own"]))
	var pay := {}
	var left := missing
	for id: String in ids:
		var f: Dictionary = from[id]
		var part: int = left if id == ids[-1] else missing * int(f["n"]) / people
		left -= part
		if part * int(plan["heads"]) >= need * int(f["n"]) + int(plan["heads"]):  # a cent of rounding is allowed
			return stop.call("riserva")
		var now := int(f["income"]) - int(f["costs"]) - int(f.get("dues", 0))
		if now < 0 and now < int(f["before"]):
			return stop.call("chi resta")
		if int(f["balance"]) - part < int(data["reserve_weeks"]) * int(f["costs"]):
			return stop.call("riserva")
		if part > 0:
			pay[id] = part
	return {"stop": "", "need": need, "pay": pay}


## Who chooses first when homes are few: with minors, then who has wanted it
## for longer, then a fixed order.
static func first(a: Dictionary, b: Dictionary) -> bool:
	if a["minors"] != b["minors"]:
		return a["minors"]
	if int(a["since"]) != int(b["since"]):
		return int(a["since"]) < int(b["since"])
	return str(a["id"]) < str(b["id"])


## Why they left, told in town: "" when the reasons differ or are unknown.
func told(whys: Array) -> String:
	var t: Array = data.get("told", {}).get(whys[0], []) if not whys.is_empty() and whys.count(whys[0]) == whys.size() else []
	return "" if t.is_empty() else str(t[mini(whys.size(), 2) - 1])
