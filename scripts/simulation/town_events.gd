extends RefCounted
## Town events (D-120, GDD 17.6). Pure: what happens today and who comes.
##   event = {id, day, start, end, crowd: [ids], family, begun, joined,
##   own: organised by the player (D-127), host: the villager who did (D-130)}
## `last` = {event id: town date of its last time}.

const PATH := "res://data/definitions/simulation/town_events.json"
const NEEDS := ["poor", "crimes", "holiday"]

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	errors.clear()
	if typeof(v) != TYPE_DICTIONARY or int(v.get("schema_version", -1)) != 1:
		errors.append("eventi: JSON non valido")
		return false
	for e: Dictionary in v["events"]:
		if e.has("needs") and not e["needs"] in NEEDS:
			errors.append("eventi: condizione sconosciuta '%s'" % e["needs"])
		for a: String in e["actions"]:
			if not v["actions"].has(a):
				errors.append("eventi: azione sconosciuta '%s'" % a)
	if not errors.is_empty():
		return false
	data = v
	return true


func event(id: String) -> Dictionary:
	for e: Dictionary in data.get("events", []):
		if e["id"] == id:
			return e
	return {}


## Id of the event of a played day that covers the town days
## [date, date + span), or "". `facts`: {poor, crimes, holiday: bool}.
func pick(date: int, span: int, facts: Dictionary, last: Dictionary, seed: int) -> String:
	for e: Dictionary in data["events"]:
		if e.has("doy") and posmod(int(e["doy"]) - date, 365) < span:
			return e["id"]
	for id: String in last:
		if date - int(last[id]) < int(data["gap"]):
			return ""
	var pool: Array = []
	var total := 0
	for e: Dictionary in data["events"]:
		if e.has("doy") or e.get("own", false) or (e.has("needs") and not facts.get(e["needs"], false)):
			continue
		if last.has(e["id"]) and date - int(last[e["id"]]) < int(e["cooldown"]):
			continue
		pool.append(e)
		total += int(e["weight"])
	var chance := minf(float(data["pct"]) * float(span) / 7.0, 100.0)
	if pool.is_empty() or float(absi(hash([seed, date, "evento"])) % 1000) >= chance * 10.0:
		return ""
	var r := absi(hash([seed, date, "quale evento"])) % total
	for e: Dictionary in pool:
		r -= int(e["weight"])
		if r < 0:
			return e["id"]
	return ""


## Who comes, among the `free` people: outgoing ones first, children only
## with an adult of their household. `first`: who helped to organise it.
func crowd(id: String, free: Array, seed: int, day: int, first: Array = []) -> Array:
	var e := event(id)
	var ranked: Array = []
	for p: Dictionary in free:
		if int(p["age"]) >= 18:
			ranked.append([(-1000 if p["id"] in first else 0) - int(p.get("traits", {}).get("extraversion", 50)) - absi(hash([seed, day, p["id"], id])) % 100, p["id"], p["household"]])
	ranked.sort()
	var out: Array = []
	var top := int(e["crowd"])
	for r: Array in ranked:
		if out.size() >= top:
			break
		out.append(r[1])
		if e["who"] != "all":
			continue
		for p: Dictionary in free:
			if int(p["age"]) < 18 and p["household"] == r[2] and not out.has(p["id"]) and out.size() < top:
				out.append(p["id"])
	return out


static func is_on(ev: Dictionary, day: int, minute: int) -> bool:
	return not ev.is_empty() and int(ev["day"]) == day and minute >= int(ev["start"]) and minute < int(ev["end"])


## "Oggi in piazza, dalle 19:30 alle 21:45: Festa del paese. ..."
func notice(ev: Dictionary) -> String:
	var s := int(ev["start"])
	var t := int(ev["end"])
	return "Oggi in piazza, dalle %d:%02d alle %d:%02d: %s. %s" % [s / 60, s % 60, t / 60, t % 60, event(ev["id"])["title"], describe(ev)]


func describe(ev: Dictionary) -> String:
	var by := ""
	if ev.get("own", false):
		by = " Organizzi tu."
	elif str(ev.get("host_name", "")) != "":
		by = " Organizza %s." % ev["host_name"]
	return str(event(ev["id"])["text"]).format({"family": ev.get("family_name", "")}) + by


## A saved event, {} when unreadable or no longer in the catalogue.
func from_saved(v: Variant) -> Dictionary:
	if typeof(v) != TYPE_DICTIONARY or event(str(v.get("id", ""))).is_empty() or typeof(v.get("crowd")) != TYPE_ARRAY:
		return {}
	return {"id": str(v["id"]), "day": int(v.get("day", 0)), "start": int(v.get("start", 0)), "end": int(v.get("end", 0)), "crowd": v["crowd"],
		"family": str(v.get("family", "")), "family_name": str(v.get("family_name", "")), "begun": bool(v.get("begun", false)), "joined": bool(v.get("joined", false)), "own": bool(v.get("own", false)), "host": str(v.get("host", "")), "host_name": str(v.get("host_name", "")), "fresh": float(v.get("fresh", 1.0))}
