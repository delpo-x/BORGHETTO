extends "res://scripts/enterprise/port.gd"
## A small town for the tests of phase 2: households with money and things
## that wear out, people with skills and jobs, a hardware shop, a craftsman
## for every field with a little capacity, out of town. Money only moves.
## Skills, fields and things come from the game's data (skills.json and
## wear.json), never from the catalogues of trades or firms.

var money := {}
var people := {}  # id: {account, age, skills {id: level}, busy, fame}
var wear_of := {}  # account: {thing: wear}
var things := {}
var skill_ids := {}
var crafts := {}  # field: {who, account, level, booked (hours this week)}
var now := 1
var town_seed := 7
var paid: Array = []


func _init(households: int = 60, seed_value: int = 7, empty_catalogues: bool = false) -> void:
	town_seed = seed_value
	var w: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/definitions/economy/wear.json"))
	things = w["things"]
	var sk: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/definitions/simulation/skills.json"))
	for k: String in sk["skills"]:
		skill_ids[k] = true
	for k: String in sk["fields"]:
		skill_ids[k] = true
	if empty_catalogues:
		sk.erase("jobs")
	money["fuori"] = 0
	money["ferramenta"] = 500000
	var names := skill_ids.keys()
	names.sort()
	for i in households:
		var hh := "hh_%02d" % i
		money[hh] = 30000 + absi(hash([seed_value, hh, "soldi"])) % 900000
		wear_of[hh] = {}
		for t: String in things:
			wear_of[hh][t] = float(absi(hash([seed_value, hh, t])) % 100) / 100.0
		for j in 2:
			var id := "p_%02d_%d" % [i, j]
			var s := {}
			for k in 5:
				s[names[absi(hash([seed_value, id, k])) % names.size()]] = float(10 + absi(hash([seed_value, id, k, "lv"])) % 75)
			people[id] = {"account": hh, "age": 22 + absi(hash([seed_value, id, "eta"])) % 50, "skills": s, "busy": [0.0, 20.0, 38.0][absi(hash([seed_value, id, "lavoro"])) % 3], "fame": 50.0}
	for field: String in ["wood", "plumbing", "electrics"]:
		var id := "craft_" + field
		money[id] = 50000
		people[id] = {"account": id, "age": 45, "skills": {field: 70.0, "repair": 60.0}, "busy": 40.0, "fame": 55.0}
		crafts[field] = {"who": id, "level": 70.0, "booked": 0.0, "hours": 30.0}


func kinds() -> Array:
	return things.keys()


func total() -> int:
	var t := 0
	for k: String in money:
		t += int(money[k])
	return t


func day() -> int:
	return now


func seed() -> int:
	return town_seed


func pay(from: String, to: String, cents: int, why: String) -> bool:
	if cents < 0 or (from != "fuori" and int(money.get(from, 0)) < cents):
		return false
	money[from] = int(money.get(from, 0)) - cents
	money[to] = int(money.get(to, 0)) + cents
	paid.append([now, from, to, cents, why])
	return true


func balance(account: String) -> int:
	return int(money.get(account, 0))


func seller() -> String:
	return "ferramenta"


func person(id: String) -> Dictionary:
	var p: Dictionary = people.get(id, {})
	return {} if p.is_empty() else {"id": id, "account": p["account"], "age": p["age"]}


func candidates(skill: String) -> Array:
	var out: Array = people.keys().filter(func(id: String) -> bool: return not id.begins_with("craft_"))
	out.sort_custom(func(a: String, b: String) -> bool: return self.skill(a, skill) > self.skill(b, skill) or (self.skill(a, skill) == self.skill(b, skill) and a < b))
	return out


func is_skill(id: String) -> bool:
	return skill_ids.has(id)


func skill(who: String, id: String) -> float:
	return float(people.get(who, {}).get("skills", {}).get(id, 0.0))


var learned: Array = []  # [who, id, hours, source] of every lesson or work that taught


func learn(who: String, id: String, hours: float, by: float, source: String = "work") -> void:
	if not people.has(who):
		return
	learned.append([who, id, hours, source])
	var s: Dictionary = people[who]["skills"]
	var v := float(s.get(id, 0.0))
	if v < by:  # alone (read, practice) is slower than with someone who knows
		var rate := 0.1 if source in ["read", "practice"] else 0.16 if source == "course" else 0.2
		s[id] = snappedf(minf(v + hours * rate * (1.0 - v / 100.0), by), 0.01)


func busy(who: String) -> float:
	return float(people.get(who, {}).get("busy", 0.0))


## A plain week (the "out" of a person, set by a test, comes first): who works
## 38 hours or more is out 8-13 and 15-19 on
## working days, who works 20 is out 8-13; Sunday is the only holiday, as in
## the game; nights 22-7 nobody is free, as in routine.gd.
func free_for(who: String, day: int, from: int, to: int) -> bool:
	if not people.has(who) or to <= from or from < 7 * 60 or to > 22 * 60:
		return false
	for b: Array in people[who].get("out", []):  # a test may set [date or -1, from, to]
		if (int(b[0]) < 0 or int(b[0]) == day) and from < int(b[2]) and to > int(b[1]):
			return false
	var h := float(people[who].get("busy", 0.0))
	if posmod(day, 7) == 6 or h <= 0.0:  # Sunday, as in the game (Calendar)
		return true
	var out: Array = [[8 * 60, 13 * 60]]
	if h >= 38.0:
		out.append([15 * 60, 19 * 60])
	for b: Array in out:
		if from < int(b[1]) and to > int(b[0]):
			return false
	return true


