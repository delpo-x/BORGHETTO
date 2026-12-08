extends RefCounted
## Second level of the plans engine (D-160): says whether a step can be done
## now, or why not. Reads a `view` of the world, never changes it.
##
## view: {now (minutes),
##  people {id: {age, dead, sick, jail, grief, gone, hh, work [from, to] or [],
##   jobless, honesty, prudence, social, handy, born (minute of the next
##   birthday), likes {id: -100..100}, broken (thing or ""), items {id: n}}},
##  money {account: cents}, debts {hh: cents},
##  places {id: {from, to, venue (cents, -1 = no), sells {item: cents},
##   stock {item: n}, jobs {job: n}, bank, pawn}},
##  hands {thing: {account, cents, far, free}},
##  held {money {account: cents}, places {"id@day": plan id}}}

const PATH := "res://data/definitions/plans/actions.json"
const DAY := 1440

var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	data = v if typeof(v) == TYPE_DICTIONARY and int(v.get("schema_version", -1)) == 1 else {}
	return not data.is_empty()


## The first fact of the step that is false now, "" if it can be done.
func problem(view: Dictionary, plan: Dictionary, step: Dictionary) -> String:
	for f: String in data["always"] + data["actions"][step["do"]]["needs"]:
		if not holds(f, view, plan, step):
			return f
	return ""


func cause(fact: String) -> String:
	return str(data["facts"].get(fact, {}).get("cause", ""))


## Money of an account that no other plan has set aside.
static func spare(view: Dictionary, plan: Dictionary, account: String) -> int:
	var held := int(view["held"]["money"].get(account, 0)) - int(plan.get("held_cents", 0))
	return int(view["money"].get(account, 0)) - maxi(held, 0)


func holds(fact: String, view: Dictionary, plan: Dictionary, step: Dictionary) -> bool:
	var me: Dictionary = view["people"].get(plan["who"], {})
	if me.is_empty():
		return false
	var minute := int(view["now"]) % DAY
	var cents := int(step.get("cents", 0))
	if fact.begins_with("t_"):
		var t: Dictionary = view["people"].get(step.get("target", ""), {})
		if t.is_empty():
			return false
		match fact:
			"t_alive": return not t["dead"]
			"t_here": return not (t["dead"] or t["jail"] or t["sick"] or t["gone"])
			"t_no_grief": return not t["grief"]
			"t_free": return not _working(t, minute)
			"t_fond": return int(t["likes"].get(plan["who"], 0)) >= 20
			"t_calm": return calm(view, plan, int(plan["softer"]))
			"t_rich": return t["hh"] != me["hh"] and int(view["money"].get(t["hh"], 0)) >= cents * 5 and spare(view, {}, t["hh"]) >= cents
			"t_adult": return int(t["age"]) >= 18
			"t_yes": return _luck([plan["id"], plan["who"], step["target"], step["do"], int(step.get("soft", 0))]) < 50 + int(t["likes"].get(plan["who"], 0)) / 2 + int(plan["softer"]) + int(me["social"]) / 5
	var place: Dictionary = view["places"].get(step.get("place", ""), {})
	match fact:
		"alive": return not (me["dead"] or me["gone"])
		"adult": return int(me["age"]) >= 18
		"well": return not me["sick"]
		"at_large": return not me["jail"]
		"no_grief": return not me["grief"]
		"free": return not _working(me, minute)
		"awake": return minute >= 420 and minute < 1320
		"money": return spare(view, plan, me["hh"]) >= cents
		"item": return int(me["items"].get(need(step), 0)) > 0
		"jobless": return me["jobless"]
		"owes": return int(view["debts"].get(me["hh"], 0)) > 0
		"handy": return int(me["handy"]) >= 50
		"crooked": return int(me["age"]) >= 18 and int(me["honesty"]) < int(data["limits"]["low_honesty"])
		"credit": return int(view["debts"].get(me["hh"], 0)) == 0 and int(view["money"].get("banca", 0)) >= cents * 2
		"broken": return me["broken"] != ""
		"open": return not place.is_empty() and minute >= int(place["from"]) and minute < int(place["to"])
		"room": return int(place.get("venue", -1)) >= 0 and int(view["held"]["places"].get(slot(step["place"], plan), plan["id"])) == int(plan["id"])
		"stock": return int(place.get("stock", {}).get(step.get("item", ""), 0)) > 0
		"till": return int(view["money"].get(step.get("place", ""), 0)) >= cents
		"hands": return bool(view["hands"].get(me["broken"], {}).get("free", false))
		"vacancy": return int(place.get("jobs", {}).get(step.get("job", ""), 0)) > 0
		"picked": return _luck([plan["id"], plan["who"], step["place"], step["job"]]) < 45 + int(me["social"]) / 3
		"venue": return plan["venue"] != ""
		"guests": return (plan["guests"] as Array).size() >= guests(plan)
		"ready": return plan["ready"]
		"day": return int(view["now"]) >= int(plan["day"]) + 17 * 60
	push_error("fatto sconosciuto: " + fact)
	return false


## The same draw every time: saving and loading changes nothing.
static func _luck(about: Array) -> int:
	return absi(hash("|".join(about.map(func(x: Variant) -> String: return x if x is String else str(int(x)))))) % 100


## Would the goal's person listen, after `softer` points of kindness?
func calm(view: Dictionary, plan: Dictionary, softer: int) -> bool:
	return int(view["people"][plan["target"]]["likes"].get(plan["who"], 0)) + softer >= -60


func guests(plan: Dictionary) -> int:
	return int(data["goals"][plan["goal"]].get("guests", 1))


## The thing a step uses: cooking needs the ingredients.
func need(step: Dictionary) -> String:
	return str(data["actions"][step["do"]].get("from", step.get("item", "")))


static func slot(place: String, plan: Dictionary) -> String:
	return "%s@%d" % [place, int(plan["day"]) / DAY]


static func _working(p: Dictionary, minute: int) -> bool:
	return (p["work"] as Array).size() == 2 and minute >= int(p["work"][0]) and minute < int(p["work"][1])


## When a `wait` fact can be true again.
func when(fact: String, view: Dictionary, plan: Dictionary, step: Dictionary) -> int:
	var now := int(view["now"])
	var at := 420
	match fact:
		"day": return int(plan["day"]) + 17 * 60
		"open": at = int(view["places"].get(step.get("place", ""), {}).get("from", 480))
		"free": at = int(view["people"][plan["who"]]["work"][1])
		"t_free": at = int(view["people"][step["target"]]["work"][1])
	var t := now / DAY * DAY + at
	return t if t > now else t + DAY
