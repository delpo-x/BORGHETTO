extends RefCounted
## The mayor, elections and the motion of no confidence (D-131). Pure.
##   state = {mayor: id or "", next: town date of the election, running: the
##   player is a candidate, promised: {id: true}, asked: {id: day}, decided:
##   day of the player mayor's last decision, order: event to hold, spoke,
##   out: the villager who just fell and cannot run in the next election}
## `like` is a Callable (voter id, candidate id) -> -100..100.

const PATH := "res://data/definitions/social/politics.json"
const PLAYER := "player"

var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	data = v if typeof(v) == TYPE_DICTIONARY and int(v.get("schema_version", -1)) == 1 else {}
	return not data.is_empty()


func text(key: String, more: Dictionary = {}) -> String:
	return str(data["texts"][key]).format(more)


static func empty() -> Dictionary:
	return {"mayor": "", "next": -1, "running": false, "promised": {}, "asked": {}, "decided": -1, "order": "", "spoke": false, "out": ""}


static func from_saved(v: Variant) -> Dictionary:
	var out := empty()
	if typeof(v) != TYPE_DICTIONARY:
		return out
	for k in ["mayor", "order", "out"]:
		out[k] = str(v.get(k, ""))
	for k in ["next", "decided"]:
		out[k] = int(v.get(k, -1))
	for k in ["running", "spoke"]:
		out[k] = bool(v.get(k, false))
	for k in ["promised", "asked"]:
		if typeof(v.get(k)) == TYPE_DICTIONARY:
			for id: String in v[k]:
				out[k][id] = int(v[k][id]) if k == "asked" else true
	return out


static func voters(people: Array) -> Array:
	return people.filter(func(p: Dictionary) -> bool: return int(p["age"]) >= 18 and not p.get("tourist", false) and not p.get("deceased", false))


## Villagers fit to be mayor, the most driven first.
func ambitious(people: Array, seed: int, date: int) -> Array:
	var l: Array = []
	for p: Dictionary in voters(people):
		if int(p["age"]) >= int(data["min_age"]) and int(p["age"]) <= int(data["max_age"]):
			var t: Dictionary = p.get("traits", {})
			l.append([-int(t.get("ambition", 50)) - int(t.get("extraversion", 50)) / 2 - absi(hash([seed, date, p["id"], "lista"])) % 40, p["id"]])
	l.sort()
	return l.map(func(x: Array) -> String: return x[1])


func start(people: Array, seed: int, date: int) -> Dictionary:
	var out := empty()
	var l := ambitious(people, seed, 0)
	out["mayor"] = l[0] if not l.is_empty() else ""
	out["next"] = date + int(data["first_min"]) + absi(hash([seed, "elezioni"])) % int(data["first_spread"])
	return out


func candidates(s: Dictionary, people: Array, seed: int) -> Array:
	var out: Array = []
	if s["mayor"] != "" and s["mayor"] != PLAYER:
		out.append(s["mayor"])
	var rivals := 0
	for id: String in ambitious(people, seed, s["next"]):
		if rivals < int(data["rivals"]) and not id in out and id != s["out"]:
			out.append(id)
			rivals += 1
	if s["running"]:
		out.append(PLAYER)
	return out


func _noise(parts: Array) -> int:
	return absi(hash(parts)) % (2 * int(data["noise"]) + 1) - int(data["noise"])


## {winner, votes: {candidate: n}, all}. Ties go to the first candidate.
func election(s: Dictionary, people: Array, like: Callable, seed: int) -> Dictionary:
	var cands := candidates(s, people, seed)
	var out := {"winner": "", "votes": {}, "all": 0}
	for c: String in cands:
		out["votes"][c] = 0
	for v: Dictionary in voters(people):
		var best := ""
		var top := -100000
		for c: String in cands:
			var n: int = int(like.call(v["id"], c)) + _noise([seed, s["next"], v["id"], c]) + (int(data["promise"]) if c == PLAYER and s["promised"].has(v["id"]) else 0)
			if n > top:
				top = n
				best = c
		if best != "":
			out["votes"][best] += 1
			out["all"] += 1
	for c: String in cands:
		if out["winner"] == "" or out["votes"][c] > out["votes"][out["winner"]]:
			out["winner"] = c
	return out


## The motion: {no, all, falls}.
func motion(s: Dictionary, people: Array, like: Callable, seed: int, date: int, signatures: int, crimes: int) -> Dictionary:
	var push := signatures + (int(data["speech"]) if s["spoke"] else 0) + mini(crimes * int(data["crime"]), int(data["crime_max"]))
	var all := voters(people)
	var no := all.filter(func(v: Dictionary) -> bool:
		return int(data["goodwill"]) + int(like.call(v["id"], s["mayor"])) + _noise([seed, date, v["id"], "sfiducia"]) - push < 0).size()
	return {"no": no, "all": all.size(), "falls": no * 2 > all.size()}


## The seat is empty: early elections.
func fall(s: Dictionary, date: int) -> void:
	s.merge({"out": s["mayor"], "mayor": "", "order": "", "running": false, "promised": {}, "asked": {}, "next": date + int(data["early"])}, true)


func elected(s: Dictionary, id: String, date: int) -> void:
	s.merge({"mayor": id, "next": date + int(data["term"]), "running": false, "promised": {}, "asked": {}, "decided": -1, "order": "", "out": ""}, true)


func campaign(s: Dictionary, date: int) -> bool:
	return s["next"] >= 0 and s["next"] - date <= int(data["campaign"])


## The player asks `p` for their vote.
func ask(s: Dictionary, p: Dictionary, liking: int, day: int, roll: int, rival: bool) -> String:
	if int(p["age"]) < 18:
		return "kid"
	if rival:
		return "rival"
	if s["promised"].has(p["id"]):
		return "already"
	if int(s["asked"].get(p["id"], -1)) == day:
		return "again"
	s["asked"][p["id"]] = day
	if roll >= clampi(int(data["vote_base"]) + liking, 5, 95):
		return "no"
	s["promised"][p["id"]] = true
	return "yes"
