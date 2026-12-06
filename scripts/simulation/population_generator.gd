extends RefCounted
## Population generator v1 (GDD §3.1, §3.6, §17.4, §17.10; D-022..D-027).
## Pure logic: seed + catalogs in, people + report out. No scenes, no files
## written. Steps, each constrained by the previous ones:
##   1 households (families with children first, so minors >= mandatory places)
##   2 homes (one household per flat, capacity checked)
##   3 identity (gender, invented names, shared family surname)
##   4 personality
##   5 genetics (founders random, children inherited) and potentials
##   6 mandatory jobs, then statuses (student, retired, homemaker...)
##   7 physical abilities (current values) and social abilities
## A world that breaks an invariant is regenerated with the next sub-seed.
## Not generated yet (v1): competences, hobbies, routines, values, secrets,
## past events, relationships beyond family.

## 2: a grandfather shares the family surname
## 3: courier and chemist added (55 mandatory places) (he is the first parent's father).
## 4: personal trainer and tennis coach added (57 mandatory places).
## 5: visible appearance (D-033), inherited from the parents.
## 6: orientation and attraction preferences (D-034).
## 7: rare exceptional villagers (D-036).
const VERSION := 7
const PROCGEN_DIR := "res://data/definitions/procgen/"
const PhysicalCatalog := preload("res://scripts/simulation/physical_catalog.gd")
const Genetics := preload("res://scripts/simulation/genetics.gd")
const Appearance := preload("res://scripts/simulation/appearance.gd")
const Attraction := preload("res://scripts/social/attraction.gd")
const MAX_ATTEMPTS := 10

var errors: PackedStringArray = PackedStringArray()
var physical: RefCounted
var appearance: RefCounted
var attraction: RefCounted
var jobs_cat: Dictionary = {}
var names_cat: Dictionary = {}
var traits_cat: Dictionary = {}
var social_cat: Dictionary = {}
var pop_cat: Dictionary = {}

# Working state of one attempt.
var _rng: RandomNumberGenerator
var _seed := 0
var _people: Array[Dictionary] = []
var _households: Array[Dictionary] = []
var _report: PackedStringArray = PackedStringArray()


func load_default() -> bool:
	errors.clear()
	physical = PhysicalCatalog.new()
	if not physical.load_default():
		errors.append_array(physical.errors)
	appearance = Appearance.new()
	if not appearance.load_default():
		errors.append_array(appearance.errors)
	attraction = Attraction.new()
	if not attraction.load_default(appearance):
		errors.append_array(attraction.errors)
	jobs_cat = _read("jobs.json")
	names_cat = _read("names.json")
	traits_cat = _read("traits.json")
	social_cat = _read("social.json")
	pop_cat = _read("population.json")
	if errors.is_empty():
		_validate_catalogs()
	return errors.is_empty()


func mandatory_places() -> int:
	var n := 0
	for j: Dictionary in jobs_cat["jobs"]:
		n += int(j["slots"])
	return n


## Generates the starting population. Returns {ok, seed, attempt, version,
## people, households, fingerprint, report, errors}.
func generate(world_seed: int) -> Dictionary:
	var last_errors := PackedStringArray()
	var log := PackedStringArray()
	for attempt in MAX_ATTEMPTS:
		_seed = hash([world_seed, attempt])
		_rng = Genetics.make_rng(world_seed, "population", str(attempt))
		_people = []
		_households = []
		_report = log
		_report.append("tentativo %d" % attempt)
		_build_households()
		_assign_homes()
		_assign_identity()
		_assign_personality()
		_assign_genetics()
		_assign_appearance()
		_assign_exceptions()
		_assign_jobs()
		_assign_physical()
		_assign_social()
		last_errors = validate(_people, _households)
		if last_errors.is_empty():
			return {"ok": true, "seed": world_seed, "attempt": attempt, "version": VERSION,
				"people": _people, "households": _households, "fingerprint": fingerprint(_people),
				"report": _report, "errors": PackedStringArray()}
		_report.append("scartato: " + "; ".join(last_errors))
	return {"ok": false, "seed": world_seed, "attempt": MAX_ATTEMPTS, "version": VERSION,
		"people": [], "households": [], "fingerprint": "", "report": _report, "errors": last_errors}


