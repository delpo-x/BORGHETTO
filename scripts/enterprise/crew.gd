extends RefCounted
## People of a service firm (FASE_2_SERVIZI.md §6): who works how many hours
## a week, on which steps, and who is taken on when the work grows. An entry:
##   {who, role "owner" | "helper" | "apprentice", hours (a week)}
## Nobody works more than hours_cap a week in all, their other job counted.
## Skills come from the steps done, not from a job's name. Pure.

const Hours := preload("res://scripts/enterprise/hours.gd")


static func members(s: Dictionary, fid: String) -> Array:
	return s["firms"][fid]["crew"]


static func ids(s: Dictionary, fid: String) -> Array:
	return members(s, fid).map(func(c: Dictionary) -> String: return c["who"])


static func has(s: Dictionary, fid: String, who: String) -> bool:
	return ids(s, fid).has(who)


## Hours of ordinary work each member can still give in this stretch:
## {who: hours}. P5 B2 review (V3), with the register on: the weekly hours
## H = min(hours, room) are one limit for each calendar week, shared by the
## fixed bookings (lessons, evenings: "fixed" of the week) and the ordinary
## work ("ord" of the week). The quota of a week for this stretch is what is
## left of it, max(H - fixed - ord, 0), times the days of the stretch in it
## over the days of it not yet played (quota). Ordinary work of the stretch
## is "used" less "fixed" of the firm: fixed hours are in "used" too, as the
## hours the member is busy, but never paid as wages nor taken from the
## quota. Without the register: as before, H times the weeks of the stretch.
static func hours_left(s: Dictionary, fid: String, port: RefCounted, cap: float) -> Dictionary:
	return _left(s, fid, port, cap, false)


## P2 4C M2: hours_left without writing anything in the register.
static func hours_left_peek(s: Dictionary, fid: String, port: RefCounted, cap: float) -> Dictionary:
	return _left(s, fid, port, cap, true)


static func _left(s: Dictionary, fid: String, port: RefCounted, cap: float, peek: bool) -> Dictionary:
	var out := {}
	var d: Dictionary = s["firms"][fid]
	var used: Dictionary = d.get("used", {})
	var fixed: Dictionary = d.get("fixed", {})
	for c: Dictionary in members(s, fid):
		var who: String = c["who"]
		if port.person(who).is_empty():
			continue
		var h := _weekly(s, fid, c, port, cap, peek)
		var q := h * float(port.weeks())
		if Hours.on(s):
			q = 0.0
			var qs := _quota_of(s, fid, who, h, port, peek)
			for ws: Variant in qs:
				q += float(qs[ws])
		out[who] = maxf(q - (float(used.get(who, 0.0)) - float(fixed.get(who, 0.0))), 0.0)
	return out


## H: the hours a week of a member for this firm, within the room of D-180.
static func _weekly(s: Dictionary, fid: String, c: Dictionary, port: RefCounted, cap: float, peek: bool) -> float:
	var r: float
	if peek:
		r = Hours.firm_room_peek(s, c["who"], fid, cap, port) if Hours.on(s) else cap - port.busy(c["who"]) - _elsewhere(s, fid, c["who"])
	else:
		r = _room(s, fid, c["who"], port, cap)
	return minf(float(c["hours"]), maxf(r, 0.0))


## The quotas of the weeks of this stretch {week start: hours}, kept for
## the stretch (s.firms[fid].quota) the first time hours_left asks after the
## fixed bookings, so that the ordinary work is given to the weeks with the
## same numbers it was allowed by. Manager.reset clears them.
static func _quota_of(s: Dictionary, fid: String, who: String, h: float, port: RefCounted, peek: bool) -> Dictionary:
	var kept: Dictionary = s["firms"][fid].get("quota", {})
	if kept.has(who):
		return kept[who]
	var q := quota(s, fid, who, h, port)
	if not peek:
		(s["firms"][fid].get_or_add("quota", {}) as Dictionary)[who] = q
	return q


