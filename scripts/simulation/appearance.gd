extends RefCounted
## Visible appearance of a person (D-032, D-033): skin, hair, eyes, height,
## weight, beard, chest and hips. Generated once from the catalog and the
## parents (inherited colours and height), stored in person["appearance"].
## What changes with age (grey hair, height while growing, shrinking when
## old, weight) is derived from the stored values and the current age, so it
## follows the clock. Muscle tone is not stored: it comes from current
## strength and endurance. Chest and hips exist only for adults' description
## and are never shown or used for minors. Pure.

const PATH := "res://data/definitions/procgen/appearance.json"

var errors: PackedStringArray = PackedStringArray()
var cat: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var d: Variant = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or int(d.get("schema_version", -1)) != 1:
		errors.append("aspetto: JSON non valido o schema_version non supportata")
		return false
	for k in ["adult_age", "skin", "hair", "eyes", "height", "bmi", "muscle", "beard", "chest", "hips", "height_words", "body_sprite"]:
		if not d.has(k):
			errors.append("aspetto: manca '%s'" % k)
	if not errors.is_empty():
		return false
	cat = d
	return true


## New appearance for `p` (needs gender). `parents` are the parents'
## appearance dictionaries (0, 1 or 2).
func generate(p: Dictionary, parents: Array, rng: RandomNumberGenerator) -> Dictionary:
	var sex := "F" if p["gender"] == "F" else "M"
	var a := {"sex": sex}
	a["skin"] = _inherit_color(cat["skin"], parents, "skin", rng)
	a["hair"] = _inherit_color(cat["hair"], parents, "hair", rng)
	a["eyes"] = _inherit_color(cat["eyes"], parents, "eyes", rng)
	var g: Dictionary = cat["hair"]["grey"]
	a["grey_age"] = rng.randi_range(int(g["start"]), int(g["full"]))
	# Height: the adult target, inherited as a deviation from each sex's mean.
	var h: Dictionary = cat["height"]
	var dev := 0.0
	var known := 0
	for par: Dictionary in parents:
		if par.has("adult_height_cm"):
			var ps: Dictionary = h[str(par.get("sex", "M"))]
			dev += (float(par["adult_height_cm"]) - float(ps["mean"])) / float(ps["sd"])
			known += 1
	var inherited := dev / known * float(h["parent_share"]) if known > 0 else 0.0
	var noise := rng.randfn(0.0, float(h["noise_share"]) if known > 0 else 1.0)
	var mine: Dictionary = h[sex]
	a["adult_height_cm"] = snappedf(clampf(float(mine["mean"]) + (inherited + noise) * float(mine["sd"]),
		float(h["min"]), float(h["max"])), 0.1)
	var adult: Dictionary = cat["bmi"]["adult"]
	var child: Dictionary = cat["bmi"]["child"]
	a["bmi_adult"] = snappedf(clampf(rng.randfn(float(adult["mean"]), float(adult["sd"])), float(adult["min"]), float(adult["max"])), 0.1)
	a["bmi_child"] = snappedf(clampf(rng.randfn(float(child["mean"]), float(child["sd"])), float(child["min"]), float(child["max"])), 0.1)
	a["beard"] = _weighted(cat["beard"]["weights"], rng) if sex == "M" else "none"
	a["chest"] = _weighted(cat["chest"]["F"]["weights"], rng) if sex == "F" else ""
	a["hips"] = _weighted(cat["hips"]["weights"], rng)
	return a


## Current height in cm at `age`.
func height_cm(a: Dictionary, age: float) -> float:
	var h: Dictionary = cat["height"]
	var frac := 1.0
	var pts: Array = h["growth"]
	for i in range(pts.size() - 1):
		var x0 := float(pts[i][0])
		var x1 := float(pts[i + 1][0])
		if age >= x0 and age < x1:
			frac = lerpf(float(pts[i][1]), float(pts[i + 1][1]), (age - x0) / (x1 - x0))
	var out := float(a["adult_height_cm"]) * frac
	if age > float(h["shrink_after"]):
		out -= (age - float(h["shrink_after"])) * float(h["shrink_per_year_cm"])
	return snappedf(out, 0.1)


## Body mass index at `age`.
func bmi(a: Dictionary, age: float) -> float:
	if age < float(cat["adult_age"]):
		return float(a["bmi_child"])
	return snappedf(float(a["bmi_adult"]) + maxf(0.0, age - 25.0) / 10.0 * float(cat["bmi"]["bmi_per_decade"]), 0.1)


func weight_kg(a: Dictionary, age: float) -> float:
	var m := height_cm(a, age) / 100.0
	return snappedf(bmi(a, age) * m * m, 0.1)


## Hair as seen now: the natural colour, or salt_pepper / grey / white.
func hair_now(a: Dictionary, age: float) -> String:
	var start := float(a.get("grey_age", 999))
	if age < start:
		return str(a["hair"])
	if age < start + 8.0:
		return "salt_pepper"
	if age < start + 18.0:
		return "grey"
	return "white"


func hair_color(a: Dictionary, age: float) -> Color:
	var now := hair_now(a, age)
	var g: Dictionary = cat["hair"]["grey"]["draw"]
	return Color(str(g[now])) if g.has(now) else Color(str(cat["hair"]["colors"][now]["draw"]))


func skin_color(a: Dictionary) -> Color:
	return Color(str(cat["skin"]["colors"][a["skin"]]["draw"]))


