extends RefCounted
## Crimes and arrests among villagers, v1 (D-048). The town follows the law;
## a crime is a rare, seeded exception (D-036) and never involves minors.
## Two kinds so far: a brawl after a serious quarrel, a shoplifting while
## shopping. Whoever commits one may be caught by the local police and held
## in the cells (D-043). A record:
##   {day, minute, kind, who: [ids], place, outcome: "arrested"|"reported"|"unsolved"}
## Pure: functions take a fixed roll and return new data, the caller stores it.

const PATH := "res://data/definitions/social/crimes.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var d: Variant = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or int(d.get("schema_version", -1)) != 1:
		errors.append("reati: JSON non valido o schema_version non supportata")
		return false
	for k in ["min_age", "brawl_from_feud", "theft_per_10000", "theft_activities", "caught_base",
			"caught_per_officer", "caught_max", "log_keep", "kinds"]:
		if not d.has(k):
			errors.append("reati: manca '%s'" % k)
	if not errors.is_empty():
		return false
	data = d
	return true


static func roll(world_seed: int, quarter: int, tag: String, id: String) -> int:
	return absi(hash([world_seed, quarter, tag, id])) % 10000


func _trait(p: Dictionary, t: String) -> float:
	return float(p.get("traits", {}).get(t, 50)) / 50.0


func _adult(p: Dictionary) -> bool:
	return int(p.get("age", 0)) >= int(data["min_age"])


## A serious quarrel between `a` and `b` turns into a brawl? `r` in 0..9999.
func brawl(a: Dictionary, b: Dictionary, r: int) -> bool:
	if not _adult(a) or not _adult(b):
		return false
	var chance := float(data["brawl_from_feud"]) * maxf(_trait(a, "impulsiveness"), _trait(b, "impulsiveness"))
	return r < int(chance * 100.0)


## Someone shopping steals this quarter hour? `r` in 0..9999.
func theft(p: Dictionary, doing: String, r: int) -> bool:
	if not _adult(p) or not (data["theft_activities"] as Array).has(doing):
		return false
	var dishonest := (100.0 - float(p.get("traits", {}).get("honesty", 50))) / 50.0
	var chance := float(data["theft_per_10000"]) * dishonest * _trait(p, "impulsiveness")
	return r < int(chance)


## `witness_bonus`: extra percent from people who saw it (D-049).
func caught_chance(officers_on_duty: int, witness_bonus: int = 0) -> int:
	return mini(int(data["caught_base"]) + int(data["caught_per_officer"]) * officers_on_duty + witness_bonus, int(data["caught_max"]))


## Settles a crime: who is caught goes to the cells. Returns
## {record, custody}. `r` in 0..99.
func settle(kind: String, who: Array, place: String, day: int, minute: int, officers_on_duty: int,
		r: int, custody: Dictionary, cells: RefCounted, people: Dictionary, witness_bonus: int = 0, span: int = 7) -> Dictionary:
	var outcome := "unsolved"
	var out := custody
	if r < caught_chance(officers_on_duty, witness_bonus):
		outcome = "arrested"
		for id: String in who:
			var res: Dictionary = cells.hold(out, people[id], day, minute, int(data["kinds"][kind]["hours"]), str(data["kinds"][kind]["label"]), span)
			if res["ok"]:
				out = res["custody"]
			else:
				outcome = "reported"  # cells full: reported and sent home
	return {"record": {"day": day, "minute": minute, "kind": kind, "who": who, "place": place, "outcome": outcome},
		"custody": out}


func add(log: Array, record: Dictionary) -> Array:
	var out := log.duplicate(true)
	out.append(record)
	while out.size() > int(data["log_keep"]):
		out.pop_front()
	return out


## Debug lines about one villager, newest first.
func describe(log: Array, id: String) -> String:
	var words := {"arrested": "arrestato", "reported": "denunciato", "unsolved": "non scoperto"}
	var lines := PackedStringArray()
	for i in range(log.size() - 1, -1, -1):
		var c: Dictionary = log[i]
		if (c["who"] as Array).has(id):
			lines.append("Giorno %d: %s, %s." % [int(c["day"]), str(data["kinds"].get(c["kind"], {}).get("label", c["kind"])), words.get(c["outcome"], c["outcome"])])
	return "\n".join(lines)


static func from_saved(d: Variant) -> Array:
	var out: Array = []
	if typeof(d) != TYPE_ARRAY:
		return out
	for c: Variant in d:
		if typeof(c) == TYPE_DICTIONARY and c.has("kind") and typeof(c.get("who")) == TYPE_ARRAY:
			var who: Array = []
			for x: Variant in c["who"]:
				who.append(str(x))
			out.append({"day": int(c.get("day", 0)), "minute": int(c.get("minute", 0)), "kind": str(c["kind"]),
				"who": who, "place": str(c.get("place", "")), "outcome": str(c.get("outcome", "unsolved"))})
	return out
