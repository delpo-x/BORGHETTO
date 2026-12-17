extends RefCounted
## Encounters between villagers, v1 (D-038, principle D-036). Villagers at
## the same place in the same quarter hour may meet: they greet, chat, joke,
## help, argue or flirt, and now and then (rare) fall out badly or become
## close. Each encounter changes the relation of the pair, stored in a
## dictionary of links keyed "a|b" (ids sorted):
##   {familiarity 0..100, warmth {a: -100..100, b: ...}, log [{day, kind, by}]}
## warmth[a] is how a feels about b. A pair with no link starts from a
## baseline (partners, family, housemates, coworkers). All rolls are fixed
## per world seed, quarter and place: the same world gives the same story.
## Pure: tick() returns the updated links and what happened.

const Calendar := preload("res://scripts/simulation/calendar.gd")
const Feelings := preload("res://scripts/social/feelings.gd")
const Brawls := preload("res://scripts/social/brawls.gd")
const Kinship := preload("res://scripts/simulation/kinship.gd")
const CLASHES := ["argue", "feud", "snub", "spite", "provoke"]
const PATH := "res://data/definitions/social/npc_interactions.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}
var attraction: RefCounted  # attraction.gd, optional: no flirting without it


func load_default(attr: RefCounted = null) -> bool:
	return load_text(FileAccess.get_file_as_string(PATH), attr)


func load_text(text: String, attr: RefCounted = null) -> bool:
	errors.clear()
	attraction = attr
	var d: Variant = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or int(d.get("schema_version", -1)) != 1:
		errors.append("incontri tra abitanti: JSON non valido o schema_version non supportata")
		return false
	for k in ["meet_chance", "min_age_flirt", "flirt_attraction", "baseline", "kinds", "rare", "log_keep"]:
		if not d.has(k):
			errors.append("incontri tra abitanti: manca '%s'" % k)
	if not errors.is_empty():
		return false
	data = d
	return true


