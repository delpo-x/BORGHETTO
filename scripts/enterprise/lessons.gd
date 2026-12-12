extends RefCounted
## P2, step 3: lessons (FASE_2_P2_PROPOSTA.md, section A and the later
## precisions). The way to learn a skill (alone, a better relative, a tutor
## of a firm), trust, cycles of weekly sessions, groups, the check at the end
## of the week and the record of each person's training. Pure: the town comes
## from the port. State in s["lessons"]:
##   cycles  {id: {id, who, skill, way, tutor, firm, srv, price, source, by,
##            weeks_left, from, h_done, spent, state, why, start, weeks,
##            renew_of?, decided?}}
##   taught  {who: {skill: [{source, hours, week, by, way, tutor, firm, spent}]}}
##           hours really done, waiting for close() to turn them into skill
##           when their calendar week (week: its Monday) is studied
##   days    {week: days of it the town lived}, the weeks not yet studied
##   studied_to  the date up to which every week is studied (step 4)
##   pause   {who: {skill: year}}: no new cycle of it until the year changes
##   wish    {skill: {who: {since, last, why}}}: looked for a tutor and found
##           none (no_offer) or none they could pay (no_money); step 4b
##   tally   what close() and settle() did, for the reports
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
static func ways(reg: Dictionary, s: Dictionary, caps: RefCounted, port: RefCounted, who: String, skill: String, seen: Dictionary = {}) -> Array:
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
	for m: String in port.members(hh):
		if m == who or port.person(m).is_empty():
			continue
		var lv: float = port.skill(m, skill)
		if lv < own + float(d["mentor_gap"]):
			continue
		if not can_meet(s, caps, port, m, who, false):  # P2 4C M4
			seen["family_time"] = int(seen.get("family_time", 0)) + 1
			continue
		seen["family"] = int(seen.get("family", 0)) + 1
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
			var q := Orders.quote(s, f["id"], caps, port, def, "", Crew.capacity_peek(s, f["id"], port, cap))
			if int(q["price"]) < 0:
				continue
			if not affordable(int(q["price"]), money, port):
				seen["dear"] = int(seen.get("dear", 0)) + 1
				continue  # cannot pay a stretch of it
			if not can_meet(s, caps, port, t, who, true, Crew.fixed_room(s, f["id"], t, int(Hours.next_open(s, port)["start"]), port, cap) if Hours.on(s) else float(Crew.hours_left_peek(s, f["id"], port, cap).get(t, 0.0))):  # P2 4C M4; V3: room of that week
				seen["firm_time"] = int(seen.get("firm_time", 0)) + 1
				continue
			seen["firm"] = int(seen.get("firm", 0)) + 1
			out.append(_worth(d, {"way": "firm", "tutor": t, "firm": f["id"], "srv": def, "source": "mentor", "by": port.skill(t, skill), "price": int(q["price"])},
				own, money, trust(s, port, who, t), results(s, port, who, t)))
	return out


## P2 4C M4: can tutor and learner meet for the first session? Read only.
## The week is Hours.next_open; the tutor of a firm needs hw of D-180 room
## (tutor_room: hours_left_peek, or for a founder the hours the firm will
## get) and a free slot; a relative needs hw of everything and a slot; the
## learner hw of everything; then one common stretch of hw. The steps of
## _session without booking: book checks it all again.
static func can_meet(s: Dictionary, caps: RefCounted, port: RefCounted, tutor_id: String, who: String, firm: bool, tutor_room: float = 0.0) -> bool:
	if Hours.off or not Hours.on(s):
		return true  # no register: as before, booking decides
	var hw := float(_d(caps)["hours_week"])
	var cap := float(caps.data["hours_cap"])
	var wk := Hours.next_open(s, port)
	if wk.is_empty():
		return true
	if firm and tutor_room < hw:
		return false
	var need := {tutor_id: 0.0 if firm else hw, who: hw}
	return not Hours.find_peek(s, wk, [tutor_id, who], roundi(hw * 60.0), need, cap, port, [tutor_id] if firm else [], Hours.next_date(port)).is_empty()


