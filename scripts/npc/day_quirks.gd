extends RefCounted
## Days out of the ordinary (D-037, principle D-036). Most days a villager
## follows the routine; now and then one is sick, skips work for the bar,
## or is in a bad or a great mood. At most one quirk per villager per game
## day, from a roll fixed per world, villager and day, so it is the same
## every time it is asked and nothing needs saving. Pure.

const PATH := "res://data/definitions/social/day_quirks.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}
var classes: Dictionary = {}  # {job: physical class}, from jobs.json


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var d: Variant = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or int(d.get("schema_version", -1)) != 1:
		errors.append("giornate fuori norma: JSON non valido o schema_version non supportata")
		return false
	for k in ["bar_place", "clinic_place", "visit_start", "visit_end", "quirks", "modifiers"]:
		if not d.has(k):
			errors.append("giornate fuori norma: manca '%s'" % k)
	if not errors.is_empty():
		return false
	data = d
	return true


## How much a job wears the body out (D-167), 1 = no job. `cls` for jobs that
## are not in `classes`.
func strain(job: String, age: int, cls := "") -> float:
	var s: Dictionary = data.get("strain", {})
	if job == "" or s.is_empty():
		return 1.0
	var v := float(s["by_job"].get(job, s["by_class"].get(classes.get(job, cls), 1.0)))
	return v * float(s["old"]) if v > 1.0 and age > int(s["old_age"]) else v


## Chance in percent that `p` has quirk `q` on a day.
func rate(q: Dictionary, p: Dictionary) -> float:
	match str(q["who"]):
		"worker":
			if str(p.get("job", "")) == "":
				return 0.0
		"adult":
			if int(p["age"]) < 18:
				return 0.0
	var m: Dictionary = data["modifiers"]
	var r := float(q["rate"])
	if str(p.get("exceptional", "")) == "wildcard":
		r *= float(m["wildcard"])
	var traits: Dictionary = p.get("traits", {})
	if int(traits.get("impulsiveness", 50)) > int(m["impulsive_above"]):
		r *= float(m["impulsive"])
	if q["id"] == "sick":
		r *= strain(str(p.get("job", "")), int(p["age"]))
	if q["id"] == "skip_work" and int(traits.get("prudence", 50)) > int(m["prudent_above"]):
		r *= float(m["prudent_skip_work"])
	return r


## The quirk id of `p` on `day`, or "".
func quirk(p: Dictionary, day: int, world_seed: int) -> String:
	if data.is_empty():
		return ""
	var roll := float(absi(hash([world_seed, p["id"], day, "quirk"])) % 10000) / 100.0
	for q: Dictionary in data["quirks"]:
		var r := rate(q, p)
		if roll < r:
			return str(q["id"])
		roll -= r
	return ""


func label(id: String) -> String:
	for q: Dictionary in data["quirks"]:
		if q["id"] == id:
			return str(q["label"])
	return ""


## Where the villager is, given where the routine would put them (`usual`)
## and today's quirk. Night is never changed.
func where(p: Dictionary, usual: String, minute: int, q: String, work_place: String) -> String:
	if minute >= 22 * 60 or minute < 7 * 60:
		return usual
	match q:
		"sick":
			if minute >= int(data["visit_start"]) and minute < int(data["visit_end"]) and int(p["age"]) >= 18:
				return str(data["clinic_place"])
			return str(p["home"])
		"skip_work":
			if usual != "" and usual == work_place:
				return str(data["bar_place"])
	return usual


## Tone shifted by the mood of the day.
static func shifted_tone(base: String, q: String) -> String:
	var order := ["cold", "plain", "warm"]
	var i := order.find(base)
	if q == "bad_day" or q == "sick":
		i -= 1
	elif q == "good_day":
		i += 1
	return order[clampi(i, 0, 2)]


## D-093: today's house calls, [{patient, home, start}]. sick: villagers sick
## today, in any order; doctor_free: a doctor is in town and well.
func house_calls(sick: Array, doctor_free: bool, seed: int, day: int) -> Array:
	var hc: Dictionary = data.get("house_calls", {})
	if hc.is_empty() or not doctor_free:
		return []
	var ids := sick.duplicate()
	ids.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["id"]) < str(b["id"]))
	var out: Array = []
	for p: Dictionary in ids:
		if int(p.get("age", 0)) >= int(hc["age"]) or absi(hash([seed, p["id"], day, "domicilio"])) % 100 < int(hc["pct"]):
			out.append({"patient": p["id"], "home": str(p["home"]), "start": int(hc["start"]) + out.size() * int(hc["minutes"])})
	return out


## Where the doctor is at `minute` on house calls, "" if not on one.
func doctor_at(calls: Array, minute: int) -> String:
	var m := int(data.get("house_calls", {}).get("minutes", 30))
	for c: Dictionary in calls:
		if minute >= int(c["start"]) and minute < int(c["start"]) + m:
			return str(c["home"])
	return ""
