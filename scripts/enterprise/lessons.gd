extends RefCounted
## P2, step 3: lessons (FASE_2_P2_PROPOSTA.md, section A and the later
## precisions). The way to learn a skill (alone, a better relative, a tutor
## of a firm), trust, cycles of weekly sessions, groups, the check at the end
## of the week and the record of each person's training. Pure: the town comes
## from the port. State in s["lessons"]:
##   cycles  {id: {id, who, skill, way, tutor, firm, srv, price, source, by,
##            weeks_left, from, h_done, spent, state, why, start, weeks}}
##   taught  {who: {skill: [{source, hours, by, way, tutor, firm, spent}]}}
##           hours really done, waiting for study() to turn them into skill
##   record  {who: [{skill, way, tutor, firm, hours, from, to, spent, start, end?}]}
##   trust   {who: {tutor: -100..100}}
##   results {tutor: [[student, gained]]}
## A session is booked in the register of hours for a calendar week and
## settled when that week is over: done (paid, learnt) or missed (nothing).

const Hours := preload("res://scripts/enterprise/hours.gd")
const Crew := preload("res://scripts/enterprise/crew.gd")
const Orders := preload("res://scripts/enterprise/orders.gd")
const Registry := preload("res://scripts/enterprise/registry.gd")


static func state(s: Dictionary) -> Dictionary:
	return s.get_or_add("lessons", {"next": 1, "cycles": {}, "taught": {}, "record": {}, "trust": {}, "results": {}})


static func _d(caps: RefCounted) -> Dictionary:
	return caps.data["lessons"]


static func _firm(reg: Dictionary, fid: String) -> Dictionary:
	for f: Dictionary in reg["firms"]:
		if f["id"] == fid:
			return f
	return {}


## Money the household can give to lessons now: the same budget as the
## products of P1 (reserve, weekly share, yearly cap); without products,
## what is above the reserve.
static func budget(s: Dictionary, caps: RefCounted, port: RefCounted, hh: String) -> int:
	if caps.products != null:
		return int(caps.products.budget(s, hh, port))
	return maxi(0, port.balance(hh) - port.reserve(hh))


static func _spend(s: Dictionary, port: RefCounted, hh: String, cents: int) -> void:
	((s.get_or_add("spent", {}) as Dictionary).get_or_add(hh, []) as Array).append([port.day(), cents])


static func trust(s: Dictionary, port: RefCounted, who: String, tutor: String) -> float:
	var t: Dictionary = s.get("lessons", {}).get("trust", {}).get(who, {})
	if t.has(tutor):
		return float(t[tutor])
	var mine := str(port.person(who).get("account", ""))
	var theirs := str(port.person(tutor).get("account", ""))
	if mine != "" and (theirs == mine or theirs in port.acquainted(mine)):
		return float(port.liking(who, tutor))
	return 0.0  # a stranger: neutral, not zero chances


## What the students this person knows gained with that tutor, on average;
## 0 when they know none.
static func results(s: Dictionary, port: RefCounted, who: String, tutor: String) -> float:
	var known: Array = port.acquainted(str(port.person(who).get("account", "")))
	var sum := 0.0
	var n := 0
	for r: Array in s.get("lessons", {}).get("results", {}).get(tutor, []):
		var acc := str(port.person(r[0]).get("account", ""))
		if acc != "" and acc in known:
			sum += float(r[1])
			n += 1
	return sum / n if n > 0 else 0.0


static func active(s: Dictionary, who: String, skill: String) -> Dictionary:
	for c: Dictionary in s.get("lessons", {}).get("cycles", {}).values():
		if c["who"] == who and c["skill"] == skill and c["state"] == "open":
			return c
	return {}