## Stable fingerprint of a population, to compare two generations. Whole
## numbers count the same as int or float, so a population read back from a
## JSON save (where every number is a float) keeps its fingerprint.
static func fingerprint(people: Array) -> String:
	return JSON.stringify(_plain_numbers(people), "", true).sha256_text()


static func _plain_numbers(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			return int(v) if is_equal_approx(v, roundf(v)) and absf(v) < 1e15 else v
		TYPE_ARRAY:
			return (v as Array).map(_plain_numbers)
		TYPE_DICTIONARY:
			var d: Dictionary = {}
			for k: Variant in v:
				d[k] = _plain_numbers(v[k])
			return d
	return v


## Invariants of GDD §17.8 / §17.10 / D-027. Empty result = valid world.
func validate(people: Array, households: Array) -> PackedStringArray:
	var e := PackedStringArray()
	var target := int(pop_cat["target"])
	var tol := int(pop_cat["tolerance"])
	if people.size() < target - tol or people.size() > target + tol:
		e.append("abitanti %d fuori da %d±%d" % [people.size(), target, tol])
	var adult := int(pop_cat["adult_age"])
	var minors := 0
	var filled: Dictionary = {}
	var by_id: Dictionary = {}
	var full_names: Dictionary = {}
	for p: Dictionary in people:
		by_id[p["id"]] = p
		if int(p["age"]) < adult:
			minors += 1
		if p["job"] != "":
			filled[p["job"]] = int(filled.get(p["job"], 0)) + 1
		var fn: String = p["first_name"] + " " + p["surname"]
		if str(p["first_name"]).is_empty() or full_names.has(fn):
			e.append("nome mancante o ripetuto: " + fn)
		full_names[fn] = true
		if str(p["home"]).is_empty():
			e.append("%s senza casa" % p["id"])
	var needed := int(ceil(mandatory_places() * float(pop_cat["min_minors_per_mandatory_place"])))
	if minors < needed:
		e.append("minorenni %d < %d" % [minors, needed])
	for j: Dictionary in jobs_cat["jobs"]:
		if int(filled.get(j["id"], 0)) != int(j["slots"]):
			e.append("mestiere %s coperto %d/%d" % [j["id"], int(filled.get(j["id"], 0)), int(j["slots"])])
	for p: Dictionary in people:
		if p["job"] != "":
			var j: Dictionary = _job(p["job"])
			if int(p["age"]) < int(j["age_min"]) or int(p["age"]) > int(j["age_max"]):
				e.append("%s: età %d fuori dal mestiere %s" % [p["id"], int(p["age"]), p["job"]])
			if j.has("gender") and p["gender"] != j["gender"]:
				e.append("%s: genere non valido per %s" % [p["id"], p["job"]])
		for parent_id: String in p["parents"]:
			var parent: Dictionary = by_id.get(parent_id, {})
			if parent.is_empty():
				e.append("%s: genitore mancante" % p["id"])
				continue
			var gap := int(parent["age"]) - int(p["age"])
			if gap < 16 or gap > 50:
				e.append("%s: differenza d'età col genitore %d" % [p["id"], gap])
	var cap := int(pop_cat["unit_capacity"])
	var used_units: Dictionary = {}
	for h: Dictionary in households:
		if (h["members"] as Array).size() > cap:
			e.append("nucleo %s oltre la capienza" % h["id"])
		var key: String = "%s#%d" % [h["home"], int(h["unit"])]
		if used_units.has(key):
			e.append("appartamento %s occupato due volte" % key)
		used_units[key] = true
	return e


# --- 1. households ----------------------------------------------------------

func _build_households() -> void:
	var target := int(pop_cat["target"])
	var minors_needed := int(ceil(mandatory_places() * float(pop_cat["min_minors_per_mandatory_place"])))
	var cap := int(pop_cat["unit_capacity"])
	var fam: Dictionary = pop_cat["families_with_children"]
	var minors := 0
	while minors < minors_needed:
		var kids := _weighted_int(fam["children_weights"])
		var single := _rng.randf() < float(fam["single_parent_share"])
		var ages: Array[int] = []
		var age := _rng.randi_range(0, 17)
		for k in kids:
			ages.append(age)
			age -= _rng.randi_range(1, 5)
			if age < 0:
				break
		var eldest: int = ages[0]
		var birth: Array = fam["parent_age_at_birth"]
		var youngest: int = ages[-1]
		# The first parent was 16..45 at the youngest child's birth.
		var first_age := mini(eldest + _rng.randi_range(int(birth[0]), int(birth[1])), youngest + 45)
		var h := _new_household("family")
		# A single parent is the mother in 70% of cases.
		var first_gender := "F" if (not single or _rng.randf() < 0.7) else "M"
		var p1 := _new_person(first_age, h, first_gender)
		p1["role"] = "parent"
		var parents: Array[String] = [p1["id"]]
		if not single:
			var p2 := _new_person(clampi(first_age + _rng.randi_range(-3, 6), eldest + 18, youngest + 50), h, "M")
			p2["role"] = "parent"
			parents.append(p2["id"])
			_pair(p1, p2)
		for a: int in ages:
			if (h["members"] as Array).size() >= cap:
				break
			var c := _new_person(a, h, "")
			c["parents"] = parents.duplicate()
			c["role"] = "child"
			minors += 1
		var yad: Dictionary = pop_cat["young_adults"]
		if (h["members"] as Array).size() < cap and eldest <= 14 and _rng.randf() < float(yad["living_with_parents_share"]):
			var ya_age := mini(eldest + _rng.randi_range(5, 9), first_age - 18)
			if ya_age >= 19:
				var y := _new_person(ya_age, h, "")
				y["parents"] = parents.duplicate()
				y["role"] = "child"
		if (h["members"] as Array).size() < cap and _rng.randf() < float(fam["grandparent_share"]):
			var gp := _new_person(mini(first_age + _rng.randi_range(22, 32), 92), h, "")
			gp["role"] = "grandparent"
			p1["parents"] = [gp["id"]]
	var eld: Dictionary = pop_cat["elderly"]
	var elderly_people := int(round(target * 0.15))
	var n_elderly := 0
	while n_elderly < elderly_people and _people.size() < target - 1:
		var h := _new_household("elderly")
		var a: Array = eld["age"]
		var e1 := _new_person(_rng.randi_range(int(a[0]), int(a[1])), h, "M" if _rng.randf() < 0.5 else "F")
		n_elderly += 1
		if n_elderly < elderly_people and _rng.randf() < float(eld["couple_share"]):
			var e2 := _new_person(clampi(int(e1["age"]) + _rng.randi_range(-5, 5), int(a[0]), int(a[1])), h,
				"F" if e1["gender"] == "M" else "M")
			_pair(e1, e2)
			n_elderly += 1
	var adl: Dictionary = pop_cat["adults_without_children"]
	var ya_range: Array = (pop_cat["young_adults"] as Dictionary)["age"]
	while _people.size() < target:
		var h := _new_household("adults")
		var a: Array = adl["age"]
		if _people.size() + 2 <= target and _rng.randf() < float(adl["couple_share"]):
			var g1 := "M" if _rng.randf() < 0.5 else "F"
			var same := _rng.randf() < float(adl["same_gender_couple_share"])
			var g2 := g1 if same else ("F" if g1 == "M" else "M")
			var c1 := _new_person(_rng.randi_range(int(a[0]), int(a[1])), h, g1)
			var c2 := _new_person(clampi(int(c1["age"]) + _rng.randi_range(-6, 6), int(a[0]), int(a[1])), h, g2)
			_pair(c1, c2)
		else:
			var r: Array = ya_range if _rng.randf() < 0.4 else a
			_new_person(_rng.randi_range(int(r[0]), int(r[1])), h, "")
	_report.append("nuclei %d, abitanti %d, minorenni %d" % [_households.size(), _people.size(), minors])


# --- 2. homes -----------------------------------------------------------------

func _assign_homes() -> void:
	var units: Array[Dictionary] = []
	for home: Dictionary in pop_cat["homes"]:
		for u in int(home["units"]):
			units.append({"home": home["id"], "unit": u})
	_shuffle(units)
	if _households.size() > units.size():
		_report.append("appartamenti insufficienti: %d nuclei, %d appartamenti" % [_households.size(), units.size()])
	for i in _households.size():
		var h: Dictionary = _households[i]
		if i >= units.size():
			continue
		h["home"] = units[i]["home"]
		h["unit"] = units[i]["unit"]
		for pid: String in h["members"]:
			var p := _person(pid)
			p["home"] = h["home"]
			p["unit"] = h["unit"]


# --- 3. identity ----------------------------------------------------------------

func _assign_identity() -> void:
	var used: Dictionary = {}
	for h: Dictionary in _households:
		var family_surname := _surname()
		for pid: String in h["members"]:
			var p := _person(pid)
			if p["gender"] == "":
				p["gender"] = "M" if _rng.randf() < 0.5 else "F"
			# Families share one surname; partners without children and
			# grandmothers keep their own; a grandfather is the first parent's
			# father, so he has the family surname.
			var own := family_surname
			if (h["kind"] != "family" and pid != h["members"][0]) or (p["role"] == "grandparent" and p["gender"] == "F"):
				own = _surname()
			p["surname"] = own
			var list: Array = names_cat["male"] if p["gender"] == "M" else names_cat["female"]
			for tries in 50:
				var first: String = list[_rng.randi_range(0, list.size() - 1)]
				if not used.has(first + " " + own):
					p["first_name"] = first
					break
			used[str(p["first_name"]) + " " + own] = true


# --- 4. personality ---------------------------------------------------------------

func _assign_personality() -> void:
	for p: Dictionary in _people:
		var t: Dictionary = {}
		for tr: Dictionary in traits_cat["traits"]:
			t[tr["id"]] = int(clampf(round(_rng.randfn(float(tr["mean"]), float(tr["sd"]))), float(tr["min"]), float(tr["max"])))
		for pair: Array in traits_cat["exclusive_pairs"]:
			var lim := int(pair[2])
			if int(t[pair[0]]) > lim and int(t[pair[1]]) > lim:
				t[pair[1]] = lim - _rng.randi_range(0, 20)
		p["traits"] = t


# --- 4b. appearance (D-033) ---------------------------------------------------------

func _assign_appearance() -> void:
	# Oldest first, so a parent's appearance exists before the child's.
	var order: Array[Dictionary] = _people.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["age"]) > int(b["age"]) or (int(a["age"]) == int(b["age"]) and str(a["id"]) < str(b["id"])))
	for p: Dictionary in order:
		var par: Array = []
		for id: String in p["parents"]:
			par.append(_person(id)["appearance"])
		p["appearance"] = appearance.generate(p, par, Genetics.make_rng(_seed, "appearance", p["id"]))
		p["attraction"] = attraction.generate(Genetics.make_rng(_seed, "attraction", p["id"]))


