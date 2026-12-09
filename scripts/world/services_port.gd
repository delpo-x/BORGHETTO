extends "res://scripts/enterprise/port.gd"
## The town as the service engine of phase 2 sees it (FASE_2_SERVIZI.md).
## Only this file knows the world: money through the purse, people, skills,
## the wear of things, the town's craftsmen. Built fresh every week.

const Business := preload("res://scripts/economy/business.gd")
const Purse := preload("res://scripts/economy/purse.gd")
const Registry := preload("res://scripts/enterprise/registry.gd")
const Calendar := preload("res://scripts/simulation/calendar.gd")
const Routine := preload("res://scripts/npc/routine.gd")

var w: Node
var _hour := 0  # cents an hour of an ordinary worker this week
var _adults: Array = []
var _by_skill := {}


func _init(world: Node) -> void:
	w = world
	var pays: Array = []
	for id: String in w._estate()["income"]:
		var v := int(w.estate["income"][id].get("paga", 0))
		if v > 0:
			pays.append(v)
	pays.sort()
	_hour = int(pays[pays.size() / 2]) / 40 if not pays.is_empty() else int(30000.0 * w._cpi()) / 40
	for p: Dictionary in w.living():
		if not p.get("tourist", false) and int(p.get("age", 0)) >= 18 and str(p.get("status", "")) not in ["retired", "child"]:
			_adults.append(p)


func day() -> int:
	return Calendar.date_of(w.clock.day())  # days of the town


func weeks() -> float:
	return Calendar.weeks()


func cpi() -> float:
	return w._cpi()


func seed() -> int:
	return int(w.population.get("seed", 0))


func pay(from: String, to: String, cents: int, why: String) -> bool:
	if cents <= 0:
		return cents == 0
	var r: Dictionary = w._purse.pay(w.economy, from, to, cents, why, w.clock.day(), 0, from == Business.OUTSIDE)
	w.economy = r["state"]
	if r["ok"] and to == seller():
		# the hardware shop books the sale and buys half of it from out of town
		w._vat(to, cents)
		w._book("hardware_owner", cents, cents / 2)
		w.economy = w._purse.pay(w.economy, to, Business.OUTSIDE, cents / 2, "materie prime", w.clock.day(), 0, true)["state"]
	return r["ok"]


func balance(account: String) -> int:
	return Purse.balance(w.economy, account)


func seller() -> String:
	return str(w._workload.data["parts_to"])


func outside() -> String:
	return Business.OUTSIDE


func person(id: String) -> Dictionary:
	if id == w.PLAYER_ID:
		return {"id": id, "account": Purse.PLAYER, "age": 30}
	var p: Dictionary = w.people_by_id.get(id, {})
	if p.is_empty() or p.get("deceased", false) or p.get("tourist", false):
		return {}
	return {"id": id, "account": str(p["household"]), "age": int(p.get("age", 0))}


func candidates(skill_id: String) -> Array:
	var out: Array = _adults.duplicate()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return w._skills.level(a, skill_id) > w._skills.level(b, skill_id) or (w._skills.level(a, skill_id) == w._skills.level(b, skill_id) and str(a["id"]) < str(b["id"])))
	return out.slice(0, 12).map(func(p: Dictionary) -> String: return p["id"])


func is_skill(id: String) -> bool:
	return w._skills.data["skills"].has(id) or w._skills.data["fields"].has(id)


func _p(who: String) -> Dictionary:
	return w._me() if who == w.PLAYER_ID else w.people_by_id.get(who, {})


func skill(who: String, id: String) -> float:
	var p := _p(who)
	return 0.0 if p.is_empty() else w._skills.level(p, id)


func player() -> String:
	return w.PLAYER_ID


func learn(who: String, id: String, hours: float, by: float, source: String = "work") -> void:
	var p := _p(who)
	if not p.is_empty() and hours > 0.0:
		w._skills.learn(p, id, source, hours, 1.0, by)


## At home, by the routine, for the whole stretch. The player is never free
## for the town: their time is theirs to play.
func free_for(who: String, date: int, from: int, to: int) -> bool:
	if who == w.PLAYER_ID or to <= from:
		return false
	var p: Dictionary = w.people_by_id.get(who, {})
	if p.is_empty():
		return false
	var hj: Array = w._calendar.data.get("holiday_jobs", [])
	var m := from
	while true:
		if Routine.where(p, mini(m, to - 1), w._workplaces, posmod(date, 7) == 6, hj) != str(p["home"]):
			return false
		if m >= to:
			return true
		m += 30
	return false


