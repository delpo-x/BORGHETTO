extends RefCounted
## Visits to villagers' homes (D-118). Pure: who lives behind a door and who
## opens it; the caller moves the player.

const PATH := "res://data/definitions/social/visits.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	errors.clear()
	if typeof(v) != TYPE_DICTIONARY or int(v.get("schema_version", -1)) != 1:
		errors.append("visite: JSON non valido")
		return false
	data = v
	return true


func text(id: String) -> String:
	return str(data["texts"][id])


## The doorbells of `home`: {id: household, label: surnames of its adults}.
static func bells(people: Array, home: String) -> Array:
	var names := {}
	for p: Dictionary in people:
		if str(p["home"]) != home or p.get("tourist", false) or int(p["age"]) < 18:
			continue
		var hh := str(p["household"])
		if not names.has(hh):
			names[hh] = PackedStringArray()
		if not (names[hh] as PackedStringArray).has(p["surname"]):
			names[hh].append(p["surname"])
	var out: Array = []
	for hh: String in names:
		out.append({"id": hh, "label": " - ".join(names[hh])})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return [a["label"], a["id"]] < [b["label"], b["id"]])
	return out


## Who opens: `present` are the household's people at home now. Returns
## {host: id or "", why: text id}. The closest acquaintance opens. `shopkeeper`
## works at home and is open to customers now (D-132), "" if nobody is.
func answer(present: Array, relations: Dictionary, minute: int, shopkeeper: String = "") -> Dictionary:
	if shopkeeper != "" and present.any(func(p: Dictionary) -> bool: return p["id"] == shopkeeper):
		return {"host": shopkeeper, "why": "customer"}
	if minute < int(data["from"]) or minute >= int(data["to"]):
		return {"host": "", "why": "late"}
	var host := ""
	var best := -1
	var why := "nobody"
	for p: Dictionary in present:
		if int(p["age"]) < 18:
			continue  # children do not open to visitors
		var r: Dictionary = relations.get(p["id"], {})
		var fam := int(r.get("familiarity", 0))
		if fam < int(data["min_familiarity"]):
			if why == "nobody":
				why = "refused"
		elif int(r.get("warmth", 0)) < int(data["min_warmth"]):
			why = "disliked"
		elif fam > best:
			best = fam
			host = p["id"]
	return {"host": host, "why": "welcome" if host != "" else why}
