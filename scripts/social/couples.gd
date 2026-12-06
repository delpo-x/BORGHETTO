extends RefCounted
## Couples between villagers (D-092). Pure decisions over people and links;
## the world moves homes and money.

const NpcInteractions := preload("res://scripts/social/npc_interactions.gd")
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
func formed(links: Dictionary, people: Dictionary, attraction: RefCounted, seed: int, week: int) -> Array:
	var out: Array = []
	var taken := {}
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
		if attraction == null or attraction.attraction(a, b) < int(data["min_attraction"]) or attraction.attraction(b, a) < int(data["min_attraction"]):
			continue
		if absi(hash([seed, k, week, "coppia"])) % 100 >= int(data["pct"]):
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
