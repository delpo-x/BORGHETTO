extends RefCounted
## Couples between villagers (D-092). Pure decisions over people and links;
## the world moves homes and money.

const Feelings := preload("res://scripts/social/feelings.gd")
const NpcInteractions := preload("res://scripts/social/npc_interactions.gd")
const Kinship := preload("res://scripts/simulation/kinship.gd")
const PATH := "res://data/definitions/social/couples.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	errors.clear()
	if typeof(v) != TYPE_DICTIONARY or int(v.get("schema_version", -1)) != 1:
		errors.append("coppie: JSON non valido")
		return false
	data = v
	return true


## Can p start a couple? Adult, in town, not a tourist, no living partner.
func single(p: Dictionary, people: Dictionary) -> bool:
	if p.get("deceased", false) or p.get("tourist", false) or int(p.get("age", 0)) < maxi(18, int(data["min_age"])):
		return false
	var partner := str(p.get("partner", ""))
	return partner == "" or not people.has(partner) or people[partner].get("deceased", false)


## Pairs that become couples this week: [[a_id, b_id]]. attraction: attraction.gd.
## `love`: id -> how many times as easily they form one (D-121).
## `with_player`: ids bound to the player, who are not free.
func formed(links: Dictionary, people: Dictionary, attraction: RefCounted, seed: int, week: int, love: Dictionary = {}, with_player: Dictionary = {}) -> Array:
	var out: Array = []
	var taken := with_player.duplicate()
	var keys := links.keys()
	keys.sort()
	for k: String in keys:
		var ids := k.split("|")
		if ids.size() != 2 or not people.has(ids[0]) or not people.has(ids[1]) or taken.has(ids[0]) or taken.has(ids[1]):
			continue
		var a: Dictionary = people[ids[0]]
		var b: Dictionary = people[ids[1]]
		if not single(a, people) or not single(b, people) or NpcInteractions.close_family(a, b, people):
			continue
		var l: Dictionary = links[k]
		var w: Dictionary = l.get("warmth", {})
		if int(l.get("familiarity", 0)) < int(data["min_familiarity"]) or int(w.get(a["id"], 0)) < int(data["min_warmth"]) or int(w.get(b["id"], 0)) < int(data["min_warmth"]):
			continue
		if mini(Feelings.of_link(l, a["id"]), Feelings.of_link(l, b["id"])) < Feelings.COUPLE:
			continue
		if attraction == null or attraction.attraction(a, b) < int(data["min_attraction"]) or attraction.attraction(b, a) < int(data["min_attraction"]):
			continue
		if absi(hash([seed, k, week, "coppia"])) % 100 >= int(data["pct"]) * maxi(int(love.get(a["id"], 1)), int(love.get(b["id"], 1))):
			continue
		out.append([a["id"], b["id"]])
		taken[a["id"]] = true
		taken[b["id"]] = true
	return out


## Couples that break up this week: [[a_id, b_id]].
func broken(links: Dictionary, people: Dictionary) -> Array:
	var out: Array = []
	var seen := {}
	for p: Dictionary in people.values():
		var q := str(p.get("partner", ""))
		if p.get("deceased", false) or q == "" or seen.has(p["id"]) or not people.has(q) or people[q].get("deceased", false):
			continue
		seen[q] = true
		var l: Dictionary = links.get(NpcInteractions.key(p["id"], q), {})
		var w: Dictionary = l.get("warmth", {})
		if w.has(p["id"]) and w.has(q) and mini(int(w[p["id"]]), int(w[q])) < int(data["break_warmth"]):
			out.append([p["id"], q])
	return out


## Who moves in with whom: [mover_id, host_id], or [] when they already live
## together or it is too early. sizes: household id -> living members.
## D-094: weeks this couple waits before living together: the median
## move_in_weeks with a wide spread, fixed per world and pair.
func wait_weeks(a_id: String, b_id: String, seed: int) -> int:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed, NpcInteractions.key(a_id, b_id), "convivenza"])
	var w := float(data["move_in_weeks"]) * exp(r.randfn(0.0, float(data.get("move_in_sigma", 0.0))))
	return clampi(int(round(w)), int(data.get("move_in_min", 1)), int(data.get("move_in_max", 156)))


func move_in(a: Dictionary, b: Dictionary, since: int, day: int, sizes: Dictionary, seed: int = 0) -> Array:
	if str(a.get("household", "")) == str(b.get("household", "")) or day - since < wait_weeks(a["id"], b["id"], seed):
		return []
	var sa := int(sizes.get(a.get("household", ""), 1))
	var sb := int(sizes.get(b.get("household", ""), 1))
	return [a["id"], b["id"]] if sa < sb or (sa == sb and str(a["id"]) < str(b["id"])) else [b["id"], a["id"]]


## Who leaves the home two people shared when they break up: the one who had
## moved in; if neither had, one of them, fixed per world and pair.
func leaver(a: Dictionary, b: Dictionary, seed: int) -> String:
	if bool(a.get("moved_in", false)) != bool(b.get("moved_in", false)):
		return str(a["id"] if a.get("moved_in", false) else b["id"])
	var ids := [str(a["id"]), str(b["id"])]
	ids.sort()
	return ids[absi(hash([seed, NpcInteractions.key(ids[0], ids[1]), "chi esce"])) % 2]