# --- 4c. rare exceptions (D-036) -----------------------------------------------------

func _assign_exceptions() -> void:
	var ex: Dictionary = pop_cat.get("exceptions", {})
	if ex.is_empty():
		return
	var r := Genetics.make_rng(_seed, "exceptions", "town")
	var ids: Array = []
	for p: Dictionary in _people:
		ids.append(p["id"])
	ids.sort()
	var n := r.randi_range(int(ex["min"]), int(ex["max"]))
	var ceiling := float(physical.genetics["potential_min"]) + float(physical.genetics["potential_span"]) + float(physical.genetics["luck_range"])
	var tries := 0
	while n > 0 and tries < 50:
		tries += 1
		var p := _person(ids[r.randi_range(0, ids.size() - 1)])
		if p.has("exceptional"):
			continue
		var kind := Appearance._weighted(ex["weights"], r)
		if kind == "beauty" and int(p["age"]) < int(pop_cat["adult_age"]):
			continue
		p["exceptional"] = kind
		match kind:
			"talent":
				var best: String = physical.ids[0]
				for a in physical.ids:
					if float(p["potential"][a]) > float(p["potential"][best]):
						best = a
				p["potential"][best] = snappedf(minf(ceiling, float(p["potential"][best]) + float(ex["talent_bonus"])), 0.1)
			"wildcard":
				for t: String in ex["wildcard"]:
					p["traits"][t] = int(ex["wildcard"][t])
		_report.append("eccezione: %s %s" % [p["id"], kind])
		n -= 1


