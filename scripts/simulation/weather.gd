extends RefCounted
## Weather of the town, v1 (D-137). Pure and drawn from seed, date and time:
## the same moment always has the same weather, so nothing is saved.

const Trade := preload("res://scripts/economy/trade.gd")
const PATH := "res://data/definitions/simulation/weather.json"
const CLEAR := "clear"
const RAIN := "rain"
const SNOW := "snow"

var data: Dictionary = {}
var errors := PackedStringArray()


func load_default() -> bool:
	errors.clear()
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(v) != TYPE_DICTIONARY or int(v.get("schema_version", -1)) != 1:
		errors.append("meteo: JSON non valido")
		return false
	for k: String in ["rain_pct", "snow_pct"]:
		if typeof(v.get(k)) != TYPE_ARRAY or (v[k] as Array).size() != 12:
			errors.append("meteo: %s vuole 12 mesi" % k)
			return false
	data = v
	return true


## CLEAR, RAIN or SNOW. date: days since 1 January of year 1.
func at(world_seed: int, date: int, minute: int) -> String:
	if data.is_empty():
		return CLEAR
	var month := Trade.month_of(date)
	var roll := absi(hash([world_seed, date, minute / int(data["block_minutes"]), "meteo"])) % 100
	var snow := int(data["snow_pct"][month])
	if roll < snow:
		return SNOW
	return RAIN if roll < snow + int(data["rain_pct"][month]) else CLEAR


## Is the fire lit in house number `house`?
func smokes(world_seed: int, date: int, minute: int, house: int) -> bool:
	if data.is_empty() or not float(Trade.month_of(date)) in data["smoke"]["months"]:
		return false
	for h: Array in data["smoke"]["hours"]:
		if minute >= int(h[0]) and minute < int(h[1]):
			return absi(hash([world_seed, date, house, "camino"])) % 100 < int(data["smoke"]["house_pct"])
	return false


## Extra percent of falling ill after the day `date` (D-148).
func chill(world_seed: int, date: int, warm: bool) -> int:
	if data.is_empty() or warm or date < 0:
		return 0
	var c: Dictionary = data["chill"]
	return (int(c["wet"]) if at(world_seed, date, 1080) != CLEAR else 0) + (int(c["cold"]) if float(Trade.month_of(date)) in c["months"] else 0)


## How good the last vintage is, 1 = normal (D-148). The wine sold from
## October on comes from the grapes of that August and September.
func harvest(world_seed: int, date: int) -> float:
	var year := floori((date - 273) / 365.0)  # 1 October is day 273
	if data.is_empty() or year < 0:
		return 1.0
	var from := year * 365 + 212
	var off := 0.0
	for d in range(from, from + 61):
		var usual := float(data["rain_pct"][Trade.month_of(d)]) / 100.0
		for minute: int in [480, 720, 960]:
			off += usual - (0.0 if at(world_seed, d, minute) == CLEAR else 1.0)
	return clampf(1.0 + float(data["harvest"]["strength"]) * off / 183.0, 0.5, 1.5)


## The news on the first wake-up of October, "" otherwise.
func harvest_news(world_seed: int, date: int, span: int) -> String:
	if data.is_empty() or posmod(date - 273, 365) >= span:
		return ""
	var h := harvest(world_seed, date)
	return str(data["harvest"]["good" if h >= 1.1 else ("bad" if h <= 0.9 else "normal")])


## What people say about the sky.
func talk(sky: String, world_seed: int, date: int, id: String) -> String:
	var t: Dictionary = data["talk"]
	var key := sky
	if sky == CLEAR:
		var m := Trade.month_of(date)
		key = "cold" if m in [0, 1, 10, 11] else ("hot" if m in [5, 6, 7] else CLEAR)
	var lines: Array = t[key]
	return str(lines[absi(hash([world_seed, date, id, "chiacchiere"])) % lines.size()])


## Open-air places: the piazza and the street in front of the buildings.
static func is_open_air(place: String) -> bool:
	return place == "piazza" or place.ends_with("_out")


## Where `p`, idle at `place`, goes in `sky` (D-139). Each person decides
## once per block of weather. Visitors have no home here: "" = out of sight.
func shelter(p: Dictionary, place: String, sky: String, bar_open: bool, world_seed: int, date: int, minute: int) -> String:
	if data.is_empty() or sky == CLEAR or not is_open_air(place):
		return place
	var s: Dictionary = data["shelter"]
	var roll := absi(hash([world_seed, p["id"], date, minute / int(data["block_minutes"]), "riparo"])) % 100
	if roll < int(s["brave_pct"]):
		return place
	if bar_open and int(p["age"]) >= 18 and roll < int(s["brave_pct"]) + int(s["bar_pct"]):
		return str(s["bar"])
	return "" if p.get("tourist", false) else str(p["home"])


## Visitors of the `days` before `date`: above 1 if drier than usual for the
## season, below 1 if wetter. Daytime only (8-20).
func tourist_factor(world_seed: int, date: int, days: int) -> float:
	if data.is_empty() or days <= 0:
		return 1.0
	var off := 0.0
	for d in range(maxi(date - days, 0), date):
		var month := Trade.month_of(d)
		for minute: int in [480, 720, 960]:
			off += (float(data["rain_pct"][month]) + float(data["snow_pct"][month])) / 100.0 - (0.0 if at(world_seed, d, minute) == CLEAR else 1.0)
	return 1.0 + float(data["tourists"]) * off / (3.0 * days)