## P2 4C P4: the D-180 room a founder will have for a new firm: the hours
## Manager.found gives a founder who keeps the job, min(spare, 48 - busy),
## within firm_room with no firm id (every firm counted, the new one is not
## there yet), used 0; as hours_left for the stretch.
static func founder_room(s: Dictionary, caps: RefCounted, port: RefCounted, who: String) -> float:
	var fo: Dictionary = caps.data["founding"]
	var cap := float(caps.data["hours_cap"])
	var given := minf(float(fo["spare"]), maxf(48.0 - float(port.busy(who)), 0.0))
	var room := maxf(Hours.firm_room_peek(s, who, "", cap, port), 0.0)
	return maxf(minf(given, room) * float(port.weeks()), 0.0)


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
## A price a household can pay for a stretch of weeks.
static func affordable(price: int, money: int, port: RefCounted) -> bool:
	return float(price) * port.weeks() <= money


static func choose(reg: Dictionary, s: Dictionary, caps: RefCounted, port: RefCounted, who: String, skill: String, seen: Dictionary = {}) -> Dictionary:
	var best := {}
	for o: Dictionary in ways(reg, s, caps, port, who, skill, seen):
		if best.is_empty() or float(o["worth"]) > float(best["worth"]):
			best = o
	return best


## The member of the firm best at the skill, an adult.
static func tutor(s: Dictionary, fid: String, skill: String, caps: RefCounted, port: RefCounted) -> String:
	var best := ""
	var lv := -1.0
	for who: String in Crew.ids(s, fid):
		var p: Dictionary = port.person(who)
		if p.is_empty() or who == port.player() or int(p.get("age", 0)) < int(_d(caps)["adult_age"]):
			continue
		var x: float = port.skill(who, skill)
		if x > lv:
			best = who
			lv = x
	return best


## Opens a cycle on a way from ways(). Alone needs no cycle: "".
## One tutor per skill and week: no new cycle while one is open.
static func start(s: Dictionary, caps: RefCounted, port: RefCounted, who: String, skill: String, way: Dictionary) -> String:
	if way.is_empty() or way["way"] == "self" or not active(s, who, skill).is_empty() or who == port.player() or str(way["tutor"]) == port.player():
		return ""
	var st := state(s)
	st["trust_step"] = float(_d(caps)["trust_step"])
	var id := "cyc%d" % int(st["next"])
	st["next"] = int(st["next"]) + 1
	st["cycles"][id] = {"id": id, "who": who, "skill": skill, "way": way["way"], "tutor": way["tutor"], "firm": way["firm"],
		"srv": way.get("srv", {}), "price": int(way["price"]), "source": way["source"], "by": snappedf(float(way["by"]), 0.001),
		"weeks_left": int(_d(caps)["cycle_weeks"]), "from": snappedf(port.skill(who, skill), 0.001), "h_done": 0.0, "spent": 0,
		"state": "open", "why": "", "start": port.day(), "weeks": {}}
	return id


## P2 step 4 (plan A2): the decision of a person who wants to get better at
## `skill` this year. A cycle starts only from here, and only with a firm (a
## relative stays the way of today). A cycle that ended asks once: if it
## was complete, whether to renew it (a new cycle, `renew_of`); if it was
## stopped, nothing. Refusing a renewal or being stopped pauses the skill
## until `year` changes. Returns the id of the new cycle, or "".
static func decide(reg: Dictionary, s: Dictionary, caps: RefCounted, port: RefCounted, who: String, skill: String, year: int) -> String:
	if who == port.player() or port.person(who).is_empty():
		return ""
	if not active(s, who, skill).is_empty() or int(s.get("lessons", {}).get("pause", {}).get(who, {}).get(skill, -1)) == year:
		wish_drop(s, who, skill)
		return ""
	var last := _last(s, who, skill)
	var renew := ""
	if not last.is_empty() and not last.get("decided", false):
		last["decided"] = true
		if last["state"] == "stopped":
			_pause(s, who, skill, year)
			wish_drop(s, who, skill)
			return ""
		renew = str(last["id"])
	var seen := {}
	var way := choose(reg, s, caps, port, who, skill, seen)
	if str(way.get("way", "")) != "firm":
		if renew != "":
			_pause(s, who, skill, year)
			wish_drop(s, who, skill)
		elif int(seen.get("firm", 0)) > 0 or int(seen.get("family", 0)) > 0:
			wish_drop(s, who, skill)  # an offer was there: not a need left unmet
		elif budget(s, caps, port, str(port.person(who)["account"])) <= 0:
			wish_drop(s, who, skill)  # nothing to pay with: no client of a firm
		else:
			wish_note(s, port, who, skill, "no_money" if int(seen.get("dear", 0)) > 0 else "no_offer")
		return ""
	wish_drop(s, who, skill)
	var id := start(s, caps, port, who, skill, way)
	if id != "" and renew != "":
		state(s)["cycles"][id]["renew_of"] = renew
	return id


