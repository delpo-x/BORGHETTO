extends RefCounted
## Physical attraction (D-032, D-034). Each villager has an orientation and a
## liked value (or "any") for hair, eyes, height, build and beard, stored in
## person["attraction"]. attraction(a, b) says how much a is drawn to b's
## looks, 0-100, one-way. Never between minors or with a minor: the score is
## 0 below min_age. Character compatibility is not part of it yet. Pure.

const PATH := "res://data/definitions/social/attraction.json"
const SIMILAR_CM := 5.0

var errors: PackedStringArray = PackedStringArray()
var cat: Dictionary = {}
var looks: RefCounted  # appearance.gd, for height, bmi and hair at an age


func load_default(appearance: RefCounted) -> bool:
	return load_text(FileAccess.get_file_as_string(PATH), appearance)


func load_text(text: String, appearance: RefCounted) -> bool:
	errors.clear()
	looks = appearance
	var d: Variant = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or int(d.get("schema_version", -1)) != 1:
		errors.append("attrazione: JSON non valido o schema_version non supportata")
		return false
	for k in ["min_age", "orientation", "base", "match", "mismatch", "prefs", "labels"]:
		if not d.has(k):
			errors.append("attrazione: manca '%s'" % k)
	if not errors.is_empty():
		return false
	cat = d
	return true


## New orientation and preferences.
func generate(rng: RandomNumberGenerator) -> Dictionary:
	var prefs := {}
	var names: Array = cat["prefs"].keys()
	names.sort()
	for t: String in names:
		prefs[t] = _weighted(cat["prefs"][t], rng)
	return {"orientation": _weighted(cat["orientation"]["weights"], rng), "prefs": prefs}


## Whether a's orientation includes b's sex.
static func orientation_allows(a: Dictionary, b: Dictionary) -> bool:
	var o := str(a.get("attraction", {}).get("orientation", "hetero"))
	var same: bool = a["gender"] == b["gender"]
	return o == "bi" or (o == "homo" and same) or (o == "hetero" and not same)


## How much a likes b's looks, 0-100. 0 if either is a minor, if b is outside
## a's orientation, or if data is missing.
func attraction(a: Dictionary, b: Dictionary) -> int:
	var min_age := float(cat["min_age"])
	if float(a["age"]) < min_age or float(b["age"]) < min_age or a["id"] == b["id"]:
		return 0
	if not a.has("attraction") or not b.has("appearance") or not orientation_allows(a, b):
		return 0
	var score := float(cat["base"])
	var prefs: Dictionary = a["attraction"]["prefs"]
	for t: String in prefs:
		var want := str(prefs[t])
		if want == "any" or (t == "beard" and b["gender"] != "M"):
			continue
		score += float(cat["match"]) if trait_of(t, a, b) == want else -float(cat["mismatch"])
	if str(b.get("exceptional", "")) == "beauty":
		score += float(cat.get("beauty_bonus", 0))
	return clampi(roundi(score), 0, 100)


## b's value for trait t, as a sees it (height is relative to a).
func trait_of(t: String, a: Dictionary, b: Dictionary) -> String:
	var ap: Dictionary = b["appearance"]
	var age := float(b["age"])
	match t:
		"hair":
			var h: String = looks.hair_now(ap, age)
			return "grey" if h in ["salt_pepper", "grey", "white"] else h
		"eyes":
			return str(ap["eyes"])
		"height":
			var d: float = looks.height_cm(ap, age) - looks.height_cm(a["appearance"], float(a["age"]))
			return "similar" if absf(d) <= SIMILAR_CM else ("taller" if d > 0.0 else "shorter")
		"build":
			var bmi: float = looks.bmi(ap, age)
			return "slim" if bmi < 21.0 else ("average" if bmi < 27.0 else "sturdy")
		"beard":
			return "beard" if str(ap.get("beard", "none")) in ["short", "full"] else "shaven"
	return ""


## Debug text: orientation and what this person likes.
func describe(p: Dictionary) -> String:
	if not p.has("attraction"):
		return ""
	var at: Dictionary = p["attraction"]
	var likes := PackedStringArray()
	for t: String in at["prefs"]:
		if str(at["prefs"][t]) != "any":
			likes.append(str(cat["labels"][t][at["prefs"][t]]))
	return "%s; preferisce: %s" % [cat["labels"]["orientation"][at["orientation"]],
		"nessuna preferenza" if likes.is_empty() else ", ".join(likes)]


static func _weighted(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var keys: Array = weights.keys()
	keys.sort()
	var total := 0.0
	for k in keys:
		total += float(weights[k])
	var x := rng.randf() * total
	for k in keys:
		x -= float(weights[k])
		if x < 0.0:
			return str(k)
	return str(keys[-1])