## The ways open to `who` for `skill`, each with its worth (higher is
## better). Alone is always there; a relative better by `mentor_gap` with
## free hours; a tutor of an open firm that teaches the skill, with a
## price the household can pay. Every way keeps its five parts apart.
static func ways(reg: Dictionary, s: Dictionary, caps: RefCounted, port: RefCounted, who: String, skill: String) -> Array:
	var d := _d(caps)
	var me: Dictionary = port.person(who)
	if me.is_empty():
		return []
	var own: float = port.skill(who, skill)
	var hw := float(d["hours_week"])
	var cap := float(caps.data["hours_cap"])
	var hh := str(me["account"])
	var money := budget(s, caps, port, hh)
	var out: Array = [_worth(d, {"way": "self", "tutor": "", "firm": "", "source": "self", "by": float(d["self_cap"]), "price": 0}, own, money, 0.0, 0.0)]
	var wk := Hours.week_of(s, port.date())
	for m: String in port.members(hh):
		if m == who or port.person(m).is_empty():
			continue
		var lv: float = port.skill(m, skill)
		if lv < own + float(d["mentor_gap"]):
			continue
		if not wk.is_empty() and Hours.total_room(s, wk, m, cap, port) < hw:
			continue
		out.append(_worth(d, {"way": "family", "tutor": m, "firm": "", "source": "mentor", "by": lv, "price": 0}, own, money, trust(s, port, who, m), 0.0))
	for f: Dictionary in reg["firms"]:
		if f["state"] != "open" or not s["firms"].has(f["id"]) or not Registry.by_orders(f):
			continue
		for def: Dictionary in Registry.services_of(reg, f):
			if def.get("need", "") != "learn" or not def["steps"].any(func(x: Dictionary) -> bool: return x["do"] == "teach" and x.get("skill", "") == skill):
				continue
			var t := tutor(s, f["id"], skill, caps, port)
			if t == "" or t == who or port.skill(t, skill) <= own:
				continue
			var q := Orders.quote(s, f["id"], caps, port, def, "", Crew.capacity(s, f["id"], port, cap))
			if int(q["price"]) < 0:
				continue
			if float(q["price"]) * port.weeks() > money:
				continue  # cannot pay a stretch of it
			out.append(_worth(d, {"way": "firm", "tutor": t, "firm": f["id"], "srv": def, "source": "mentor", "by": port.skill(t, skill), "price": int(q["price"])},
				own, money, trust(s, port, who, t), results(s, port, who, t)))
	return out


static func _worth(d: Dictionary, o: Dictionary, own: float, money: int, tr: float, res: float) -> Dictionary:
	var speed := float(d["speed"][o["way"]])
	var gain := speed * maxf(0.0, 1.0 - own / maxf(float(o["by"]), 1.0))
	var price := float(o["price"]) / maxf(float(money), 1.0) if int(o["price"]) > 0 else 0.0
	o["gain"] = snappedf(gain, 0.0001)
	o["trust"] = tr
	o["results"] = res
	o["worth"] = snappedf(float(d["w_gain"]) * gain - float(d["w_price"]) * price + float(d["w_trust"]) * tr / 100.0 + float(d["w_results"]) * res / 10.0, 0.0001)
	return o


## The way worth most; ties go to the first found (alone, then relatives,
## then firms in the register's order).
static func choose(reg: Dictionary, s: Dictionary, caps: RefCounted, port: RefCounted, who: String, skill: String) -> Dictionary:
	var best := {}
	for o: Dictionary in ways(reg, s, caps, port, who, skill):
		if best.is_empty() or float(o["worth"]) > float(best["worth"]):
			best = o
	return best


## The member of the firm best at the skill, an adult.
static func tutor(s: Dictionary, fid: String, skill: String, caps: RefCounted, port: RefCounted) -> String:
	var best := ""
	var lv := -1.0
	for who: String in Crew.ids(s, fid):
		var p: Dictionary = port.person(who)
		if p.is_empty() or int(p.get("age", 0)) < int(_d(caps)["adult_age"]):
			continue
		var x: float = port.skill(who, skill)
		if x > lv:
			best = who
			lv = x
	return best


