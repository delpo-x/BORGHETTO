extends RefCounted
## Witnesses and gossip (D-049, D-053). What each villager knows about what
## happened in town, how they learned it and when:
##   {npc_id: {story_id: {day, seen: bool, kind, who: [ids], extra: [ids], place, outcome, crime_day}}}
## Kinds: crimes (rissa, furto, D-048), quarrels and flirting seen in public
## (lite, corteggiamento, tradimento), life events (nascita, morte, pensione,
## scuola, D-051/D-052). `who` are the people the story is about (it is not
## told to them), `extra` other people named (the baby). crime_day is the
## day of the event, whatever the kind. A story starts with whoever saw it
## and travels from mouth to mouth in friendly encounters; after a while it
## is forgotten. Only blame kinds lower the opinion of who is involved. Pure: the
## caller stores what the functions return.

const PATH := "res://data/definitions/social/gossip.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var d: Variant = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or int(d.get("schema_version", -1)) != 1:
		errors.append("pettegolezzi: JSON non valido o schema_version non supportata")
		return false
	for k in ["caught_per_witness", "spread_kinds", "spread_chance", "drop_seen", "drop_heard", "forget_days", "blame_kinds"]:
		if not d.has(k):
			errors.append("pettegolezzi: manca '%s'" % k)
	if not errors.is_empty():
		return false
	data = d
	return true


static func story_id(record: Dictionary) -> String:
	return "%d_%d_%s_%s" % [int(record["day"]), int(record.get("minute", 0)), record["kind"], ",".join(record["who"])]


## Does learning this kind of story lower the opinion of who is involved?
func blames(kind: String) -> bool:
	return (data["blame_kinds"] as Array).has(kind)


## Who is to blame in a story: in a betrayal only who betrays, never who was
## courted (D-174); in a brawl who started it (D-177).
static func guilty(story: Dictionary) -> Array:
	return (story["who"] as Array).slice(0, 1) if story["kind"] in ["tradimento", "rissa"] else story["who"]


## Who saw a crime: everyone at its place then, except the culprits.
static func witnesses(record: Dictionary, where: Dictionary) -> Array:
	var out: Array = []
	for id: String in where:
		if where[id] == record["place"] and not (record["who"] as Array).has(id):
			out.append(id)
	out.sort()
	return out


## `id` learns about a crime. Returns the new state; unchanged if known.
static func learn(state: Dictionary, id: String, record: Dictionary, day: int, seen: bool) -> Dictionary:
	var sid := story_id(record)
	if state.get(id, {}).has(sid):
		return state
	var out := state.duplicate(true)
	if not out.has(id):
		out[id] = {}
	out[id][sid] = {"day": day, "seen": seen, "kind": record["kind"], "who": (record["who"] as Array).duplicate(),
		"extra": (record.get("extra", []) as Array).duplicate(), "place": str(record.get("place", "")),
		"outcome": str(record.get("outcome", "")), "crime_day": int(record["day"])}
	if record.has("why"):
		out[id][sid]["why"] = record["why"]
	return out


## The freshest story `id` knows, {} if none.
static func freshest(state: Dictionary, id: String) -> Dictionary:
	var best := {}
	for sid: String in state.get(id, {}):
		var s: Dictionary = state[id][sid]
		if best.is_empty() or int(s["crime_day"]) > int(best["crime_day"]) or (int(s["crime_day"]) == int(best["crime_day"]) and sid > str(best["id"])):
			best = s.duplicate()
			best["id"] = sid
	return best


