extends RefCounted
## P2, step 2: the register of people's hours, week by week of the calendar
## (FASE_2_P2_PROPOSTA.md, «Precisazioni tecniche» and the step 2 plan).
## It keeps two things apart:
##   load  - hours of the week, by item: "busy" (job, school and phase 1 together,
##           as port.busy gives them), "p1" (the phase 1 part of busy), "art",
##           "firm:<id>" (hours given to a firm of D-180), "lessons";
##   slots - where in the week a timed booking sits: day of the week and slot.
## Three different readings, never mixed:
##   firm_room  - the capacity of D-180, the formula it always had;
##   total_room - everything counted, art and lessons too;
##   can        - free by the routine and no booking in that slot.
## D-180 has no hours of the clock: its firms are in the load only, so the
## register cannot show that a lesson never falls in an hour of firm work.
## Pure: what it needs of the world comes from the port.

const SLOTS := [[480, 780], [780, 900], [900, 1140], [1140, 1380]]  # 8-13, 13-15, 15-19, 19-23
const STEP := 30
const EVENING := 3
const FIXED_MAX := 240  # minutes a fixed booking takes in one evening

## Tests only: the register switched off, D-180 back on its own numbers.
static var off := false


static func on(s: Dictionary) -> bool:
	return not off and s.has("hours") and not (s["hours"]["weeks"] as Dictionary).is_empty()


static func ensure(s: Dictionary) -> Dictionary:
	return s.get_or_add("hours", {"next": 1, "upto": -1, "weeks": {}})


## P5 B2 review (V3): the weeks of the register are calendar weeks, on a
## fixed grid (their Monday, date % 7 == 0), so every date is in one week
## only, whatever the span of the stretch. A week also keeps, by firm and
## member, the hours of fixed bookings (lessons, evenings) and of ordinary
## work given to it: "fixed" and "ord" {fid: {who: hours}}.
static func grid(date: int) -> int:
	return date - posmod(date, 7)


## Days the stretch of this turn covers, from today.
static func span_days(port: RefCounted) -> int:
	return maxi(1, roundi(float(port.weeks()) * 7.0))


## The date of the next turn: where the stretch of this turn ends.
static func next_date(port: RefCounted) -> int:
	return int(port.date()) + span_days(port)


static func _new_week(ws: int) -> Dictionary:
	return {"start": ws, "load": {}, "slots": {}, "books": {}, "unplaced": {}, "fixed": {}, "ord": {}}


## Opens every calendar week the stretch of this turn touches, once, and
## drops the weeks that are over. A register of an older version (weeks
## from the date of each turn, which could overlap) is moved on the grid
## first (to_grid).
static func advance(s: Dictionary, port: RefCounted) -> void:
	if off:
		return
	var h := ensure(s)
	to_grid(s, port)
	var start: int = port.date()
	for k: String in (h["weeks"] as Dictionary).keys():
		if int(h["weeks"][k]["start"]) + 7 <= start:
			h["weeks"].erase(k)
	var ws := grid(start)
	while ws < start + span_days(port):
		if not (h["weeks"] as Dictionary).has(str(ws)):
			h["weeks"][str(ws)] = _new_week(ws)
		h["upto"] = maxi(int(h["upto"]), ws)
		ws += 7


## P2 4C M3: the week that will hold the first session of a cycle decided
## now. A cycle decided in this turn is booked by Lessons.book in the next
## turn, after Hours.advance: the first open week then is the calendar week
## of the date of the next turn. The week from the register if there is
## one, else a temporary one of the same form, never stored.
static func next_open(s: Dictionary, port: RefCounted) -> Dictionary:
	var h: Dictionary = s.get("hours", {"upto": -1, "weeks": {}})
	var first := grid(next_date(port))
	if (h["weeks"] as Dictionary).has(str(first)):
		return h["weeks"][str(first)]
	return _new_week(first)


## The weeks the stretch of this turn touches: {week start: [days of the
## stretch in it, days of it not yet played]}.
static func touched(port: RefCounted) -> Dictionary:
	var t: int = port.date()
	var out := {}
	for date in range(t, t + span_days(port)):
		var ws := grid(date)
		if not out.has(ws):
			out[ws] = [0, ws + 7 - maxi(t, ws)]
		out[ws][0] = int(out[ws][0]) + 1
	return out


static func _of(s: Dictionary, ws: int, what: String, fid: String, who: String) -> float:
	var wk: Dictionary = s.get("hours", {}).get("weeks", {}).get(str(ws), {})
	return float(wk.get(what, {}).get(fid, {}).get(who, 0.0))