## Step 4b: the need for a tutor nobody meets. One entry a person and
## skill: a new failed search only moves "last".
static func wish_note(s: Dictionary, port: RefCounted, who: String, skill: String, why: String) -> void:
	var w: Dictionary = (state(s).get_or_add("wish", {}) as Dictionary).get_or_add(skill, {})
	var e: Dictionary = w.get(who, {})
	if e.is_empty():
		e = {"since": port.date()}
	e["last"] = port.date()
	e["why"] = why
	w[who] = e


static func wish_drop(s: Dictionary, who: String, skill: String) -> void:
	var wish: Dictionary = s.get("lessons", {}).get("wish", {})
	if not wish.has(skill):
		return
	(wish[skill] as Dictionary).erase(who)
	if (wish[skill] as Dictionary).is_empty():
		wish.erase(skill)


## Once a week: drops what is past (`look` days without a new search), the
## people gone, and whoever no longer wants that skill this year.
static func wish_prune(s: Dictionary, port: RefCounted, wants: Dictionary, look: int) -> void:
	var wish: Dictionary = s.get("lessons", {}).get("wish", {})
	for skill: String in wish.keys():
		for who: String in (wish[skill] as Dictionary).keys():
			var e: Dictionary = wish[skill][who]
			if port.person(who).is_empty() or not wants.has(who) or str(wants[who].get("id", "")) != skill or port.date() - int(e["last"]) > look:
				wish_drop(s, who, skill)


## Open firms that could take a new learner of `skill` now: they teach it,
## have an adult tutor, and their queue leaves room (quote is not -1). The
## same checks as ways(), less those that depend on the learner.
static func serving(reg: Dictionary, s: Dictionary, caps: RefCounted, port: RefCounted, skill: String) -> int:
	var n := 0
	for f: Dictionary in reg["firms"]:
		if f["state"] != "open" or not s["firms"].has(f["id"]) or not Registry.by_orders(f):
			continue
		for def: Dictionary in Registry.services_of(reg, f):
			if def.get("need", "") != "learn" or not def["steps"].any(func(x: Dictionary) -> bool: return x["do"] == "teach" and x.get("skill", "") == skill):
				continue
			if tutor(s, f["id"], skill, caps, port) == "":
				continue
			if int(Orders.quote(s, f["id"], caps, port, def, "", Crew.capacity(s, f["id"], port, float(caps.data["hours_cap"])))["price"]) < 0:
				continue
			n += 1
			break
	return n


## Who of the wish for `skill` would be a client of `who`, at level `lv`:
## not past, not of their household, less good than them, and able to pay
## the price their firm would ask (Orders.quote_at, nothing waiting, the
## spare hours of a founder). With the register, won counts those of them
## for whom the new firm would be worth strictly more than every way they
## have now, as choose compares; without it won is clients.
## {people, clients, won, price}.
static func demand_for(s: Dictionary, caps: RefCounted, port: RefCounted, who: String, skill: String, lv: float, reg: Dictionary = {}) -> Dictionary:
	var fo: Dictionary = caps.data["founding"]
	var w: Dictionary = s.get("lessons", {}).get("wish", {}).get(skill, {})
	var look := int(fo["look_weeks"]) * 7
	var def := {"title": "Lezioni", "need": "learn", "steps": [{"do": "teach", "skill": skill}]}
	var price := int(Orders.quote_at(caps, port, def, "", [lv], 0.0, float(fo["spare"]))["price"])
	var hh := str(port.person(who).get("account", ""))
	var people := 0
	var clients := 0
	var won := 0  # P2 4C A corrected: who would choose the new firm
	var room := founder_room(s, caps, port, who)  # P2 4C P4
	var ids: Array = w.keys()
	ids.sort()
	for p: String in ids:
		if port.date() - int(w[p]["last"]) > look:
			continue
		people += 1
		var me: Dictionary = port.person(p)
		if price < 0 or p == who or me.is_empty() or str(me["account"]) == hh or port.skill(p, skill) >= lv:
			continue
		var money := budget(s, caps, port, str(me["account"]))
		if not affordable(price, money, port) or not can_meet(s, caps, port, who, p, true, room):
			continue
		clients += 1
		if not reg.is_empty():  # P2 4C variant A: only who would choose the new firm (choose: strictly more worth)
			var mine := _worth(_d(caps), {"way": "firm", "tutor": who, "firm": "", "source": "mentor", "by": lv, "price": price}, port.skill(p, skill), money, trust(s, port, p, who), results(s, port, p, who))
			var beat := true
			for o: Dictionary in ways(reg, s, caps, port, p, skill):
				beat = beat and float(mine["worth"]) > float(o["worth"])
			if not beat:
				continue
		won += 1
	return {"people": people, "clients": clients, "won": won, "price": price}


