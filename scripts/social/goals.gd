extends RefCounted
## Villagers' dreams (D-121). Pure. A villager's dream lives in the person:
##   goal = {id, since, other (pace), known: told to the player, helped: day
##   of the player's last help or -1}

const Lifecycle := preload("res://scripts/simulation/lifecycle.gd")
const PATH := "res://data/definitions/social/goals.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	errors.clear()
	if typeof(v) != TYPE_DICTIONARY or int(v.get("schema_version", -1)) != 1:
		errors.append("sogni degli abitanti: JSON non valido")
		return false
	data = v
	return true


func text(id: String) -> String:
	return str(data["texts"][id])


static func of(p: Dictionary) -> Dictionary:
	return p["goal"] if typeof(p.get("goal")) == TYPE_DICTIONARY else {}


static func has(p: Dictionary, id: String) -> bool:
	return str(of(p).get("id", "")) == id


## Dreams the life of `p` allows now. ctx: {people, renters: {household},
## owners: {id}, with_player: {id}, foes: {id: other id}, founders: {}}.
func possible(p: Dictionary, ctx: Dictionary) -> Array:
	var out: Array = []
	var age := int(p.get("age", 0))
	if age < 18 or p.get("tourist", false) or not Lifecycle.is_alive(p):
		return out
	if str(p.get("status", "")) == "unemployed":
		out.append("lavoro")
	if ctx["renters"].has(p.get("household", "")):
		out.append("casa")
	if not _paired(p, ctx) and age <= int(data["love_max_age"]):
		out.append("amore")
	var f: Dictionary = ctx["founders"]
	var t: Dictionary = p.get("traits", {})
	if not f.is_empty() and not ctx["owners"].has(p["id"]) and not str(p.get("status", "")) in ["retired", "student"] and age >= int(f["min_age"]) and age <= int(f["max_age"]) \
			and int(t.get("ambition", 50)) >= int(f["min_ambition"]) and int(t.get("prudence", 50)) <= int(f["max_prudence"]):
		out.append("attivita")
	if ctx["foes"].has(p["id"]):
		out.append("pace")
	return out


func _paired(p: Dictionary, ctx: Dictionary) -> bool:
	var q: Dictionary = ctx["people"].get(str(p.get("partner", "")), {})
	return ctx["with_player"].has(p["id"]) or (not q.is_empty() and Lifecycle.is_alive(q))


## Has the dream of `p` come true? `peace`: p no longer minds the other.
func come_true(p: Dictionary, ctx: Dictionary, peace: bool) -> bool:
	match str(of(p).get("id", "")):
		"lavoro":
			return str(p.get("job", "")) != ""
		"casa":
			return ctx["buyers"].has(p.get("household", ""))
		"amore":
			return _paired(p, ctx)
		"attivita":
			return ctx["owners"].has(p["id"])
		"pace":
			return peace
	return false


## A new dream for `p`, {} if none this week.
func draw(p: Dictionary, ctx: Dictionary, seed: int, day: int) -> Dictionary:
	if absi(hash([seed, p["id"], day, "sogno"])) % 100 >= int(data["pick_pct"]):
		return {}
	var l := possible(p, ctx)
	if l.is_empty():
		return {}
	var id: String = l[absi(hash([seed, p["id"], day, "quale sogno"])) % l.size()]
	return {"id": id, "since": day, "other": str(ctx["foes"].get(p["id"], "")) if id == "pace" else "", "known": false, "helped": -1}


## Text `key` of the dream of `p`; names fill {other}.
func say(p: Dictionary, key: String, other: String = "", cents: String = "") -> String:
	return str(data["goals"][of(p)["id"]][key]).format({"other": other, "cents": cents})
