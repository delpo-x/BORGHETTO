extends RefCounted
## P5, block B1: the evenings of firms (P5A_PROPOSTA_TECNICA.md, rev. 3;
## P5_PIANO_TECNICO.md, rev. 4). Pure: the town comes from the port. A firm
## that offers a service of the need "leisure" with a step "entertain" can
## book an evening of one of its members: 19:00 to 20:30, in the evening
## slot of the register of hours, with the hours given to the firm, as a
## tutor of a firm does for a lesson (slot_only, Crew.book).
## B1 finds, books and cancels. Who may really perform is decided by
## why_not (B2), through the caller's `ok`, and checked again on the evening.
## B2 adds the end of an evening: done, or missed when its week is over
## (settle). The game calls this module from artists.gd and
## enterprise_desk.gd, with the services on.
## State in s["evenings"]:
##   booked    {booking id: {firm, who, week, day, ticket, state, on}}
##             state: booked, then cancelled, done or missed, once;
##             on: the date it was booked
##   audience  {date: {person: booking id}}: one evening of a firm a day
##             for each person in the audience

const Registry := preload("res://scripts/enterprise/registry.gd")
const Hours := preload("res://scripts/enterprise/hours.gd")
const Crew := preload("res://scripts/enterprise/crew.gd")

const FROM := 1140  # 19:00
const TO := 1230  # 20:30
const MINUTES := 90
const HOURS := 1.5
const SLOT := Hours.EVENING
const ADULT := 18


## The skills of the "entertain" steps of the firm's leisure services, if it
## is open; [] if it is closed, unknown or offers none.
static func skills(reg: Dictionary, fid: String) -> Array:
	var f := Registry.firm(reg, fid)
	if f.is_empty() or f["state"] != "open":
		return []
	var out: Array = []
	for def: Dictionary in Registry.services_of(reg, f):
		if def.get("need", "") != "leisure":
			continue
		for st: Dictionary in def["steps"]:
			if st["do"] == "entertain" and not str(st.get("skill", "")) in out:
				out.append(str(st.get("skill", "")))
	return out


## Members of the firm who could perform: alive, adult, and accepted by
## `ok(who, skills)`, where skills are those of skills(). [] if the firm
## offers no entertainment.
static func performers(reg: Dictionary, s: Dictionary, fid: String, port: RefCounted, ok: Callable) -> Array:
	var sk := skills(reg, fid)
	if sk.is_empty() or not s.get("firms", {}).has(fid):
		return []
	var out: Array = []
	for who: String in Crew.ids(s, fid):
		if _person_ok(port, who) and bool(ok.call(who, sk.duplicate())):
			out.append(who)
	return out


## The first free evening of the open week for `who`, from today: {week,
## day, from, to}, always 19:00 to 20:30; {} if none. Writes nothing.
static func propose(reg: Dictionary, s: Dictionary, fid: String, who: String, cap: float, port: RefCounted) -> Dictionary:
	if not _member_ok(reg, s, fid, who, port) or not Hours.on(s):
		return {}
	var wk := Hours.week_of(s, port.date())
	if wk.is_empty() or not _hours_ok(s, fid, who, cap, port, int(wk["start"])):
		return {}
	var first := maxi(0, int(port.date()) - int(wk["start"]))
	for day in range(first, 7):
		if _fits(s, wk, who, day, cap, port):
			return {"week": int(wk["start"]), "day": day, "from": FROM, "to": TO}
	return {}


