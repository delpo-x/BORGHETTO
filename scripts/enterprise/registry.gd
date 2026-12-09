extends RefCounted
## Register of the town's enterprises (D-179). Firm, site, service and
## profession are separate things, each with its own lasting id:
##   {v, next, firms: [firm], services: {id: {v, origin, made, def}},
##    professions: {id: {v, origin, made, def: {name, class}}}, closed: [], lost: []}
##   firm: {id, account, state "open" | "suspended", type, opened, days (of the town), missed,
##    owner (who runs it), owners [{who, share}], sites [{id, place, building}],
##    services [id], roles [{prof, job, slots}], hours {who: a week}, log}
## Shares are in ten-thousandths and always add up to WHOLE. Definitions are
## copied here, so a change in the game's data never breaks a saved firm.
## Pure, apart from the state it is given.

const VERSION := 1
const WHOLE := 10000
const KEEP_LOG := 20
const KEEP_CLOSED := 60


static func empty() -> Dictionary:
	return {"v": VERSION, "next": 1, "firms": [], "services": {}, "professions": {}, "closed": [], "lost": []}


static func _id(st: Dictionary, kind: String) -> String:
	var id := "%s_%d" % [kind, int(st["next"])]
	st["next"] = int(st["next"]) + 1
	return id


## JSON gives back every number as a float: whole ones become int again.
static func tidy(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			return int(v) if v == floorf(v) and absf(v) < 1e15 else v
		TYPE_ARRAY:
			return v.map(tidy)
		TYPE_DICTIONARY:
			var out := {}
			for k: Variant in v:
				out[k] = tidy(v[k])
			return out
	return v


## The id of `body` in a table, added if nothing equal is there.
static func _define(st: Dictionary, table: String, kind: String, body: Dictionary, origin: String, day: int) -> String:
	for id: String in st[table]:
		if st[table][id]["def"] == body:
			return id
	var id := _id(st, kind)
	st[table][id] = {"v": 1, "origin": origin, "made": day, "def": body}
	return id


static func firm(st: Dictionary, id: String) -> Dictionary:
	for f: Dictionary in st["firms"]:
		if f["id"] == id:
			return f
	return {}


static func place(f: Dictionary) -> String:
	return str(f["sites"][0]["place"]) if not (f["sites"] as Array).is_empty() else ""


static func building(f: Dictionary) -> String:
	return str(f["sites"][0]["building"]) if not (f["sites"] as Array).is_empty() else ""


static func at(st: Dictionary, where: String) -> Dictionary:
	for f: Dictionary in st["firms"]:
		for s: Dictionary in f["sites"]:
			if s["place"] == where:
				return f
	return {}


static func job(f: Dictionary) -> String:
	return str(f["roles"][0]["job"])


## What the firm does: the definition saved with it.
static func kind(st: Dictionary, f: Dictionary) -> Dictionary:
	return st["services"][f["services"][0]]["def"]


static func note(f: Dictionary, day: int, what: String) -> void:
	f["log"].append({"day": day, "what": what})
	if f["log"].size() > KEEP_LOG:
		f["log"].remove_at(1)  # the first line, the founding, stays


## Opens a firm doing `def`. where "" = no premises. {} if the place is taken
## or the shares are wrong. `account` and `job_id` only for older saves.
static func open(st: Dictionary, def: Dictionary, where: String, in_building: String, owner: String, day: int, owners: Array = [], account: String = "", job_id: String = "") -> Dictionary:
	if def.is_empty() or (where != "" and not at(st, where).is_empty()):
		return {}
	var who: Array = owners if not owners.is_empty() else [{"who": owner, "share": WHOLE}]
	if not fair(who) or not who.any(func(o: Dictionary) -> bool: return o["who"] == owner):
		return {}
	var body: Dictionary = tidy(def.duplicate(true))
	var origin := "migration" if account != "" else "catalogue"
	var id := _id(st, "ent")
	var f := {"id": id, "account": account if account != "" else id, "state": "open", "type": str(body["id"]), "opened": day, "days": 0, "missed": 0,
		"owner": owner, "owners": who.duplicate(true), "sites": [], "services": [_define(st, "services", "srv", body, origin, day)],
		"roles": [{"prof": _define(st, "professions", "prof", {"name": str(body["staff"]), "class": str(body["class"])}, origin, day),
			"job": job_id if job_id != "" else id + "_staff", "slots": int(body["slots"])}], "hours": {}, "log": [{"day": day, "what": "founded"}]}
	if where != "":
		f["sites"].append({"id": _id(st, "site"), "place": where, "building": in_building})
	st["firms"].append(f)
	return f


static func close(st: Dictionary, id: String, day: int) -> void:
	var f := firm(st, id)
	if f.is_empty():
		return
	st["firms"].erase(f)
	st["closed"].append({"id": id, "type": f["type"], "owner": f["owner"], "opened": f["opened"], "closed": day})
	if st["closed"].size() > KEEP_CLOSED:
		st["closed"].pop_front()
	for pair: Array in [["services", func(x: Dictionary) -> Array: return x["services"]], ["professions", func(x: Dictionary) -> Array: return x["roles"].map(func(r: Dictionary) -> String: return r["prof"])]]:
		var used := {}
		for x: Dictionary in st["firms"]:
			for k: String in pair[1].call(x):
				used[k] = true
		for k: String in st[pair[0]].keys():
			if not used.has(k) and st[pair[0]][k]["origin"] != "generated":
				st[pair[0]].erase(k)


# --- partners ---

## Every partner once, every share positive, all together the whole firm.
static func fair(owners: Array) -> bool:
	var sum := 0
	var seen := {}
	for o: Dictionary in owners:
		if int(o["share"]) <= 0 or seen.has(o["who"]):
			return false
		seen[o["who"]] = true
		sum += int(o["share"])
	return sum == WHOLE


static func owns(f: Dictionary, who: String) -> bool:
	return f["owners"].any(func(o: Dictionary) -> bool: return o["who"] == who)


## `share` goes from one partner to another, who may be new. The caller moves
## the money. False if `from` has less than that.
static func pass_share(f: Dictionary, from: String, to: String, share: int, day: int) -> bool:
	var a: Dictionary = {}
	var b: Dictionary = {}
	for o: Dictionary in f["owners"]:
		if o["who"] == from:
			a = o
		elif o["who"] == to:
			b = o
	if a.is_empty() or from == to or share <= 0 or int(a["share"]) < share:
		return false
	a["share"] = int(a["share"]) - share
	if b.is_empty():
		f["owners"].append({"who": to, "share": share})
	else:
		b["share"] = int(b["share"]) + share
	if int(a["share"]) == 0:
		f["owners"].erase(a)
		f["hours"].erase(from)
		if f["owner"] == from:
			f["owner"] = f["owners"].reduce(func(x: Dictionary, o: Dictionary) -> Dictionary: return o if int(o["share"]) > int(x["share"]) else x)["who"]
	note(f, day, "share")
	return true


## `cents` divided by share: [[who, cents]], nothing lost in rounding.
static func split(f: Dictionary, cents: int) -> Array:
	var out: Array = []
	var left := cents
	for o: Dictionary in f["owners"]:
		out.append([o["who"], cents * int(o["share"]) / WHOLE])
		left -= int(out[-1][1])
	out[0][1] += left
	return out


# --- saves ---

static func _sound(f: Variant, st: Dictionary) -> bool:
	if typeof(f) != TYPE_DICTIONARY:
		return false
	for k: String in ["id", "account", "state", "type", "opened", "days", "missed", "owner", "owners", "sites", "services", "roles", "hours", "log"]:
		if not f.has(k):
			return false
	return not f["roles"].is_empty() and not f["services"].is_empty() and fair(f["owners"]) and firm(st, f["id"]).is_empty() \
		and f["services"].all(func(s: String) -> bool: return st["services"].has(s)) and f["roles"].all(func(r: Dictionary) -> bool: return st["professions"].has(r["prof"]))


## A saved register. What cannot be read goes to `lost`, never away.
static func from_saved(d: Dictionary) -> Dictionary:
	var out := empty()
	var t: Dictionary = tidy(d)
	for k: String in out:
		if k != "firms" and typeof(t.get(k)) == typeof(out[k]):
			out[k] = t[k]
	for k: String in ["work", "moves"]:  # phase 2, only where it was switched on
		if t.has(k):
			out[k] = t[k]
	if t.has("work"):
		out["v"] = maxi(2, int(t.get("v", 2)))
	for f: Variant in t.get("firms", []):
		if _sound(f, out):
			out["firms"].append(f)
		else:
			out["lost"].append(f)
	return out


## Register from the businesses of a save made before D-179: [{id (premises),
## type, building, opened, missed, owner, worked}]. Till and staff job keep
## their names, so no money moves and nobody loses their place. `type_of`
## gives {} for a type the game no longer has: that firm is suspended.
static func migrate(old: Variant, type_of: Callable) -> Dictionary:
	var st := empty()
	for r: Variant in old if typeof(old) == TYPE_ARRAY else []:
		if typeof(r) != TYPE_DICTIONARY or not r.has("id") or not r.has("type") or not at(st, str(r["id"])).is_empty():
			st["lost"].append(tidy(r))
			continue
		var id := str(r["id"])
		var def: Dictionary = type_of.call(str(r["type"]))
		var known := not def.is_empty()
		if not known:
			def = {"id": str(r["type"]), "label": "Attività sospesa", "staff": "Addetto", "class": "office", "slots": 1, "weight": 0, "equipment": 0, "home": id.begins_with("loc_casa_")}
		var f := open(st, def, id, str(r.get("building", "")), str(r.get("owner", "player")), int(r.get("opened", 0)), [], id, id + "_staff")
		f["missed"] = int(r.get("missed", 0))
		f["days"] = 700  # not a newcomer
		if r.get("worked", false):
			f["worked"] = true
		if not known:
			f["state"] = "suspended"
			f["old"] = tidy(r)
	return st


## Suspended firms whose type is back in the game's data start again.
static func revive(st: Dictionary, type_of: Callable, day: int) -> void:
	for f: Dictionary in st["firms"]:
		var def: Dictionary = type_of.call(f["type"]) if f["state"] == "suspended" else {}
		if not def.is_empty():
			f["services"] = [_define(st, "services", "srv", tidy(def.duplicate(true)), "catalogue", day)]
			f["roles"][0]["prof"] = _define(st, "professions", "prof", {"name": str(def["staff"]), "class": str(def["class"])}, "catalogue", day)
			f["roles"][0]["slots"] = int(def["slots"])
			f["state"] = "open"
			f.erase("old")


# --- service firms (phase 2) ---

## A firm that works by orders (FASE_2_SERVIZI.md): its services are lists of
## steps, its profession the group of those steps, named after them.
## where "" = no premises, no rent.
static func open_service(st: Dictionary, services: Array, name: String, where: String, in_building: String, owner: String, day: int, owners: Array = [], origin: String = "villager") -> Dictionary:
	if services.is_empty() or (where != "" and not at(st, where).is_empty()):
		return {}
	var who: Array = owners if not owners.is_empty() else [{"who": owner, "share": WHOLE}]
	if not fair(who) or not who.any(func(o: Dictionary) -> bool: return o["who"] == owner):
		return {}
	var ids: Array = []
	var tasks: Array = []
	for def: Dictionary in services:
		var body: Dictionary = tidy(def.duplicate(true))
		ids.append(_define(st, "services", "srv", body, origin, day))
		for s: Dictionary in body["steps"]:
			if not s["do"] in tasks:
				tasks.append(s["do"])
	var id := _id(st, "ent")
	var f := {"id": id, "account": id, "state": "open", "type": "orders", "mode": "orders", "opened": day, "days": 0, "missed": 0,
		"owner": owner, "owners": who.duplicate(true), "sites": [], "services": ids,
		"roles": [{"prof": _define(st, "professions", "prof", {"name": name, "class": "orders", "tasks": tasks}, origin, day), "job": "", "slots": 0}],
		"hours": {}, "log": [{"day": day, "what": "founded"}]}
	if where != "":
		f["sites"].append({"id": _id(st, "site"), "place": where, "building": in_building})
	st["firms"].append(f)
	return f


static func services_of(st: Dictionary, f: Dictionary) -> Array:
	return f["services"].map(func(id: String) -> Dictionary: return st["services"][id]["def"])


static func by_orders(f: Dictionary) -> bool:
	return f.get("mode", "") == "orders"