## Opens a cycle on a way from ways(). Alone needs no cycle: "".
## One tutor per skill and week: no new cycle while one is open.
static func start(s: Dictionary, caps: RefCounted, port: RefCounted, who: String, skill: String, way: Dictionary) -> String:
	if way.is_empty() or way["way"] == "self" or not active(s, who, skill).is_empty():
		return ""
	var st := state(s)
	st["trust_step"] = float(_d(caps)["trust_step"])
	var id := "cyc%d" % int(st["next"])
	st["next"] = int(st["next"]) + 1
	st["cycles"][id] = {"id": id, "who": who, "skill": skill, "way": way["way"], "tutor": way["tutor"], "firm": way["firm"],
		"srv": way.get("srv", {}), "price": int(way["price"]), "source": way["source"], "by": float(way["by"]),
		"weeks_left": int(_d(caps)["cycle_weeks"]), "from": port.skill(who, skill), "h_done": 0.0, "spent": 0,
		"state": "open", "why": "", "start": port.day(), "weeks": {}}
	return id


## The cycle ends: complete, or someone stops. No more sessions are booked;
## the tutor's results and the learner's trust are updated.
static func stop(s: Dictionary, id: String, why: String, port: RefCounted) -> void:
	var st := state(s)
	var c: Dictionary = st["cycles"].get(id, {})
	if c.is_empty() or c["state"] != "open":
		return
	c["state"] = "done" if why == "complete" else "stopped"
	c["why"] = why
	c["end"] = port.day()
	var gained: float = port.skill(c["who"], c["skill"]) - float(c["from"])
	if float(c["h_done"]) > 0.0:
		var r: Array = (st["results"] as Dictionary).get_or_add(c["tutor"], [])
		r.append([c["who"], snappedf(gained, 0.01)])
		if r.size() > 32:
			r.remove_at(0)
	var step := float(st.get("trust_step", 10.0))
	var t: Dictionary = (st["trust"] as Dictionary).get_or_add(c["who"], {})
	var now := float(t.get(c["tutor"], port.liking(c["who"], c["tutor"])))
	if why in ["tutor_time", "tutor_away"]:
		t[c["tutor"]] = clampf(now - step, -100.0, 100.0)
	elif gained > 0.0:
		t[c["tutor"]] = clampf(now + step, -100.0, 100.0)


## Books a session for every open cycle in every open week not yet booked.
## The cycles of one tutor, firm and skill go together, up to the group
## size the service allows (its "group_max", 1 if it says nothing) and never
## more than group_max of the data. All or nothing for the whole group; if
## the group cannot, each learner is tried alone.
static func book(reg: Dictionary, s: Dictionary, caps: RefCounted, port: RefCounted) -> void:
	var st: Dictionary = s.get("lessons", {})
	if st.is_empty() or Hours.off or not Hours.on(s):
		return
	var d := _d(caps)
	var cap := float(caps.data["hours_cap"])
	var ids: Array = st["cycles"].keys()
	ids.sort()
	for wk: Dictionary in Hours.weeks(s):
		var groups := {}
		var order: Array = []
		for id: String in ids:
			var c: Dictionary = st["cycles"][id]
			if c["state"] != "open" or (c["weeks"] as Dictionary).has(str(wk["start"])):
				continue
			var why := _cannot(reg, s, caps, port, c)
			if why != "":
				stop(s, id, why, port)
				continue
			var key := "%s|%s|%s" % [c["firm"], c["tutor"], c["skill"]]
			if not groups.has(key):
				groups[key] = []
				order.append(key)
			groups[key].append(c)
		for key: String in order:
			var all: Array = groups[key]
			var size := 1
			if all[0]["way"] == "firm":
				size = clampi(int(all[0]["srv"].get("group_max", 1)), 1, int(d["group_max"]))
			var i := 0
			while i < all.size():
				var part: Array = all.slice(i, i + size)
				if not _session(s, caps, port, wk, part, cap):
					if part.size() > 1:
						for c: Dictionary in part:
							if not _session(s, caps, port, wk, [c], cap):
								_no_time(s, caps, port, c, wk)
					else:
						_no_time(s, caps, port, part[0], wk)
				i += size