# --- 5. genetics --------------------------------------------------------------------

func _assign_genetics() -> void:
	# Oldest first, so a parent always has a genome before the child.
	var order: Array[Dictionary] = _people.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["age"]) > int(b["age"]) or (int(a["age"]) == int(b["age"]) and str(a["id"]) < str(b["id"])))
	for p: Dictionary in order:
		var parents: Array = p["parents"]
		var pid: String = p["id"]
		if parents.is_empty():
			p["genome_bytes"] = Genetics.random_genome(physical, Genetics.make_rng(_seed, "founders", pid))
		else:
			var g1: PackedByteArray = _person(parents[0])["genome_bytes"]
			var g2: PackedByteArray
			if parents.size() > 1:
				g2 = _person(parents[1])["genome_bytes"]
			else:
				g2 = Genetics.random_genome(physical, Genetics.make_rng(_seed, "absent_parent", pid))
			p["genome_bytes"] = Genetics.inherit(physical, g1, g2, Genetics.make_rng(_seed, "genetics", pid))
		p["luck"] = Genetics.random_luck(physical, Genetics.make_rng(_seed, "luck", pid))
		var pot: Dictionary = {}
		for a in physical.ids:
			pot[a] = snappedf(Genetics.potential(physical, p["genome_bytes"], a, p["luck"][a]), 0.1)
		p["potential"] = pot


