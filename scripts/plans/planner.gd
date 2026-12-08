extends RefCounted
## First level of the plans engine (D-160): picks a goal and builds its steps
## from the written methods, filling what is missing by searching backwards.
## Pure: reads the view, returns plans.

const Checker := preload("res://scripts/plans/checker.gd")
const OVER := ["done", "failed", "dropped"]

var check: Checker
var nodes := 0
var _most := 200


func _init(c: Checker) -> void:
	check = c


## What `who` could want now: [[goal, target, value]], best first. `rest`
## {wish key: minute} keeps failed goals away for a while.
func wishes(view: Dictionary, who: String, plans: Array, rest: Dictionary) -> Array:
	var me: Dictionary = view["people"][who]
	var now := int(view["now"])
	if me["dead"] or me["gone"] or me["jail"] or me["sick"] or me["grief"] or int(me["age"]) < 14:
		return []
	var adult := int(me["age"]) >= 18
	var taken := {}
	var mine := 0
	for p: Dictionary in plans:
		if not p["state"] in OVER:
			mine += 1 if p["who"] == who else 0
			taken[topic(view, p["who"], p["goal"], p["target"])] = true
	if mine >= int(check.data["limits"]["per_person"]):
		return []
	var found: Array = []
	if adult and me["jobless"]:
		found.append(["job", ""])
	if adult and me["broken"] != "":
		found.append(["repair", ""])
	if adult and int(view["debts"].get(me["hh"], 0)) > 0:
		found.append(["debt", ""])
	for id: String in me["likes"]:
		var t: Dictionary = view["people"].get(id, {})
		if t.is_empty() or t["dead"] or t["gone"]:
			continue
		var w := int(me["likes"][id])
		if adult and w >= 50 and int(t["born"]) > now + 3 * Checker.DAY and int(t["born"]) < now + int(check.data["goals"]["birthday"]["due"]) * Checker.DAY:
			found.append(["birthday", id])
		if w <= -30 and int(me["honesty"]) >= 40:
			found.append(["peace", id])
		if w >= 40 and t["hh"] != me["hh"] and int(view["money"].get(t["hh"], 0)) < 20000:
			found.append(["help", id])
	var out: Array = []
	for f: Array in found:
		var k := topic(view, who, f[0], f[1])
		if taken.has(k) or int(rest.get(who + "/" + k, 0)) > now:
			continue
		var g: Dictionary = check.data["goals"][f[0]]
		out.append([f[0], f[1], float(g["value"]) + (float(me.get(g["trait"], 50)) - 50.0) * 0.6 + absi(int(me["likes"].get(f[1], 0))) * 0.1])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	return out


## Two plans on the same topic would do the same thing twice.
static func topic(view: Dictionary, who: String, goal: String, target: String) -> String:
	if goal in ["birthday", "help"]:
		return goal + "|" + target
	return goal + "|" + (str(view["people"].get(who, {}).get("hh", "")) if goal in ["repair", "debt"] else who + "|" + target)


## A new plan, {} if no method can work.
func make(view: Dictionary, who: String, goal: String, target: String, id: int) -> Dictionary:
	var now := int(view["now"])
	var plan := {"id": id, "who": who, "goal": goal, "target": target, "state": "active", "steps": [], "at": 0, "until": now, "waits": 0, "replans": 0, "tried": [],
		"due": now + int(check.data["goals"][goal]["due"]) * Checker.DAY, "day": 0, "venue": "", "guests": [], "ready": false, "softer": 0, "held_cents": 0, "why": "", "log": []}
	if goal == "birthday":
		plan["day"] = int(view["people"][target]["born"]) / Checker.DAY * Checker.DAY
		plan["due"] = int(plan["day"]) + Checker.DAY
	return plan if build(view, plan) else {}


## Writes the steps that are still needed, cheapest way first. False: no way.
func build(view: Dictionary, plan: Dictionary) -> bool:
	var me: Dictionary = view["people"][plan["who"]]
	var methods: Array = check.data["goals"][plan["goal"]]["methods"]
	var best := {}
	nodes = 0
	_most = 0
	for method: Array in methods:
		_most += int(check.data["limits"]["nodes"]) / methods.size()
		var s := {"cents": Checker.spare(view, plan, me["hh"]), "spent": 0, "items": (me["items"] as Dictionary).duplicate(), "venue": plan["venue"] != "",
			"guests": (plan["guests"] as Array).size(), "ready": plan["ready"], "softer": int(plan["softer"]), "used": {}, "steps": [], "cost": 0.0}
		for tpl: Dictionary in method:
			if not _wanted(tpl, s, plan):
				continue
			for i in int(tpl.get("times", 1)):
				var ns := _add(view, plan, s, tpl, 0)
				if ns.is_empty():
					if not tpl.get("opt", false):
						s = {}
					break
				s = ns
			if s.is_empty():
				break
		if not s.is_empty() and (best.is_empty() or s["cost"] < best["cost"]) and (s["steps"] as Array).size() <= int(check.data["limits"]["steps"]):
			best = s
	if best.is_empty():
		return false
	plan["steps"] = best["steps"]
	plan["at"] = 0
	plan["waits"] = 0
	plan["held_cents"] = clampi(int(best["spent"]), 0, maxi(0, Checker.spare(view, plan, me["hh"])))
	return true