## Why a cycle cannot go on before booking: "" if it can.
static func _cannot(reg: Dictionary, s: Dictionary, caps: RefCounted, port: RefCounted, c: Dictionary) -> String:
	if int(c["weeks_left"]) <= 0:
		return "complete"
	if port.person(c["who"]).is_empty() or port.person(c["tutor"]).is_empty():
		return "gone"
	if port.skill(c["who"], c["skill"]) >= float(c["by"]):
		return "caught_up"
	if c["way"] == "firm":
		var f := _firm(reg, c["firm"])
		if f.is_empty() or f["state"] != "open" or not s["firms"].has(c["firm"]) or not c["tutor"] in Crew.ids(s, c["firm"]):
			return "firm_gone"
		if budget(s, caps, port, str(port.person(c["who"])["account"])) < _share(caps, c, 1):
			return "no_money"
	return ""


## What one learner pays for a session: the whole price alone, group_share
## of it in a group.
static func _share(caps: RefCounted, c: Dictionary, n: int) -> int:
	if int(c["price"]) <= 0:
		return 0
	return int(c["price"]) if n <= 1 else int(float(c["price"]) * float(_d(caps)["group_share"]))


## No stretch for a learner even alone: whose time is missing ends the cycle.
static func _no_time(s: Dictionary, caps: RefCounted, port: RefCounted, c: Dictionary, wk: Dictionary) -> void:
	var cap := float(caps.data["hours_cap"])
	var hw := float(_d(caps)["hours_week"])
	var tutor_short := false
	if c["way"] == "firm":
		tutor_short = float(Crew.hours_left(s, c["firm"], port, cap).get(c["tutor"], 0.0)) < hw
	else:
		tutor_short = Hours.total_room(s, wk, c["tutor"], cap, port) < hw
	if not tutor_short:  # hours, but no stretch of them free in the week
		tutor_short = Hours.find(s, wk, [c["tutor"]], roundi(hw * 60.0), {c["tutor"]: 0.0}, cap, port).is_empty()
	stop(s, c["id"], "tutor_time" if tutor_short else "no_time", port)


static func _session(s: Dictionary, caps: RefCounted, port: RefCounted, wk: Dictionary, part: Array, cap: float) -> bool:
	var hw := float(_d(caps)["hours_week"])
	var c0: Dictionary = part[0]
	var t: String = c0["tutor"]
	if c0["way"] == "firm":
		if float(Crew.hours_left(s, c0["firm"], port, cap).get(t, 0.0)) < hw:
			return false
	var hours := {t: hw}
	var need := {t: 0.0 if c0["way"] == "firm" else hw}
	for c: Dictionary in part:
		if hours.has(c["who"]):
			return false
		hours[c["who"]] = hw
		need[c["who"]] = hw
		if c["way"] == "firm" and budget(s, caps, port, str(port.person(c["who"])["account"])) < _share(caps, c, part.size()):
			return false
	var at := Hours.find(s, wk, hours.keys(), roundi(hw * 60.0), need, cap, port)
	if at.is_empty():
		return false
	var b := {"what": "lesson", "of": part.map(func(c: Dictionary) -> String: return c["id"]), "day": at["day"], "from": at["from"], "to": at["to"], "hours": hours}
	if c0["way"] == "firm":
		b["slot_only"] = [t]  # the tutor's hours are those given to the firm
	var id := Hours.book(s, wk, b, cap, port)
	if id == "":
		return false
	if c0["way"] == "firm":
		Crew.book(s, c0["firm"], t, hw)
	for c: Dictionary in part:
		c["weeks"][str(wk["start"])] = {"book": id, "share": _share(caps, c, part.size()), "n": part.size(), "state": "booked"}
	return true


