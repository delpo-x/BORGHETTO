extends RefCounted
## Life over the weeks (D-051, D-052): birthdays, the status changes they
## bring, births and deaths with mourning. One call per week (one played day, D-050). Works in place on
## the people array; returns what happened, in Italian, for the player.

const Kinship := preload("res://scripts/simulation/kinship.gd")
const PATH := "res://data/definitions/simulation/lifecycle.json"
const WEEKS := 52

var _mourn := -1
var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var d: Variant = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or int(d.get("schema_version", -1)) != 1:
		errors.append("ciclo di vita: JSON non valido o schema_version non supportata")
		return false
	for k in ["school_age", "school_leave", "retire_age", "fertility", "children_factor", "mortality", "mourning_weeks"]:
		if not d.has(k):
			errors.append("ciclo di vita: manca '%s'" % k)
	if not errors.is_empty():
		return false
	data = d
	return true


## Birthday week 1..52, fixed for a world and a villager.
static func birthday_week(world_seed: int, id: String) -> int:
	return absi(hash([world_seed, "birthday", id])) % WEEKS + 1


## Week of the year for a played day (D-050: a day is a week).
static func week_of_year(day: int) -> int:
	return (day - 1) % WEEKS + 1


## Yearly percent chance of dying at `age` (interpolated table).
func yearly_mortality(age: int) -> float:
	var pts: Array = data["mortality"]
	if age <= int(pts[0][0]):
		return float(pts[0][1])
	for i in range(1, pts.size()):
		var a: Array = pts[i - 1]
		var b: Array = pts[i]
		if age <= int(b[0]):
			var t := float(age - int(a[0])) / float(int(b[0]) - int(a[0]))
			return lerpf(float(a[1]), float(b[1]), t)
	return float(pts[pts.size() - 1][1])


static func is_alive(p: Dictionary) -> bool:
	return not p.get("deceased", false)


## Close family of `id`: partner, parents, children, siblings (alive).
static func close_family(id: String, by_id: Dictionary) -> Array:
	var p: Dictionary = by_id.get(id, {})
	var out := {}
	if str(p.get("partner", "")) != "":
		out[p["partner"]] = true
	var mine := Kinship.official_parents(p)
	for par: String in mine:
		out[par] = true
	for o: Dictionary in by_id.values():
		var op := Kinship.official_parents(o)
		if op.has(id) or _share(op, mine):
			out[o["id"]] = true
	out.erase(id)
	return out.keys().filter(func(k: String) -> bool: return by_id.has(k) and is_alive(by_id[k]))


## Percent chance per week that `mother` has a baby with her partner.
func birth_chance(mother: Dictionary, by_id: Dictionary) -> float:
	if mother.get("gender", "") != "F" or str(mother.get("partner", "")) == "" or mother.get("deceased", false):
		return 0.0
	var father: Dictionary = by_id.get(mother["partner"], {})
	if father.is_empty() or father.get("gender", "") != "M" or father.get("deceased", false):
		return 0.0
	var age := int(mother["age"])
	var pct := 0.0
	for band: Array in data["fertility"]:
		if age >= int(band[0]) and age <= int(band[1]):
			pct = float(band[2])
	var kids := 0
	for p: Dictionary in by_id.values():
		var of := Kinship.official_parents(p)
		if of.has(mother["id"]) and of.has(father["id"]):
			kids += 1
	var f: Array = data["children_factor"]
	var chosen := 1.0 if wants_child(mother, father) else float(data.get("accident_share", 1.0))
	return pct * float(f[mini(kids, f.size() - 1)]) * chosen


## D-095: does the couple want a child this year of the mother's age?
func wants_child(mother: Dictionary, father: Dictionary) -> bool:
	return absi(hash([mother["id"], father["id"], int(mother["age"]), "figlio"])) % 100 < int(data.get("want_pct", 100))


