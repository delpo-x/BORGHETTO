extends RefCounted
## Home rents (D-082). Pure: rent level and who rents; the caller pays.

const Market := preload("res://scripts/economy/market.gd")
const PATH := "res://data/definitions/economy/housing.json"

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