# --- 6. jobs and statuses ---------------------------------------------------------

func _assign_jobs() -> void:
	var jobs: Array = (jobs_cat["jobs"] as Array).duplicate()
	# Narrowest constraints first: fixed gender, then shortest age range.
	jobs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ga := 0 if a.has("gender") else 1
		var gb := 0 if b.has("gender") else 1
		if ga != gb:
			return ga < gb
		var ra := int(a["age_max"]) - int(a["age_min"])
		var rb := int(b["age_max"]) - int(b["age_min"])
		return ra < rb or (ra == rb and str(a["id"]) < str(b["id"])))
	var adult := int(pop_cat["adult_age"])
	for j: Dictionary in jobs:
		for slot in int(j["slots"]):
			var best: Dictionary = {}
			var best_score := -INF
			for p: Dictionary in _people:
				if p["job"] != "" or int(p["age"]) < maxi(adult, int(j["age_min"])) or int(p["age"]) > int(j["age_max"]):
					continue
				if j.has("gender") and p["gender"] != j["gender"]:
					continue
				var s := _job_fit(j, p) + _rng.randf() * 20.0
				if s > best_score:
					best_score = s
					best = p
			if best.is_empty():
				_report.append("nessun candidato per %s" % j["id"])
				continue
			best["job"] = j["id"]
			best["status"] = "worker"
			if j["id"] == "athlete":
				var d: Array = jobs_cat["athlete_disciplines"]
				best["athlete_discipline"] = d[_rng.randi_range(0, d.size() - 1)]
	var w: Dictionary = pop_cat["other_status_weights"]
	for p: Dictionary in _people:
		if p["job"] != "":
			continue
		var age := int(p["age"])
		if age < 6:
			p["status"] = "child"
		elif age < adult:
			p["status"] = "student"
		elif age >= 66:
			p["status"] = "retired"
		elif age <= 25 and _rng.randf() < 0.6:
			p["status"] = "student"
		else:
			p["status"] = _weighted_key(w)


## Higher is better: physical jobs prefer the matching potential (the
## blacksmith among the strongest), the athlete the best all-round body.
func _job_fit(j: Dictionary, p: Dictionary) -> float:
	var pot: Dictionary = p["potential"]
	if j["physical_class"] == "athlete":
		var total := 0.0
		for a in physical.ids:
			total += float(pot[a])
		return total / physical.ids.size()
	var focus: Dictionary = jobs_cat["physical_classes"][j["physical_class"]]["focus"]
	var s := 0.0
	for a: String in focus:
		s += float(pot[a]) * float(focus[a]) * 5.0
	return s


# --- 7. physical and social abilities ------------------------------------------------

func _assign_physical() -> void:
	var dev_cat: Dictionary = physical.development
	for p: Dictionary in _people:
		var base := 0.74
		var focus: Dictionary = {}
		if p["job"] != "":
			var cls: Dictionary = jobs_cat["physical_classes"][_job(p["job"])["physical_class"]]
			base = float(cls["development"])
			focus = cls["focus"]
		elif int(p["age"]) < int(pop_cat["adult_age"]):
			base = float(dev_cat["newborn"])
		elif p["status"] == "retired":
			base = 0.72
		var dev: Dictionary = {}
		var cur: Dictionary = {}
		var r := Genetics.make_rng(_seed, "development", p["id"])
		for a in physical.ids:
			var d := clampf(base + float(focus.get(a, 0.0)) + r.randf_range(-0.04, 0.04),
				float(dev_cat["min"]), float(dev_cat["max"]))
			dev[a] = snappedf(d, 0.001)
			cur[a] = int(round(Genetics.current_value(physical, float(p["potential"][a]), a, float(p["age"]), d)))
		p["development"] = dev
		p["physical"] = cur
	# Genomes are saved as hex text: JSON-friendly and compact (84 bytes).
	for p: Dictionary in _people:
		p["genome"] = (p["genome_bytes"] as PackedByteArray).hex_encode()
		p.erase("genome_bytes")