## The warmth of the town's links, as art_desk.warmth reads it.
func liking(who: String, other: String) -> int:
	if who == other:
		return 0
	if other == w.PLAYER_ID:
		return int(w.relations.get(who, {}).get("warmth", 0))
	return int((w.links.get(w.NpcInteractions.key(who, other), {}).get("warmth", {}) as Dictionary).get(who, 0))


func date() -> int:
	return Calendar.date_of(w.clock.day())


func p1_hours(who: String) -> float:
	var h := 0.0
	for f: Dictionary in w.businesses:
		h += float(f["hours"].get(who, 0))
	return h


func art_hours(who: String) -> float:
	var p := _p(who)
	return w._artists.hours(p) if p.has("art") else 0.0


## Their job, their spare-time firm and school take hours of the week.
func busy(who: String) -> float:
	if who == w.PLAYER_ID:
		return 48.0  # the player plays: their firm works through helpers
	var p: Dictionary = w.people_by_id.get(who, {})
	var h := 0.0
	if str(p.get("job", "")) != "":
		h += 40.0
	elif str(p.get("status", "")) == "student":
		h += 30.0
	for f: Dictionary in w.businesses:
		h += float(f["hours"].get(who, 0))
	return h


## What the town pays an hour for that skill: the median wage of the trades
## that use it, a trained hand (level 70) earning it in full.
func hour_value(skill_id: String, level: float) -> int:
	if not _by_skill.has(skill_id):
		var pays: Array = []
		for job: String in w._skills.data["jobs"]:
			var j: Array = w._skills.data["jobs"][job]
			if j[0] == skill_id or (j[1] as Array).has(skill_id):
				var d: Dictionary = w._job_def(job)
				if not d.is_empty():
					pays.append(w._vmoney.wage(d))
		pays.sort()
		_by_skill[skill_id] = int(pays[pays.size() / 2]) / 40 if not pays.is_empty() else _hour
	return int(float(_by_skill[skill_id]) * (0.6 + clampf(level, 0.0, 100.0) / 100.0) / 1.3)


func fame(who: String) -> float:
	return float(_p(who).get("fame", 50.0))


func kinds() -> Array:
	return w._wear.data["things"].keys()


func thing(kind: String) -> Dictionary:
	return w._wear.data["things"].get(kind, {})


func wear(owner: String, kind: String) -> float:
	return float(w._estate()["wear"].get(owner, {}).get(kind, 0.0))


func set_wear(owner: String, kind: String, value: float) -> void:
	w._estate()["wear"].get_or_add(owner, {})[kind] = snappedf(clampf(value, 0.0, 1.0), 0.0001)


func craft_offer(_owner: String, kind: String) -> Dictionary:
	var t := thing(kind)
	if t.is_empty():
		return {}
	var job := str(t["job"])
	var outside_price: int = w._wear.repair(t, w._vmoney.wage(w._job_def(job)), w._cpi(), true)
	if w._worker_account(job) == Business.OUTSIDE:
		return {"outside": outside_price}
	var who: Dictionary = w._worker(job)
	return {"price": w._repair_cost(t), "wait": 0 if w._has_hands(job, float(t["hours"])) else 7, "level": w._skills.able(who, job) * 100.0 if not who.is_empty() else 50.0,
		"fame": float(who.get("fame", 50.0)), "outside": outside_price}


func has_space(firm: Dictionary) -> bool:
	if not (firm["sites"] as Array).is_empty():
		return true
	for o: Dictionary in firm["owners"]:
		var p: Dictionary = w.people_by_id.get(o["who"], {})
		if o["who"] == w.PLAYER_ID or (not p.is_empty() and w._owns_home(p)):
			return true
	return false


func skills_of(who: String) -> Dictionary:
	var p := _p(who)
	var out := {}
	if p.is_empty():
		return out
	for id: String in w._skills.data["skills"].keys() + w._skills.data["fields"].keys():
		var lv: float = w._skills.level(p, id)
		if lv > 0.0:
			out[id] = lv
	return out


func income(who: String) -> int:
	var inc: Dictionary = w._estate()["income"].get(who, {})
	return int(inc.get("paga", 0)) + int(inc.get("compensi", 0)) + int(inc.get("utili", 0))


