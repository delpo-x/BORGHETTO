extends RefCounted
## Wear, repairs and car prices (D-157). Pure.

const Market := preload("res://scripts/economy/market.gd")
const PATH := "res://data/definitions/economy/wear.json"

var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	data = v if typeof(v) == TYPE_DICTIONARY and int(v.get("schema_version", -1)) == 1 else {}
	return not data.is_empty()


## Share of a thing's life taken by `uses`, each worth `weeks`.
func used(thing: String, uses: float, weeks: float) -> float:
	return uses * weeks / float(data["things"][thing]["life"])


## Share of a car's service taken by a distance and a time.
func driven(km: float, hours: float) -> float:
	return km / float(data["car"]["service_km"]) + hours / float(data["car"]["service_hours"])


## Cost of a repair {hours, parts} by someone who earns `wage` a week.
func repair(r: Dictionary, wage: int, cpi: float, outside: bool) -> int:
	return int(round((wage * float(r["hours"]) / 40.0 + float(r["parts"]) * cpi) * (float(data["outside"]) if outside else 1.0)))


## Price of a "new" or "used" car.
func car_price(which: String, sold: float, lot: int, cpi: float) -> int:
	var c: Dictionary = data["car"]
	return int(round(Market.equilibrium(float(c[which]) * cpi, 1.0 + sold, 1.0 + (lot if which == "used" else 0), float(c["ed"]), float(c["es"]))))