func _assign_social() -> void:
	var ages: Array = social_cat["age_base"]
	var share := float(social_cat["personality_share_max"])
	for p: Dictionary in _people:
		var r := Genetics.make_rng(_seed, "social", p["id"])
		var bonus: Dictionary = {}
		if p["job"] != "":
			bonus = _job(p["job"]).get("social_bonus", {})
		var out: Dictionary = {}
		var base := _interp(ages, float(p["age"]))
		for ab: Dictionary in social_cat["abilities"]:
			var push := 0.0
			for t: String in ab["personality"]:
				push += (float(p["traits"][t]) - 50.0) * float(ab["personality"][t])
			var v := base + float(bonus.get(ab["id"], 0)) + r.randfn(0.0, float(social_cat["noise_sd"]))
			push = clampf(push, -absf(v) * share, absf(v) * share)
			out[ab["id"]] = int(clampf(round(v + push), 0.0, 100.0))
		p["social"] = out


# --- 8. life after generation (D-051) ---------------------------------------------------

## A baby born in town: same pieces as a generated villager, inherited from
## the two parents. `people` is the whole town (for unique names and ids);
## the baby is returned, the caller adds it. Fixed by world seed and id.
## The next free id with `prefix` (D-091: records may be removed, so the
## count of people is not enough).
static func next_id(people: Array, prefix: String = "npc_", extra: int = 0) -> String:
	var top := 0
	for o: Dictionary in people:
		var id := str(o.get("id", ""))
		if id.begins_with(prefix) and id.substr(prefix.length()).is_valid_int():
			top = maxi(top, int(id.substr(prefix.length())))
	return "%s%03d" % [prefix, top + 1 + extra]


func newborn(people: Array, mother: Dictionary, father: Dictionary, world_seed: int) -> Dictionary:
	var pid := next_id(people)
	var r := Genetics.make_rng(world_seed, "newborn", pid)
	var p := {"id": pid, "age": 0, "gender": "M" if r.randf() < 0.5 else "F", "surname": father["surname"],
		"household": mother["household"], "home": mother["home"], "unit": mother.get("unit", -1), "role": "child",
		"parents": [mother["id"], father["id"]], "partner": "", "job": "", "status": "child"}
	var used := {}
	for o: Dictionary in people:
		used[str(o["first_name"]) + " " + str(o["surname"])] = true
	var list: Array = names_cat["male"] if p["gender"] == "M" else names_cat["female"]
	p["first_name"] = list[0]
	for tries in 50:
		var first: String = list[r.randi_range(0, list.size() - 1)]
		if not used.has(first + " " + str(p["surname"])):
			p["first_name"] = first
			break
	var t: Dictionary = {}
	for tr: Dictionary in traits_cat["traits"]:
		t[tr["id"]] = int(clampf(round(r.randfn(float(tr["mean"]), float(tr["sd"]))), float(tr["min"]), float(tr["max"])))
	p["traits"] = t
	p["appearance"] = appearance.generate(p, [mother["appearance"], father["appearance"]], Genetics.make_rng(world_seed, "appearance", pid))
	p["attraction"] = attraction.generate(Genetics.make_rng(world_seed, "attraction", pid))
	var g := Genetics.inherit(physical, PackedByteArray(str(mother["genome"]).hex_decode()), PackedByteArray(str(father["genome"]).hex_decode()),
		Genetics.make_rng(world_seed, "genetics", pid))
	p["genome"] = g.hex_encode()
	p["luck"] = Genetics.random_luck(physical, Genetics.make_rng(world_seed, "luck", pid))
	var pot: Dictionary = {}
	var dev: Dictionary = {}
	for a in physical.ids:
		pot[a] = snappedf(Genetics.potential(physical, g, a, p["luck"][a]), 0.1)
		dev[a] = float(physical.development["newborn"])
	p["potential"] = pot
	p["development"] = dev
	refresh_body(p)
	var soc: Dictionary = {}
	var base := _interp(social_cat["age_base"], 0.0)
	for ab: Dictionary in social_cat["abilities"]:
		soc[ab["id"]] = int(clampf(round(base), 0.0, 100.0))
	p["social"] = soc
	return p