## The quota of each week the stretch touches: floor of max(H - fixed - ord,
## 0) * days in it / days of it left, in hundredths of an hour.
static func quota(s: Dictionary, fid: String, who: String, h: float, port: RefCounted) -> Dictionary:
	var out := {}
	var t := Hours.touched(port)
	for ws: int in t:
		var r := maxf(h - Hours.fixed_of(s, ws, fid, who) - Hours.ord_of(s, ws, fid, who), 0.0)
		var rc := floori(r * 100.0 + 0.0001)
		out[str(ws)] = ((rc * int(t[ws][0])) / int(t[ws][1])) / 100.0
	return out


## P5 B2 review (V3): hours a member can still give to a fixed booking in
## the calendar week `ws`: H - fixed - ord of that week. Fixed bookings are
## decided before the ordinary work of the night, which is then 0 here.
## Never below 0. Writes nothing.
static func fixed_room(s: Dictionary, fid: String, who: String, ws: int, port: RefCounted, cap: float) -> float:
	if not s.get("firms", {}).has(fid):
		return 0.0
	for c: Dictionary in members(s, fid):
		if c["who"] == who:
			var h := _weekly(s, fid, c, port, cap, true)
			return maxf(h - Hours.fixed_of(s, ws, fid, who) - Hours.ord_of(s, ws, fid, who), 0.0)
	return 0.0


## A fixed booking of `hours` for a member in the week `ws`: busy in "used",
## counted in "fixed" of the stretch and of the week.
static func book_fixed(s: Dictionary, fid: String, who: String, hours: float, ws: int) -> void:
	book(s, fid, who, hours)
	var f: Dictionary = s["firms"][fid].get_or_add("fixed", {})
	f[who] = snappedf(float(f.get(who, 0.0)) + hours, 0.01)
	Hours.add_to(s, ws, "fixed", fid, who, hours)


## A fixed booking called off on the night it was booked: everything back.
static func unbook_fixed(s: Dictionary, fid: String, who: String, hours: float, ws: int) -> void:
	unbook(s, fid, who, hours)
	var f: Dictionary = s["firms"].get(fid, {}).get("fixed", {})
	if f.has(who):
		f[who] = snappedf(maxf(0.0, float(f[who]) - hours), 0.01)
	Hours.add_to(s, ws, "fixed", fid, who, -hours)


## At the end of the firms' work of a stretch: the ordinary hours of each
## member ("used" less "fixed") given to the weeks of the stretch in
## proportion to their quotas (Hours.split). Once a stretch.
static func record(s: Dictionary, fid: String, port: RefCounted, cap: float) -> void:
	var d: Dictionary = s["firms"].get(fid, {})
	if d.is_empty() or d.get("recorded", false) or not Hours.on(s):
		return
	d["recorded"] = true
	var fixed: Dictionary = d.get("fixed", {})
	for who: String in d.get("used", {}):
		var x := snappedf(float(d["used"][who]) - float(fixed.get(who, 0.0)), 0.01)
		if x <= 0.0:
			continue
		var q: Dictionary = d.get("quota", {}).get(who, {})
		if q.is_empty():
			var h := 0.0
			for c: Dictionary in members(s, fid):
				if c["who"] == who:
					h = _weekly(s, fid, c, port, cap, true)
			q = quota(s, fid, who, h, port)
		var parts := Hours.split(q, x)
		for ws: Variant in parts:
			if float(parts[ws]) > 0.0:
				Hours.add_to(s, int(ws), "ord", fid, who, float(parts[ws]))


## A new stretch for the firm: nothing used, booked or recorded yet.
static func reset(s: Dictionary, fid: String) -> void:
	var d: Dictionary = s["firms"][fid]
	d["used"] = {}
	d["fixed"] = {}
	d["quota"] = {}
	d["recorded"] = false