## One week. `gen` is the population generator (newborns, bodies).
## Returns {births, deaths: [ids], news: PackedStringArray, events}. Each
## event is {kind, who: [ids], extra: [ids]} for gossip (D-053): kinds
## scuola, pensione, nascita (who = parents, extra = baby), morte.
## D-062: `weeks` are the weeks of the year that began in this span (birthdays),
## `factor` the span in weeks (chances of births and deaths), `mourn` the
## mourning in played days; defaults keep one week per played day.
func week(people: Array, by_id: Dictionary, households: Array, day: int, world_seed: int, gen: RefCounted,
		weeks: Array = [], factor: float = 1.0, mourn: int = -1) -> Dictionary:
	if weeks.is_empty() and factor == 1.0:
		weeks = [week_of_year(day)]
	_mourn = mourn
	var news := PackedStringArray()
	var events: Array = []
	var births: Array = []
	for p: Dictionary in people:
		if p.has("mourning_until") and day > int(p["mourning_until"]):
			p.erase("mourning_until")
		if not is_alive(p) or not weeks.has(birthday_week(world_seed, p["id"])):
			continue
		p["age"] = int(p["age"]) + 1
		var age := int(p["age"])
		if age == int(data["school_age"]) and p["status"] == "child":
			p["status"] = "student"
		elif age == int(data["school_leave"]) and p["status"] == "student" and p["job"] == "":
			p["status"] = "unemployed"
			news.append("%s %s ha finito la scuola e cerca lavoro." % [p["first_name"], p["surname"]])
			events.append({"kind": "scuola", "who": [p["id"]], "extra": []})
		elif age >= int(data["retire_age"]) and p["status"] in ["worker", "commuter"]:
			p["status"] = "retired"
			p["job"] = ""
			events.append({"kind": "pensione", "who": [p["id"]], "extra": []})
			news.append("%s %s è andato in pensione." % [p["first_name"], p["surname"]] if p["gender"] == "M"
				else "%s %s è andata in pensione." % [p["first_name"], p["surname"]])
		if gen != null and p.has("potential"):
			gen.refresh_body(p)
	var mothers: Array = []
	for p: Dictionary in people:
		mothers.append(p)
	for m: Dictionary in mothers:
		var c := minf(100.0, birth_chance(m, by_id) * factor)
		if c <= 0.0 or gen == null:
			continue
		if float(absi(hash([world_seed, day, "birth", m["id"]])) % 10000) / 100.0 >= c:
			continue
		var baby: Dictionary = gen.newborn(people, m, by_id[m["partner"]], world_seed)
		people.append(baby)
		by_id[baby["id"]] = baby
		for h: Dictionary in households:
			if h["id"] == baby["household"]:
				(h["members"] as Array).append(baby["id"])
		births.append(baby["id"])
		events.append({"kind": "nascita", "who": [m["id"], m["partner"]], "extra": [baby["id"]]})
		news.append("È nat%s %s %s, figli%s di %s." % ["o" if baby["gender"] == "M" else "a", baby["first_name"], baby["surname"],
			"o" if baby["gender"] == "M" else "a", m["first_name"]])
	var deaths: Array = []
	for p: Dictionary in people:
		if not is_alive(p) or p.get("id", "") in births or p.get("tourist", false):
			continue  # tourists live and die away from town (D-091)
		var weekly := minf(100.0, yearly_mortality(int(p["age"])) / 52.0 * factor)
		if weekly <= 0.0 or float(absi(hash([world_seed, day, "death", p["id"]])) % 100000) / 1000.0 >= weekly:
			continue
		deaths.append(p["id"])
	for id: String in deaths:
		news.append(die(by_id[id], by_id, households, day))
		events.append({"kind": "morte", "who": [id], "extra": []})
	return {"births": births, "deaths": deaths, "news": news, "events": events}


## `p` dies on `day`: leaves home, job and partner; close family mourns.
## Returns the news line.
func die(p: Dictionary, by_id: Dictionary, households: Array, day: int) -> String:
	var family := close_family(p["id"], by_id)
	p["deceased"] = true
	p["died_day"] = day
	if str(p.get("job", "")) != "":
		p["last_job"] = p["job"]  # coworkers come to the funeral (D-061)
	p["job"] = ""
	p.erase("mourning_until")
	for h: Dictionary in households:
		if h["id"] == p.get("household", ""):
			(h["members"] as Array).erase(p["id"])
	var mate: Dictionary = by_id.get(str(p.get("partner", "")), {})
	if not mate.is_empty() and mate.get("partner", "") == p["id"]:
		mate["partner"] = ""
		mate["late_partner"] = p["id"]
	for k: String in family:
		by_id[k]["mourning_until"] = day + (_mourn if _mourn > 0 else int(data["mourning_weeks"]))
	return "È mort%s %s %s, a %d anni." % ["o" if p.get("gender", "") == "M" else "a", p["first_name"], p["surname"], int(p["age"])]


## D-183: `kids` (minors of one home) split into groups of brothers and
## sisters: whoever shares a parent, also through a third child, stays together.
static func sibling_groups(kids: Array, by_id: Dictionary) -> Array:
	var out: Array = []
	for k: String in kids:
		var group := [k]
		var rest: Array = []
		for g: Array in out:
			if g.any(func(o: String) -> bool: return _share(Kinship.official_parents(by_id[o]), Kinship.official_parents(by_id[k]))):
				group = g + group
			else:
				rest.append(g)
		out = rest + [group]
	return out


## D-183: who takes in the brothers and sisters `kids`: an official parent,
## else a blood father who is known (D-184), a grown sibling, a grandparent, an
## uncle or aunt; the eldest of the closest ones.
## `can` tells whether a person is able to. "" when there is nobody.
static func guardian(kids: Array, by_id: Dictionary, can: Callable) -> String:
	var ranked: Array = []
	for p: Dictionary in by_id.values():
		var degree := kin_degree(p, kids, by_id)
		if degree >= 0 and not kids.has(p["id"]) and can.call(p):
			ranked.append([degree, -int(p["age"]), p["id"]])
	ranked.sort()
	return "" if ranked.is_empty() else ranked[0][2]


## What `p` is to the brothers and sisters `kids`, as guardian() ranks it:
## 0 parent, 1 known blood father, 2 sibling, 3 grandparent, 4 uncle or aunt,
## -1 none of these.
static func kin_degree(p: Dictionary, kids: Array, by_id: Dictionary) -> int:
	var parents: Array = []
	var natural: Array = []
	for k: String in kids:
		parents.append_array(Kinship.official_parents(by_id[k]))
		natural.append(Kinship.natural_father(by_id[k]))
	var grand: Array = []
	for k: String in parents:
		grand.append_array(Kinship.official_parents(by_id.get(k, {})))
	var mine := Kinship.official_parents(p)
	return 0 if parents.has(p["id"]) else 1 if natural.has(p["id"]) else 2 if _share(mine, parents) else 3 if grand.has(p["id"]) else 4 if _share(mine, grand) else -1


static func _share(a: Array, b: Array) -> bool:
	return a.any(func(x: String) -> bool: return b.has(x))