## D-090: someone who moves into town. Same pieces as a generated villager;
## no parents in town. `people` is the whole town (for unique ids and names).
## The caller adds the person and sets household, home and unit.
func newcomer(people: Array, age: int, gender: String, surname: String, job_id: String, world_seed: int, extra: int = 0, prefix: String = "npc_") -> Dictionary:
	var pid := next_id(people, prefix, extra)
	var r := Genetics.make_rng(world_seed, "newcomer", pid)
	if gender == "":
		gender = "M" if r.randf() < 0.5 else "F"
	if surname == "":
		var a: Array = names_cat["surname_start"]
		var b: Array = names_cat["surname_end"]
		surname = str(a[r.randi_range(0, a.size() - 1)]) + str(b[r.randi_range(0, b.size() - 1)])
	var adult := age >= int(pop_cat["adult_age"])
	var p := {"id": pid, "age": age, "gender": gender, "surname": surname, "household": "", "home": "", "unit": -1,
		"role": "member" if adult else "child", "parents": [], "partner": "", "job": job_id,
		"status": "worker" if job_id != "" else ("unemployed" if adult else ("student" if age >= 6 else "child"))}
	var used := {}
	for o: Dictionary in people:
		used[str(o.get("first_name", "")) + " " + str(o.get("surname", ""))] = true
	var list: Array = names_cat["male"] if gender == "M" else names_cat["female"]
	p["first_name"] = list[0]
	for tries in 50:
		var first: String = list[r.randi_range(0, list.size() - 1)]
		if not used.has(first + " " + surname):
			p["first_name"] = first
			break
	var t: Dictionary = {}
	for tr: Dictionary in traits_cat["traits"]:
		t[tr["id"]] = int(clampf(round(r.randfn(float(tr["mean"]), float(tr["sd"]))), float(tr["min"]), float(tr["max"])))
	p["traits"] = t
	p["appearance"] = appearance.generate(p, [], Genetics.make_rng(world_seed, "appearance", pid))
	p["attraction"] = attraction.generate(Genetics.make_rng(world_seed, "attraction", pid))
	var g := Genetics.random_genome(physical, Genetics.make_rng(world_seed, "founders", pid))
	p["genome"] = g.hex_encode()
	p["luck"] = Genetics.random_luck(physical, Genetics.make_rng(world_seed, "luck", pid))
	var base := 0.74 if adult else float(physical.development["newborn"])
	var focus: Dictionary = {}
	if job_id != "":
		var cls: Dictionary = jobs_cat["physical_classes"][_job(job_id)["physical_class"]]
		base = float(cls["development"])
		focus = cls["focus"]
	var pot: Dictionary = {}
	var dev: Dictionary = {}
	for a in physical.ids:
		pot[a] = snappedf(Genetics.potential(physical, g, a, p["luck"][a]), 0.1)
		dev[a] = snappedf(clampf(base + float(focus.get(a, 0.0)) + r.randf_range(-0.04, 0.04), float(physical.development["min"]), float(physical.development["max"])), 0.001)
	p["potential"] = pot
	p["development"] = dev
	refresh_body(p)
	var bonus: Dictionary = _job(job_id).get("social_bonus", {}) if job_id != "" else {}
	var soc: Dictionary = {}
	var sbase := _interp(social_cat["age_base"], float(age))
	var share := float(social_cat["personality_share_max"])
	for ab: Dictionary in social_cat["abilities"]:
		var push := 0.0
		for tk: String in ab["personality"]:
			push += (float(t[tk]) - 50.0) * float(ab["personality"][tk])
		var v := sbase + float(bonus.get(ab["id"], 0)) + r.randfn(0.0, float(social_cat["noise_sd"]))
		push = clampf(push, -absf(v) * share, absf(v) * share)
		soc[ab["id"]] = int(clampf(round(v + push), 0.0, 100.0))
	p["social"] = soc
	return p


## Physical values for the current age (after a birthday, D-051).
func refresh_body(p: Dictionary) -> void:
	var cur: Dictionary = {}
	for a in physical.ids:
		cur[a] = int(round(Genetics.current_value(physical, float(p["potential"][a]), a, float(p["age"]), float(p["development"][a]))))
	p["physical"] = cur