## Hours a week left of the cap for this firm: from the register of hours
## when there is one (P2 step 2), else as before. The two give the same
## number: the register reads the same busy and the same crews.
static func _room(s: Dictionary, fid: String, who: String, port: RefCounted, cap: float) -> float:
	if Hours.on(s):
		return Hours.firm_room(s, who, fid, cap, port)
	return cap - port.busy(who) - _elsewhere(s, fid, who)


## Hours the person gives to other service firms.
static func _elsewhere(s: Dictionary, fid: String, who: String) -> float:
	var h := 0.0
	for f: String in s["firms"]:
		if f != fid:
			for c: Dictionary in s["firms"][f]["crew"]:
				if c["who"] == who:
					h += float(c["hours"])
	return h


static func capacity(s: Dictionary, fid: String, port: RefCounted, cap: float) -> float:
	var h := 0.0
	var all := hours_left(s, fid, port, cap)
	for who: String in all:
		h += float(all[who])
	return h


## P2 4C: capacity without writing anything (the same number).
static func capacity_peek(s: Dictionary, fid: String, port: RefCounted, cap: float) -> float:
	var h := 0.0
	var all := hours_left_peek(s, fid, port, cap)
	for who: String in all:
		h += float(all[who])
	return h


## Who does a step with `skill`: the best with hours left, {who, level, rate}.
## An apprentice (under `floor_level`) works only next to someone above it.
static func pick(s: Dictionary, fid: String, port: RefCounted, skill: String, left: Dictionary, floor_level: float, apprentice: float) -> Dictionary:
	var best := {}
	var top := 0.0
	for who: String in left:
		var lv: float = port.skill(who, skill) if skill != "" else 50.0
		top = maxf(top, lv)
		if float(left[who]) > 0.0 and (best.is_empty() or lv > float(best["level"]) or (lv == float(best["level"]) and who < str(best["who"]))):
			best = {"who": who, "level": lv, "rate": 1.0}
	if best.is_empty():
		return {}
	if float(best["level"]) < floor_level:
		if top < floor_level:
			return {}
		best["rate"] = apprentice
	return best


static func book(s: Dictionary, fid: String, who: String, hours: float) -> void:
	var used: Dictionary = s["firms"][fid].get_or_add("used", {})
	used[who] = snappedf(float(used.get(who, 0.0)) + hours, 0.01)



## Gives back hours booked and never worked (P2: a lesson that did not happen).
static func unbook(s: Dictionary, fid: String, who: String, hours: float) -> void:
	var used: Dictionary = s["firms"].get(fid, {}).get("used", {})
	if used.has(who):
		used[who] = snappedf(maxf(0.0, float(used[who]) - hours), 0.01)


## Takes someone on for `need` hours of `skill`: a helper who knows it, or an
## apprentice if the crew has someone good enough to teach. {} if nobody.
static func hire(s: Dictionary, fid: String, port: RefCounted, skill: String, need: float, cap: float, floor_level: float) -> Dictionary:
	var mentor_here := ids(s, fid).any(func(w: String) -> bool: return port.skill(w, skill) >= floor_level)
	for who: String in port.candidates(skill):
		if has(s, fid, who) or port.person(who).is_empty() or int(port.person(who).get("age", 0)) < 18:
			continue
		var room: float = _room(s, fid, who, port, cap)
		if room < 4.0:
			continue
		var lv: float = port.skill(who, skill)
		if lv < floor_level and not mentor_here:
			continue
		var c := {"who": who, "role": "helper" if lv >= floor_level else "apprentice", "hours": snappedf(clampf(need, 4.0, minf(room, 24.0)), 0.5), "since": port.day()}
		members(s, fid).append(c)
		return c
	return {}


## Helpers without work for weeks leave; owners stay.
static func release(s: Dictionary, fid: String) -> Array:
	var gone: Array = []
	var crew := members(s, fid)
	for i in range(crew.size() - 1, -1, -1):
		if crew[i]["role"] != "owner":
			gone.append(crew[i]["who"])
			crew.remove_at(i)
	return gone