## Books the evening `at` (as propose gives it) and fixes the ticket once:
## round(like * cpi / 10) * 10 cents, `like` given by the caller. All or
## nothing: the booking id, or "" having written nothing.
static func book(reg: Dictionary, s: Dictionary, fid: String, who: String, at: Dictionary, like: int, cap: float, port: RefCounted) -> String:
	if not _member_ok(reg, s, fid, who, port) or not Hours.on(s):
		return ""
	if int(at.get("from", -1)) != FROM or int(at.get("to", -1)) != TO:
		return ""
	var wk: Dictionary = s["hours"]["weeks"].get(str(int(at.get("week", -1))), {})
	var day := int(at.get("day", -1))
	if wk.is_empty() or day < 0 or day > 6 or int(wk["start"]) + day < int(port.date()):
		return ""
	if not _hours_ok(s, fid, who, cap, port, int(wk["start"])) or not _fits(s, wk, who, day, cap, port):
		return ""
	Hours.person(s, wk, who, port)  # the fixed evenings of art and phase 1 placed first, as find does
	var id := Hours.book(s, wk, {"what": "evening", "of": fid, "day": day, "from": FROM, "to": TO, "hours": {who: HOURS}, "slot_only": [who]}, cap, port)
	if id == "":
		return ""
	Crew.book_fixed(s, fid, who, HOURS, int(wk["start"]))
	var ev: Dictionary = s.get_or_add("evenings", {"booked": {}, "audience": {}})
	(ev.get_or_add("booked", {}) as Dictionary)[id] = {"firm": fid, "who": who, "week": int(wk["start"]), "day": day, "ticket": ticket(like, port), "state": "booked", "on": int(port.date())}
	return id


## A booked evening called off: the slot and the firm's hours go back, no
## money moves. False if it is not booked (twice gives back nothing).
## `today` (B2): the firm's hours go back only on the date it was booked; a
## later day the firm's week has started again (Manager.week clears "used"),
## so giving them back then would take them from the new week. -1: always.
static func cancel(s: Dictionary, id: String, today: int = -1) -> bool:
	return _end(s, id, "cancelled", today)


## The evening was played: the slot and the hours stay spent.
static func done(s: Dictionary, id: String) -> bool:
	return _end(s, id, "done", -1)


## B3: the evening of a firm `who` has on `date` in `state` ("booked": still
## to play), "" if none. One a day at most (busy_on, D13). Reads only.
static func booked_on(s: Dictionary, who: String, date: int, state: String = "booked") -> String:
	var ev: Dictionary = s.get("evenings", {}).get("booked", {})
	for id: String in ev:
		var e: Dictionary = ev[id]
		if e["who"] == who and e["state"] == state and int(e["week"]) + int(e["day"]) == date:
			return id
	return ""


## B3 (A2, P2): the evening `id` is played: it becomes done, once, and only
## then may its money move. The firm's account, its ticket and the booking;
## {} if it was not booked (done, cancelled, missed: never paid again).
static func play(reg: Dictionary, s: Dictionary, id: String) -> Dictionary:
	var e: Dictionary = s.get("evenings", {}).get("booked", {}).get(id, {})
	if e.is_empty() or not done(s, id):
		return {}
	return {"id": id, "firm": e["firm"], "account": str(Registry.firm(reg, e["firm"]).get("account", "")), "ticket": int(e["ticket"])}


## B3 (A1, P2): money really paid to the firm for an evening, written down for
## the firm's next week (Manager.week reads and clears evenings_in). A firm
## closed meanwhile has no book: its cash went to its owners at closing (P3).
static func earn(s: Dictionary, fid: String, cents: int) -> void:
	if cents > 0 and s.get("firms", {}).has(fid):
		s["firms"][fid]["evenings_in"] = int(s["firms"][fid].get("evenings_in", 0)) + cents


## B2 (A3, A11, A14): every evening still booked in a week that is over is
## missed, its slot given back, no money; the audience of those weeks goes.
## Each booking ends once: a second call changes nothing.
static func settle(s: Dictionary, port: RefCounted) -> void:
	if Hours.off or not s.has("evenings"):
		return
	var over: Array = Hours.ended(s, port)
	for wk: Dictionary in over:
		var ids: Array = (wk["books"] as Dictionary).keys()
		ids.sort_custom(func(a: String, b: String) -> bool: return int(a.substr(1)) < int(b.substr(1)))
		for id: String in ids:
			var b: Dictionary = wk["books"][id]
			if b["what"] == "evening" and b["state"] == "booked":
				_end(s, id, "missed", int(port.date()))
	var aud: Dictionary = s["evenings"].get("audience", {})
	for d: String in aud.keys():
		for wk: Dictionary in over:
			if int(d) >= int(wk["start"]) and int(d) < int(wk["start"]) + 7:
				aud.erase(d)
				break


