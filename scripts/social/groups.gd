extends RefCounted
## Groups (D-135): clubs and clans. Pure: the world moves the money and
## shows things. Two places in the state, {} when empty:
##   mine = {kind: "club" or "clan", members: [ids], asked: {id: day},
##   paying: [buildings], caught: "" or who told the police, name, vice: the
##   deputy or "", met: day of the last evening with the player (D-152)}
##   town = {leader: id, members: [ids], joined: the player is a member}

const PATH := "res://data/definitions/social/groups.json"
const ACCOUNT := "circolo_player"

var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	data = v if typeof(v) == TYPE_DICTIONARY and int(v.get("schema_version", -1)) == 1 else {}
	return not data.is_empty()


func text(key: String, more: Dictionary = {}) -> String:
	return str(data["texts"][key]).format(more)


static func empty() -> Dictionary:
	return {"mine": {}, "town": {}}


static func found(kind: String) -> Dictionary:
	return {"kind": kind, "members": [], "asked": {}, "paying": [], "caught": "", "name": "", "vice": "", "met": -1}


static func _strings(v: Variant) -> Array:
	return (v as Array).map(func(i: Variant) -> String: return str(i)) if typeof(v) == TYPE_ARRAY else []


static func from_saved(v: Variant) -> Dictionary:
	var out := empty()
	if typeof(v) != TYPE_DICTIONARY:
		return out
	var m: Variant = v.get("mine")
	if typeof(m) == TYPE_DICTIONARY and str(m.get("kind", "")) in ["club", "clan"]:
		out["mine"] = found(str(m["kind"]))
		out["mine"]["members"] = _strings(m.get("members"))
		out["mine"]["paying"] = _strings(m.get("paying"))
		out["mine"]["caught"] = str(m.get("caught", ""))
		out["mine"]["name"] = str(m.get("name", ""))
		out["mine"]["vice"] = str(m.get("vice", ""))
		out["mine"]["met"] = int(m.get("met", -1))
		if typeof(m.get("asked")) == TYPE_DICTIONARY:
			for id: String in m["asked"]:
				out["mine"]["asked"][id] = int(m["asked"][id])
	var t: Variant = v.get("town")
	if typeof(t) == TYPE_DICTIONARY and str(t.get("leader", "")) != "":
		out["town"] = {"leader": str(t["leader"]), "members": _strings(t.get("members")), "joined": bool(t.get("joined", false))}
	return out


func _trait(p: Dictionary, t: String) -> int:
	return int(p.get("traits", {}).get(t, 50))


## `p` (an adult) answers an invitation: "yes", "no", "again", "already" or
## "shocked" (the police will know). Changes `g`. `roll` is seeded, 0..99.
func invite(g: Dictionary, p: Dictionary, rel: Dictionary, day: int, roll: int) -> String:
	if int(p.get("age", 0)) < 18:
		return "no"
	if p["id"] in g["members"]:
		return "already"
	if int(g["asked"].get(p["id"], -1)) == day:
		return "again"
	g["asked"][p["id"]] = day
	if g["kind"] == "clan":
		if p.get("job", "") == "police_officer" or _trait(p, "honesty") >= int(data["shocked_honesty"]):
			g["caught"] = "invite"
			return "shocked"
		if _trait(p, "honesty") > int(data["clan_honesty"]) or int(rel.get("familiarity", 0)) < int(data["clan_familiarity"]):
			return "no"
	if roll >= clampi(int(data["base"]) + int(rel.get("familiarity", 0)) / 2 + int(rel.get("warmth", 0)) / 2 + (_trait(p, data["traits"][g["kind"]]) - 50) / 2, 5, 95):
		return "no"
	g["members"].append(p["id"])
	return "yes"


## Who the deputy brings in this wake-up, "" if nobody. friends: adults the
## deputy gets on with. roll 0..99.
func recruit(g: Dictionary, friends: Array, roll: int) -> String:
	if not g.get("vice", "") in g["members"] or roll >= int(data["vice_pct"]):
		return ""
	var pool := friends.filter(func(p: Dictionary) -> bool:
		return int(p["age"]) >= 18 and not p.get("tourist", false) and not p["id"] in g["members"] and (g["kind"] == "club" or (_trait(p, "honesty") <= int(data["clan_honesty"]) and p.get("job", "") != "police_officer")))
	if pool.is_empty():
		return ""
	var id: String = pool[roll % pool.size()]["id"]
	g["members"].append(id)
	return id


func can_squeeze(g: Dictionary, p: Dictionary, building: String) -> bool:
	return g.get("kind", "") == "clan" and g["members"].size() >= int(data["clan_min"]) and int(p.get("age", 0)) >= 18 \
		and building in data["targets"] and not p["id"] in g["members"]


## A shop worker is asked for protection money: "yes", "no", "report",
## "already" or "again". Changes `g`. Rolls are seeded, 0..99.
func squeeze(g: Dictionary, p: Dictionary, building: String, armed: bool, day: int, roll: int, report_roll: int) -> String:
	if building in g["paying"]:
		return "already"
	if int(g["asked"].get(building, -1)) == day:
		return "again"
	g["asked"][building] = day
	if roll < int(data["fear_base"]) + int(data["fear_member"]) * g["members"].size() + (int(data["fear_weapon"]) if armed else 0) + (50 - _trait(p, "assertiveness")) / 2:
		g["paying"].append(building)
		return "yes"
	if report_roll < _trait(p, "honesty") / int(data["refuse_divisor"]):
		g["caught"] = "shop"
		return "report"
	return "no"


## What a shop with `cash` pays: a share of what it can spare (D-147).
func racket(cash: int) -> int:
	return maxi(0, int((cash - int(data["keep"])) * float(data["pay_share"])))


## A new wake-up for a clan: who talked, "" if nobody. `rolls`: id -> 0..99,
## for the paying buildings and the members in `people`.
func talks(g: Dictionary, people: Dictionary, rolls: Dictionary) -> String:
	if g["caught"] != "":
		return g["caught"]
	for b: String in g["paying"]:
		if int(rolls[b]) < int(data["shop_report"]):
			return "shop"
	for id: String in g["members"]:
		if _trait(people[id], "honesty") > int(data["talk_honesty"]) and int(rolls[id]) < int(data["member_talk"]):
			return "member"
	return ""
