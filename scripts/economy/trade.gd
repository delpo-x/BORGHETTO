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


## D-111: what clients outside the town pay this week, {job: cents}.
func client_fees(people: Array, seed: int, week: int, factor: float = 1.0) -> Dictionary:
	var out := {}
	var fees: Dictionary = data.get("clients", {}).get("weekly", {})
	for p: Dictionary in people:
		var j := str(p.get("job", ""))
		if fees.has(j) and not p.get("deceased", false) and p.get("status", "") == "worker":
			var fee := float(fees[j]) * (1.0 + Market.shock(seed, "clienti " + j, week, float(data["shock"]))) * factor
			out[j] = int(out.get(j, 0)) + int(fee)
	return out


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


## D-091: how many of `n` tourists walk in town.
func visible_count(n: int) -> int:
	var v: Dictionary = data["visible"]
	return clampi(int(round(float(n) / float(v["per"]))), 0, int(v["max"]))


## Where a tourist is at `minute` of `day`: a spot by day, "" at night.
func tourist_where(p: Dictionary, minute: int, day: int) -> String:
	if minute < 9 * 60 or minute >= 21 * 60:
		return ""
	var spots: Array = data["visible"]["spots"]
	return str(spots[absi(hash([p["id"], day, minute / 90])) % spots.size()])


## Does an away tourist come back this week?
func comes_back(id: String, month: int, seed: int, week: int) -> bool:
	var chance := float(data["visible"]["return_pct"]) * float(data["season"][month]) / 2.0
	return absi(hash([seed, id, week, "ritorno"])) % 1000 < int(chance * 10.0)


## D-096: the week's short lets. tourists: visitors this week; free: free
## dwellings ("home#unit", sorted); rent: weekly long rent now.
## Returns {booked: [dwelling], price: cents per dwelling for the week}.
func lodging(tourists: int, free: Array, rent: float) -> Dictionary:
	var l: Dictionary = data["lodging"]
	var want := int(ceil(float(tourists) / float(l["group"])))
	var booked := free.slice(0, mini(want, free.size()))
	var a := rent * float(l["premium"])
	var p := Market.equilibrium(a, float(maxi(want, 1)), float(maxi(free.size(), 1)), float(l["ed"]), float(l["es"]))
	return {"booked": booked, "price": int(clampf(p, a * float(l["floor"]), a * float(l["ceiling"])))}


## Who owns a free dwelling: an owner household among `owners` (sorted ids).
static func owner_of(dwelling: String, owners: Array, seed: int) -> String:
	if owners.is_empty():
		return "fuori"
	return str(owners[absi(hash([seed, dwelling, "proprietario"])) % owners.size()])


## D-140: does `p` take the taxi for a trip of `tiles`? roll: 0..99.
func takes_taxi(p: Dictionary, tiles: float, wet: bool, cpi: float, roll: int) -> bool:
	var r: Dictionary = data.get("taxi", {}).get("riders", {})
	if r.is_empty() or int(p["age"]) < 18 or p.get("job", "") == data["taxi"]["job"] or tiles < float(r["min_tiles"]):
		return false
	var pct := float(r["tourist_pct"] if p.get("tourist", false) else (r["elder_pct"] if int(p["age"]) >= int(r["elder_age"]) else r["pct"]))
	return roll < pct * (float(r["wet"]) if wet else 1.0) / maxf(cpi, 0.1)


## Taxi fare for `tiles` (D-106).
func taxi_fare(tiles: float, cpi: float) -> int:
	return int(float(data["taxi"]["base_cents"]) * cpi * (1.0 + tiles / float(data["taxi"]["tiles_ref"])))