func date() -> int:
	return now


var me := ""  # the player, if a test names one


func player() -> String:
	return me


## Hours in spare-time firms (part of busy) and in art, if a test sets them.
func p1_hours(who: String) -> float:
	return float(people.get(who, {}).get("p1", 0.0))


func art_hours(who: String) -> float:
	return float(people.get(who, {}).get("art", 0.0))


## Fixed by the seed, -100..100; the same both ways.
func liking(who: String, other: String) -> int:
	if who == other or not people.has(who) or not people.has(other):
		return 0
	var pair := [who, other] if who < other else [other, who]
	return absi(hash([town_seed, pair, "simpatia"])) % 201 - 100


func hour_value(_skill: String, level: float) -> int:
	return int(850.0 * (0.6 + level / 100.0))


func fame(who: String) -> float:
	return float(people.get(who, {}).get("fame", 50.0))


func thing(kind: String) -> Dictionary:
	return things.get(kind, {})


func wear(owner: String, kind: String) -> float:
	return float(wear_of.get(owner, {}).get(kind, 0.0))


func set_wear(owner: String, kind: String, value: float) -> void:
	if wear_of.has(owner):
		wear_of[owner][kind] = value


func _craft_price(kind: String) -> int:
	var t: Dictionary = things[kind]
	return int(hour_value(t["field"], 70.0) * float(t["hours"]) + float(t["parts"]))


func craft_offer(_owner: String, kind: String) -> Dictionary:
	var t: Dictionary = things.get(kind, {})
	if t.is_empty():
		return {}
	var c: Dictionary = crafts.get(t["field"], {})
	var outside := int(_craft_price(kind) * 1.5)
	if c.is_empty():
		return {"outside": outside}
	return {"price": _craft_price(kind), "wait": int(float(c["booked"]) / 6.0), "level": c["level"], "fame": 55.0, "outside": outside}


func craft_take(owner: String, kind: String, price: int) -> bool:
	var t: Dictionary = things[kind]
	var c: Dictionary = crafts.get(t["field"], {})
	var to: String = c["who"] if not c.is_empty() else "fuori"
	if not pay(owner, to, price, "riparazione"):
		return false
	if not c.is_empty():
		c["booked"] = float(c["booked"]) + float(t["hours"])
		pay(to, "ferramenta", int(t["parts"]), "ricambi")
	set_wear(owner, kind, 0.0)
	return true


func has_space(_firm: Dictionary) -> bool:
	return true


## A week of wear; craftsmen work through their bookings.
func next_week() -> void:
	now += 7
	for hh: String in wear_of:
		for t: String in things:
			wear_of[hh][t] = minf(float(wear_of[hh][t]) + float(things[t]["uses"]) * 2.0 / float(things[t]["life"]), 1.0)
	for f: String in crafts:
		crafts[f]["booked"] = maxf(float(crafts[f]["booked"]) - float(crafts[f]["hours"]), 0.0)
	# the hardware shop buys from out of town half of what it sold
	var shop := balance("ferramenta") - 500000
	if shop > 0:
		pay("ferramenta", "fuori", shop / 2, "materie prime")


func skills_of(who: String) -> Dictionary:
	return people.get(who, {}).get("skills", {})


## A job pays its hours at the value of their best skill.
func income(who: String) -> int:
	var p: Dictionary = people.get(who, {})
	var best := 0.0
	for k: String in p.get("skills", {}):
		best = maxf(best, float(p["skills"][k]))
	return int(float(p.get("busy", 0.0)) * hour_value("", best))


func stability(who: String) -> float:
	return 0.6 if float(people.get(who, {}).get("busy", 0.0)) >= 38.0 else 0.3


func wish(who: String) -> float:
	return float(absi(hash([town_seed, who, "sogno"])) % 100) / 100.0


func prudence(who: String) -> float:
	return float(absi(hash([town_seed, who, "prudenza"])) % 100) / 100.0


func need(_account: String) -> int:
	return 25000


func leave_job(who: String) -> void:
	people[who]["busy"] = 0.0


func members(account: String) -> Array:
	var out: Array = people.keys().filter(func(id: String) -> bool: return people[id]["account"] == account and not id.begins_with("craft_"))
	out.sort()
	return out


func trait_of(who: String, name: String) -> float:
	return float(absi(hash([town_seed, who, name, "tratto"])) % 101) / 100.0


func acquainted(account: String) -> Array:
	var i := int(account.substr(3))
	var out: Array = []
	for d in [-2, -1, 1, 2]:
		var j: int = i + d
		var hh := "hh_%02d" % j
		if wear_of.has(hh):
			out.append(hh)
	return out


func reserve(account: String) -> int:
	return 150000 if account.begins_with("hh_") else 0


func free_spend(account: String) -> int:
	return 6000 + absi(hash([town_seed, account, "spesa"])) % 12000


func has_kids(account: String) -> bool:
	return absi(hash([town_seed, account, "figli"])) % 100 < 35


func households() -> Array:
	var out: Array = wear_of.keys()
	out.sort()
	return out


var cpi_value := 1.0  # prices of the whole town, for a test that needs another


func cpi() -> float:
	return cpi_value
