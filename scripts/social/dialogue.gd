extends RefCounted
## Deterministic dialogue v1 (GDD §17.7, §18.9 "Dialogo", §4.3). Always
## available, no AI. The content of a reply comes only from what the
## villager knows: themself, their family, the people they live with, their
## neighbours, colleagues and schoolmates. Personality picks the tone; the
## variant is chosen from the world seed, so it repeats less and stays
## reproducible. Free text is mapped to a topic by keywords; an AI
## interpreter can replace that mapping later (§18.3) without changing
## what the villager says.
## A reply also lists what the player learns, for the villager card.

const Kinship := preload("res://scripts/simulation/kinship.gd")
const PATH := "res://data/definitions/dialogue/lines.json"

var errors: PackedStringArray = PackedStringArray()
var topics: Array = []
var lines: Dictionary = {}
var places: Dictionary = {}
var status_lines: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		errors.append("dialoghi: JSON non valido")
		return false
	var d: Dictionary = json.data
	if int(d.get("schema_version", -1)) != 1:
		errors.append("dialoghi: schema_version non supportata")
		return false
	topics = d.get("topics", [])
	lines = d.get("lines", {})
	places = d.get("places", {})
	status_lines = d.get("status_lines", {})
	for key: String in lines:
		for tone_id in ["warm", "plain", "cold"]:
			if (lines[key].get(tone_id, []) as Array).is_empty():
				errors.append("dialoghi: mancano battute '%s' per il tono %s" % [key, tone_id])
	for t: Dictionary in topics:
		# "other" answers with other_known / other_unknown / other_ask.
		if not lines.has(t["id"]) and not lines.has(str(t["id"]) + "_known"):
			errors.append("dialoghi: argomento senza battute '%s'" % t["id"])
	return errors.is_empty()


## Topic id for a line written by the player; "unknown" if none matches.
## A full name of a villager in the text means the player asks about them.
func topic_from_text(text: String, people_by_id: Dictionary) -> String:
	var t := " " + _plain(text) + " "
	if not mentioned(text, people_by_id).is_empty():
		return "other"
	for id in ["bye", "treat", "help", "offer", "news", "other", "name", "job", "family", "home", "now", "greet"]:
		for t2: Dictionary in topics:
			if t2["id"] != id:
				continue
			for k: String in t2["keywords"]:
				# Word start only: "ora" must not match "lavora".
				if t.contains(" " + _plain(k)):
					return id
	return "unknown"


## Id of the villager whose first name and surname appear in the text.
static func mentioned(text: String, people_by_id: Dictionary) -> String:
	var t := _plain(text)
	var ids: Array = people_by_id.keys()
	ids.sort()
	for pid: String in ids:
		var p: Dictionary = people_by_id[pid]
		if t.contains(_plain("%s %s" % [p["first_name"], p["surname"]])):
			return pid
	return ""


## ctx: people_by_id, home_title, occupation, place ("home", "work",
## "school", "away"), text (the player's line, for "other"), turn (int),
## seed (int), workplaces (job -> workplace), tone (optional override,
## e.g. shifted by how the villager sees the player).
## Returns {text, learned: PackedStringArray}.
func reply(npc: Dictionary, topic: String, ctx: Dictionary) -> Dictionary:
	var learned := PackedStringArray()
	var key := topic
	var vars := {"name": npc["first_name"], "surname": npc["surname"]}
	var by_id: Dictionary = ctx["people_by_id"]
	match topic:
		"name":
			learned.append("name")
		"job":
			var occ := str(ctx.get("occupation", ""))
			vars["job"] = occ
			vars["job_l"] = occ.left(1).to_lower() + occ.substr(1)
			if npc["job"] == "":
				key = "job_none"
				var st: Array = status_lines.get(str(npc.get("status", "")), [occ + ".", occ + "."])
				vars["status"] = str(st[1 if npc.get("gender", "") == "F" else 0])
			learned.append("job")
		"family":
			var fam := family_text(npc, by_id)
			if fam.is_empty():
				key = "family_none"
			vars["family"] = fam
			learned.append("family")
		"home":
			vars["home"] = ctx.get("home_title", "")
			learned.append("home")
		"news":
			vars["story"] = str(ctx.get("story", ""))
			if vars["story"].is_empty():
				key = "news_none"
			elif ctx.get("story_seen", false):
				key = "news_seen"
		"now":
			vars["place"] = str(places.get(ctx.get("place", "home"), ""))
		"other":
			var other_id := mentioned(str(ctx.get("text", "")), by_id)
			if other_id.is_empty() or other_id == npc["id"]:
				key = "other_ask"
			else:
				var other: Dictionary = by_id[other_id]
				vars["other"] = "%s %s" % [other["first_name"], other["surname"]]
				var rel := relation(npc, other, by_id, ctx.get("workplaces", {}))
				key = "other_known" if not rel.is_empty() else "other_unknown"
				vars["relation"] = rel
	if not lines.has(key):
		key = "unknown"
	var options: Array = lines[key][str(ctx.get("tone", tone(npc)))]
	var pick := absi(hash([int(ctx.get("seed", 0)), npc["id"], key, int(ctx.get("turn", 0))])) % options.size()
	return {"text": str(options[pick]).format(vars), "learned": learned}


