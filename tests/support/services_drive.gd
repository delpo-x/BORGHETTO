extends RefCounted
## Runs a fake town with service firms week after week, as the game does:
## broken things go to firms or craftsmen, every firm runs its own week.
## Nothing here steers a firm.

const Services := preload("res://scripts/enterprise/services.gd")
const Registry := preload("res://scripts/enterprise/registry.gd")
const Stock := preload("res://scripts/enterprise/stock.gd")
const Manager := preload("res://scripts/enterprise/manager.gd")
const Orders := preload("res://scripts/enterprise/orders.gd")
const Founder := preload("res://scripts/enterprise/founder.gd")
const Lessons := preload("res://scripts/enterprise/lessons.gd")

var town: RefCounted
var caps: RefCounted
var reg: Dictionary
var s: Dictionary
var faults := PackedStringArray()
var seen := {}  # what happened: counts by outcome
var closed: Array = []
var save_each_week := false
var found_freely := false  # villagers found firms of their own ideas
var opened: Array = []
var why := {}  # per firm, why clients went elsewhere: only counted, never acted on


func _init(t: RefCounted, c: RefCounted) -> void:
	town = t
	caps = c
	reg = Registry.empty()
	s = Stock.empty()


## A firm proposed by a villager: services (lists of steps), owners
## [[who, share, hours]], capital put in by the first owner.
func found(services: Array, owners: Array, capital: int, where: String = "") -> Dictionary:
	var who: Array = owners.map(func(o: Array) -> Dictionary: return {"who": o[0], "share": o[1]})
	var f := Registry.open_service(reg, services, "", where, "", owners[0][0], town.day(), who)
	if f.is_empty():
		return {}
	var hours := {}
	for o: Array in owners:
		hours[o[0]] = o[2]
	Manager.found(s, f, town, hours)
	var acc: String = town.person(owners[0][0])["account"]
	town.pay(acc, f["account"], mini(capital, town.balance(acc)), "capitale")
	return f


func week() -> void:
	var before: int = town.total()
	town.next_week()
	var hhs: Array = town.wear_of.keys()
	hhs.sort()
	for hh: String in hhs:
		for kind: String in town.things:
			if town.wear(hh, kind) < 1.0:
				continue
			var r := Services.broken(reg, s, caps, town, hh, "", kind)
			_tally(r)
			if r["by"] == "craft":
				var offer: Dictionary = town.craft_offer(hh, kind)
				if town.balance(hh) >= int(offer["price"]) * 2:
					town.craft_take(hh, kind, int(offer["price"]))
			seen[r["by"]] = int(seen.get(r["by"], 0)) + 1
	_wishes(hhs)
	if found_freely:
		var adults: Array = town.people.keys().filter(func(id: String) -> bool: return id.begins_with("p_"))
		adults.sort()
		for f: Dictionary in Founder.week(reg, s, caps, town, adults):
			opened.append([f["id"], town.day(), Registry.services_of(reg, f).map(func(d: Dictionary) -> String: return d["title"])])
	var w := Services.week(reg, s, caps, town)
	_study()
	for c: Array in w["closed"]:
		Registry.close(reg, c[0], town.day())
		closed.append(c)
	if town.total() != before:
		faults.append("denaro %d -> %d al giorno %d" % [before, town.total(), town.day()])
	faults.append_array(Stock.audit(s))
	if save_each_week:
		s = Registry.tidy(JSON.parse_string(JSON.stringify(s)))
		reg = Registry.from_saved(JSON.parse_string(JSON.stringify(reg)))


## Wishes that are not breakdowns, the same for every firm: a household with
## money to spare sometimes wants to learn, to have fun, or to have a worn
## thing done up. Chances are fixed and come from no firm.
func _wishes(hhs: Array) -> void:
	for hh: String in hhs:
		var spare: int = town.balance(hh)
		if spare < 60000:
			continue
		var who := "p_" + hh.substr(3) + "_" + str(absi(hash([hh, town.day()])) % 2)
		var roll := absi(hash([town.town_seed, hh, town.day(), "voglia"])) % 100
		if roll < 6:
			_count(Services.want(reg, s, caps, town, hh, who, "learn"), "learn")
		elif roll < 14:
			_count(Services.want(reg, s, caps, town, hh, who, "leisure"), "leisure")
		elif roll < 18:
			for kind: String in town.things:
				var wr: float = town.wear(hh, kind)
				if wr >= 0.6 and wr < 1.0 and not Services.busy_with(s, hh, kind):
					_count(Orders.ask(s, Services.market(reg, s, town), caps, town, hh, who, "worn_thing", kind, Services.hours(reg, s, caps, town)), "worn")
					break


func _count(r: Dictionary, need: String) -> void:
	_tally(r)
	var k := need + ":" + str(r["by"])
	seen[k] = int(seen.get(k, 0)) + 1
	if r["by"] == "none":
		for o: Dictionary in r.get("offers", []):
			if o.has("cause"):
				seen[need + ":no:" + str(o["cause"])] = int(seen.get(need + ":no:" + str(o["cause"]), 0)) + 1


func _tally(r: Dictionary) -> void:
	var won := str(r["order"]["firm"]) if r.has("order") else str(r["by"])
	for o: Dictionary in r.get("offers", []):
		if o["by"] == "craft" or o["by"] == won:
			continue
		var k := ("no:" + str(o["cause"])) if o.has("cause") else ("lost_to:" + ("craft" if won == "craft" else "firm" if won.begins_with("ent_") else won))
		var d: Dictionary = why.get_or_add(o["by"], {})
		d[k] = int(d.get(k, 0)) + 1


## What the game does once a week in _skills_week (P2, step 4): the hours of
## lessons done are learnt, at most 3 a week. The fake town has no study
## alone, so nothing else is added.
func _study() -> void:
	var taught: Dictionary = s.get("lessons", {}).get("taught", {})
	var who_all: Array = taught.keys()
	who_all.sort()
	for who: String in who_all:
		var skills: Array = taught[who].keys()
		skills.sort()
		for skill: String in skills:
			Lessons.study(s, town, who, skill, town.weeks(), 3.0, "")
