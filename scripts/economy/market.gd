extends RefCounted
## Market prices by Marshall's scissors (D-075): every price is where a
## demand curve and a supply curve cross, recomputed each game week from what
## happened. State: {good: {price, bought, unmet, delivered}}: bought and
## unmet count the player's purchases and sold-out attempts this week,
## delivered the units the shop received at its last delivery (-1 = normal).
## Pure: the caller stores what the functions return.

const PATH := "res://data/definitions/economy/market.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var v: Variant = JSON.parse_string(text)
	if typeof(v) != TYPE_DICTIONARY or int(v.get("schema_version", -1)) != 1:
		errors.append("mercato: JSON non valido")
		return false
	for k in ["adults_ref", "adjust", "floor", "ceiling", "scarcity", "wholesale_share", "goods"]:
		if not v.has(k):
			errors.append("mercato: manca '%s'" % k)
	if errors.is_empty():
		for g: String in v["goods"]:
			var d: Dictionary = v["goods"][g]
			if float(d.get("anchor", 0)) <= 0 or float(d.get("ed", 0)) + float(d.get("es", 0)) <= 0 or int(d.get("capacity", 0)) <= 0:
				errors.append("mercato: bene %s non valido" % g)
	if errors.is_empty():
		data = v
	return errors.is_empty()


func has(good: String) -> bool:
	return data.get("goods", {}).has(good)


## Every good at its anchor, as before any week of trade.
func start() -> Dictionary:
	var out := {}
	for g: String in data["goods"]:
		out[g] = {"price": float(data["goods"][g]["anchor"]), "bought": 0, "unmet": 0, "delivered": -1}
	return out


## Goods missing from `state` (new goods, old saves) at their anchor.
func complete(state: Dictionary) -> Dictionary:
	var out := state.duplicate(true)
	var fresh := start()
	for g: String in fresh:
		if not out.has(g):
			out[g] = fresh[g]
	return out


## Where demand meets supply: P* = A x (D/S)^(1/(ed+es)).
static func equilibrium(anchor: float, demand: float, supply: float, ed: float, es: float) -> float:
	return anchor * pow(maxf(demand, 0.001) / maxf(supply, 0.001), 1.0 / (ed + es))


## Seasonal shift of supply, fixed per world, good and week: -shock..+shock.
static func shock(seed: int, good: String, week: int, size: float) -> float:
	var u := float(absi(hash([seed, good, week, "market"])) % 10001) / 10000.0
	return (u * 2.0 - 1.0) * size


## The week's demand and supply of `good`, {demand, supply, target}.
## spend: households' real weekly spending per adult (D-088), 0 = not known.
func curves(state: Dictionary, good: String, adults: int, seed: int, week: int, spend: float = 0.0) -> Dictionary:
	var d: Dictionary = data["goods"][good]
	var s: Dictionary = state.get(good, {})
	var cap := float(d["capacity"])
	var demand := float(adults) / float(data["adults_ref"]) * (1.0 + float(int(s.get("bought", 0)) + int(s.get("unmet", 0))) / cap)
	if spend > 0.0 and data.has("spend_ref") and not d.get("index_only", false):
		demand *= pow(spend / float(data["spend_ref"]), float(data["spend_weight"]))
	var delivered := int(s.get("delivered", -1))
	var supply := (1.0 if delivered < 0 else float(delivered) / cap) * (1.0 + shock(seed, good, week, float(d.get("shock", 0.0))))
	return {"demand": demand, "supply": supply,
		"target": equilibrium(float(d["anchor"]), demand, supply, float(d["ed"]), float(d["es"]))}


## The weekly step: each price moves `adjust` of the way to its equilibrium,
## within floor..ceiling x anchor; the week's counters start again.
func week(state: Dictionary, adults: int, seed: int, week_no: int, spend: float = 0.0) -> Dictionary:
	var out := complete(state)
	for g: String in out:
		if not has(g):
			continue
		var a := float(data["goods"][g]["anchor"])
		var c := curves(out, g, adults, seed, week_no, spend)
		var p := float(out[g]["price"])
		p += (float(c["target"]) - p) * float(data["adjust"])
		out[g]["price"] = clampf(p, a * float(data["floor"]), a * float(data["ceiling"]))
		out[g]["bought"] = 0
		out[g]["unmet"] = 0
		out[g]["delivered"] = -1
	return out


## Price in cents now. stock_left: units on the shelf (-1 when the good is
## not sold from a stock, as at the bar): scarcity raises the price.
func price(state: Dictionary, good: String, stock_left: int = -1) -> int:
	if not has(good):
		return 0
	var d: Dictionary = data["goods"][good]
	var p := float(state.get(good, {}).get("price", d["anchor"]))
	if stock_left >= 0:
		p *= pow(float(d["capacity"]) / float(maxi(stock_left, 1)), float(data["scarcity"]))
	return maxi(1, int(round(minf(p, float(d["anchor"]) * float(data["ceiling"])))))


## What a shop pays its wholesaler per unit of `good`.
func wholesale(state: Dictionary, good: String) -> int:
	return maxi(1, int(round(float(state.get(good, {}).get("price", data["goods"][good]["anchor"])) * float(data["wholesale_share"]))))


## Counts a purchase (or, sold_out, an attempt that found nothing).
static func note(state: Dictionary, good: String, sold_out: bool = false) -> Dictionary:
	var out := state.duplicate(true)
	if out.has(good):
		out[good][("unmet" if sold_out else "bought")] = int(out[good].get("unmet" if sold_out else "bought", 0)) + 1
	return out


## Units delivered to the shop for `good` at the weekly restock.
static func delivered(state: Dictionary, good: String, units: int) -> Dictionary:
	var out := state.duplicate(true)
	if out.has(good):
		out[good]["delivered"] = units
	return out


## Price / anchor of one good (1.0 when unknown).
func index_of(state: Dictionary, good: String) -> float:
	if not has(good):
		return 1.0
	return float(state.get(good, {}).get("price", data["goods"][good]["anchor"])) / float(data["goods"][good]["anchor"])


## Consumer price index: weighted food and energy indexes (D-080).
func cpi(state: Dictionary) -> float:
	var w: Dictionary = data.get("cpi_weights", {"basket": 1.0})
	return float(w.get("basket", 1.0)) * food_index(state) + float(w.get("energy", 0.0)) * index_of(state, "energy")


## Average price / anchor of the basket goods: scales households' food bills.
func food_index(state: Dictionary) -> float:
	var sum := 0.0
	var n := 0
	for g: String in data["goods"]:
		if data["goods"][g].get("basket", false):
			sum += float(state.get(g, {}).get("price", data["goods"][g]["anchor"])) / float(data["goods"][g]["anchor"])
			n += 1
	return 1.0 if n == 0 else sum / n


static func from_saved(d: Variant) -> Dictionary:
	var out := {}
	if typeof(d) != TYPE_DICTIONARY:
		return out
	for g: String in d:
		if typeof(d[g]) == TYPE_DICTIONARY:
			out[g] = {"price": float(d[g].get("price", 0)), "bought": int(d[g].get("bought", 0)),
				"unmet": int(d[g].get("unmet", 0)), "delivered": int(d[g].get("delivered", -1))}
	return out