static func _last(s: Dictionary, who: String, skill: String) -> Dictionary:
	var best := {}
	for c: Dictionary in s.get("lessons", {}).get("cycles", {}).values():
		if c["who"] == who and c["skill"] == skill and (best.is_empty() or int(str(c["id"]).substr(3)) > int(str(best["id"]).substr(3))):
			best = c
	return best


static func _pause(s: Dictionary, who: String, skill: String, year: int) -> void:
	((state(s).get_or_add("pause", {}) as Dictionary).get_or_add(who, {}) as Dictionary)[skill] = year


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
					var whole := int(wk["start"]) >= int(port.date())  # V3: a week partly played may have no stretch left; the next one is tried
					if part.size() > 1:
						for c: Dictionary in part:
							if not _session(s, caps, port, wk, [c], cap) and whole:
								_no_time(s, caps, port, c, wk)
					elif whole:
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
		tutor_short = Crew.fixed_room(s, c["firm"], c["tutor"], int(wk["start"]), port, cap) < hw
	else:
		tutor_short = Hours.total_room(s, wk, c["tutor"], cap, port) < hw
	if not tutor_short:  # hours, but no stretch of them free in the week
		tutor_short = Hours.find(s, wk, [c["tutor"]], roundi(hw * 60.0), {c["tutor"]: 0.0}, cap, port, [c["tutor"]] if c["way"] == "firm" else []).is_empty()
	stop(s, c["id"], "tutor_time" if tutor_short else "no_time", port)


static func _session(s: Dictionary, caps: RefCounted, port: RefCounted, wk: Dictionary, part: Array, cap: float) -> bool:
	var hw := float(_d(caps)["hours_week"])
	var c0: Dictionary = part[0]
	var t: String = c0["tutor"]
	if c0["way"] == "firm":
		if Crew.fixed_room(s, c0["firm"], t, int(wk["start"]), port, cap) < hw:  # V3: the hours of that week, fixed and ordinary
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
	var only: Array = [t] if c0["way"] == "firm" else []  # one list for find and book
	var at := Hours.find(s, wk, hours.keys(), roundi(hw * 60.0), need, cap, port, only)
	if at.is_empty():
		return false
	var b := {"what": "lesson", "of": part.map(func(c: Dictionary) -> String: return c["id"]), "day": at["day"], "from": at["from"], "to": at["to"], "hours": hours}
	if c0["way"] == "firm":
		b["slot_only"] = only  # the tutor's hours are those given to the firm
	var id := Hours.book(s, wk, b, cap, port)
	if id == "":
		return false
	if c0["way"] == "firm":
		Crew.book_fixed(s, c0["firm"], t, hw, int(wk["start"]))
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
	var week := week_start(int(wk["start"]) + int(b["day"]))
	if studied(s, week):  # step 4, A3: its week was studied without it (no economy then): no pay, no hours
		Hours.close(s, b["id"], "cancelled_late")
		_free_tutor(s, c0, hours)
		for c: Dictionary in cycles:
			_mark(c, wk, "cancelled_late")
		var tl: Dictionary = st.get_or_add("tally", {})
		tl["late"] = int(tl.get("late", 0)) + 1
		return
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
			"hours": hours, "week": week, "by": float(c["by"]), "way": c["way"], "tutor": c["tutor"], "firm": c["firm"], "spent": share})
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


