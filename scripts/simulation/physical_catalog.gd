extends RefCounted
## Physical abilities catalog (GDD §3.6, D-022..D-026): ability list, genetic
## layout, age curves, training rules and activities, read from
## data/definitions/physical/. Pure data + pure functions, no engine state,
## so the future authoritative server runs the same numbers.

const SCHEMA_VERSION := 1
const ABILITIES_PATH := "res://data/definitions/physical/abilities.json"
const ACTIVITIES_PATH := "res://data/definitions/physical/activities.json"

var errors: PackedStringArray = PackedStringArray()

## Ability ids in catalog order.
var ids: PackedStringArray = PackedStringArray()
var abilities: Dictionary = {}       # id -> ability dictionary (curve params, name)
var genetics: Dictionary = {}
var development: Dictionary = {}
var player: Dictionary = {}
var rules: Dictionary = {}
var activities: Dictionary = {}      # id -> {id, name, weights: {ability: float}}
## Genome layout: every ability reads `loci_per_ability` loci; the first
## `shared_loci` of each pair are shared by both abilities of the pair.
var loci_count := 0
var _loci_of: Dictionary = {}        # ability id -> PackedInt32Array of locus indices


func load_default() -> bool:
	return load_texts(FileAccess.get_file_as_string(ABILITIES_PATH),
		FileAccess.get_file_as_string(ACTIVITIES_PATH))


func load_texts(abilities_text: String, activities_text: String) -> bool:
	errors.clear()
	var a: Variant = _parse(abilities_text, "abilità fisiche")
	var t: Variant = _parse(activities_text, "attività")
	if a == null or t == null:
		return false
	genetics = a.get("genetics", {})
	development = a.get("development", {})
	player = a.get("player", {})
	rules = t.get("rules", {})
	for key in ["loci_per_ability", "shared_loci", "allele_frequency", "mutation_rate",
			"potential_min", "potential_span", "luck_range"]:
		_need_number(genetics, key, "genetics")
	for key in ["min", "max", "newborn", "sedentary"]:
		_need_number(development, key, "development")
	for key in ["budget", "min", "max"]:
		_need_number(player, key, "player")
	for b: Variant in a.get("abilities", []):
		_add_ability(b)
	if ids.is_empty():
		errors.append("abilità fisiche: elenco vuoto")
	_build_layout(a.get("pairs", []))
	for act: Variant in t.get("activities", []):
		_add_activity(act)
	return errors.is_empty()


## Loci read by an ability, as indices into the genome (2 copies per locus).
func loci_of(ability: String) -> PackedInt32Array:
	return _loci_of.get(ability, PackedInt32Array())


## Age factor 0..1 that multiplies the potential (GDD §3.6 "Crescita").
func age_factor(ability: String, age: float) -> float:
	var p: Dictionary = abilities[ability]
	var birth: float = p["birth"]
	var ps: float = p["peak_start"]
	var pe: float = p["peak_end"]
	var old: float = p["old_age"]
	if age < ps:
		var t := clampf(age / ps, 0.0, 1.0)
		t = t * t * (3.0 - 2.0 * t)
		return birth + (1.0 - birth) * t
	if age <= pe:
		return 1.0
	var v := 1.0 - float(p["decline"]) * (minf(age, old) - pe)
	if age > old:
		v -= float(p["decline_old"]) * (age - maxf(old, pe))
	return maxf(float(p["floor"]), v)


## Training age factor, linear between the points of rules.age_factor.
func training_age_factor(age: float) -> float:
	var pts: Array = rules.get("age_factor", [[0, 1.0]])
	if age <= float(pts[0][0]):
		return float(pts[0][1])
	for i in range(1, pts.size()):
		var x0: float = pts[i - 1][0]
		var x1: float = pts[i][0]
		if age <= x1:
			var y0: float = pts[i - 1][1]
			var y1: float = pts[i][1]
			return lerpf(y0, y1, (age - x0) / maxf(x1 - x0, 0.0001))
	return float(pts[-1][1])