## Hours of fixed bookings of firm `fid` for `who` in the week `ws`.
static func fixed_of(s: Dictionary, ws: int, fid: String, who: String) -> float:
	return _of(s, ws, "fixed", fid, who)


## Hours of ordinary work of firm `fid` given by `who` to the week `ws`.
static func ord_of(s: Dictionary, ws: int, fid: String, who: String) -> float:
	return _of(s, ws, "ord", fid, who)


## Adds (or takes, with hours < 0) hours to "fixed" or "ord" of a week that
## is open; never below 0. False if the week is not open.
static func add_to(s: Dictionary, ws: int, what: String, fid: String, who: String, hours: float) -> bool:
	var wk: Dictionary = s.get("hours", {}).get("weeks", {}).get(str(ws), {})
	if wk.is_empty():
		return false
	var m: Dictionary = (wk.get_or_add(what, {}) as Dictionary).get_or_add(fid, {})
	m[who] = snappedf(maxf(float(m.get(who, 0.0)) + hours, 0.0), 0.01)
	return true


## Splits `x` hours among weeks in proportion to their quotas `q` {ws:
## hours}, in hundredths of an hour, by largest remainder: each week gets at
## most its quota and the parts add up to x exactly (x <= the sum of q).
## Ties go to the earlier week. Hours above the sum of the quotas, if any,
## go to the last week, so that no hour is lost.
static func split(q: Dictionary, x: float) -> Dictionary:
	var ws: Array = q.keys()
	ws.sort_custom(func(a: Variant, b: Variant) -> bool: return int(a) < int(b))
	var cents := {}
	var total := 0
	for w: Variant in ws:
		cents[w] = maxi(floori(float(q[w]) * 100.0 + 0.0001), 0)
		total += int(cents[w])
	var xc := maxi(roundi(x * 100.0), 0)
	var over := maxi(xc - total, 0)
	xc -= over
	var out := {}
	var rest: Array = []
	var given := 0
	for w: Variant in ws:
		var a := (xc * int(cents[w])) / total if total > 0 else 0
		out[w] = a
		given += a
		rest.append([(xc * int(cents[w])) % total if total > 0 else 0, w])
	rest.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and int(a[1]) < int(b[1])))
	var r := xc - given
	for e: Array in rest:
		if r <= 0:
			break
		if int(out[e[1]]) < int(cents[e[1]]):
			out[e[1]] = int(out[e[1]]) + 1
			r -= 1
	if over > 0 and not ws.is_empty():
		out[ws[-1]] = int(out[ws[-1]]) + over
	for w: Variant in ws:
		out[w] = int(out[w]) / 100.0
	return out


## A register of an older version moved on the grid, once: each booking
## goes to the calendar week of its date, with its slot; the evenings and
## the sessions of lessons follow it; the fixed evenings of art and phase 1
## are placed again when a person's load is made in the new week. Weeks
## already on the grid are left as they are. Idempotent.
static func to_grid(s: Dictionary, port: RefCounted) -> void:
	var h: Dictionary = s.get("hours", {})
	var old: Array = (h.get("weeks", {}) as Dictionary).values().filter(func(w: Dictionary) -> bool: return posmod(int(w["start"]), 7) != 0)
	if old.is_empty():
		return
	old.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["start"]) < int(b["start"]))
	for w: Dictionary in old:
		h["weeks"].erase(str(w["start"]))
	var ev: Dictionary = s.get("evenings", {}).get("booked", {})
	var cycles: Dictionary = s.get("lessons", {}).get("cycles", {})
	for w: Dictionary in old:
		var ids: Array = (w["books"] as Dictionary).keys()
		ids.sort_custom(func(a: String, b: String) -> bool: return int(a.substr(1)) < int(b.substr(1)))
		for id: String in ids:
			var b: Dictionary = w["books"][id]
			if str(b["what"]).begins_with("fixed_"):
				continue  # placed again with the person's load
			var date := int(w["start"]) + int(b["day"])
			var ws := grid(date)
			if not (h["weeks"] as Dictionary).has(str(ws)):
				h["weeks"][str(ws)] = _new_week(ws)
			h["upto"] = maxi(int(h["upto"]), ws)
			var nw: Dictionary = h["weeks"][str(ws)]
			var old_key := "%d:%d" % [int(b["day"]), slot_of(int(b["from"]))]
			b["day"] = date - ws
			var key := "%d:%d" % [int(b["day"]), slot_of(int(b["from"]))]
			nw["books"][id] = b
			for who: String in b["hours"]:
				if str(w["slots"].get(who, {}).get(old_key, "")) == id and not (nw["slots"].get(who, {}) as Dictionary).has(key):
					(nw["slots"].get_or_add(who, {}) as Dictionary)[key] = id
			if ev.has(id):
				ev[id]["week"] = ws
				ev[id]["day"] = date - ws
			if b["what"] == "lesson":
				for cid: String in b["of"]:
					var cw: Dictionary = cycles.get(cid, {}).get("weeks", {})
					if cw.has(str(w["start"])) and str(cw[str(w["start"])].get("book", "")) == id:
						var rec: Variant = cw[str(w["start"])]
						cw.erase(str(w["start"]))
						cw[str(ws) if not cw.has(str(ws)) else "%d:%s" % [ws, id]] = rec
	for w: Dictionary in old:  # the hours of lessons into the load of the new weeks
		for id: String in w["books"]:
			var b: Dictionary = w["books"][id]
			if str(b["what"]).begins_with("fixed_") or str(b["item"]) == "" or not b["state"] in ["booked", "done"]:
				continue
			var nw := _week_with(h, id)  # "day" is already the day of the new week
			for who: String in b["hours"]:
				if who in b.get("slot_only", []):
					continue
				var l := person(s, nw, who, port)
				l[b["item"]] = snappedf(float(l[b["item"]]) + float(b["hours"][who]), 0.01)