static func tone(npc: Dictionary) -> String:
	var e := int(npc["traits"].get("extraversion", 50))
	return "warm" if e >= 60 else ("cold" if e <= 40 else "plain")


## How `npc` knows `other`, as words ("mia figlia", "un collega"), or ""
## when they do not know each other (GDD §4.3: no knowledge without source).
static func relation(npc: Dictionary, other: Dictionary, by_id: Dictionary, workplaces: Dictionary) -> String:
	var f: bool = other["gender"] == "F"
	if npc["partner"] == other["id"]:
		return "la mia compagna" if f else "il mio compagno"
	var mine := Kinship.official_parents(npc)
	var theirs := Kinship.official_parents(other)
	if other["id"] in mine:
		return "mia madre" if f else "mio padre"
	if npc["id"] in theirs:
		return "mia figlia" if f else "mio figlio"
	for pid: String in mine:
		if pid in theirs:
			return "mia sorella" if f else "mio fratello"
	if npc["household"] == other["household"]:
		return "una persona che vive con me"
	if npc["home"] == other["home"]:
		return "una vicina di casa" if f else "un vicino di casa"
	var w1 := str(workplaces.get(npc["job"], "")) if npc["job"] != "" else ""
	var w2 := str(workplaces.get(other["job"], "")) if other["job"] != "" else ""
	if w1 != "" and w1 == w2:
		return "una collega" if f else "un collega"
	if _pupil(npc) and _pupil(other):
		return "una compagna di scuola" if f else "un compagno di scuola"
	return ""


## Family in the villager's own words, or "" when no relative lives here.
static func family_text(npc: Dictionary, by_id: Dictionary) -> String:
	var parts := PackedStringArray()
	var partner: Dictionary = by_id.get(npc["partner"], {})
	if not partner.is_empty():
		parts.append(("La mia compagna si chiama %s." if partner["gender"] == "F" else "Il mio compagno si chiama %s.") % partner["first_name"])
	var kids := PackedStringArray()
	var only_daughters := true
	var ids: Array = by_id.keys()
	ids.sort()
	for pid: String in ids:
		if npc["id"] in Kinship.official_parents(by_id[pid]):
			kids.append(by_id[pid]["first_name"])
			only_daughters = only_daughters and by_id[pid]["gender"] == "F"
	if kids.size() == 1:
		parts.append(("Ho una figlia, %s." if only_daughters else "Ho un figlio, %s.") % kids[0])
	elif kids.size() > 1:
		parts.append("Ho %d %s: %s e %s." % [kids.size(), "figlie" if only_daughters else "figli", ", ".join(kids.slice(0, kids.size() - 1)), kids[-1]])
	for pid: String in Kinship.official_parents(npc):
		var par: Dictionary = by_id.get(pid, {})
		if not par.is_empty():
			parts.append(("Mia madre è %s." if par["gender"] == "F" else "Mio padre è %s.") % par["first_name"])
	return " ".join(parts)


static func _pupil(p: Dictionary) -> bool:
	return int(p["age"]) >= 6 and int(p["age"]) < 19 and p["job"] == "" and str(p["status"]) in ["child", "student"]


## Lowercase, accents removed, punctuation as spaces: "Perché?" -> "perche ".
static func _plain(s: String) -> String:
	var out := s.to_lower()
	for pair in [["à", "a"], ["è", "e"], ["é", "e"], ["ì", "i"], ["ò", "o"], ["ù", "u"]]:
		out = out.replace(pair[0], pair[1])
	for c in ["?", "!", ".", ",", ";", ":", "'"]:
		out = out.replace(c, " ")
	return out