## The children who go with `p` when they leave the home of `members`: their
## own under 18, unless the other parent stays there. If no adult would be
## left, every minor goes: none stays alone.
func followers(p: Dictionary, members: Array, people: Dictionary) -> Array:
	var home: Array = members.filter(func(m: String) -> bool:
		return m != p["id"] and people.has(m) and not people[m].get("deceased", false))
	var minors: Array = home.filter(func(m: String) -> bool: return int(people[m].get("age", 0)) < 18)
	if minors.size() == home.size():
		return minors
	return minors.filter(func(m: String) -> bool:
		var parents := Kinship.official_parents(people[m])
		return parents.has(p["id"]) and not parents.any(func(o: String) -> bool: return home.has(o)))


## D-097: is `p` an adult who may take part in an affair (both consent: the
## checks below ask the same of both sides).
func _adult(p: Dictionary) -> bool:
	return not p.get("deceased", false) and int(p.get("age", 0)) >= 18


## Affairs that start this week: [[a_id, b_id]]; at least one has a partner
## and neither is the other's partner. lovers: "a|b" -> day.
func affairs_started(links: Dictionary, people: Dictionary, attraction: RefCounted, seed: int, week: int, lovers: Dictionary) -> Array:
	var f: Dictionary = data.get("affairs", {})
	var out: Array = []
	if f.is_empty() or attraction == null:
		return out
	var keys := links.keys()
	keys.sort()
	for k: String in keys:
		var ids := k.split("|")
		if ids.size() != 2 or lovers.has(k) or not people.has(ids[0]) or not people.has(ids[1]):
			continue
		var a: Dictionary = people[ids[0]]
		var b: Dictionary = people[ids[1]]
		if not _adult(a) or not _adult(b) or str(a.get("partner", "")) == b["id"]:
			continue
		var cheats := [a, b].filter(func(p: Dictionary) -> bool: return not single_partner(p, people))
		if cheats.is_empty() or NpcInteractions.close_family(a, b, people):
			continue
		var l: Dictionary = links[k]
		var w: Dictionary = l.get("warmth", {})
		if int(l.get("familiarity", 0)) < int(f["min_familiarity"]) or mini(int(w.get(a["id"], 0)), int(w.get(b["id"], 0))) < int(f["min_warmth"]):
			continue
		if mini(attraction.attraction(a, b), attraction.attraction(b, a)) < int(f["min_attraction"]):
			continue
		var honesty := 100
		for p: Dictionary in cheats:
			honesty = mini(honesty, int((p.get("traits", {}) as Dictionary).get("honesty", 50)))
		if float(absi(hash([seed, k, week, "amanti"])) % 10000) / 100.0 >= float(f["pct"]) * float(100 - honesty) / 50.0:
			continue
		out.append([a["id"], b["id"]])
	return out


## Has `p` a living partner?
func single_partner(p: Dictionary, people: Dictionary) -> bool:
	var q := str(p.get("partner", ""))
	return q == "" or not people.has(q) or people[q].get("deceased", false)


## Are the two of "a|b" each other's partner? Then it is no secret affair.
static func together(k: String, people: Dictionary) -> bool:
	var ids := k.split("|")
	return ids.size() == 2 and str(people.get(ids[0], {}).get("partner", "")) == ids[1] and str(people.get(ids[1], {}).get("partner", "")) == ids[0]


## Affairs that end by themselves this week.
func affairs_ended(lovers: Dictionary, seed: int, week: int) -> Array:
	var f: Dictionary = data.get("affairs", {})
	return lovers.keys().filter(func(k: String) -> bool: return absi(hash([seed, k, week, "fine"])) % 100 < int(f.get("end_pct", 0)))


## Discoveries this week: [{key, partner, cheater, lover}].
func discovered(lovers: Dictionary, people: Dictionary, seed: int, week: int) -> Array:
	var f: Dictionary = data.get("affairs", {})
	var out: Array = []
	var keys := lovers.keys()
	keys.sort()
	for k: String in keys:
		var ids := k.split("|")
		for i in 2:
			var cheater: Dictionary = people.get(ids[i], {})
			if cheater.is_empty() or single_partner(cheater, people):
				continue
			var mate: Dictionary = people[cheater["partner"]]
			var pct := int(f["discover_pct"]) + int((mate.get("traits", {}) as Dictionary).get("curiosity", 50)) / 10
			if absi(hash([seed, k, week, "scoperta", mate["id"]])) % 100 < pct:
				out.append({"key": k, "partner": mate["id"], "cheater": cheater["id"], "lover": ids[1 - i]})
	return out


## The mother of an affair, if a baby comes this week (else "").
func affair_mother(k: String, people: Dictionary, seed: int, week: int) -> String:
	var f: Dictionary = data.get("affairs", {})
	var ids := k.split("|")
	for i in 2:
		var m: Dictionary = people.get(ids[i], {})
		var o: Dictionary = people.get(ids[1 - i], {})
		if m.get("gender", "") == "F" and o.get("gender", "") == "M" and _adult(m) and _adult(o) and int(m["age"]) <= int(f["max_mother_age"]):
			if absi(hash([seed, k, week, "figlio segreto"])) % 1000 < int(f["birth_permille"]):
				return m["id"]
	return ""
