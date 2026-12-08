extends RefCounted
## Costs and choices of new businesses (D-078). Records: the firms of
## enterprise/registry.gd (D-179). Pure: the caller moves the money.

const Registry := preload("res://scripts/enterprise/registry.gd")
const Market := preload("res://scripts/economy/market.gd")
const PATH := "res://data/definitions/economy/business.json"
const OUTSIDE := "fuori"
const HOME := "loc_casa_"  # + owner id, or the flat key of a flat the player owns (D-132)

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var v: Variant = JSON.parse_string(text)
	if typeof(v) != TYPE_DICTIONARY or int(v.get("schema_version", -1)) != 1:
		errors.append("attività: JSON non valido")
		return false
	for k in ["ed", "es", "rent_anchor", "recent_weeks", "capital_weeks", "min_capital", "max_missed", "deposit", "premises", "types"]:
		if not v.has(k):
			errors.append("attività: manca '%s'" % k)
	if errors.is_empty():
		data = v
	return errors.is_empty()


func type_of(id: String) -> Dictionary:
	for t: Dictionary in data["types"]:
		if t["id"] == id:
			return t
	return {}


func premises_of(id: String) -> Dictionary:
	for p: Dictionary in data["premises"]:
		if p["id"] == id:
			return p
	return {}


static func is_home(id: String) -> bool:
	return id.begins_with(HOME)


## Does it rent a unit? At home and on the move there is no rent.
static func rents_unit(r: Dictionary) -> bool:
	return r["state"] == "open" and Registry.place(r) != "" and not is_home(Registry.place(r))


## Businesses in rented units only.
static func in_units(records: Array) -> Array:
	return records.filter(func(r: Dictionary) -> bool: return rents_unit(r))


func free_premises(records: Array) -> Array:
	var used := {}
	for r: Dictionary in records:
		for s: Dictionary in r["sites"]:
			used[s["place"]] = true
	return (data["premises"] as Array).filter(func(p: Dictionary) -> bool: return not used.has(p["id"]))


func _k() -> float:
	return 1.0 / (float(data["ed"]) + float(data["es"]))


## Weekly rent of a unit now: dearer as fewer stay free.
func rent(records: Array) -> int:
	var n := float((data["premises"] as Array).size())
	return int(round(Market.equilibrium(float(data["rent_anchor"]), float(in_units(records).size() + 1), n, float(data["ed"]), float(data["es"]))))


## Equipment of `type` now: dearer when many opened lately.
func equipment(type: Dictionary, records: Array, day: int) -> int:
	var recent := 0
	for r: Dictionary in records:
		if day - int(r["opened"]) < int(data["recent_weeks"]):
			recent += 1
	return int(round(float(type["equipment"]) * pow(1.0 + recent, _k())))


## Capital the owner puts in: capital_weeks of staff wages.
func capital(type: Dictionary, wage: int) -> int:
	if type.get("home", false):
		return int(data["home_capital"])
	return maxi(int(data["min_capital"]), wage * int(type["slots"]) * int(data["capital_weeks"]))


## The staff job of a firm, for the jobs catalog. Whoever runs it in their
## spare time, or is working out their notice elsewhere, keeps a place.
static func job_of(f: Dictionary, prof: Dictionary, home_wage: int = 0) -> Dictionary:
	var role: Dictionary = f["roles"][0]
	var out := {"id": role["job"], "name": prof["name"], "slots": maxi(0, int(role["slots"]) - (1 if f["hours"].has(f["owner"]) else 0)), "age_min": 18, "age_max": 66,
		"workplace": Registry.building(f), "payer": f["account"], "physical_class": prof["class"]}
	if is_home(Registry.place(f)):
		out["wage"] = home_wage  # self-employed (D-132)
	return out


## Type with the least supply for its demand: fewest businesses per weight
## (existing shops in town count as `base`: {type: n}).
func pick_type(records: Array, base: Dictionary = {}, home: bool = false) -> String:
	var best := ""
	var best_v := INF
	for t: Dictionary in data["types"]:
		if t.get("home", false) != home:
			continue
		var n := float(base.get(t["id"], 0))
		for r: Dictionary in records:
			if r["type"] == t["id"]:
				n += 1.0
		var v := (n + 1.0) / float(t["weight"])
		if v < best_v:
			best_v = v
			best = t["id"]
	return best


## A villager who opens a business this week, or {}. savings: Callable(p) ->
## household cents; cost: cents the whole opening needs.
func pick_founder(people: Array, savings: Callable, cost: int, seed: int, day: int, records: Array = [], keen: Dictionary = {}, min_ambition: int = -1) -> Dictionary:
	var f: Dictionary = data["founders"]
	# At home (min_ambition given) there is no town draw: few people qualify.
	if min_ambition < 0 and absi(hash([seed, day, "nuove_imprese"])) % 100 + 1 > int(f.get("town_chance", 100)):
		return {}
	var owners := {}
	for r: Dictionary in records:
		owners[r["owner"]] = true
	var best: Dictionary = {}
	var best_amb := -1
	for p: Dictionary in people:
		if p.get("deceased", false) or owners.has(p["id"]) or str(p.get("status", "")) in ["retired", "student", "child"]:
			continue
		var age := int(p.get("age", 0))
		var t: Dictionary = p.get("traits", {})
		if age < int(f["min_age"]) or age > int(f["max_age"]) or int(t.get("ambition", 50)) < (min_ambition if min_ambition >= 0 else int(f["min_ambition"])) 				or int(t.get("prudence", 50)) > int(f["max_prudence"]):
			continue
		if float(cost) > float(savings.call(p)) * float(f["max_share"]):
			continue
		if absi(hash([seed, p["id"], day, "impresa"])) % 100 + 1 > int(f["chance"]) * int(keen.get(p["id"], 1)):
			continue
		var amb := int(t.get("ambition", 50))
		if amb > best_amb or (amb == best_amb and str(p["id"]) < str(best.get("id", "~"))):
			best = p
			best_amb = amb
	return best
