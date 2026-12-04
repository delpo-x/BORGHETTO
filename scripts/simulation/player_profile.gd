extends RefCounted
## The player character's sex, age and looks (D-035), chosen in the short
## creation screen at the start of a new game and saved with the world.
## build() turns the choices into a person-like dictionary with the same
## "appearance" shape villagers have (D-033), so attraction (D-034) and
## courtship can treat the player like anyone else. Always an adult. Pure.

const PLAYER_ID := "player"
const MIN_AGE := 18
const MAX_AGE := 80
const MIN_HEIGHT := 145
const MAX_HEIGHT := 205
const BUILD_BMI := {"slim": 20.0, "average": 23.5, "sturdy": 28.5}
const BUILD_LABELS := {"slim": "Magra", "average": "Media", "sturdy": "Robusta"}
const SIZE_LABELS := {"small": "Piccolo", "medium": "Medio", "large": "Grande"}


static func default_choice() -> Dictionary:
	return {"gender": "M", "age": 30, "skin": "light", "hair": "brown", "eyes": "brown",
		"height_cm": 176, "build": "average", "beard": "none", "chest": "medium", "hips": "medium"}


## Problems with the choices, in Italian; empty when valid.
static func validate(c: Dictionary, looks: RefCounted) -> PackedStringArray:
	var out := PackedStringArray()
	if not str(c.get("gender", "")) in ["M", "F"]:
		out.append("scegli il sesso")
	if int(c.get("age", 0)) < MIN_AGE or int(c.get("age", 0)) > MAX_AGE:
		out.append("l'età va da %d a %d anni" % [MIN_AGE, MAX_AGE])
	if int(c.get("height_cm", 0)) < MIN_HEIGHT or int(c.get("height_cm", 0)) > MAX_HEIGHT:
		out.append("la statura va da %d a %d cm" % [MIN_HEIGHT, MAX_HEIGHT])
	for k in ["skin", "hair", "eyes"]:
		if not looks.cat[k]["colors"].has(str(c.get(k, ""))):
			out.append("valore non valido: " + k)
	if not BUILD_BMI.has(str(c.get("build", ""))):
		out.append("corporatura non valida")
	return out


## Person-like dictionary for the player. Assumes validate() passed.
static func build(c: Dictionary) -> Dictionary:
	var sex := str(c["gender"])
	var bmi: float = BUILD_BMI[str(c["build"])]
	var age := int(c["age"])
	# The chosen height and build are what the player looks like now, so the
	# stored adult values undo the age effects appearance.gd applies.
	var adult_h := float(c["height_cm"]) + maxf(0.0, age - 70.0) * 0.15
	var adult_bmi := bmi - maxf(0.0, age - 25.0) / 10.0 * 0.6
	var a := {"sex": sex, "skin": str(c["skin"]), "hair": str(c["hair"]), "eyes": str(c["eyes"]),
		"grey_age": 999, "adult_height_cm": snappedf(adult_h, 0.1), "bmi_adult": snappedf(adult_bmi, 0.1),
		"bmi_child": 16.8,
		"beard": str(c.get("beard", "none")) if sex == "M" else "none",
		"chest": str(c.get("chest", "medium")) if sex == "F" else "",
		"hips": str(c.get("hips", "medium"))}
	return {"id": PLAYER_ID, "gender": sex, "age": age, "appearance": a, "choice": c.duplicate()}


## Rebuilds the player from a save; {} when missing, empty or invalid, so
## the creation screen opens again.
static func from_saved(d: Variant, looks: RefCounted) -> Dictionary:
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("choice")) != TYPE_DICTIONARY or (d["choice"] as Dictionary).is_empty():
		return {}
	var c: Dictionary = default_choice()
	c.merge(d["choice"], true)
	c["age"] = int(c["age"])
	c["height_cm"] = int(c["height_cm"])
	if not validate(c, looks).is_empty():
		return {}
	return build(c)


## Where the player stood at the last save, if that cell can still be
## stood on: {zone, cell} or {} (then the game starts at the usual spawn).
## `zones` maps zone id -> ZoneData.
static func saved_spot(d: Variant, zones: Dictionary) -> Dictionary:
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("cell")) != TYPE_ARRAY or (d["cell"] as Array).size() != 2:
		return {}
	var zone: Variant = zones.get(str(d.get("zone", "")))
	if zone == null:
		return {}
	var cell := Vector2i(int(d["cell"][0]), int(d["cell"][1]))
	if not zone.in_bounds(cell) or not zone.is_walkable(cell) or not zone.door_at(cell).is_empty():
		return {}
	return {"zone": zone.id, "cell": cell}