# --- helpers ---------------------------------------------------------------------------

func _new_household(kind: String) -> Dictionary:
	var h := {"id": "hh_%03d" % (_households.size() + 1), "kind": kind, "members": [], "home": "", "unit": -1}
	_households.append(h)
	return h


func _new_person(age: int, h: Dictionary, gender: String) -> Dictionary:
	var p := {"id": "npc_%03d" % (_people.size() + 1), "age": age, "gender": gender, "first_name": "", "surname": "",
		"household": h["id"], "home": "", "unit": -1, "role": "member", "parents": [], "partner": "",
		"job": "", "status": "", "traits": {}}
	_people.append(p)
	(h["members"] as Array).append(p["id"])
	return p


func _pair(a: Dictionary, b: Dictionary) -> void:
	a["partner"] = b["id"]
	b["partner"] = a["id"]


func _person(pid: String) -> Dictionary:
	return _people[int(pid.substr(4)) - 1]


func _job(job_id: String) -> Dictionary:
	for j: Dictionary in jobs_cat["jobs"]:
		if j["id"] == job_id:
			return j
	return {}


func _surname() -> String:
	var a: Array = names_cat["surname_start"]
	var b: Array = names_cat["surname_end"]
	return str(a[_rng.randi_range(0, a.size() - 1)]) + str(b[_rng.randi_range(0, b.size() - 1)])


func _weighted_int(pairs: Array) -> int:
	var total := 0.0
	for pr: Array in pairs:
		total += float(pr[1])
	var x := _rng.randf() * total
	for pr: Array in pairs:
		x -= float(pr[1])
		if x <= 0.0:
			return int(pr[0])
	return int(pairs[-1][0])


func _weighted_key(weights: Dictionary) -> String:
	var keys: Array = weights.keys()
	keys.sort()
	var total := 0.0
	for k: String in keys:
		total += float(weights[k])
	var x := _rng.randf() * total
	for k: String in keys:
		x -= float(weights[k])
		if x <= 0.0:
			return k
	return str(keys[-1])


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


static func _interp(points: Array, x: float) -> float:
	if x <= float(points[0][0]):
		return float(points[0][1])
	for i in range(1, points.size()):
		if x <= float(points[i][0]):
			var x0: float = points[i - 1][0]
			var x1: float = points[i][0]
			return lerpf(float(points[i - 1][1]), float(points[i][1]), (x - x0) / maxf(x1 - x0, 0.0001))
	return float(points[-1][1])


func _read(file: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(PROCGEN_DIR + file)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		errors.append("%s: JSON non valido" % file)
		return {}
	if int(json.data.get("schema_version", -1)) != 1:
		errors.append("%s: schema_version non supportata" % file)
		return {}
	return json.data


func _validate_catalogs() -> void:
	var ids: Dictionary = {}
	var social_ids: Array = (social_cat.get("abilities", []) as Array).map(func(a: Dictionary) -> String: return a["id"])
	var trait_ids: Array = (traits_cat.get("traits", []) as Array).map(func(t: Dictionary) -> String: return t["id"])
	for j: Dictionary in jobs_cat.get("jobs", []):
		var jid := str(j.get("id", ""))
		if jid.is_empty() or ids.has(jid):
			errors.append("jobs: id mancante o duplicato '%s'" % jid)
		ids[jid] = true
		if not (jobs_cat["physical_classes"] as Dictionary).has(j.get("physical_class", "")):
			errors.append("jobs: classe fisica sconosciuta per %s" % jid)
		if int(j.get("age_min", 0)) < int(pop_cat.get("adult_age", 18)) or int(j.get("age_max", 0)) < int(j.get("age_min", 0)):
			errors.append("jobs: età non valide per %s" % jid)
		for s: String in j.get("social_bonus", {}):
			if not social_ids.has(s):
				errors.append("jobs: abilità sociale sconosciuta %s" % s)
	for ab: Dictionary in social_cat.get("abilities", []):
		for t: String in ab.get("personality", {}):
			if not trait_ids.has(t):
				errors.append("social: tratto sconosciuto %s" % t)
	if (names_cat.get("male", []) as Array).size() < 20 or (names_cat.get("female", []) as Array).size() < 20:
		errors.append("names: servono almeno 20 nomi per genere")
