extends RefCounted
## Third level of the plans engine (D-160): carries a plan on, one step at a
## time. Asks for changes as a list of `ops`, all of them or none; the world
## (or the test world) applies them with its own functions.
##
## ops: pay {from, to, cents, why}, item {who, item, n}, stock {place, item,
## n}, like {a, b, d}, hire {who, job, place}, debt {hh, cents}, fix {who,
## thing, by}, crime {who, victim, cents}, party {who, target, place, guests}.

const Checker := preload("res://scripts/plans/checker.gd")
const Planner := preload("res://scripts/plans/planner.gd")
const OVER := Planner.OVER

var check: Checker
var planner: Planner


func _init(c: Checker) -> void:
	check = c
	planner = Planner.new(c)


## What open plans keep for themselves; goes in view["held"].
static func held(plans: Array, people: Dictionary) -> Dictionary:
	var out := {"money": {}, "places": {}}
	for p: Dictionary in plans:
		if p["state"] in OVER or not people.has(p["who"]):
			continue
		var hh: String = people[p["who"]]["hh"]
		out["money"][hh] = int(out["money"].get(hh, 0)) + int(p["held_cents"])
		if not p["venue"] in ["", "home"]:
			out["places"][Checker.slot(p["venue"], p)] = p["id"]
	return out


## Goes on with `plan` (changed in place). Returns the ops to apply now.
func tick(view: Dictionary, plan: Dictionary) -> Array:
	if plan["state"] in OVER:
		return []
	var now := int(view["now"])
	var me: Dictionary = view["people"].get(plan["who"], {})
	if me.is_empty() or me["dead"] or me["gone"]:
		return _close(view, plan, "dropped", "alive")
	var t: Dictionary = view["people"].get(plan["target"], {})
	if plan["target"] != "" and (t.is_empty() or t["dead"] or t["gone"]):
		return _close(view, plan, "dropped", "t_alive")
	if plan["goal"] == "birthday" and t["grief"]:
		return _close(view, plan, "dropped", "t_no_grief")
	if now > int(plan["due"]):
		return _close(view, plan, "failed", "day")
	if now < int(plan["until"]):
		return []
	var step: Dictionary = plan["steps"][plan["at"]]
	var act: Dictionary = check.data["actions"][step["do"]]
	var bad := check.problem(view, plan, step)
	if bad == "":
		var ops := _do(view, plan, step, act)
		plan["state"] = "active"
		plan["until"] = now + int(act["minutes"])
		plan["log"].append([now, step["do"], "ok"])
		plan["at"] = int(plan["at"]) + 1
		plan["waits"] = 0
		if "end" in act["gives"]:
			plan["state"] = "done"
			plan["held_cents"] = 0
		return ops
	match str(check.data["facts"][bad]["then"]):
		"pause":
			plan["state"] = "paused"
			return []
		"goal":
			return _close(view, plan, "dropped", bad)
		"wait":
			plan["waits"] = int(plan["waits"]) + (0 if bad == "day" else 1)
			if int(plan["waits"]) <= int(check.data["limits"]["waits"]):
				plan["state"] = "waiting"
				plan["until"] = check.when(bad, view, plan, step)
				return []
	plan["state"] = "active"
	plan["waits"] = 0
	plan["log"].append([now, step["do"], bad])
	if not check.data["facts"][bad].get("make", false):
		plan["tried"].append([Planner.key(step), bad])  # a missing thing can be found; a refusal stays
	if step.get("opt", false):
		plan["at"] = int(plan["at"]) + 1
		return []
	plan["replans"] = int(plan["replans"]) + 1
	if int(plan["replans"]) > int(check.data["limits"]["replans"]) or not planner.build(view, plan):
		return _close(view, plan, "failed", bad)
	return []


## Ends a plan: what it kept is free again, who was invited is let down.
func _close(view: Dictionary, plan: Dictionary, state: String, why: String) -> Array:
	var ops: Array = []
	for g: String in plan["guests"]:
		ops.append({"op": "like", "a": g, "b": plan["who"], "d": -2})
	plan["state"] = state
	plan["why"] = why
	plan["held_cents"] = 0
	plan["log"].append([int(view["now"]), state, why])
	return ops


func _do(view: Dictionary, plan: Dictionary, step: Dictionary, act: Dictionary) -> Array:
	var who: String = plan["who"]
	var me: Dictionary = view["people"][who]
	var hh: String = me["hh"]
	var cents := int(step.get("cents", 0))
	var to := str(step.get("target", ""))
	var ops: Array = []
	var pay := func(from: String, dest: String) -> void:
		if cents > 0 and from != dest:
			ops.append({"op": "pay", "from": from, "to": dest, "cents": cents, "why": act["label"]})
	if "item" in act["needs"]:
		ops.append({"op": "item", "who": who, "item": check.need(step), "n": -1})
	match str(step["do"]):
		"book_place":
			pay.call(hh, step["place"])
			plan["venue"] = step["place"]
		"use_home": plan["venue"] = "home"
		"invite": plan["guests"].append(to)
		"set_up": plan["ready"] = true
		"buy":
			pay.call(hh, step["place"])
			ops.append({"op": "stock", "place": step["place"], "item": step["item"], "n": -1})
			ops.append({"op": "item", "who": who, "item": step["item"], "n": 1})
		"cook": ops.append({"op": "item", "who": who, "item": step["item"], "n": 1})
		"celebrate":
			ops.append({"op": "party", "who": who, "target": to, "place": plan["venue"], "guests": (plan["guests"] as Array).duplicate()})
			ops.append({"op": "like", "a": to, "b": who, "d": 10})
			for g: String in plan["guests"]:
				ops.append({"op": "like", "a": g, "b": to, "d": 3})
		"ask_job": ops.append({"op": "hire", "who": who, "job": step["job"], "place": step["place"]})
		"odd_job": pay.call(view["people"][to]["hh"], hh)
		"ask_gift":
			pay.call(view["people"][to]["hh"], hh)
			ops.append({"op": "like", "a": to, "b": who, "d": -5})
		"ask_bank":
			pay.call("banca", hh)
			ops.append({"op": "debt", "hh": hh, "cents": cents})
		"sell": pay.call(step["place"], hh)
		"steal": ops.append({"op": "crime", "who": who, "victim": to, "cents": cents})
		"call_worker":
			pay.call(hh, view["hands"][me["broken"]]["account"])
			ops.append({"op": "fix", "who": who, "thing": me["broken"], "by": "worker"})
		"call_outside":
			pay.call(hh, "fuori")
			ops.append({"op": "fix", "who": who, "thing": me["broken"], "by": "outside"})
		"fix_it": ops.append({"op": "fix", "who": who, "thing": me["broken"], "by": "self"})
		"apologise":
			ops.append({"op": "like", "a": to, "b": who, "d": 50})
			ops.append({"op": "like", "a": who, "b": to, "d": 50})
		"give_present", "ask_mediator": plan["softer"] = int(plan["softer"]) + 30
		"give_money":
			pay.call(hh, view["people"][to]["hh"])
			ops.append({"op": "like", "a": to, "b": who, "d": 10})
		"bring_food", "keep_company": ops.append({"op": "like", "a": to, "b": who, "d": 6})
		"pay_debt", "pay_part":
			pay.call(hh, "banca")
			ops.append({"op": "debt", "hh": hh, "cents": -cents})
	if "money" in act["needs"]:
		plan["held_cents"] = maxi(0, int(plan["held_cents"]) - cents)
	elif "money" in act["gives"]:
		plan["held_cents"] = int(plan["held_cents"]) + cents
	return ops
