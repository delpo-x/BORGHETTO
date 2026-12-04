extends RefCounted
## Holding cells of the local police station, v1 (D-043). The station is in
## the Municipio and has a few cells for short stays. A record says who is
## held and until which game day and minute:
##   {id: {from_day, until_day, until_minute, reason}}
## Stays are given in real hours (D-062) and turned into game clock time:
## one clock minute is `span` real minutes, the span of a played day.
## A held villager is out of sight inside the building, whatever the
## routine, needs or quirks say. Never minors, never more people than cells,
## never longer than max_hours. Nothing arrests anyone yet: there are no
## crimes and no police actions; hold() is the entry point for them.
## Pure: functions return new records, the caller stores them.

## Place id of the cells: an anchor only inside the Municipio interior.
const CELLS := "celle"
const PATH := "res://data/definitions/social/custody.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var d: Variant = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or int(d.get("schema_version", -1)) != 1:
		errors.append("celle: JSON non valido o schema_version non supportata")
		return false
	for k in ["place", "cells", "max_hours", "min_age", "label"]:
		if not d.has(k):
			errors.append("celle: manca '%s'" % k)
	if not errors.is_empty():
		return false
	data = d
	return true


## `minute` -1 means "some time that day" (the start of the day counts).
static func is_held(custody: Dictionary, id: String, day: int, minute: int = -1) -> bool:
	var r: Variant = custody.get(id)
	if typeof(r) != TYPE_DICTIONARY or day < int(r["from_day"]) or day > int(r["until_day"]):
		return false
	return day < int(r["until_day"]) or maxi(minute, 0) < int(r.get("until_minute", 1440))


static func held_count(custody: Dictionary, day: int, minute: int = -1) -> int:
	var n := 0
	for id: String in custody:
		if is_held(custody, id, day, minute):
			n += 1
	return n


## Why `p` cannot be held now, or "" when they can.
func refusal(custody: Dictionary, p: Dictionary, day: int, minute: int = -1) -> String:
	if int(p["age"]) < int(data["min_age"]):
		return "minore"
	if is_held(custody, p["id"], day, minute):
		return "già trattenuto"
	if held_count(custody, day, minute) >= int(data["cells"]):
		return "celle piene"
	return ""


## Holds `p` from `day`/`minute` for `hours` real hours (capped at
## max_hours), scaled by `span` real days per played day. Returns
## {ok, custody, reason}: custody unchanged when refused.
func hold(custody: Dictionary, p: Dictionary, day: int, minute: int, hours: int, reason: String, span: int = 7) -> Dictionary:
	var why := refusal(custody, p, day, minute)
	if why != "":
		return {"ok": false, "custody": custody, "reason": why}
	var out := custody.duplicate(true)
	var clock := maxi(1, roundi(clampi(hours, 1, int(data["max_hours"])) * 60.0 / maxi(span, 1)))
	var end := (day - 1) * 1440 + minute + clock
	out[p["id"]] = {"from_day": day, "until_day": end / 1440 + 1, "until_minute": end % 1440, "reason": reason}
	return {"ok": true, "custody": out, "reason": ""}


## Drops records whose stay has ended.
static func released(custody: Dictionary, day: int) -> Dictionary:
	var out := {}
	for id: String in custody:
		if int(custody[id]["until_day"]) >= day:
			out[id] = custody[id]
	return out


## Debug text for the card, "" when not held.
func describe(custody: Dictionary, id: String, day: int, minute: int = -1) -> String:
	if not is_held(custody, id, day, minute):
		return ""
	var r: Dictionary = custody[id]
	var m := int(r.get("until_minute", 1440))
	return "%s fino al giorno %d, %02d:%02d (%s)." % [str(data["label"]).capitalize(), int(r["until_day"]), m / 60, m % 60, r["reason"]]


## Cleans records read from a save.
static func from_saved(d: Variant) -> Dictionary:
	var out := {}
	if typeof(d) != TYPE_DICTIONARY:
		return out
	for id: String in d:
		var r: Variant = d[id]
		if typeof(r) != TYPE_DICTIONARY or not r.has("from_day") or not r.has("until_day"):
			continue
		out[id] = {"from_day": int(r["from_day"]), "until_day": int(r["until_day"]),
			"until_minute": clampi(int(r.get("until_minute", 1440)), 0, 1440), "reason": str(r.get("reason", ""))}
	return out
