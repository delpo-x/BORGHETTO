extends RefCounted
## Home rents (D-082). Pure: rent level and who rents; the caller pays.

const Market := preload("res://scripts/economy/market.gd")
const PATH := "res://data/definitions/economy/housing.json"
const FIRST := "first"  # the player's first home, as a place to move to (D-182)

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	errors.clear()
	if typeof(v) != TYPE_DICTIONARY or int(v.get("schema_version", -1)) != 1:
		errors.append("case: JSON non valido")
		return false
	data = v
	return true


## Does household `h` rent? Fixed per world.
func renter(h: Dictionary, seed: int) -> bool:
	if h.has("renter"):
		return bool(h["renter"])
	var share := int(data["renter_share_elderly"] if h.get("kind", "") == "elderly" else data["renter_share"])
	return absi(hash([seed, h["id"], "affitto"])) % 100 < share


## Next week's rent from the last one (0 = start at the anchor).
func week(last: float, households: int, dwellings: int, seed: int, week_no: int) -> float:
	var a := float(data["anchor"])
	var r := last if last > 0.0 else a
	var target := Market.equilibrium(a, float(households), float(maxi(dwellings, 1)), float(data["ed"]), float(data["es"]))
	target *= 1.0 + Market.shock(seed, "case", week_no, float(data["shock"]))
	r += (target - r) * float(data["adjust"])
	return clampf(r, a * float(data["floor"]), a * float(data["ceiling"]))


## D-083: is a tenant `weeks` behind evicted?
func evicts(weeks: int) -> bool:
	return weeks >= int(data["evict_weeks"])


## Where an evicted household goes: the id of a relative's household that
## still has its own home, else "" (the parish).
static func shelter(h: Dictionary, households: Array, by_id: Dictionary, close_family: Callable) -> String:
	var hh := {}
	for o: Dictionary in households:
		hh[o["id"]] = o
	for m: String in h.get("members", []):
		for rel: String in close_family.call(m, by_id):
			var other := str(by_id[rel].get("household", ""))
			if other != "" and other != h["id"] and hh.has(other) and str(hh[other].get("guest_of", "")) == "":
				return other
	return ""


## P6: the bank manager's line on `rent`, "" near normal. The cause is told
## only as the week's own figures give it: households and dwellings, the
## seasonal shift, or neither (the rent still going back to normal).
func explain(rent: float, households: int, dwellings: int, seed: int, week_no: int) -> String:
	var x: Dictionary = data.get("explain", {})
	if x.is_empty():
		return ""
	var side := "high" if rent >= float(x["high"]) else ("low" if rent <= float(x["low"]) else "")
	if side == "":
		return ""
	var a := float(data["anchor"])
	var base := Market.equilibrium(a, float(households), float(maxi(dwellings, 1)), float(data["ed"]), float(data["es"]))
	var seasonal := base * (1.0 + Market.shock(seed, "case", week_no, float(data["shock"])))
	var past := func(v: float) -> bool: return v >= float(x["high"]) if side == "high" else v <= float(x["low"])
	var cause := "homes" if past.call(base) else ("season" if past.call(seasonal) else "back")
	return str(x[side + "_" + cause])


## D-084: price of a dwelling now, cents.
func price(rent: float, yearly: float) -> int:
	var m: Dictionary = data["market"]
	var years := clampf(1.0 / maxf(yearly + float(m["yield_premium"]), 0.001), float(m["min_years"]), float(m["max_years"]))
	return int(round(rent * 52.0 * years))


## Can an evicted household with weekly `income` and `balance` rent again?
func can_return(income: int, balance: int, rent: float) -> bool:
	var m: Dictionary = data["market"]
	return income >= rent * float(m["return_income"]) and balance >= rent * float(m["deposit_weeks"])


## Dwellings ("home#unit") nobody lives in. homes: catalog; households: those
## that live in town and are not guests.
static func free_units(homes: Array, households: Array) -> Array:
	var used := {}
	for h: Dictionary in households:
		used["%s#%d" % [h.get("home", ""), int(h.get("unit", -1))]] = true
	var out := []
	for home: Dictionary in homes:
		for u in int(home["units"]):
			var k := "%s#%d" % [home["id"], u]
			if not used.has(k):
				out.append(k)
	return out


# --- the home the player lives in (D-182) ---

## Why the player cannot move into the flat `key` now: "lost" (not theirs),
## "shop" (their business is there), "wait" (a family lives there), "" if they can.
static func cannot_live(key: String, owned: Dictionary, tenants: bool, shop: bool) -> String:
	if not owned.has(key):
		return "lost"
	if shop:
		return "shop"
	return "wait" if tenants else ""


## {home, next, here}: the flat the player lives in ("" = the first home), the
## one they asked to move to (FIRST = back to the first home, "" = none) and
## the home their room is now. Missing or broken: the first home.
static func saved_residence(v: Variant, owned: Dictionary) -> Dictionary:
	var out := {"home": "", "next": "", "here": ""}
	if typeof(v) != TYPE_DICTIONARY:
		return out
	var home := str(v.get("home", ""))
	var next := str(v.get("next", ""))
	if owned.has(home):
		out["home"] = home
		if str(v.get("here", "")) == home:
			out["here"] = home
	if next != home and (owned.has(next) or (next == FIRST and out["home"] != "")):
		out["next"] = next
	return out


## Which part of a town of `size` the `cell` is in, in words.
static func area(cell: Vector2i, size: Vector2i) -> String:
	var words := PackedStringArray()
	if cell.y * 3 < size.y:
		words.append("nord")
	elif cell.y * 3 >= size.y * 2:
		words.append("sud")
	if cell.x * 3 < size.x:
		words.append("ovest")
	elif cell.x * 3 >= size.x * 2:
		words.append("est")
	return "al centro del paese" if words.is_empty() else "nella parte %s del paese" % "-".join(words)