## Steps already achieved are not repeated after a change of plan.
func _wanted(tpl: Dictionary, s: Dictionary, plan: Dictionary) -> bool:
	match str(tpl["do"]):
		"book_place", "use_home": return not s["venue"]
		"invite": return int(s["guests"]) <= check.guests(plan)
		"set_up": return not s["ready"]
		"buy", "cook": return int(s["items"].get(tpl["item"], 0)) == 0 and not (s["ready"] and tpl["item"] == "cake") and not (tpl["item"] == "present" and int(s["softer"]) > 0)
	return true


## The projected state after `tpl`, with what it needs put before it; {} = no.
func _add(view: Dictionary, plan: Dictionary, s: Dictionary, tpl: Dictionary, depth: int) -> Dictionary:
	var best := {}
	if depth > int(check.data["limits"]["depth"]):
		return best
	var act: Dictionary = check.data["actions"][tpl["do"]]
	for step: Dictionary in _choices(view, plan, s, tpl, act):
		nodes += 1
		if nodes > _most:
			break
		var ns := s.duplicate(true)
		for f: String in act["needs"]:
			var rule: Dictionary = check.data["facts"][f]
			var ok := true
			if rule["then"] == "wait" or _unknown(f, tpl["do"]):
				continue  # it passes; and nobody knows a refusal before asking
			if f == "t_calm":
				ok = check.calm(view, plan, int(ns["softer"]))
			elif not rule.get("make", false):
				ok = check.holds(f, view, plan, step)
			elif not _has(f, ns, step, plan):
				ns = _supply(view, plan, ns, f, step, depth)
				ok = not ns.is_empty()
			if not ok:
				ns = {}
				break
		if ns.is_empty():
			continue
		_expect(ns, step, act)
		ns["cost"] += _cost(view["people"][plan["who"]], step, act)
		(ns["steps"] as Array).append(step)
		if best.is_empty() or ns["cost"] < best["cost"]:
			best = ns
	return best


func _has(f: String, s: Dictionary, step: Dictionary, plan: Dictionary) -> bool:
	match f:
		"money": return int(s["cents"]) >= int(step.get("cents", 0))
		"item": return int(s["items"].get(check.need(step), 0)) > 0
		"guests": return int(s["guests"]) >= check.guests(plan)
	return s[f]


## Backwards: the cheapest action that gives the missing fact.
func _supply(view: Dictionary, plan: Dictionary, s: Dictionary, f: String, step: Dictionary, depth: int) -> Dictionary:
	var best := {}
	for a: String in check.data["actions"]:
		var act: Dictionary = check.data["actions"][a]
		if not f in act["gives"] or a == step["do"]:
			continue
		var tpl := {"do": a}
		if f == "item":
			tpl["item"] = check.need(step)
			if act.get("item", tpl["item"]) != tpl["item"]:
				continue
		elif f == "money":
			tpl["cents"] = int(step["cents"]) - maxi(int(s["cents"]), 0)
			if int(tpl["cents"]) > int(act["max"]):
				continue
		elif f == "ready":
			tpl["item"] = "cake"
		var r := s
		while not r.is_empty() and not _has(f, r, step, plan):
			r = _add(view, plan, r, tpl, depth + 1)
		if not r.is_empty() and (best.is_empty() or r["cost"] < best["cost"]):
			best = r
	return best