## Settles every booked session of the weeks that are over: run before
## Hours.advance drops them. A session is done for a learner only if the
## tutor and the learner were free for the whole stretch, the slot is
## still theirs, and the learner can pay; otherwise it is missed for them.
static func settle(reg: Dictionary, s: Dictionary, caps: RefCounted, port: RefCounted) -> void:
	var st: Dictionary = s.get("lessons", {})
	if st.is_empty() or Hours.off:
		return
	for wk: Dictionary in Hours.ended(s, port):
		var bids: Array = wk["books"].keys()
		bids.sort()
		for bid: String in bids:
			var b: Dictionary = wk["books"][bid]
			if b["what"] != "lesson" or b["state"] != "booked":
				continue
			_settle(reg, s, caps, port, wk, b)


static func _here(wk: Dictionary, b: Dictionary, who: String, port: RefCounted) -> bool:
	var key := "%d:%d" % [int(b["day"]), Hours.slot_of(int(b["from"]))]
	return str(wk["slots"].get(who, {}).get(key, "")) == str(b["id"]) and port.free_for(who, int(wk["start"]) + int(b["day"]), int(b["from"]), int(b["to"]))


static func _settle(reg: Dictionary, s: Dictionary, caps: RefCounted, port: RefCounted, wk: Dictionary, b: Dictionary) -> void:
	var st := state(s)
	var cycles: Array = (b["of"] as Array).map(func(id: String) -> Dictionary: return st["cycles"].get(id, {})).filter(func(c: Dictionary) -> bool: return not c.is_empty())
	if cycles.is_empty():
		Hours.close(s, b["id"], "cancelled")
		return
	var c0: Dictionary = cycles[0]
	var hours := float(b["hours"].get(c0["tutor"], 0.0))
	if not _here(wk, b, c0["tutor"], port):
		Hours.close(s, b["id"], "missed")
		_free_tutor(s, c0, hours)
		for c: Dictionary in cycles:
			_mark(c, wk, "missed")
			stop(s, c["id"], "tutor_away", port)
		return
	var any := false
	for c: Dictionary in cycles:
		if not (b["hours"] as Dictionary).has(c["who"]):
			continue
		var w: Dictionary = c["weeks"].get(str(wk["start"]), {})
		var share := int(w.get("share", 0))
		var hh := str(port.person(c["who"]).get("account", ""))
		if not _here(wk, b, c["who"], port):
			Hours.release(s, b["id"], c["who"])
			_mark(c, wk, "missed")
			continue
		if share > 0:
			var to := str(_firm(reg, c["firm"]).get("account", ""))
			if to == "" or budget(s, caps, port, hh) < share or not port.pay(hh, to, share, "lezione: " + str(c["srv"].get("title", ""))):
				Hours.release(s, b["id"], c["who"])
				_mark(c, wk, "missed")
				stop(s, c["id"], "no_money", port)
				continue
			_spend(s, port, hh, share)
			var fs: Dictionary = s["firms"].get(c["firm"], {})
			if not fs.is_empty():
				fs["sales"] = int(fs.get("sales", 0)) + share
				fs["lessons_in"] = int(fs.get("lessons_in", 0)) + share  # counted in the week of the manager
				fs["paid_n"] = int(fs.get("paid_n", 0)) + 1
		any = true
		_mark(c, wk, "done")
		c["h_done"] = snappedf(float(c["h_done"]) + hours, 0.01)
		c["spent"] = int(c["spent"]) + share
		c["weeks_left"] = int(c["weeks_left"]) - 1
		taught(s, c["who"], c["skill"], {"source": "course" if int(w.get("n", 1)) > 1 else c["source"],
			"hours": hours, "by": float(c["by"]), "way": c["way"], "tutor": c["tutor"], "firm": c["firm"], "spent": share})
		if int(c["weeks_left"]) <= 0:
			stop(s, c["id"], "complete", port)
	if not any:
		_free_tutor(s, c0, hours)  # nobody came: the hours were never taught
	Hours.close(s, b["id"], "done" if any else "missed")


## A session that did not happen gives the tutor's hours back to the firm;
## one that happened keeps them (they were booked with Crew.book).
static func _free_tutor(s: Dictionary, c0: Dictionary, hours: float) -> void:
	if c0["way"] == "firm":
		Crew.unbook(s, c0["firm"], c0["tutor"], hours)