## Pixel-art body of `p` (D-065): build * 3 + height, as villager_sprite.gd
## orders its sheet. Build 0 average, 1 heavy, 2 thin, 3 broad-shouldered;
## height 0 average, 1 short, 2 tall. Women use the second half of the sheet
## (12 + the same index, build 3 is athletic). Children under child_age get
## the child bodies (24 boy, 25 girl), teenagers the average adult body of
## their sex, people without appearance 0.
func body_sprite(p: Dictionary) -> int:
	var a: Dictionary = p.get("appearance", {})
	var age := float(p.get("age", 30))
	if a.is_empty():
		return 0
	var girl := str(a.get("sex", "M")) == "F"
	if age < float(cat["body_sprite"]["child_age"]):
		return 25 if girl else 24
	if age < float(cat["adult_age"]):
		return 12 if girl else 0
	var s: Dictionary = cat["body_sprite"]
	var b := bmi(a, age)
	var build := 0
	if b >= float(s["heavy_bmi"]):
		build = 1
	elif b < float(s["thin_bmi"]):
		build = 2
	elif muscle_tone(p) >= int(s["broad_muscle"]):
		build = 3
	var hs: Dictionary = cat["height"][a["sex"]]
	var z := (height_cm(a, age) - float(hs["mean"])) / float(hs["sd"])
	var stature := 1 if z <= float(s["short_sd"]) else (2 if z >= float(s["tall_sd"]) else 0)
	return (12 if str(a.get("sex", "M")) == "F" else 0) + build * 3 + stature


## Hairstyle drawn over the body (D-068), "" when the body keeps its own
## hair (men, children, catalogs without hairstyles). The pick comes from a
## fixed roll of the stored appearance, so it never changes from day to day;
## older women draw from F_old.
func hairstyle(p: Dictionary) -> String:
	var a: Dictionary = p.get("appearance", {})
	var age := float(p.get("age", 30))
	if a.is_empty() or str(a.get("sex", "M")) != "F" or not cat.has("hairstyle"):
		return ""
	if age < float(cat["body_sprite"]["child_age"]):
		return ""
	var hs: Dictionary = cat["hairstyle"]
	var w: Dictionary = hs["F_old"] if age >= float(hs["old_age"]) else hs["F"]
	var roll := float(absi(hash([a.get("hair"), a.get("skin"), a.get("eyes"), a.get("adult_height_cm"), a.get("grey_age")])) % 10000) / 10000.0
	var keys: Array = w.keys()
	keys.sort()
	var total := 0.0
	for k in keys:
		total += float(w[k])
	var x := roll * total
	for k in keys:
		x -= float(w[k])
		if x < 0.0:
			return str(k)
	return str(keys[-1])


## Muscle tone 0-100 from current strength and endurance.
static func muscle_tone(p: Dictionary) -> int:
	var ph: Dictionary = p.get("physical", {})
	return int(round((float(ph.get("strength", 50)) * 2.0 + float(ph.get("endurance", 50))) / 3.0))


## What anyone sees, in words, one sentence per line. Adults' height is
## compared with adults of the same sex. Minors get colours and a plain
## build only.
func describe(p: Dictionary) -> PackedStringArray:
	var a: Dictionary = p.get("appearance", {})
	if a.is_empty():
		return PackedStringArray()
	var f := 1 if a["sex"] == "F" else 0
	var age := float(p["age"])
	var out := PackedStringArray()
	var now := hair_now(a, age)
	var grey: Dictionary = cat["hair"]["grey"]["labels"]
	var hair := str(grey[now]) if grey.has(now) else str(cat["hair"]["colors"][now]["label"][f])
	out.append("Carnagione %s, capelli %s, occhi %s." % [cat["skin"]["colors"][a["skin"]]["label"][f], hair,
		cat["eyes"]["colors"][a["eyes"]]["label"][f]])
	if age < float(cat["adult_age"]):
		return out
	var hs: Dictionary = cat["height"][a["sex"]]
	var body := PackedStringArray([_band(cat["height_words"], (height_cm(a, age) - float(hs["mean"])) / float(hs["sd"]), f),
		_band(cat["bmi"]["words"], bmi(a, age), f)])
	for w: Array in cat["muscle"]["words_f" if f == 1 else "words"]:
		if muscle_tone(p) < int(w[0]):
			if str(w[1]) != "":
				body.append(str(w[1]))
			break
	out.append(_sentence(body))
	var extra := PackedStringArray()
	var beard := str(cat["beard"]["labels"].get(a["beard"], ""))
	if age >= float(cat["beard"]["min_age"]) and beard != "":
		extra.append(beard)
	if str(a.get("chest", "")) != "":
		extra.append(str(cat["chest"]["labels"][a["chest"]]))
	if str(a.get("hips", "")) != "":
		extra.append(str(cat["hips"]["labels"][a["hips"]]))
	if not extra.is_empty():
		out.append(_sentence(extra))
	return out


static func _sentence(parts: PackedStringArray) -> String:
	var s := ", ".join(parts) + "."
	return s.left(1).to_upper() + s.substr(1)


func _inherit_color(section: Dictionary, parents: Array, key: String, rng: RandomNumberGenerator) -> String:
	var from: Array = parents.filter(func(par: Dictionary) -> bool: return par.has(key))
	if not from.is_empty() and rng.randf() < float(section["inherit"]):
		return str(from[rng.randi_range(0, from.size() - 1)][key])
	var w := {}
	for c: String in section["colors"]:
		w[c] = section["colors"][c]["weight"]
	return _weighted(w, rng)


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


static func _band(bands: Array, v: float, f: int) -> String:
	for b: Array in bands:
		if v < float(b[0]):
			return str(b[1][f])
	return str(bands[-1][1][f])
