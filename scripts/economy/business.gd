extends RefCounted
## New businesses (D-078). Records: [{id (premises), type, building, opened,
## missed, owner}]. Pure: returns what changes; the caller moves the money,
## adds the jobs and the shop weight.

const Market := preload("res://scripts/economy/market.gd")
const PATH := "res://data/definitions/economy/business.json"
const OUTSIDE := "fuori"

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


func free_premises(records: Array) -> Array:
	var used := {}
	for r: Dictionary in records:
		used[r["id"]] = true
	return (data["premises"] as Array).filter(func(p: Dictionary) -> bool: return not used.has(p["id"]))


func _k() -> float:
	return 1.0 / (float(data["ed"]) + float(data["es"]))


## Weekly rent of a unit now: dearer as fewer stay free.
func rent(records: Array) -> int:
	var n := float((data["premises"] as Array).size())
	return int(round(Market.equilibrium(float(data["rent_anchor"]), float(records.size() + 1), n, float(data["ed"]), float(data["es"]))))


## Equipment of `type` now: dearer when many opened lately.
func equipment(type: Dictionary, records: Array, day: int) -> int:
	var recent := 0
	for r: Dictionary in records:
		if day - int(r["opened"]) < int(data["recent_weeks"]):
			recent += 1
	return int(round(float(type["equipment"]) * pow(1.0 + recent, _k())))


## Capital the owner puts in: capital_weeks of staff wages.
func capital(type: Dictionary, wage: int) -> int:
	return maxi(int(data["min_capital"]), wage * int(type["slots"]) * int(data["capital_weeks"]))


## The staff job of a business, for the jobs catalog.
static func job_of(record: Dictionary, type: Dictionary) -> Dictionary:
	return {"id": "%s_staff" % record["id"], "name": type["staff"], "slots": int(type["slots"]), "age_min": 18, "age_max": 66,
		"workplace": record["building"], "payer": record["id"], "physical_class": type["class"]}


## New record for the player opening `type` at `premises`.
func open(records: Array, premises: String, type: String, day: int) -> Array:
	var p := premises_of(premises)
	var out := records.duplicate(true)
	out.append({"id": premises, "type": type, "building": p["building"], "opened": day, "missed": 0, "owner": "player"})
	return out


static func close(records: Array, id: String) -> Array:
	return records.filter(func(r: Dictionary) -> bool: return r["id"] != id)


## After this week's rent: paid resets missed, unpaid adds one. Returns
## {records, closing: [ids]}.
func rent_result(records: Array, paid: Dictionary) -> Dictionary:
	var out: Array = []
	var closing: Array = []
	for r: Dictionary in records:
		var c := r.duplicate()
		c["missed"] = 0 if paid.get(r["id"], false) else int(c["missed"]) + 1
		if int(c["missed"]) >= int(data["max_missed"]):
			closing.append(c["id"])
		out.append(c)
	return {"records": out, "closing": closing}


static func from_saved(d: Variant) -> Array:
	var out: Array = []
	if typeof(d) == TYPE_ARRAY:
		for r in d:
			if typeof(r) == TYPE_DICTIONARY and r.has("id") and r.has("type"):
				out.append({"id": str(r["id"]), "type": str(r["type"]), "building": str(r.get("building", "")), "opened": int(r.get("opened", 0)),
					"missed": int(r.get("missed", 0)), "owner": str(r.get("owner", "player"))})
	return out