## The concrete steps a template can become, without what already failed.
func _choices(view: Dictionary, plan: Dictionary, s: Dictionary, tpl: Dictionary, act: Dictionary) -> Array:
	var me: Dictionary = view["people"][plan["who"]]
	var likes: Dictionary = me["likes"]
	var base := {"do": tpl["do"]}
	for k: String in ["item", "cents", "opt"]:
		if tpl.has(k):
			base[k] = tpl[k]
	if act.has("item"):
		base["item"] = act["item"]
	var out: Array = []
	match str(act.get("on", act.get("at", ""))):
		"bank", "pawn":
			for id: String in view["places"]:
				if view["places"][id].get(act["at"], false):
					out.append(base.merged({"place": id}))
		"venue":
			for id: String in view["places"]:
				if int(view["places"][id].get("venue", -1)) >= 0:
					out.append(base.merged({"place": id, "cents": int(view["places"][id]["venue"])}))
		"seller":
			for id: String in view["places"]:
				if view["places"][id]["sells"].has(tpl["item"]):
					out.append(base.merged({"place": id, "cents": int(view["places"][id]["sells"][tpl["item"]])}))
		"employer":
			for id: String in view["places"]:
				for job: String in view["places"][id]["jobs"]:
					out.append(base.merged({"place": id, "job": job}))
		"target":
			out.append(base.merged({"target": plan["target"]}))
		"":
			out.append(base)
		var on:
			var ids: Array = likes.keys().filter(func(i: String) -> bool:
				return i != plan["target"] and i != plan["who"] and view["people"].has(i) and not s["used"].has(tpl["do"] + i) and not (tpl["do"] == "invite" and i in plan["guests"]) \
					and (on == "victim" or int(likes[i]) > 10) and (on != "mediator" or int(view["people"][i]["likes"].get(plan["target"], 0)) >= 20))
			var sign := -1 if on == "victim" else 1
			ids.sort_custom(func(a: String, b: String) -> bool: return sign * int(likes[a]) > sign * int(likes[b]) or (likes[a] == likes[b] and a < b))
			for i: String in ids:
				var step := base.merged({"target": i})
				if not _tried(plan, step) and _could(view, plan, step, act):
					out.append(step)
					if out.size() == (1 if tpl["do"] == "invite" else 3):
						break
	for x: Dictionary in out:
		match str(tpl["do"]):
			"apologise": x["soft"] = int(s["softer"])  # a present is worth a second try
			"call_worker": x["cents"] = int(view["hands"].get(me["broken"], {}).get("cents", 0))
			"call_outside": x["cents"] = int(view["hands"].get(me["broken"], {}).get("far", 0))
			"pay_debt": x["cents"] = int(view["debts"].get(me["hh"], 0))
			"pay_part": x["cents"] = ceili(int(view["debts"].get(me["hh"], 0)) / 4.0)
	return out.filter(func(x: Dictionary) -> bool: return not _tried(plan, x))


## Nobody knows the answer before asking; friends are asked for favours only
## by who is sure to be liked.
func _unknown(f: String, action: String) -> bool:
	return check.data["facts"][f].get("ask", false) and (f != "t_fond" or action == "invite")


## People who cannot say yes are not worth one of the places.
func _could(view: Dictionary, plan: Dictionary, step: Dictionary, act: Dictionary) -> bool:
	for f: String in act["needs"]:
		if f.begins_with("t_") and check.data["facts"][f]["then"] != "wait" and not _unknown(f, step["do"]) and not check.holds(f, view, plan, step):
			return false
	return true


static func key(step: Dictionary) -> String:
	return "%s:%s%s%s%d" % [step["do"], step.get("target", ""), step.get("place", ""), step.get("job", ""), int(step.get("soft", 0))]


static func _tried(plan: Dictionary, step: Dictionary) -> bool:
	var k := key(step)
	return (plan["tried"] as Array).any(func(t: Array) -> bool: return t[0] == k)


func _expect(s: Dictionary, step: Dictionary, act: Dictionary) -> void:
	if "money" in act["needs"]:
		s["cents"] -= int(step.get("cents", 0))
		s["spent"] += int(step.get("cents", 0))
	if "item" in act["needs"]:
		s["items"][check.need(step)] = int(s["items"].get(check.need(step), 0)) - 1
	if step.has("target"):
		s["used"][step["do"] + step["target"]] = true
	for g: String in act["gives"]:
		match g:
			"money": s["cents"] += int(step["cents"])
			"item": s["items"][step["item"]] = int(s["items"].get(step["item"], 0)) + 1
			"venue", "ready": s[g] = true
			"guests": s["guests"] += 1
			"softer": s["softer"] += 30


func _cost(me: Dictionary, step: Dictionary, act: Dictionary) -> float:
	var c := float(act["minutes"]) / 60.0 + float(act.get("risk", 0)) * float(me["prudence"]) / 50.0 + float(act.get("shame", 0)) * (100.0 - float(me["social"])) / 50.0
	if "money" in act["needs"]:
		c += float(step.get("cents", 0)) / 2000.0 * (0.5 + float(me["prudence"]) / 100.0)
	return c + (float(check.data["limits"]["steal_cost"]) if act.get("sensitive", false) else 0.0)
