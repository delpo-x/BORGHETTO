extends RefCounted
## Export and tourists (D-089): the money that comes into town from outside
## through the town's work. Pure: returns amounts per account; the caller
## pays them from 'fuori'.

const Market := preload("res://scripts/economy/market.gd")
const PATH := "res://data/definitions/economy/trade.json"
const MONTH_DAYS := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	errors.clear()
	if typeof(v) != TYPE_DICTIONARY or int(v.get("schema_version", -1)) != 1:
		errors.append("commercio: JSON non valido")
		return false
	data = v
	return true


## Month 0..11 of a calendar date (days since the start of year 1).
static func month_of(date: int) -> int:
	var doy := posmod(date, 365)
	var m := 0
	while doy >= int(MONTH_DAYS[m]):
		doy -= int(MONTH_DAYS[m])
		m += 1
	return m


## Carriers at work among `people`.
func carriers(people: Array) -> int:
	var n := 0
	for p: Dictionary in people:
		if not p.get("deceased", false) and p.get("status", "") == "worker" and str(p.get("job", "")) in data["carriers"]:
			n += 1
	return n


## The week's export, {account: cents}.
func export_week(n_carriers: int, cpi: float, seed: int, week: int, factor: float = 1.0) -> Dictionary:
	var total := float(data["export_ref"]) * float(n_carriers) / float(data["carriers_ref"])
	total *= pow(maxf(cpi, 0.1), -float(data["price_elasticity"])) * (1.0 + Market.shock(seed, "export", week, float(data["shock"]))) * factor
	return _split(total * maxf(cpi, 0.1), data["producers"])


## Visitors this week.
func tourists(month: int, cpi: float, seed: int, week: int, factor: float = 1.0) -> int:
	var n := float(data["tourists_ref"]) * float(data["season"][month]) * pow(maxf(cpi, 0.1), -float(data["price_elasticity"]))
	return int(round(n * (1.0 + Market.shock(seed, "turisti", week, float(data["shock"]))) * factor))


## What `n` tourists spend, {account: cents}.
func tourist_spend(n: int, cpi: float) -> Dictionary:
	return _split(float(n) * float(data["spend_each"]) * cpi, data["places"])


static func _split(total: float, weights: Dictionary) -> Dictionary:
	var w := 0
	for k: String in weights:
		w += int(weights[k])
	var out := {}
	for k: String in weights:
		out[k] = int(total * int(weights[k]) / maxf(float(w), 1.0))
	return out
