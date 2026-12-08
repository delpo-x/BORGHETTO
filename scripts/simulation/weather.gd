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
