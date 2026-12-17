extends RefCounted
## Funerals and inheritance, v1 (D-061). Pure: functions return new data.
##   funeral = {who, day, start, end, place, mourners: [ids]}

const Lifecycle := preload("res://scripts/simulation/lifecycle.gd")
const Kinship := preload("res://scripts/simulation/kinship.gd")
const PATH := "res://data/definitions/simulation/funerals.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var d: Variant = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or int(d.get("schema_version", -1)) != 1:
		errors.append("funerali: JSON non valido o schema_version non supportata")
		return false
	for k in ["place", "start", "end", "cost", "offering"]:
		if not d.has(k):
			errors.append("funerali: manca '%s'" % k)
	if not errors.is_empty():
		return false
	data = d
	return true


## The funeral of `id`, dead on `day`. `workplaces`: job id -> building.
func plan(id: String, by_id: Dictionary, day: int, workplaces: Dictionary) -> Dictionary:
	var p: Dictionary = by_id[id]
	var who := {}
	for k: String in Lifecycle.close_family(id, by_id):
		who[k] = true
	var work := str(workplaces.get(str(p.get("last_job", p.get("job", ""))), ""))
	for o: Dictionary in by_id.values():
		if not Lifecycle.is_alive(o) or o["id"] == id:
			continue
		if o.get("household", "") == p.get("household", "-"):
			who[o["id"]] = true
		elif work != "" and str(workplaces.get(str(o.get("job", "")), "")) == work:
			who[o["id"]] = true
	var mourners: Array = who.keys()
	mourners.sort()
	return {"who": id, "day": day, "start": int(data["start"]), "end": int(data["end"]), "place": str(data["place"]), "mourners": mourners}


## The funeral `id` is at now, {} if none.
static func attending(funerals: Array, id: String, day: int, minute: int) -> Dictionary:
	for f: Dictionary in funerals:
		if int(f["day"]) == day and minute >= int(f["start"]) and minute < int(f["end"]) and (f["mourners"] as Array).has(id):
			return f
	return {}


## The funeral going on now at `place`, {} if none.
static func ongoing(funerals: Array, place: String, day: int, minute: int) -> Dictionary:
	for f: Dictionary in funerals:
		if int(f["day"]) == day and f["place"] == place and minute >= int(f["start"]) and minute < int(f["end"]):
			return f
	return {}


## Households that inherit from `id`: [] when their own household still has
## someone (the money stays), ["fuori"] when there is no heir.
## D-110: `spouse` (the player's account, when married to `id`) shares with
## the first group of heirs; a parent missing from by_id under `player_id` is
## the player, who inherits as a parent.
static func heirs(id: String, by_id: Dictionary, households: Array, spouse := "", player_id := "player") -> Array:
	var p: Dictionary = by_id[id]
	for h: Dictionary in households:
		if h["id"] == p.get("household", "") and not (h["members"] as Array).is_empty():
			return []
	var mine := Kinship.official_parents(p)
	var children: Array = []
	var siblings: Array = []
	for o: Dictionary in by_id.values():
		if not Lifecycle.is_alive(o) or o["id"] == id:
			continue
		var of := Kinship.official_parents(o)
		if of.has(id):
			children.append(o)
		elif of.any(func(x: String) -> bool: return mine.has(x)):
			siblings.append(o)
	var parents: Array = []
	for par: String in mine:
		if by_id.has(par) and Lifecycle.is_alive(by_id[par]):
			parents.append(by_id[par])
		elif par == player_id:
			parents.append({"household": player_id})
	for group: Array in [children, parents, siblings]:
		if not group.is_empty():
			var out := {}
			for o: Dictionary in group:
				out[str(o["household"])] = true
			if spouse != "":
				out[spouse] = true
			var ids: Array = out.keys()
			ids.sort()
			return ids
	return [spouse] if spouse != "" else ["fuori"]


## Money after the death of `id`: the family pays the funeral, then the
## inheritance moves. Returns {state, paid, inherited: {account: cents}}.
## `state` is the economy (see purse.gd); ledger lines are added.
func settle(state: Dictionary, id: String, by_id: Dictionary, households: Array, day: int, spouse := "") -> Dictionary:
	var st := state.duplicate(true)
	var acc: Dictionary = st["accounts"]
	var hh := str(by_id[id].get("household", ""))
	var out := {"state": st, "paid": 0, "inherited": {}}
	if not acc.has(hh):
		return out
	var ledger: Array = st["ledger"]
	for bill: Array in [["fuori", int(data["cost"]), "funerale"], ["parrocchia", int(data["offering"]), "offerta funebre"]]:
		var c := mini(int(bill[1]), maxi(0, int(acc[hh])))
		if c > 0:
			acc[hh] = int(acc[hh]) - c
			acc[bill[0]] = int(acc.get(bill[0], 0)) + c
			out["paid"] += c
			ledger.append({"day": day, "minute": 0, "from": hh, "to": bill[0], "cents": c, "reason": bill[2]})
	var to := heirs(id, by_id, households, spouse)
	var left := int(acc[hh])
	if to.is_empty() or left <= 0:
		return out
	var will := int(left * float(data["will"]["no_heirs" if to == ["fuori"] else "share"])) if absi(hash([id, "testamento"])) % 100 < int(data["will"]["pct"]) else 0
	if will > 0:
		acc[hh] = int(acc[hh]) - will
		acc["parrocchia"] = int(acc.get("parrocchia", 0)) + will
		left -= will
		ledger.append({"day": day, "minute": 0, "from": hh, "to": "parrocchia", "cents": will, "reason": "testamento"})
	var share := left / to.size()
	for i in to.size():
		var c := share + (left - share * to.size() if i == 0 else 0)
		acc[hh] = int(acc[hh]) - c
		acc[to[i]] = int(acc.get(to[i], 0)) + c
		out["inherited"][to[i]] = c
		ledger.append({"day": day, "minute": 0, "from": hh, "to": to[i], "cents": c, "reason": "eredità"})
	return out


static func from_saved(d: Variant, day: int) -> Array:
	var out: Array = []
	if typeof(d) != TYPE_ARRAY:
		return out
	for f: Variant in d:
		if typeof(f) == TYPE_DICTIONARY and f.has("who") and int(f.get("day", -1)) >= day:
			out.append({"who": str(f["who"]), "day": int(f["day"]), "start": int(f.get("start", 600)), "end": int(f.get("end", 690)),
				"place": str(f.get("place", "bld_chiesa")), "mourners": (f.get("mourners", []) as Array).map(func(x: Variant) -> String: return str(x))})
	return out