## Hours of lesson really done, waiting to be learnt when their week closes.
static func taught(s: Dictionary, who: String, skill: String, e: Dictionary) -> void:
	var t: Dictionary = (state(s)["taught"] as Dictionary).get_or_add(who, {})
	(t.get_or_add(skill, []) as Array).append(e)


## P2 step 4: the calendar week of a town date, by its Monday (date % 7 == 0).
static func week_start(date: int) -> int:
	return date - posmod(date, 7)


## A week whose study is applied: it is closed for lessons too.
static func studied(s: Dictionary, week: int) -> bool:
	var st: Dictionary = s.get("lessons", {})
	return st.has("studied_to") and week + 7 <= int(st["studied_to"])


## The one place where hours turn into skill (FASE_2_P2_PASSO4_PIANO.md, A).
## The town lived the days [from, from + days): they are counted for their
## calendar week, and every week now over is studied once, whole, then
## marked as studied. For each person and skill of a closed week: the hours
## of lessons done in that week, then the rest of the cap studied alone on
## the way of `wants` ({who: {id, way, by}}, the yearly choice). Cap of a
## week: improve_h for a whole week, less only for a week the town did not
## live whole. One call to port.learn per source a week; two ways with the
## same source are joined, at the lower level of the two who taught. Returns the calls:
## [[who, week, skill, source, hours, by]].
static func close(s: Dictionary, port: RefCounted, from: int, days: int, wants: Dictionary, improve_h: float) -> Array:
	var st := state(s)
	var dd: Dictionary = st.get_or_add("days", {})
	for d in range(from, from + days):
		var k := str(week_start(d))
		dd[k] = int(dd.get(k, 0)) + 1
	var closed: Array = []
	for k: String in dd:
		if int(k) + 7 <= from + days:
			closed.append(int(k))
	closed.sort()
	var t: Dictionary = st.get_or_add("tally", {})
	_drop_stale(st, port, t)
	var calls: Array = []
	for w: int in closed:
		var cap := improve_h * minf(float(dd[str(w)]), 7.0) / 7.0
		var who_all: Array = wants.keys()
		for who: String in st["taught"]:
			if not who in who_all:
				who_all.append(who)
		who_all.sort()
		for who: String in who_all:
			var want: Dictionary = wants.get(who, {})
			var skills: Array = []
			if not want.is_empty():
				skills.append(str(want["id"]))
			var mine: Array = st["taught"].get(who, {}).keys()
			mine.sort()
			for k: String in mine:
				if not k in skills and (st["taught"][who][k] as Array).any(func(e: Dictionary) -> bool: return int(e["week"]) == w):
					skills.append(k)
			for k: String in skills:
				calls.append_array(_study_week(st, port, who, k, w, cap, want if k == str(want.get("id", "")) else {}, t))
		st["studied_to"] = maxi(int(st.get("studied_to", w + 7)), w + 7)
		dd.erase(str(w))
		t["weeks"] = int(t.get("weeks", 0)) + 1
	return calls


## Hours that can never be learnt: of a week already studied, with no week
## (a save from before step 4), or of someone who is no longer in town.
static func _drop_stale(st: Dictionary, port: RefCounted, t: Dictionary) -> void:
	for who: String in st["taught"].keys():
		var gone: bool = port.person(who).is_empty()
		for k: String in st["taught"][who].keys():
			var keep: Array = []
			for e: Dictionary in st["taught"][who][k]:
				if not gone and e.has("week") and not (st.has("studied_to") and int(e["week"]) + 7 <= int(st["studied_to"])):
					keep.append(e)
				else:
					t["stale_h"] = snappedf(float(t.get("stale_h", 0.0)) + float(e["hours"]), 0.01)
					t["stale_n"] = int(t.get("stale_n", 0)) + 1
			if keep.is_empty():
				st["taught"][who].erase(k)
			else:
				st["taught"][who][k] = keep
		if (st["taught"][who] as Dictionary).is_empty():
			st["taught"].erase(who)