## Weeks of pay the employer has in the till, over a year.
func stability(who: String) -> float:
	var p := _p(who)
	if str(p.get("job", "")) == "":
		return 0.0
	var d: Dictionary = w._job_def(str(p["job"]))
	var payer: String = w._vmoney.payer_for(d) if not d.is_empty() else ""
	if payer == "":
		return 0.5
	return clampf(float(Purse.balance(w.economy, payer)) / maxf(float(income(who)) * 52.0, 1.0), 0.0, 1.0)


func wish(who: String) -> float:
	var t: Dictionary = _p(who).get("traits", {})
	var dream := 0.5 if w._dreamers("attivita", 1).has(who) else 0.0
	return clampf(dream + float(t.get("ambition", 50)) / 200.0 + float(t.get("curiosity", 50)) / 400.0, 0.0, 1.0)


func prudence(who: String) -> float:
	return float(_p(who).get("traits", {}).get("prudence", 50)) / 100.0


func need(_account: String) -> int:
	return int(30000.0 * w._cpi())


## They leave their job: the place falls vacant, the labour market fills it.
func leave_job(who: String) -> void:
	var p: Dictionary = w.people_by_id.get(who, {})
	if not p.is_empty() and str(p.get("job", "")) != "":
		Log.info("World", "%s lascia il lavoro di %s per un'impresa sua" % [who, p["job"]])
		p["job"] = ""
		p["status"] = "unemployed"


func adults() -> Array:
	return _adults.map(func(p: Dictionary) -> String: return p["id"])


# --- P1, products (docs/FASE_2_P1_PRODOTTI.md) ---

var _friends := {}  # household: [households], built once a week
var _hh_income := {}


func households() -> Array:
	var out: Array = []
	for h: Dictionary in w.population["households"]:
		if not str(h["id"]).begins_with("tourist"):
			out.append(str(h["id"]))
	out.sort()
	return out


func members(account: String) -> Array:
	return _adults.filter(func(p: Dictionary) -> bool: return str(p["household"]) == account).map(func(p: Dictionary) -> String: return p["id"])


## Traits are 0..100 in the world.
func trait_of(who: String, name: String) -> float:
	return float(_p(who).get("traits", {}).get(name, 50)) / 100.0


## Households of people this household's adults like (the town's links).
func acquainted(account: String) -> Array:
	if _friends.is_empty():
		var hh_of := {}
		for p: Dictionary in _adults:
			hh_of[p["id"]] = str(p["household"])
		for k: String in w.links:
			var two := k.split("|")
			if two.size() != 2 or not hh_of.has(two[0]) or not hh_of.has(two[1]) or hh_of[two[0]] == hh_of[two[1]]:
				continue
			var warm: Dictionary = w.links[k].get("warmth", {})
			if int(warm.get(two[0], 0)) + int(warm.get(two[1], 0)) >= 60:
				(_friends.get_or_add(hh_of[two[0]], []) as Array).append(hh_of[two[1]])
				(_friends.get_or_add(hh_of[two[1]], []) as Array).append(hh_of[two[0]])
		_friends["_"] = []
	return _friends.get(account, [])


## The money a household keeps aside: the same savings the town's accounts
## start from (villager_money.json), at today's prices.
func reserve(account: String) -> int:
	var kind := ""
	for h: Dictionary in w.population["households"]:
		if str(h["id"]) == account:
			kind = str(h.get("kind", ""))
			break
	return int(float(w._vmoney.data["savings"].get(kind, 500000)) * w._cpi())


## What a household spends a week beyond the bills: the share of its income
## villager_money.gd spends in town.
func free_spend(account: String) -> int:
	if _hh_income.is_empty():
		var inc: Dictionary = w._estate()["income"]
		for p: Dictionary in w.living():
			var i: Dictionary = inc.get(p["id"], {})
			_hh_income[str(p["household"])] = int(_hh_income.get(str(p["household"]), 0)) + int(i.get("paga", 0)) + int(i.get("compensi", 0)) + int(i.get("utili", 0)) + int(i.get("pensione", 0))
		_hh_income["_"] = 0
	return int(float(_hh_income.get(account, 0)) * float(w._vmoney.data["other_share"]))


func has_kids(account: String) -> bool:
	for p: Dictionary in w.living():
		if str(p["household"]) == account and int(p.get("age", 99)) < 14:
			return true
	return false