## After an encounter `a` -> `b` of `kind`: does a pass on a story? `r` in
## 0..99. Returns {state, story ({} when nothing was told)}.
func spread(state: Dictionary, a: Dictionary, b: Dictionary, kind: String, day: int, r: int) -> Dictionary:
	var none := {"state": state, "story": {}}
	if not (data["spread_kinds"] as Array).has(kind):
		return none
	var chance := float(data["spread_chance"]) * float(a.get("traits", {}).get("extraversion", 50)) / 50.0
	if r >= int(chance):
		return none
	# The freshest story b has not heard and is not about b.
	var known: Dictionary = state.get(a["id"], {})
	var pick := ""
	for sid: String in known:
		var s: Dictionary = known[sid]
		if state.get(b["id"], {}).has(sid) or (s["who"] as Array).has(b["id"]):
			continue
		if pick == "" or int(s["crime_day"]) > int(known[pick]["crime_day"]) or (int(s["crime_day"]) == int(known[pick]["crime_day"]) and sid > pick):
			pick = sid
	if pick == "":
		return none
	var s: Dictionary = known[pick]
	var rec := {"day": s["crime_day"], "kind": s["kind"], "who": s["who"], "extra": s.get("extra", []), "place": s["place"], "outcome": s["outcome"]}
	var out := state.duplicate(true)
	if not out.has(b["id"]):
		out[b["id"]] = {}
	out[b["id"]][pick] = {"day": day, "seen": false, "kind": s["kind"], "who": (s["who"] as Array).duplicate(),
		"extra": (s.get("extra", []) as Array).duplicate(), "place": s["place"], "outcome": s["outcome"], "crime_day": int(s["crime_day"])}
	if s.has("why"):
		out[b["id"]][pick]["why"] = s["why"]
	rec["id"] = pick
	return {"state": out, "story": rec}


func drop(seen: bool) -> int:
	return int(data["drop_seen"] if seen else data["drop_heard"])


## Drops stories learned more than forget_days ago (`days` overrides it:
## the same two weeks in played days, D-062).
func forget(state: Dictionary, day: int, days: int = -1) -> Dictionary:
	var limit := days if days > 0 else int(data["forget_days"])
	var out := {}
	for id: String in state:
		var keep := {}
		for sid: String in state[id]:
			if day - int(state[id][sid]["day"]) <= limit:
				keep[sid] = state[id][sid]
		if not keep.is_empty():
			out[id] = keep
	return out


## Id of the freshest story `id` knows about `who`, "" if none (D-072).
static func about(state: Dictionary, id: String, who: String) -> String:
	var best := ""
	var best_day := -1
	for sid: String in state.get(id, {}):
		var s: Dictionary = state[id][sid]
		if (s["who"] as Array).has(who) and (int(s["crime_day"]) > best_day or (int(s["crime_day"]) == best_day and sid > best)):
			best = sid
			best_day = int(s["crime_day"])
	return best


## `to` hears story `sid` from `from` (told, not seen), same story id.
static func pass_on(state: Dictionary, from: String, to: String, sid: String, day: int) -> Dictionary:
	if not state.get(from, {}).has(sid) or state.get(to, {}).has(sid):
		return state
	var out := state.duplicate(true)
	if not out.has(to):
		out[to] = {}
	var e: Dictionary = out[from][sid].duplicate(true)
	e["day"] = day
	e["seen"] = false
	out[to][sid] = e
	return out


## How many villagers know some story about `id` (a rough reputation).
static func talked_about(state: Dictionary, id: String) -> int:
	var n := 0
	for other: String in state:
		if other == "player":  # what the player heard (D-072) is not talk
			continue
		for sid: String in state[other]:
			if (state[other][sid]["who"] as Array).has(id):
				n += 1
				break
	return n


static func from_saved(d: Variant) -> Dictionary:
	var out := {}
	if typeof(d) != TYPE_DICTIONARY:
		return out
	for id: String in d:
		if typeof(d[id]) != TYPE_DICTIONARY:
			continue
		var keep := {}
		for sid: String in d[id]:
			var s: Variant = d[id][sid]
			if typeof(s) != TYPE_DICTIONARY or typeof(s.get("who")) != TYPE_ARRAY or not s.has("kind"):
				continue
			var who: Array = []
			for x: Variant in s["who"]:
				who.append(str(x))
			var extra: Array = []
			if typeof(s.get("extra")) == TYPE_ARRAY:
				for x: Variant in s["extra"]:
					extra.append(str(x))
			keep[sid] = {"day": int(s.get("day", 0)), "seen": bool(s.get("seen", false)), "kind": str(s["kind"]), "who": who, "extra": extra,
				"place": str(s.get("place", "")), "outcome": str(s.get("outcome", "")), "crime_day": int(s.get("crime_day", 0))}
			if s.has("why"):
				keep[sid]["why"] = str(s["why"])
		if not keep.is_empty():
			out[id] = keep
	return out