static func _study_week(st: Dictionary, port: RefCounted, who: String, skill: String, w: int, cap: float, want: Dictionary, t: Dictionary) -> Array:
	var by_source := {}
	var order: Array = []
	var keep: Array = []
	for e: Dictionary in st["taught"].get(who, {}).get(skill, []):
		if int(e["week"]) != w:
			keep.append(e)
			continue
		var k := str(e["source"])
		if not by_source.has(k):
			by_source[k] = {"hours": 0.0, "by": float(e["by"]), "e": e, "spent": 0}
			order.append(k)
		by_source[k]["hours"] = float(by_source[k]["hours"]) + float(e["hours"])
		by_source[k]["by"] = minf(float(by_source[k]["by"]), float(e["by"]))  # never above the one who taught it
		by_source[k]["spent"] = int(by_source[k]["spent"]) + int(e.get("spent", 0))
	if st["taught"].has(who):
		if keep.is_empty():
			st["taught"][who].erase(skill)
		else:
			st["taught"][who][skill] = keep
		if (st["taught"][who] as Dictionary).is_empty():
			st["taught"].erase(who)
	var calls := {}  # source -> [hours, by]
	var srcs: Array = []
	var rows: Array = []  # [row, hours, spent]
	var used := 0.0
	for k: String in order:
		var all := float(by_source[k]["hours"])
		var h := minf(all, cap - used)
		if all > h:
			t["lost_h"] = snappedf(float(t.get("lost_h", 0.0)) + all - maxf(h, 0.0), 0.01)
		if h <= 0.0:
			continue
		var e: Dictionary = by_source[k]["e"]
		calls[k] = [h, float(by_source[k]["by"])]
		srcs.append(k)
		rows.append([_row_in(st, port, who, skill, str(e["way"]), str(e["tutor"]), str(e["firm"])), h, int(by_source[k]["spent"])])
		used += h
	var lesson_h := used
	var rest := cap - used
	if not want.is_empty() and rest > 0.0:
		var k := str(want["way"])
		if calls.has(k):  # a relative and a firm, both mentor: one call, the lower level
			calls[k] = [float(calls[k][0]) + rest, minf(float(calls[k][1]), float(want["by"]))]
		else:
			calls[k] = [rest, float(want["by"])]
			srcs.append(k)
		rows.append([_row_in(st, port, who, skill, "self", "", ""), rest, 0])
		used += rest
	var out: Array = []
	for k: String in srcs:
		port.learn(who, skill, float(calls[k][0]), float(calls[k][1]), k)
		out.append([who, w, skill, k, float(calls[k][0]), float(calls[k][1])])
	for r: Array in rows:
		_wrote(r[0], port, who, skill, float(r[1]), int(r[2]))
	t["lesson_h"] = snappedf(float(t.get("lesson_h", 0.0)) + lesson_h, 0.01)
	t["self_h"] = snappedf(float(t.get("self_h", 0.0)) + used - lesson_h, 0.01)
	t["max_h"] = maxf(float(t.get("max_h", 0.0)), snappedf(used, 0.0001))
	t["calls"] = int(t.get("calls", 0)) + srcs.size()
	return out


## The open row of training for this way, or a new one; a new way for the
## tutor for the skill closes the row of the one before.
static func _row_in(st: Dictionary, port: RefCounted, who: String, skill: String, way: String, tutor_id: String, firm: String) -> Dictionary:
	var rows: Array = (st["record"] as Dictionary).get_or_add(who, [])
	for r: Dictionary in rows:
		if r["skill"] == skill and not r.has("end") and r["way"] == way and r["tutor"] == tutor_id and r["firm"] == firm:
			return r
	for r: Dictionary in rows:  # study alone runs beside a lesson; another tutor closes the old row
		if r["skill"] == skill and not r.has("end") and way != "self" and r["way"] != "self":
			r["end"] = port.day()
	var r := {"skill": skill, "way": way, "tutor": tutor_id, "firm": firm, "hours": 0.0, "from": snappedf(port.skill(who, skill), 0.001), "to": snappedf(port.skill(who, skill), 0.001), "spent": 0, "start": port.day()}
	rows.append(r)
	return r


static func _wrote(row: Dictionary, port: RefCounted, who: String, skill: String, hours: float, spent: int) -> void:
	row["hours"] = snappedf(float(row["hours"]) + hours, 0.01)
	row["to"] = snappedf(port.skill(who, skill), 0.001)
	row["spent"] = int(row["spent"]) + spent
