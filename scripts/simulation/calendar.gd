extends RefCounted
## Calendar and sleep rules, v1 (D-050, D-062). A played day stands for
## `span` days of town life, chosen in the settings (1, 7, 14, 30 or 60;
## default 7). The town's date counts days from 1 January, year 1 (a
## Monday), in 365-day years. The date of a played day comes from an anchor
## (a played day and its date) moved at every wake-up, so the span can
## change between days. Holidays: with a span shorter than a week, Sundays;
## otherwise played days alternate, odd working, even holiday.

const PATH := "res://data/definitions/simulation/calendar.json"

const SPANS := [1, 7, 14, 30, 60]
const SPAN_LABELS := {1: "1 giorno", 7: "1 settimana", 14: "2 settimane", 30: "1 mese", 60: "2 mesi"}
const MONTHS := ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto",
	"settembre", "ottobre", "novembre", "dicembre"]
const MONTH_DAYS := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]

static var span := 7
static var anchor_day := 1
static var anchor_date := 0

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var d: Variant = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or int(d.get("schema_version", -1)) != 1:
		errors.append("calendario: JSON non valido o schema_version non supportata")
		return false
	for k in ["wake", "bedtime", "sleep_from", "collapse", "holiday_jobs"]:
		if not d.has(k):
			errors.append("calendario: manca '%s'" % k)
	if not errors.is_empty():
		return false
	data = d
	return true


static func is_holiday(day: int) -> bool:
	if span < 7:
		return date_of(day) % 7 == 6
	return day % 2 == 0


## Days from 1 January, year 1, at the start of played day `day`.
static func date_of(day: int) -> int:
	return anchor_date + (day - anchor_day) * span


## A valid span: the closest allowed value.
static func clean_span(v: int) -> int:
	var best: int = SPANS[1]
	for s: int in SPANS:
		if absi(s - v) < absi(best - v):
			best = s
	return best


## Moves the anchor to `day` (date counted with the span so far), then
## switches to `new_span`. Returns how many town days have passed.
static func advance(day: int, new_span: int) -> int:
	var d := date_of(day)
	var passed := d - anchor_date
	anchor_day = day
	anchor_date = d
	span = clean_span(new_span)
	return passed


## Weeks of the year (1..52) that start in the town days [from, from + days).
static func weeks_starting(from: int, days: int) -> Array:
	var out: Array = []
	for d in range(from, from + days):
		if d % 7 == 0:
			var w := (d / 7) % 52 + 1
			if not out.has(w):
				out.append(w)
	return out


## How many weeks of town life a played day is worth (D-154): 1.0 by default.
static func weeks() -> float:
	return span / 7.0


## How many times something that happens once in a played week happens now.
## `h`: a seeded hash for the fraction.
static func times(h: int) -> int:
	return floori(weeks()) + (1 if float(absi(h) % 1000) / 1000.0 < fposmod(weeks(), 1.0) else 0)


## A 0..99 roll against a weekly percent, adjusted to the span: over more
## weeks the same event is more likely.
static func weekly(roll: int) -> int:
	return int(100.0 * (1.0 - pow(1.0 - roll / 100.0, 1.0 / weeks())) + 0.0001)


## Played days that cover at least `days` town days (at least 1).
static func played_days(days: int) -> int:
	return maxi(1, ceili(float(days) / float(span)))


## "12 marzo, anno 1".
static func date_text(date: int) -> String:
	var year := date / 365 + 1
	var doy := date % 365
	var m := 0
	while doy >= int(MONTH_DAYS[m]):
		doy -= int(MONTH_DAYS[m])
		m += 1
	return "%d %s, anno %d" % [doy + 1, MONTHS[m], year]


static func to_saved() -> Dictionary:
	return {"span": span, "anchor_day": anchor_day, "anchor_date": anchor_date}


## Restores the calendar; old saves (D-050) had one week per day.
static func from_saved(d: Variant, today: int) -> void:
	if typeof(d) == TYPE_DICTIONARY and d.has("anchor_day"):
		span = clean_span(int(d.get("span", 7)))
		anchor_day = int(d["anchor_day"])
		anchor_date = int(d.get("anchor_date", 0))
	else:
		span = 7
		anchor_day = today
		anchor_date = (today - 1) * 7


static func day_kind(day: int) -> String:
	return "festivo" if is_holiday(day) else "feriale"


## "15 gennaio, anno 1, festivo — 12:30" (D-062).
static func label(day: int, minute: int) -> String:
	return "%s, %s — %02d:%02d" % [date_text(date_of(day)), day_kind(day), minute / 60, minute % 60]


## Can the player go to bed now?
func can_sleep(minute: int) -> bool:
	return minute >= int(data["sleep_from"]) or minute < int(data["wake"])


## Too late: whoever is awake collapses.
func collapses(minute: int) -> bool:
	return minute >= int(data["collapse"]) and minute < int(data["wake"])


## Total minutes of the next wake-up from `total` (today's if before it).
func next_wake(total: float) -> float:
	var day_start := floorf(total / 1440.0) * 1440.0
	var wake := day_start + float(data["wake"])
	return wake if total < wake else wake + 1440.0


## Night is skipped only when every player is in bed (multiplayer-ready).
static func all_asleep(asleep: Dictionary) -> bool:
	if asleep.is_empty():
		return false
	for id: String in asleep:
		if not asleep[id]:
			return false
	return true