static func _mark(c: Dictionary, wk: Dictionary, what: String) -> void:
	var w: Dictionary = (c["weeks"] as Dictionary).get_or_add(str(wk["start"]), {})
	w["state"] = what


## Hours of lesson really done, waiting to be learnt in study().
static func taught(s: Dictionary, who: String, skill: String, e: Dictionary) -> void:
	var t: Dictionary = (state(s)["taught"] as Dictionary).get_or_add(who, {})
	(t.get_or_add(skill, []) as Array).append(e)


## The one place where hours turn into skill, for a stretch of `weeks`: the
## hours of lessons done, one call to port.learn for each source, then what
## is left of `improve_h` a week studied alone with `self_source` ("" for
## none). Never more than improve_h a week in all; lesson hours beyond it
## are not learnt twice. Returns the calls: [[source, hours, by]]. The
## record of training is kept here too.
static func study(s: Dictionary, port: RefCounted, who: String, skill: String, weeks: float, improve_h: float, self_source: String) -> Array:
	var st := state(s)
	var limit := improve_h * weeks
	var by_source := {}
	var order: Array = []
	for e: Dictionary in st["taught"].get(who, {}).get(skill, []):
		var k := str(e["source"])
		if not by_source.has(k):
			by_source[k] = {"hours": 0.0, "by": 0.0, "e": e, "spent": 0}
			order.append(k)
		by_source[k]["hours"] = float(by_source[k]["hours"]) + float(e["hours"])
		by_source[k]["by"] = maxf(float(by_source[k]["by"]), float(e["by"]))
		by_source[k]["spent"] = int(by_source[k]["spent"]) + int(e.get("spent", 0))
	if st["taught"].has(who):
		st["taught"][who].erase(skill)
		if (st["taught"][who] as Dictionary).is_empty():
			st["taught"].erase(who)
	var calls: Array = []
	var used := 0.0
	for k: String in order:
		var h := minf(float(by_source[k]["hours"]), limit - used)
		if h <= 0.0:
			break
		var e: Dictionary = by_source[k]["e"]
		var row := _row(s, port, who, skill, str(e["way"]), str(e["tutor"]), str(e["firm"]))
		port.learn(who, skill, h, float(by_source[k]["by"]), k)
		calls.append([k, h, float(by_source[k]["by"])])
		used += h
		_wrote(row, port, who, skill, h, int(by_source[k]["spent"]))
	var rest := limit - used
	if self_source != "" and rest > 0.0:
		var row := _row(s, port, who, skill, "self", "", "")
		port.learn(who, skill, rest, 100.0, self_source)
		calls.append([self_source, rest, 100.0])
		_wrote(row, port, who, skill, rest, 0)
	return calls


## The open row of training for this way, or a new one; a new way for the
## tutor for the skill closes the row of the one before.
static func _row(s: Dictionary, port: RefCounted, who: String, skill: String, way: String, tutor_id: String, firm: String) -> Dictionary:
	var rows: Array = (state(s)["record"] as Dictionary).get_or_add(who, [])
	for r: Dictionary in rows:
		if r["skill"] == skill and not r.has("end") and r["way"] == way and r["tutor"] == tutor_id and r["firm"] == firm:
			return r
	for r: Dictionary in rows:  # study alone runs beside a lesson; another tutor closes the old row
		if r["skill"] == skill and not r.has("end") and way != "self" and r["way"] != "self":
			r["end"] = port.day()
	var r := {"skill": skill, "way": way, "tutor": tutor_id, "firm": firm, "hours": 0.0, "from": port.skill(who, skill), "to": port.skill(who, skill), "spent": 0, "start": port.day()}
	rows.append(r)
	return r


static func _wrote(row: Dictionary, port: RefCounted, who: String, skill: String, hours: float, spent: int) -> void:
	row["hours"] = snappedf(float(row["hours"]) + hours, 0.01)
	row["to"] = port.skill(who, skill)
	row["spent"] = int(row["spent"]) + spent