static func _end(s: Dictionary, id: String, state: String, today: int) -> bool:
	var e: Dictionary = s.get("evenings", {}).get("booked", {}).get(id, {})
	if e.is_empty() or e["state"] != "booked":
		return false
	if not Hours.close(s, id, state):
		return false
	if state != "done" and (today < 0 or today == int(e.get("on", today))):
		Crew.unbook_fixed(s, e["firm"], e["who"], HOURS, int(e["week"]))  # V3: a later day it stays in the week's fixed hours
	e["state"] = state
	return true


## Why `p` may not perform an evening for a firm offering `skills`, or "" if
## they may (B2, decisions D8-D12 of B2_PREPARAZIONE.md). `p` is the villager
## as the town keeps them, `art` the data of the arts as Art keeps them, `level` their
## Art.playing on their own instrument and `sick` today's illness, both worked
## out by the caller. The first reason, always in this order: dead, minor,
## no_rule (only music has a show), no_art, painter, no_gear (read, never
## bought), level (under bar_min), mourning, sick.
static func why_not(p: Dictionary, skills: Array, art: Dictionary, level: float, sick: bool) -> String:
	if p.is_empty() or p.get("deceased", false):
		return "dead"
	if int(p.get("age", 0)) < ADULT:
		return "minor"
	if not "music" in skills:
		return "no_rule"
	var id := str(p.get("art", {}).get("id", ""))
	if id == "":
		return "no_art"
	if id == "painting":
		return "painter"
	if not (art.get("instruments", {}) as Dictionary).has(id):
		return "no_art"  # an art the town no longer knows
	if not "obj_" + id in p.get("gear", []):
		return "no_gear"
	if level < float(art.get("bar_min", 0)):
		return "level"
	if p.has("mourning_until"):
		return "mourning"
	if sick:
		return "sick"
	return ""


## Cents of a ticket: `like` before prices, times the prices of the town.
static func ticket(like: int, port: RefCounted) -> int:
	return roundi(float(like) * float(port.cpi()) / 10.0) * 10


static func _person_ok(port: RefCounted, who: String) -> bool:
	var p: Dictionary = port.person(who)
	return not p.is_empty() and int(p.get("age", 0)) >= ADULT


static func _member_ok(reg: Dictionary, s: Dictionary, fid: String, who: String, port: RefCounted) -> bool:
	return not skills(reg, fid).is_empty() and s.get("firms", {}).has(fid) and Crew.has(s, fid, who) and _person_ok(port, who)


## P5 B2 review (V3): the 1.5 hours come from the weekly hours of the
## calendar week of the evening, shared with lessons and ordinary work:
## admitted if fixed + ordinary + 1.5 <= H of that week (Crew.fixed_room).
static func _hours_ok(s: Dictionary, fid: String, who: String, cap: float, port: RefCounted, ws: int) -> bool:
	return Crew.fixed_room(s, fid, who, ws, port, cap) >= HOURS


## On a temporary copy of the week (as Hours.find_peek): the fixed evenings
## of `who` placed, then room for the hours and the evening slot free.
static func _fits(s: Dictionary, wk: Dictionary, who: String, day: int, cap: float, port: RefCounted) -> bool:
	var tw := {"start": wk["start"], "load": {}, "slots": {}, "books": {}, "unplaced": {}}
	if (wk["load"] as Dictionary).has(who):
		tw["load"][who] = (wk["load"][who] as Dictionary).duplicate()
	if (wk["slots"] as Dictionary).has(who):
		tw["slots"][who] = (wk["slots"][who] as Dictionary).duplicate()
	var ts := {"firms": s.get("firms", {}), "hours": {"next": 1, "upto": -1, "weeks": {}}}
	Hours.person(ts, tw, who, port)
	if Hours.total_room(ts, tw, who, cap, port) < HOURS:
		return false
	return Hours.slot_of(FROM) == SLOT and Hours.can(tw, who, day, FROM, TO, port)
