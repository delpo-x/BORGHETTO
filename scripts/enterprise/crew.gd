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


## Hours each member can still give this week: {who: hours}.
static func hours_left(s: Dictionary, fid: String, port: RefCounted, cap: float) -> Dictionary:
	var out := {}
	var used: Dictionary = s["firms"][fid].get("used", {})
	for c: Dictionary in members(s, fid):
		if port.person(c["who"]).is_empty():
			continue
		var room := maxf(_room(s, fid, c["who"], port, cap), 0.0)
		out[c["who"]] = maxf(minf(float(c["hours"]), room) * float(port.weeks()) - float(used.get(c["who"], 0.0)), 0.0)
	return out


## P2 4C M2: hours_left without writing anything in the register.
static func hours_left_peek(s: Dictionary, fid: String, port: RefCounted, cap: float) -> Dictionary:
	var out := {}
	var used: Dictionary = s["firms"][fid].get("used", {})
	for c: Dictionary in members(s, fid):
		if port.person(c["who"]).is_empty():
			continue
		var r: float = Hours.firm_room_peek(s, c["who"], fid, cap, port) if Hours.on(s) else cap - port.busy(c["who"]) - _elsewhere(s, fid, c["who"])
		var room := maxf(r, 0.0)
		out[c["who"]] = maxf(minf(float(c["hours"]), room) * float(port.weeks()) - float(used.get(c["who"], 0.0)), 0.0)
	return out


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