static func _week_with(h: Dictionary, id: String) -> Dictionary:
	for k: String in h["weeks"]:
		if (h["weeks"][k]["books"] as Dictionary).has(id):
			return h["weeks"][k]
	return {}


## P2 4C M2: find without writing anything. It runs find on a temporary
## week holding copies of the load and slots of the people asked only, with
## a temporary counter of ids: what find writes (fixed slots of someone not
## yet in the week) stays there and is dropped. Same answer as find.
static func find_peek(s: Dictionary, wk: Dictionary, people: Array, minutes: int, hours: Dictionary, cap: float, port: RefCounted, slot_only: Array = [], not_before: int = -1) -> Dictionary:
	var tw := {"start": wk["start"], "load": {}, "slots": {}, "books": {}, "unplaced": {}}
	for who: String in people:
		if (wk["load"] as Dictionary).has(who):
			tw["load"][who] = (wk["load"][who] as Dictionary).duplicate()
		if (wk["slots"] as Dictionary).has(who):
			tw["slots"][who] = (wk["slots"][who] as Dictionary).duplicate()
	var ts := {"firms": s.get("firms", {}), "hours": {"next": 1, "upto": -1, "weeks": {}}}
	return find(ts, tw, people, minutes, hours, cap, port, slot_only, not_before)


## The open weeks that are over by today, oldest first: their bookings can
## be settled before advance() drops them.
static func ended(s: Dictionary, port: RefCounted) -> Array:
	var today: int = port.date()
	return weeks(s).filter(func(w: Dictionary) -> bool: return int(w["start"]) + 7 <= today)


## The open week holding `date`, else the first open one; {} if none.
static func week_of(s: Dictionary, date: int) -> Dictionary:
	var first := {}
	for k: String in s.get("hours", {}).get("weeks", {}):
		var w: Dictionary = s["hours"]["weeks"][k]
		if date >= int(w["start"]) and date < int(w["start"]) + 7:
			return w
		if first.is_empty() or int(w["start"]) < int(first["start"]):
			first = w
	return first


static func weeks(s: Dictionary) -> Array:
	var out: Array = s.get("hours", {}).get("weeks", {}).values()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["start"]) < int(b["start"]))
	return out


## A person's load in a week; made the first time, with the fixed bookings of
## phase 1 and art placed in their evenings.
static func person(s: Dictionary, wk: Dictionary, who: String, port: RefCounted) -> Dictionary:
	if wk["load"].has(who):
		return wk["load"][who]
	var busy: float = port.busy(who)
	var l := {"busy": busy, "p1": float(port.p1_hours(who)), "art": float(port.art_hours(who)), "lessons": 0.0}
	wk["load"][who] = l
	_place_fixed(s, wk, who, "fixed_p1", float(l["p1"]), port)
	_place_fixed(s, wk, who, "fixed_art", float(l["art"]), port)
	return l