static func key(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a


## Parent, child, sibling, grandparent or grandchild.
static func close_family(a: Dictionary, b: Dictionary, people: Dictionary) -> bool:
	return _related(a, b, people, Kinship.all_parents)


## The same, as far as the town knows (D-184): how they treat each other.
static func known_family(a: Dictionary, b: Dictionary, people: Dictionary) -> bool:
	return _related(a, b, people, Kinship.official_parents)


static func _related(a: Dictionary, b: Dictionary, people: Dictionary, parents_of: Callable) -> bool:
	var pa: Array = parents_of.call(a)
	var pb: Array = parents_of.call(b)
	if b["id"] in pa or a["id"] in pb:
		return true
	for x in pa:
		if x in pb:
			return true
		if b["id"] in parents_of.call(people.get(x, {})):
			return true
	for x in pb:
		if a["id"] in parents_of.call(people.get(x, {})):
			return true
	return false


## The relation of a and b: the stored link, or the baseline.
func link(links: Dictionary, a: Dictionary, b: Dictionary, people: Dictionary, workplaces: Dictionary) -> Dictionary:
	var k := key(a["id"], b["id"])
	if links.has(k):
		var l: Dictionary = links[k]
		# A discovered affair (D-097) may have stored only one side.
		for id: String in [a["id"], b["id"]]:
			if not l["warmth"].has(id):
				l["warmth"][id] = 0
		l.get_or_add("log", [])
		return l
	var base: Dictionary = data["baseline"]["none"]
	if str(a.get("partner", "")) == b["id"]:
		base = data["baseline"]["partner"]
	elif known_family(a, b, people):
		base = data["baseline"]["family"]
	elif str(a.get("household", "")) != "" and a.get("household", "") == b.get("household", ""):
		base = data["baseline"]["household"]
	elif str(workplaces.get(a.get("job", ""), "")) != "" \
			and workplaces.get(a.get("job", ""), "") == workplaces.get(b.get("job", ""), "-"):
		base = data["baseline"]["coworker"]
	return {"familiarity": int(base["familiarity"]),
		"warmth": {a["id"]: int(base["warmth"]), b["id"]: int(base["warmth"])}, "log": []}


## One quarter hour. `where` maps villager id -> place ("" = out of sight).
## Returns {links, events: [{a, b, kind, label, rare}]}.
func tick(links: Dictionary, people: Dictionary, where: Dictionary, quarter: int, world_seed: int,
		workplaces: Dictionary = {}) -> Dictionary:
	var out := links.duplicate(true)
	var events: Array = []
	var day := quarter / 96 + 1
	var places := {}
	for id: String in where:
		var place := str(where[id])
		if place != "" and people.has(id):
			if not places.has(place):
				places[place] = []
			places[place].append(id)
	var names: Array = places.keys()
	names.sort()
	for place: String in names:
		var ids: Array = places[place]
		if ids.size() < 2:
			continue
		ids.sort()
		# Fixed shuffle, then pairs of neighbours.
		for i in range(ids.size() - 1, 0, -1):
			var j := absi(hash([world_seed, quarter, place, i])) % (i + 1)
			var t: Variant = ids[i]
			ids[i] = ids[j]
			ids[j] = t
		for i in range(0, ids.size() - 1, 2):
			var roll := absi(hash([world_seed, quarter, ids[i], ids[i + 1], "meet"])) % 100
			if roll >= int(data["meet_chance"]):
				continue
			# Longer played days hold more encounters, shorter ones leave fewer
			# marks (D-154). "again": already shown; "faint": changes nothing.
			var n := Calendar.times(hash([world_seed, quarter, ids[i], ids[i + 1], "volte"]))
			for j in maxi(n, 1):
				var seeds: Array = [world_seed, quarter, ids[i], ids[i + 1]]
				if j > 0:
					seeds.append(j)
				var ev := meet(out if n > 0 else {}, people[ids[i]], people[ids[i + 1]], people, workplaces, hash(seeds), day)
				if not ev.is_empty():
					ev["again"] = j > 0
					ev["faint"] = n == 0
					events.append(ev)
	return {"links": out, "events": events}


## One encounter, `a` acting. Updates `links` in place, returns the event.
func meet(links: Dictionary, a: Dictionary, b: Dictionary, people: Dictionary, workplaces: Dictionary,
		h: int, day: int) -> Dictionary:
	var l := link(links, a, b, people, workplaces).duplicate(true)
	var kind := _pick(a, b, l, people, absi(h), day)
	if kind.is_empty():
		return {}
	var wa := Feelings.hurt(int(kind["wa"]), a)
	var wb := Feelings.hurt(int(kind["wb"]), b)
	if kind.get("flirt", false):
		var back: int = attraction.attraction(b, a)
		wb = int(data["flirt_reply_up"]) if back >= int(data["flirt_reply_like"]) else int(data["flirt_reply_down"])
	l["familiarity"] = clampi(int(l["familiarity"]) + int(kind["familiarity"]), 0, 100)
	l["warmth"][a["id"]] = clampi(int(l["warmth"][a["id"]]) + wa, -100, 100)
	l["warmth"][b["id"]] = clampi(int(l["warmth"][b["id"]]) + wb, -100, 100)
	l.erase("was_cool")
	if kind["id"] in CLASHES:
		Brawls.clashed(l, a["id"], kind["id"], Calendar.date_of(day))
	if kind["id"] in CLASHES and _enemies(l):
		l["was_cool"] = int(l.get("cool", -1))  # the brawl of this very clash is decided on it
		l["cool"] = Calendar.date_of(day) + int(data["cool_days"])
	var entries: Array = l["log"]
	entries.append({"day": day, "kind": kind["id"], "by": a["id"]})
	while entries.size() > int(data["log_keep"]):
		entries.pop_front()
	links[key(a["id"], b["id"])] = l
	return {"a": a["id"], "b": b["id"], "kind": kind["id"], "label": kind["label"],
		"rare": (data["rare"] as Array).has(kind)}


func _pick(a: Dictionary, b: Dictionary, l: Dictionary, people: Dictionary, h: int, day: int) -> Dictionary:
	# D-174: after a clash enemies cool down: they mostly keep apart, and when
	# they do meet they are civil. Later they clash less often, until one of
	# them has a new reason (Feelings.blame, hit_link).
	var enemies := _enemies(l) or l.has("brawl")  # who fought keeps apart too (D-177)
	var cooling := enemies and Calendar.date_of(day) < int(l.get("cool", -1))
	if cooling and absi(hash([h, "evita"])) % 100 < int(data["cool_avoid_pct"]):
		return {}
	if enemies and not cooling and l.has("cool") and absi(hash([h, "stanchi"])) % 100 < int(data["after_avoid_pct"]):
		return {}
	# D-172: half the times, who cannot stand the other acts by character.
	if not cooling and int(l["warmth"][a["id"]]) <= Feelings.DISLIKE and absi(hash([h, "antipatia"])) % 100 < int(data.get("dislike_pct", 0)):
		return data["dislike"].get(Feelings.style(a), {})  # "avoid": they do not meet
	# Rare turns first (D-036): the norm holds, with the odd exception.
	var r := float(h % 10000) / 100.0
	var wild := str(a.get("exceptional", "")) == "wildcard" or str(b.get("exceptional", "")) == "wildcard"
	for k: Dictionary in data["rare"]:
		if cooling and k["id"] in CLASHES:
			continue
		var rate := float(k["rate"]) * (float(data.get("wildcard_rare", 1.0)) if wild else 1.0)
		if r < rate:
			return k
		r -= rate
	var traits: Dictionary = a.get("traits", {})
	var my_warmth := int(l["warmth"][a["id"]])
	var weights: Array = []
	var total := 0.0
	for k: Dictionary in data["kinds"]:
		var w := float(k["weight"])
		if cooling and k["id"] in CLASHES:
			w = 0.0
		if k.has("trait_up"):
			w *= float(traits.get(k["trait_up"], 50)) / 50.0
		if int(l["familiarity"]) < int(k.get("min_familiarity", 0)):
			w = 0.0
		if my_warmth <= -20:
			w *= float(k.get("more_if_cold", 1.0))
		elif my_warmth >= 40:
			w *= float(k.get("less_if_warm", 1.0))
		if k.get("flirt", false):
			w *= _flirt_factor(a, b, people)
		weights.append(w)
		total += w
	if total <= 0.0:
		return {}
	var x := float((h / 10000) % 100000) / 100000.0 * total
	for i in weights.size():
		x -= weights[i]
		if x < 0.0:
			return data["kinds"][i]
	return data["kinds"][-1]


func _enemies(l: Dictionary) -> bool:
	return (l["warmth"] as Dictionary).values().any(func(w: Variant) -> bool: return int(w) <= Feelings.DISLIKE)


func _flirt_factor(a: Dictionary, b: Dictionary, people: Dictionary) -> float:
	if attraction == null:
		return 0.0
	var adult := int(data["min_age_flirt"])
	if int(a["age"]) < adult or int(b["age"]) < adult or close_family(a, b, people):
		return 0.0
	if attraction.attraction(a, b) < int(data["flirt_attraction"]):
		return 0.0
	var partner := str(a.get("partner", ""))
	if partner != "" and partner != b["id"]:
		if int(a.get("traits", {}).get("honesty", 50)) >= int(data["flirt_taken_honest"]):
			return 0.0
		return float(data["flirt_taken_factor"])
	return 1.0


## Speech bubble of one side of an encounter (role "a" or "b"). Who stands
## within hearing range reads the words; from farther away only a sign.
func bubble(kind: String, role: String, hears: bool, h: int) -> String:
	if not hears:
		return str(data.get("far", {}).get(kind, "..."))
	var options: Array = data.get("lines", {}).get(kind, {}).get(role, [])
	if options.is_empty():
		return "..."
	return str(options[absi(h) % options.size()])


## Debug text for a villager: closest and coldest relations.
func describe(id: String, links: Dictionary, names: Dictionary) -> String:
	var rows: Array = []
	for k: String in links:
		var ids := k.split("|")
		if not id in ids:
			continue
		var other: String = ids[1] if ids[0] == id else ids[0]
		rows.append([int(links[k]["warmth"].get(id, 0)), other, links[k]])
	if rows.is_empty():
		return "Nessun incontro ancora."
	rows.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var parts := PackedStringArray()
	for r: Array in rows.slice(0, 3):
		parts.append("%s (simpatia %d, fiducia %d, confidenza %d)" % [names.get(r[1], r[1]), r[0], Feelings.of_link(r[2], id), int(r[2]["familiarity"])])
	var text := "Più vicini: " + ", ".join(parts)
	var cold: Array = rows.filter(func(r: Array) -> bool: return r[0] <= -20)
	if not cold.is_empty():
		var c := PackedStringArray()
		for r: Array in cold.slice(maxi(0, cold.size() - 3)):
			c.append("%s (%d)" % [names.get(r[1], r[1]), r[0]])
		text += ". In urto con: " + ", ".join(c)
	return text + "."


static func _dict(v: Variant) -> Dictionary:
	return v if typeof(v) == TYPE_DICTIONARY else {}


## Cleans links read from a save.
static func from_saved(d: Variant) -> Dictionary:
	var out := {}
	if typeof(d) != TYPE_DICTIONARY:
		return out
	for k: String in d:
		var l: Variant = d[k]
		if typeof(l) != TYPE_DICTIONARY or typeof(l.get("warmth")) != TYPE_DICTIONARY or k.split("|").size() != 2:
			continue
		var w := {}
		for id: String in l["warmth"]:
			w[id] = int(l["warmth"][id])
		var entries: Array = []
		for e: Variant in l.get("log", []):
			if typeof(e) == TYPE_DICTIONARY:
				entries.append({"day": int(e.get("day", 0)), "kind": str(e.get("kind", "")), "by": str(e.get("by", ""))})
		out[k] = {"familiarity": int(l.get("familiarity", 0)), "warmth": w, "log": entries}
		if l.has("cool"):
			out[k]["cool"] = int(l["cool"])
		Brawls.from_saved(l, out[k])
		for id: String in _dict(l.get("blame")):
			for kind: String in _dict(l["blame"][id]):
				var b := _dict(l["blame"][id][kind])
				if typeof(b.get("ids")) == TYPE_ARRAY:
					out[k].get_or_add("blame", {}).get_or_add(id, {})[kind] = {"n": float(b.get("n", 0.0)), "rest": float(b.get("rest", 0.0)),
						"ids": (b["ids"] as Array).map(func(x: Variant) -> int: return int(x))}
		if typeof(l.get("trust")) == TYPE_DICTIONARY:
			out[k]["trust"] = {}
			for id: String in l["trust"]:
				out[k]["trust"][id] = int(l["trust"][id])
	return out