## Checks a player's starting allocation (GDD §3.6, D-026). Returns "" if
## valid, otherwise a message for the player in Italian.
func validate_player_allocation(values: Dictionary) -> String:
	for key: Variant in values:
		if not abilities.has(str(key)):
			return "Abilità sconosciuta: %s." % key
	var total := 0
	for ability_id in ids:
		if not values.has(ability_id):
			return "Manca %s." % abilities[ability_id]["name"]
		var v := int(values[ability_id])
		if v < int(player["min"]) or v > int(player["max"]):
			return "%s deve stare tra %d e %d." % [abilities[ability_id]["name"], int(player["min"]), int(player["max"])]
		total += v
	if total != int(player["budget"]):
		return "Hai distribuito %d punti su %d." % [total, int(player["budget"])]
	return ""


func _add_ability(b: Variant) -> void:
	if typeof(b) != TYPE_DICTIONARY or str(b.get("id", "")).is_empty():
		errors.append("abilità fisiche: voce non valida")
		return
	var a_id := str(b["id"])
	if abilities.has(a_id):
		errors.append("abilità fisiche: id duplicato '%s'" % a_id)
		return
	var before := errors.size()
	for key in ["birth", "peak_start", "peak_end", "decline", "decline_old", "old_age", "floor"]:
		_need_number(b, key, a_id)
	if errors.size() > before:
		return
	if float(b["peak_start"]) <= 0.0 or float(b["peak_end"]) < float(b["peak_start"]):
		errors.append("abilità fisiche: picco non valido per '%s'" % a_id)
		return
	ids.append(a_id)
	abilities[a_id] = b


func _build_layout(pairs: Variant) -> void:
	if not errors.is_empty():
		return
	var per := int(genetics["loci_per_ability"])
	var shared := int(genetics["shared_loci"])
	if per <= 0 or shared < 0 or shared > per:
		errors.append("genetics: loci non validi")
		return
	var paired: Dictionary = {}
	var next := 0
	for pair: Variant in pairs:
		if typeof(pair) != TYPE_ARRAY or pair.size() != 2:
			errors.append("abilità fisiche: coppia non valida")
			return
		var a := str(pair[0])
		var b := str(pair[1])
		if not abilities.has(a) or not abilities.has(b) or a == b or paired.has(a) or paired.has(b):
			errors.append("abilità fisiche: coppia non valida %s/%s" % [a, b])
			return
		var common := PackedInt32Array()
		for i in shared:
			common.append(next)
			next += 1
		for ability_id: String in [a, b]:
			var loci := common.duplicate()
			for i in per - shared:
				loci.append(next)
				next += 1
			_loci_of[ability_id] = loci
			paired[ability_id] = true
	for ability_id in ids:
		if not paired.has(ability_id):
			var loci := PackedInt32Array()
			for i in per:
				loci.append(next)
				next += 1
			_loci_of[ability_id] = loci
	loci_count = next


func _add_activity(act: Variant) -> void:
	if typeof(act) != TYPE_DICTIONARY or str(act.get("id", "")).is_empty():
		errors.append("attività: voce non valida")
		return
	var w: Variant = act.get("weights")
	if typeof(w) != TYPE_DICTIONARY or (w as Dictionary).is_empty():
		errors.append("attività: pesi mancanti per '%s'" % act["id"])
		return
	var weights: Dictionary = {}
	for k: Variant in w:
		var v: Variant = w[k]
		if not abilities.has(str(k)) or not (v is float or v is int) or float(v) < 0.0 or float(v) > 1.0:
			errors.append("attività: peso non valido '%s' in '%s'" % [k, act["id"]])
			return
		weights[str(k)] = float(v)
	activities[str(act["id"])] = {"id": str(act["id"]), "name": str(act.get("name", "")), "weights": weights}


func _parse(text: String, what: String) -> Variant:
	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		errors.append("%s: JSON non valido" % what)
		return null
	if int(json.data.get("schema_version", -1)) != SCHEMA_VERSION:
		errors.append("%s: schema_version non supportata" % what)
		return null
	return json.data


func _need_number(d: Variant, key: String, where: String) -> void:
	if typeof(d) != TYPE_DICTIONARY or not (d.get(key) is float or d.get(key) is int):
		errors.append("%s: manca il numero '%s'" % [where, key])