## The capacity of D-180 for `who` in firm `fid`: hours_cap less job, school,
## phase 1 and the other firms, as it always was. Art and lessons do not
## count. The load is written from the same numbers D-180 reads, then read.
static func firm_room(s: Dictionary, who: String, fid: String, cap: float, port: RefCounted) -> float:
	var wk := week_of(s, port.date())
	var l := person(s, wk, who, port)
	l["busy"] = float(port.busy(who))
	l["p1"] = float(port.p1_hours(who))
	_sync_firms(s, l, who)
	var others := 0.0
	for f: String in s["firms"]:
		if f != fid and l.has("firm:" + f):
			others += float(l["firm:" + f])
	return cap - float(l["busy"]) - others


## P2 4C M2: firm_room without writing anything: the same number, read
## from the port and the crews, never from the load.
static func firm_room_peek(s: Dictionary, who: String, fid: String, cap: float, port: RefCounted) -> float:
	var others := 0.0
	for f: String in s["firms"]:
		if f == fid:
			continue
		for c: Dictionary in s["firms"][f]["crew"]:
			if c["who"] == who:
				others += float(c["hours"])
	return cap - float(port.busy(who)) - others


static func _sync_firms(s: Dictionary, l: Dictionary, who: String) -> void:
	for k: String in l.keys():
		if k.begins_with("firm:"):
			l.erase(k)
	for f: String in s["firms"]:
		for c: Dictionary in s["firms"][f]["crew"]:
			if c["who"] == who:
				l["firm:" + f] = float(l.get("firm:" + f, 0.0)) + float(c["hours"])


## Everything counted: what is left of `cap` this week.
static func total_room(s: Dictionary, wk: Dictionary, who: String, cap: float, port: RefCounted) -> float:
	var l := person(s, wk, who, port)
	_sync_firms(s, l, who)
	var h := float(l["busy"]) + float(l["art"]) + float(l["lessons"])
	for k: String in l:
		if k.begins_with("firm:"):
			h += float(l[k])
	return cap - h


static func slot_of(from: int) -> int:
	for i in SLOTS.size():
		if from >= int(SLOTS[i][0]) and from < int(SLOTS[i][1]):
			return i
	return -1


## Free by the routine for the whole stretch, inside one slot, and nothing
## else of theirs in that slot. `day` 0..6 of the week.
static func can(wk: Dictionary, who: String, day: int, from: int, to: int, port: RefCounted) -> bool:
	var i := slot_of(from)
	if i < 0 or to <= from or to > int(SLOTS[i][1]):
		return false
	if wk["slots"].get(who, {}).has("%d:%d" % [day, i]):
		return false
	return port.free_for(who, int(wk["start"]) + day, from, to)


## The first stretch of `minutes` in which all of `people` are free, day by
## day, slot by slot, from the start of the slot in steps of half an hour.
## {day, slot, from, to}; {} if none. Only days from `not_before` (a date;
## -1: today), as a calendar week can be partly played already.
static func find(s: Dictionary, wk: Dictionary, people: Array, minutes: int, hours: Dictionary, cap: float, port: RefCounted, slot_only: Array = [], not_before: int = -1) -> Dictionary:
	var first := maxi(0, (int(port.date()) if not_before < 0 else not_before) - int(wk["start"]))
	for who: String in people:
		if who in slot_only:  # P2 4C M1: as book, the hours are those given to the firm; the fixed slots are placed
			person(s, wk, who, port)
			continue
		if total_room(s, wk, who, cap, port) < float(hours.get(who, 0.0)):
			return {}
	for day in range(first, 7):
		for i in SLOTS.size():
			var from := int(SLOTS[i][0])
			while from + minutes <= int(SLOTS[i][1]):
				if people.all(func(who: String) -> bool: return can(wk, who, day, from, from + minutes, port)):
					return {"day": day, "slot": i, "from": from, "to": from + minutes}
				from += STEP
	return {}


## All or nothing: every person is checked, then everything is written.
## `b`: {what, of, day, from, to, hours {who: hours}}; the people are the keys
## of hours, so a tutor of a group is there once. `slot_only` (optional):
## people whose hours are already in the load elsewhere, as a tutor's are in
## the hours given to the firm; they take the slot only. Returns the id, ""
## if anyone cannot.
static func book(s: Dictionary, wk: Dictionary, b: Dictionary, cap: float, port: RefCounted) -> String:
	var people: Array = (b["hours"] as Dictionary).keys()
	if people.is_empty():
		return ""
	for who: String in people:
		if not can(wk, who, int(b["day"]), int(b["from"]), int(b["to"]), port):
			return ""
		if not who in b.get("slot_only", []) and total_room(s, wk, who, cap, port) < float(b["hours"][who]):
			return ""
	return _write(s, wk, b, "lessons")


