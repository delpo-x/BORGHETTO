extends RefCounted
## Work for the player, v1 (D-056). Hire from the job board, be at the
## workplace during the hours, get paid at the wake-up by the employer.
## Pure: functions return new states.
##   state = {job: offer id or "", worked: minutes today, warnings, since_day,
##            asked: tasks today, tally: {good, sloppy, bad, missed} today,
##            rating: what the employer thinks, 0..100 (D-058)}

const PATH := "res://data/definitions/economy/player_jobs.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}
var offers: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var d: Variant = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or int(d.get("schema_version", -1)) != 1:
		errors.append("lavoro: JSON non valido o schema_version non supportata")
		return false
	for k in ["offers", "min_age", "warn_below", "max_warnings", "employer_capital"]:
		if not d.has(k):
			errors.append("lavoro: manca '%s'" % k)
	if not errors.is_empty():
		return false
	data = d
	offers.clear()
	for o: Dictionary in d["offers"]:
		offers[o["id"]] = o
	return true


static func empty() -> Dictionary:
	return {"job": "", "worked": 0.0, "warnings": 0, "since_day": 0, "asked": 0, "tally": {}, "rating": 60}


## Minutes of work in a day for `offer` (0 on a holiday it does not work).
func shift_minutes(offer: Dictionary, holiday: bool) -> int:
	if holiday and not offer.get("holiday", false):
		return 0
	var t := 0
	for span: Array in offer["hours"]:
		t += int(span[1]) - int(span[0])
	return t


func on_duty(offer: Dictionary, minute: int, holiday: bool) -> bool:
	if holiday and not offer.get("holiday", false):
		return false
	for span: Array in offer["hours"]:
		if minute >= int(span[0]) and minute < int(span[1]):
			return true
	return false


static func hours_label(offer: Dictionary) -> String:
	var parts := PackedStringArray()
	for span: Array in offer["hours"]:
		parts.append("%d:%02d–%d:%02d" % [int(span[0]) / 60, int(span[0]) % 60, int(span[1]) / 60, int(span[1]) % 60])
	return " e ".join(parts)


func hire(state: Dictionary, offer_id: String, age: int, day: int) -> Dictionary:
	if not offers.has(offer_id):
		return {"ok": false, "state": state, "reason": "offerta inesistente"}
	if age < int(data["min_age"]):
		return {"ok": false, "state": state, "reason": "minorenne"}
	var s := empty()
	s["job"] = offer_id
	s["since_day"] = day
	return {"ok": true, "state": s, "reason": ""}


## D4: whoever works in `building` enters it during their own shift, even
## when it is closed to the public. Breaks and other hours follow the building.
func on_shift_at(state: Dictionary, building: String, minute: int, holiday: bool) -> bool:
	var o: Dictionary = offers.get(str(state.get("job", "")), {})
	return not o.is_empty() and building == str(o["workplace"]) and on_duty(o, minute, holiday)


## Adds worked minutes when the player is at the workplace on duty.
func clock_in(state: Dictionary, building: String, minute: int, holiday: bool, minutes: float) -> Dictionary:
	var o: Dictionary = offers.get(state["job"], {})
	if o.is_empty() or building != o["workplace"] or not on_duty(o, minute, holiday):
		return state
	var s := state.duplicate()
	s["worked"] = float(s["worked"]) + minutes
	return s


## End of the working day (at the wake-up). `holiday` is the day that ended.
## `poor_tasks`: the day's tasks went badly (D-058), also a warning.
## Returns {state, cents, warned, fired, share, why}.
func settle(state: Dictionary, holiday: bool, poor_tasks: bool = false) -> Dictionary:
	var o: Dictionary = offers.get(state["job"], {})
	var s := state.duplicate(true)
	s["worked"] = 0.0
	s["asked"] = 0
	s["tally"] = {}
	if o.is_empty():
		return {"state": s, "cents": 0, "warned": false, "fired": false, "share": 0.0}
	var shift := shift_minutes(o, holiday)
	if shift == 0:
		return {"state": s, "cents": 0, "warned": false, "fired": false, "share": 0.0}
	var share := clampf(float(state["worked"]) / float(shift), 0.0, 1.0)
	var cents := int(round(float(o["weekly_net"]) * share))
	var why := "hours" if share < float(data["warn_below"]) else ("tasks" if poor_tasks else "")
	var warned := why != ""
	var fired := false
	if warned:
		s["warnings"] = int(s["warnings"]) + 1
		if int(s["warnings"]) >= int(data["max_warnings"]):
			fired = true
			s = empty()
	return {"state": s, "cents": cents, "warned": warned, "fired": fired, "share": share, "why": why}


static func from_saved(d: Variant) -> Dictionary:
	var s := empty()
	if typeof(d) != TYPE_DICTIONARY:
		return s
	s["job"] = str(d.get("job", ""))
	s["worked"] = maxf(0.0, float(d.get("worked", 0.0)))
	s["warnings"] = maxi(0, int(d.get("warnings", 0)))
	s["since_day"] = int(d.get("since_day", 0))
	s["asked"] = maxi(0, int(d.get("asked", 0)))
	s["rating"] = clampi(int(d.get("rating", 60)), 0, 100)
	if d.has("notice"):  # D-179
		s["notice"] = int(d["notice"])
		s["next"] = str(d.get("next", ""))
	if typeof(d.get("tally")) == TYPE_DICTIONARY:
		for k: String in d["tally"]:
			s["tally"][k] = maxi(0, int(d["tally"][k]))
	return s