static func _write(s: Dictionary, wk: Dictionary, b: Dictionary, item: String) -> String:
	var h := ensure(s)
	var id := "b%d" % int(h["next"])
	h["next"] = int(h["next"]) + 1
	var key := "%d:%d" % [int(b["day"]), slot_of(int(b["from"]))]
	for who: String in b["hours"]:
		(wk["slots"].get_or_add(who, {}) as Dictionary)[key] = id
		if item != "" and not who in b.get("slot_only", []):
			var l: Dictionary = wk["load"][who]
			l[item] = snappedf(float(l[item]) + float(b["hours"][who]), 0.01)
	var rec := b.duplicate(true)
	rec["id"] = id
	rec["state"] = "booked"
	rec["item"] = item
	wk["books"][id] = rec
	return id


## Frees the slots and the hours: "cancelled" or "missed". "done" keeps the
## hours as used and frees nothing else.
static func close(s: Dictionary, id: String, state: String) -> bool:
	for wk: Dictionary in weeks(s):
		if not wk["books"].has(id):
			continue
		var b: Dictionary = wk["books"][id]
		if b["state"] != "booked":
			return false
		b["state"] = state
		if state == "done":
			return true
		var key := "%d:%d" % [int(b["day"]), slot_of(int(b["from"]))]
		for who: String in b["hours"]:
			_free(wk, b, who, key)
		return true
	return false


## One person leaves a booking that stays for the others: their slot and
## their hours go back. The booking keeps its state.
static func release(s: Dictionary, id: String, who: String) -> bool:
	for wk: Dictionary in weeks(s):
		var b: Dictionary = wk["books"].get(id, {})
		if b.is_empty() or b["state"] != "booked" or not (b["hours"] as Dictionary).has(who):
			continue
		_free(wk, b, who, "%d:%d" % [int(b["day"]), slot_of(int(b["from"]))])
		b["hours"].erase(who)
		return true
	return false


static func _free(wk: Dictionary, b: Dictionary, who: String, key: String) -> void:
	var mine: Dictionary = wk["slots"].get(who, {})
	if str(mine.get(key, "")) == str(b["id"]):
		mine.erase(key)
	if str(b["item"]) != "" and not who in b.get("slot_only", []):
		var l: Dictionary = wk["load"][who]
		l[b["item"]] = snappedf(float(l[b["item"]]) - float(b["hours"][who]), 0.01)


## A booking and the week that holds it; {} if none.
static func booking(s: Dictionary, id: String) -> Dictionary:
	for wk: Dictionary in weeks(s):
		if wk["books"].has(id):
			return {"week": wk, "b": wk["books"][id]}
	return {}


## Phase 1 first, then art: evenings Monday to Sunday, up to 4 hours an
## evening from 19:00 as long as the person is at home (in the game, until
## 22); then the day slots of Saturday and Sunday; what is
## left is unplaced, still in the load, never turned into free time.
## These hours are already in the load, so placing them adds nothing to it.
static func _place_fixed(s: Dictionary, wk: Dictionary, who: String, what: String, hours: float, port: RefCounted) -> void:
	var left := roundi(hours * 60.0)
	if left <= 0:
		return
	var tries: Array = []
	for wd in 7:  # weekday 0 Monday .. 6 Sunday (Calendar: date % 7 == 6 is Sunday)
		tries.append([posmod(wd - int(wk["start"]), 7), EVENING, FIXED_MAX])
	for wd in [5, 6]:
		for i in 3:
			tries.append([posmod(wd - int(wk["start"]), 7), i, int(SLOTS[i][1]) - int(SLOTS[i][0])])
	for t: Array in tries:
		if left <= 0:
			break
		var from := int(SLOTS[t[1]][0])
		var size := mini(left, int(t[2]))
		while size > 0 and not can(wk, who, int(t[0]), from, from + size, port):
			size -= STEP  # the longest stretch free from the start of the slot
		if size <= 0:
			continue
		_write(s, wk, {"what": what, "of": who, "day": t[0], "from": from, "to": from + size, "hours": {who: snappedf(size / 60.0, 0.01)}}, "")
		left -= size
	if left > 0:
		(wk["unplaced"].get_or_add(who, {}) as Dictionary)[what] = snappedf(left / 60.0, 0.01)
