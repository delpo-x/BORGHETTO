extends RefCounted
## Villagers who make music or paint (D-176), by the rules of the player:
## they learn with art.gd, pay for instruments and materials, play, sell and
## show through art_desk.gd. On the person: art = {id, since}, gear = [things
## owned], easel, art_fame, heard, sold_art, painted, shown.
## Today's evening of music is estate["gig"].

const Art := preload("res://scripts/social/art.gd")
const Calendar := preload("res://scripts/simulation/calendar.gd")
const Purse := preload("res://scripts/economy/purse.gd")
const Weather := preload("res://scripts/simulation/weather.gd")
const NpcCard := preload("res://scripts/ui/npc_card.gd")
const MusicBox := preload("res://scripts/audio/music_box.gd")
const Evenings := preload("res://scripts/enterprise/evenings.gd")
const Hours := preload("res://scripts/enterprise/hours.gd")
const Crew := preload("res://scripts/enterprise/crew.gd")
const Lessons := preload("res://scripts/enterprise/lessons.gd")
const ServicesPort := preload("res://scripts/world/services_port.gd")
const BAR := "bld_bar_campanile"

var w: Node
var desk: RefCounted
var box: Node
var _heard_at := 0
var _mine := {}        # what the player is playing, heard until `until` (msec)


func _init(world: Node, art_desk: RefCounted) -> void:
	w = world
	desk = art_desk


func _roll(id: String, what: String, n: int = 10000) -> int:
	return absi(hash([int(w.population.get("seed", 0)), w.clock.day(), id, what])) % n


func name_of(p: Dictionary) -> String:
	return "%s %s" % [p["first_name"], p["surname"]]


static func is_painter(p: Dictionary) -> bool:
	return str(p.get("art", {}).get("id", "")) == "painting"


## The art someone is most cut out for: [id, talent].
func talent(p: Dictionary) -> Array:
	var best := ["", -1.0]
	for id: String in desk.art.data["instruments"].keys() + ["painting"]:
		var t: float = w._skills.predisposition(p, id)
		if id != "painting":
			t = (t + w._skills.predisposition(p, "music")) / 2.0
		if t > best[1]:
			best = [id, t]
	return best


## Hours a week they give to it.
func hours(p: Dictionary) -> float:
	var h: Array = desk.art.data["villagers"]["hours"]
	return float(h[0]) + float(h[1]) * int(p["traits"].get("ambition", 50)) / 100.0


## Every stretch of town life. Returns news about people the player knows.
func week(weeks: float) -> PackedStringArray:
	var news := PackedStringArray()
	if w.economy.is_empty():
		return news
	var c: Dictionary = desk.art.data["villagers"]
	var date := Calendar.date_of(w.clock.day())
	_settle()  # an evening nobody has seen
	var first: bool = not w._estate().has("artists")
	w.estate["artists"] = true
	var firms := _firms_today(news)  # P5 B2: the evenings of firms come first
	var gigs: Array = []
	for p: Dictionary in w.living():
		if p.get("tourist", false) or int(p["age"]) < int(c["age"]):
			continue
		w._skilled(p)
		if not p.has("art"):
			_begin(p, weeks, first, date, news)
			continue
		if _roll(p["id"], "smette") < float(c["quit"]) * 100.0 * weeks / 52.0 * (1.5 - int(p["traits"].get("ambition", 50)) / 100.0):
			Log.info("World", "arte: %s smette (%s)" % [p["id"], p["art"]["id"]])
			p.erase("art")
			continue
		var id: String = p["art"]["id"]
		if p.has("mourning_until") or w.quirk_today(p) == "sick" or not _gear(p, "obj_paintbrush" if id == "painting" else "obj_" + id):
			continue
		if id == "painting":
			_paint(p, weeks, date, news)
			continue
		_study(p, id, hours(p) * weeks)
		if int(p["age"]) >= 18 and not firms["busy"].has(p["id"]) and desk.art.playing(w._skills, p, id) >= float(desk.art.data["bar_min"]) \
				and _roll(p["id"], "suona", 100) < (float(c["gig"][0]) + float(c["gig"][1]) * int(p["traits"].get("extraversion", 50)) / 100.0) * minf(weeks, 2.0):
			gigs.append(p)
	if first:  # no town without anybody: the most gifted make up the number
		var rest: Array = w.living().filter(func(p: Dictionary) -> bool: return not p.get("tourist", false) and int(p["age"]) >= 18 and not p.has("art"))
		rest.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return talent(a)[1] > talent(b)[1])
		var n: int = w.living().filter(func(p: Dictionary) -> bool: return p.has("art")).size()
		for p: Dictionary in rest.slice(0, maxi(0, int(c["at_least"]) - n)):
			_begin(p, weeks, true, date, news, true)
	gigs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _roll(a["id"], "sera") < _roll(b["id"], "sera"))
	for i in gigs.size():
		if i == 0 and not firms["seen"]:
			_tonight(gigs[0], news, firms["there"])
		else:  # the other evenings of the week, not seen by the player
			desk.perform(gigs[i], gigs[i]["art"]["id"], _genre(gigs[i]), "bar", desk.drop_in(gigs[i], "bar", int(c["start"]), firms["there"]), int(c["start"]))
	for p: Dictionary in w.living():
		_known(p, news)
	return news


## Somebody finds out they like it. When the arts first reach a town some
## have been at it for years.
func _begin(p: Dictionary, weeks: float, first: bool, date: int, news: PackedStringArray, sure: bool = false) -> void:
	var c: Dictionary = desk.art.data["villagers"]
	var t := talent(p)
	var keen := (float(t[1]) - float(c["talent"])) / 25.0 * int(p["traits"].get("curiosity", 50)) / 50.0
	if not sure and (keen <= 0.0 or _roll(p["id"], "comincia") >= keen * 100.0 * (float(c["had"]) if first else float(c["start_year"]) * weeks / 52.0)):
		return
	p["art"] = {"id": t[0], "since": date}
	Log.info("World", "arte: %s comincia (%s), talento %d" % [p["id"], t[0], int(t[1])])
	if not first:
		_tell(p, "%s vuole imparare: %s." % [name_of(p), str(w._skills.def(t[0])["name"]).to_lower()], news)
		return
	p["gear"] = ["obj_paintbrush" if t[0] == "painting" else "obj_" + t[0]]
	var past := hours(p) * 52.0 * mini(1 + _roll(p["id"], "anni", 15), maxi(1, int(p["age"]) - 13))
	_study(p, t[0], past)


## Hours of their art: mostly practice, some on books, like the player can do.
func _study(p: Dictionary, id: String, h: float) -> void:
	var books := float(desk.art.data["villagers"]["study"])
	w._skills.learn(p, id, "read", h * books)
	if id == "painting":
		desk.art.work_on(w._skills, p, h * (1.0 - books))
	else:
		w._skills.learn(p, "music", "read", h * books * 0.5)
		desk.art.practise(w._skills, p, id, h * (1.0 - books))


func _tell(p: Dictionary, text: String, news: PackedStringArray) -> void:
	if w.knows(p["id"], "name"):
		news.append(text)


func _known(p: Dictionary, news: PackedStringArray) -> void:
	for a: String in p.get("art_fame", {}):
		if Art.fame(p, a) >= float(desk.art.data["villagers"]["known"]) and not a in p.get("art_known", []):
			p.get_or_add("art_known", []).append(a)
			Log.info("World", "arte: %s ora ha un nome (%s)" % [p["id"], a])
			news.append("In paese tutti parlano di %s: %s." % [name_of(p), "dipinge bene" if a == "painting" else "suona bene"])


## Has `item`, or buys it if the family can afford it.
func _gear(p: Dictionary, item: String) -> bool:
	if item in p.get("gear", []):
		return true
	if not _buy(p, item, float(desk.art.data["villagers"]["afford"])):
		return false
	p.get_or_add("gear", []).append(item)
	Log.info("World", "arte: %s compra %s" % [p["id"], item])
	return true


func _buy(p: Dictionary, item: String, times: float) -> bool:
	var cents: int = w._order_price(item)
	return cents > 0 and Purse.balance(w.economy, str(p["household"])) >= cents * times and w._pay_order(str(p["household"]), item, cents)


# --- painters ------------------------------------------------------------------------

## A sitting of the player stands for two hours a day: the same work here.
func _paint(p: Dictionary, weeks: float, date: int, news: PackedStringArray) -> void:
	var c: Dictionary = desk.art.data["villagers"]
	if not p.has("easel"):
		var rich := Purse.balance(w.economy, str(p["household"])) > 100 * int(w._order_price("obj_oil_paints"))
		var paint := "obj_oil_paints" if rich else "obj_tempera"
		if _buy(p, "obj_canvas", float(c["afford"])) and _buy(p, paint, 1.0):
			p["easel"] = _idea(p, paint)
	if not p.has("easel"):
		desk.art.work_on(w._skills, p, hours(p) * weeks * 0.5)  # only studies
	else:
		_study(p, "painting", hours(p) * weeks)
		p["easel"]["work"] = float(p["easel"].get("work", 0.0)) + hours(p) * weeks / 14.0
		p["easel"]["sessions"] = int(p["easel"]["work"])
		if int(p["easel"]["sessions"]) >= (4 if int(p["traits"].get("prudence", 50)) >= 45 else 3):
			desk.sign_work(p, name_of(p))
	if int(p["age"]) < 18:
		return
	var left: Array = desk.works().filter(func(a: Dictionary) -> bool: return a["owner"] == p["id"] and a["author"] == p["id"])
	if left.is_empty():
		return
	var least := int(float(c["least"]) * w._cpi())
	if left.size() >= int(desk.art.data["show"]["works"]) and date - int(p.get("shown", -1000)) >= int(c["show_days"]) and int(p["traits"].get("ambition", 50)) >= 45 \
			and Purse.balance(w.economy, str(p["household"])) >= desk.rent() * 20 and desk._pay(str(p["household"]), "comune", desk.rent(), "sala per la mostra") > 0:
		p["shown"] = date
		var s: Dictionary = desk.hold_show(p, left)
		var sold := 0
		for o: Array in s["offers"]:
			if int(o[2]) >= least and desk.sell(desk.work(o[0]), o[1], int(o[2])):
				sold += 1
		Log.info("World", "mostra di %s: visitatori %d, da fuori %d, venduti %d di %d" % [p["id"], s["guests"], s["outside"], sold, left.size()])
		_tell(p, "%s ha fatto una mostra in Municipio: %d visitatori, %d quadri venduti." % [name_of(p), int(s["guests"]) + int(s["outside"]), sold], news)
	elif (int(p["traits"].get("ambition", 50)) < 55 or w._skills.level(p, "painting") < 40.0 or left.size() > 5) and _roll(p["id"], "vende", 100) < int(c["sell"]):  # the ambitious keep them for a show
		var a: Dictionary = left[_roll(p["id"], "quale", left.size())]
		var s: Dictionary = desk.best_offer(a)
		if int(s.get("cents", 0)) >= least:
			desk.sell(a, s["id"], int(s["cents"]))


func _idea(p: Dictionary, paint: String) -> Dictionary:
	var top := func(kinds: Array) -> String:  # mostly what they like, not always the same
		var best: String = kinds[0]
		var s := -9.0
		for k: String in kinds:
			var v: float = desk.art.taste(p, k, int(w.population.get("seed", 0))) + _roll(p["id"], k, 150) / 100.0
			if v > s:
				s = v
				best = k
		return best
	var e := {"subject": top.call(desk.art.data["subjects"].keys()), "style": top.call(desk.art.data["styles"].keys()), "paint": paint, "sessions": 0}
	if e["subject"] == "portrait":
		var near: Array = w.living().filter(func(o: Dictionary) -> bool: return int(o["age"]) >= Art.MIN_AGE and o["id"] != p["id"] and not o.get("tourist", false))
		near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return desk.warmth(a["id"], p["id"]) * 100 + _roll(a["id"], "posa", 3000) > desk.warmth(b["id"], p["id"]) * 100 + _roll(b["id"], "posa", 3000))
		if near.is_empty():
			e["subject"] = "self"
		else:
			e["of"] = near[0]["id"]
			e["of_name"] = name_of(near[0])
	return e


# --- tonight's music -----------------------------------------------------------------

func _genre(p: Dictionary) -> String:
	var g: Array = desk.art.data["instruments"][p["art"]["id"]]
	return g[_roll(p["id"], "genere", g.size())]


## `there`: the audience of today's evenings of firms, who stay there (P5 B2).
func _tonight(p: Dictionary, news: PackedStringArray, there: Array = []) -> void:
	var c: Dictionary = desk.art.data["villagers"]
	var m := int(c["start"])
	var place := "street" if w.town_event.is_empty() and w.sky(m) == Weather.CLEAR and _roll(p["id"], "dove", 2) == 0 else "bar"
	w._estate()["gig"] = {"id": p["id"], "day": w.clock.day(), "start": m, "end": int(c["end"]), "place": place, "genre": _genre(p), "instrument": p["art"]["id"],
		"crowd": desk.drop_in(p, place, m, there).map(func(x: Dictionary) -> String: return x["id"]), "done": false}
	news.append(notice())


## P5 B2: the evenings of firms of today, then the bookings
## (B2_PREPARAZIONE.md, D8-D14). With the services off nothing happens, as
## before. Returns {busy: {who: true} with an evening of a firm today, kept
## from a personal one (D13); there: the people in today's audience of
## firms; seen: an evening of a firm is tonight's evening}.
func _firms_today(news: PackedStringArray, port: RefCounted = null) -> Dictionary:
	var out := {"busy": {}, "there": [], "seen": false}
	if not w._firms.services_on() or Hours.off:
		return out
	var s: Dictionary = w._firms._work()
	if s.is_empty() or not _any_show(s):
		return out
	if port == null:
		port = ServicesPort.new(w)
	var today := int(port.date())
	# P5 B2 review (V3): the evenings of today were booked earlier in the night,
	# by book_firms_today in the cycle of the services, before the firms' work
	_play_firms(s, port, today, out, news)  # the evenings of today, those just booked included
	out["busy"] = busy_on(s.get("evenings", {}).get("booked", {}), today)
	return out


## Who has an evening of a firm on `date`, booked or played: no personal
## evening for them that day (D13, rule 1). A cancelled one keeps nobody.
static func busy_on(booked: Dictionary, date: int) -> Dictionary:
	var out := {}
	for id: String in booked:
		var e: Dictionary = booked[id]
		if int(e["week"]) + int(e["day"]) == date and e["state"] in ["booked", "done"]:
			out[e["who"]] = true
	return out


## The evening of today's date, as Evenings.book takes it ({week, day, from,
## to}), if a week of the register holds it; else {}. A night of play jumps
## days_per_played_day days of calendar and live_week then runs the day it
## lands on, its evening at 19:00 included: today is the only evening of the
## calendar the game will play, the days jumped over are never played. So a
## firm books for today only, never a later date. Reads only.
static func evening_of(s: Dictionary, date: int) -> Dictionary:
	for k: String in (s.get("hours", {}).get("weeks", {}) as Dictionary):
		var start := int(s["hours"]["weeks"][k]["start"])
		if date >= start and date < start + 7:
			return {"week": start, "day": date - start, "from": Evenings.FROM, "to": Evenings.TO}
	return {}


## An evening of a firm `at` may be booked for `who` unless it falls today
## and they already played their own evening today (D13, rule 2).
static func may_book(at: Dictionary, who: String, today: int, played: Dictionary) -> bool:
	return not (int(at.get("week", 0)) + int(at.get("day", 0)) == today and played.has(who))


func _any_show(s: Dictionary) -> bool:
	if not (s.get("evenings", {}).get("booked", {}) as Dictionary).is_empty():
		return true
	for f: Dictionary in w.enterprise.get("firms", []):
		if not Evenings.skills(w.enterprise, str(f["id"])).is_empty():
			return true
	return false


## Why `p` may not perform for the firm `fid` today, "" if they may (D8-D12).
func _why(p: Dictionary, fid: String) -> String:
	var id := str(p.get("art", {}).get("id", ""))
	var level: float = desk.art.playing(w._skills, p, id) if not p.is_empty() and desk.art.data["instruments"].has(id) else 0.0
	var sick: bool = not p.is_empty() and w.quirk_today(p) == "sick"
	return Evenings.why_not(p, Evenings.skills(w.enterprise, fid), desk.art.data, level, sick)


## Today's evenings of firms, in order of booking: checked again (D14), then
## played. The first is tonight's evening, seen by the player; the others are
## played at once, as the personal ones not seen. One evening of a firm a
## day for each listener (audience).
func _play_firms(s: Dictionary, port: RefCounted, today: int, out: Dictionary, news: PackedStringArray) -> void:
	var ev: Dictionary = s.get("evenings", {}).get("booked", {})
	var ids: Array = ev.keys().filter(func(id: String) -> bool: return ev[id]["state"] == "booked" and int(ev[id]["week"]) + int(ev[id]["day"]) == today)
	if ids.is_empty():
		return
	ids.sort_custom(func(a: String, b: String) -> bool: return int(a.substr(1)) < int(b.substr(1)))
	var aud: Dictionary = ((s["evenings"] as Dictionary).get_or_add("audience", {}) as Dictionary).get_or_add(str(today), {})
	for id: String in ids:
		var e: Dictionary = ev[id]
		var p: Dictionary = w.people_by_id.get(e["who"], {})
		var why := _why(p, str(e["firm"]))
		if why == "" and w.npc_where(p, Evenings.FROM) != str(p["home"]):
			why = "away"
		if why != "":
			_firm_end(id, why, today)
			continue
		var know := _aware(p, str(e["firm"]), s)
		var crowd: Array = desk.drop_in(p, "bar", Evenings.FROM, out["there"], func(o: Dictionary) -> bool: return _listens(o, e, know, s, port))
		for o: Dictionary in crowd:
			aud[o["id"]] = id
		out["there"].append_array(crowd)
		Log.info("World", "serata d'impresa %s: %s per %s, biglietto %d, pubblico %d" % [id, e["who"], e["firm"], int(e["ticket"]), crowd.size()])
		if not out["seen"]:
			out["seen"] = true
			w._estate()["gig"] = {"id": p["id"], "day": w.clock.day(), "start": Evenings.FROM, "end": Evenings.TO, "place": "bar", "genre": _genre(p), "instrument": p["art"]["id"],
				"crowd": crowd.map(func(x: Dictionary) -> String: return x["id"]), "done": false, "booking": id}
			news.append(notice())
		else:
			desk.perform(p, p["art"]["id"], _genre(p), "bar", crowd, Evenings.FROM)
			_firm_end(id, "", today)


## The end of an evening of a firm: played ("") or called off, with the
## reason in the log. Each booking ends once.
func _firm_end(id: String, why: String, today: int) -> void:
	var s: Dictionary = w._firms._work()
	if why == "":
		Evenings.done(s, id)
	elif Evenings.cancel(s, id, today):
		Log.info("World", "serata d'impresa %s annullata: %s" % [id, why])


## Who knows of an evening (section 3.4, criteria 1 and 2): a direct link
## with the performer or a member of the firm, or the family of such a one.
func _aware(p: Dictionary, fid: String, s: Dictionary) -> Dictionary:
	var members: Array = [p["id"]] + Crew.ids(s, fid)
	var direct := {}
	var families := {}
	for o: Dictionary in w.living():
		for m: String in members:
			if o["id"] != m and w.links.has(w.NpcInteractions.key(o["id"], m)):
				direct[o["id"]] = true
				if str(o.get("household", "")) != "":
					families[str(o["household"])] = true
				break
	return {"direct": direct, "families": families}


## One more listener of an evening of a firm: they know of it (criteria 1,
## 2, or 3: their day takes them to the bar for half an hour from 8 to 19),
## the ticket fits their family's budget, no lesson of theirs that evening.
func _listens(o: Dictionary, e: Dictionary, know: Dictionary, s: Dictionary, port: RefCounted) -> bool:
	if not knows_of(o, know, func(m: int) -> String: return w.routine_where(o, m, w.clock.day())):
		return false
	if not Lessons.affordable(int(e["ticket"]), Lessons.budget(s, w._firms.caps, port, str(o.get("household", ""))), port):
		return false
	var wk := Hours.week_of(s, int(e["week"]))
	return wk.is_empty() or not (wk["slots"].get(o["id"], {}) as Dictionary).has("%d:%d" % [int(e["day"]), Hours.EVENING])


## Section 3.4: criterion 1 or 2 from `know`, else criterion 3 by `where_at`
## (minute -> place), one level only.
static func knows_of(o: Dictionary, know: Dictionary, where_at: Callable) -> bool:
	if know["direct"].has(o["id"]) or know["families"].has(str(o.get("household", "_"))):
		return true
	for m in range(480, 1140, 30):
		if str(where_at.call(m)) == BAR:
			return true
	return false


func _has_evening(s: Dictionary, who: String) -> bool:
	var ev: Dictionary = s.get("evenings", {}).get("booked", {})
	for id: String in ev:
		if ev[id]["who"] == who and ev[id]["state"] == "booked":
			return true
	return false


## P5 B2 review (V3): the bookings of today's evenings of firms, called by
## enterprise_desk in the night's cycle of the services, after the lessons
## and before the firms' ordinary work, so that an evening is a fixed booking
## of the week. Nobody has played their own evening yet: rule 2 holds by the
## order. With the services off nothing happens.
func book_firms_today(port: RefCounted = null) -> void:
	if not w._firms.services_on() or Hours.off:
		return
	var s: Dictionary = w._firms._work()
	if s.is_empty() or not _any_show(s):
		return
	if port == null:
		port = ServicesPort.new(w)
	_book_firms(s, port, int(port.date()), {})


## Each member who may perform and has no evening waiting gets the evening of
## today, if the open register holds today and it fits; never a later date
## (see evening_of). The player is left out: their music is their own.
func _book_firms(s: Dictionary, port: RefCounted, today: int, played: Dictionary) -> void:
	var at := evening_of(s, int(port.date()))
	if at.is_empty():
		return
	var cap := float(w._firms.caps.data["hours_cap"])
	var like := int(desk.art.data["tips"]["like"])
	for f: Dictionary in w.enterprise.get("firms", []):
		var fid := str(f["id"])
		if Evenings.skills(w.enterprise, fid).is_empty():
			continue
		var ok := func(who: String, _sk: Array) -> bool: return who != w.PLAYER_ID and _why(w.people_by_id.get(who, {}), fid) == ""
		for who: String in Evenings.performers(w.enterprise, s, fid, port, ok):
			if _has_evening(s, who):
				continue
			if not may_book(at, who, today, played):
				continue
			var id := Evenings.book(w.enterprise, s, fid, who, at, like, cap, port)
			if id != "":
				Log.info("World", "serata d'impresa prenotata %s: %s per %s, data %d" % [id, who, fid, int(at["week"]) + int(at["day"])])


func gig() -> Dictionary:
	var g: Variant = w.estate.get("gig", {})
	return g if typeof(g) == TYPE_DICTIONARY and g.has("crowd") and int(g["day"]) == w.clock.day() and w.people_by_id.has(g["id"]) else {}


func notice() -> String:
	var g := gig()
	if g.is_empty():
		return ""
	return "Oggi %s, dalle %d:%02d, suona %s: %s." % ["in piazza" if g["place"] == "street" else "al bar", int(g["start"]) / 60, int(g["start"]) % 60, name_of(w.people_by_id[g["id"]]),
		str(desk.art.data["genres"][g["genre"]]["label"]).to_lower()]


func _is_on(g: Dictionary, minute: int) -> bool:
	return not g.is_empty() and minute >= int(g["start"]) and minute < int(g["end"])


## Where tonight's music takes `id`, "" if it does not.
func where(id: String, minute: int) -> String:
	var g := gig()
	if not _is_on(g, minute) or (id != g["id"] and not id in g["crowd"]):
		return ""
	return _place(g)


func _place(g: Dictionary) -> String:
	return str(w._town.data["place"]) if g["place"] == "street" else BAR


## The money and the applause, once, for who is really there.
func _settle() -> void:
	var g: Variant = w.estate.get("gig", {})
	if typeof(g) != TYPE_DICTIONARY or not g.has("crowd") or g["done"]:
		return
	g["done"] = true
	var p: Dictionary = w.people_by_id.get(g["id"], {})
	if p.is_empty() or not w.Lifecycle.is_alive(p) or int(g["day"]) != w.clock.day() or w.npc_where(p, int(g["start"])) != _place(g):
		if g.has("booking"):  # P5 B2, A11: the performer of a firm is not there
			_firm_end(str(g["booking"]), "dead" if p.is_empty() or not w.Lifecycle.is_alive(p) else "away", Calendar.date_of(w.clock.day()))
		return
	var there: Array = w.living().filter(func(o: Dictionary) -> bool: return o["id"] != p["id"] and w.npc_where(o, int(g["start"])) == _place(g))
	g["quality"] = desk.perform(p, g["instrument"], g["genre"], g["place"], there, int(g["start"]))["quality"]
	if g.has("booking"):
		_firm_end(str(g["booking"]), "", Calendar.date_of(w.clock.day()))


## Every frame, and every quarter of an hour when time runs.
func tick() -> void:
	var g := gig()
	if not g.is_empty() and not g["done"] and w.clock.minute_of_day() >= int(g["start"]):
		_settle()
	var now := Time.get_ticks_msec()
	if now - _heard_at < 300 or w._transitioning or w.current_zone == null:
		return
	_heard_at = now
	if box == null:
		box = MusicBox.new()
		w.add_child(box)
	box.set_sources(_sounds(g, now))


## The player's own music, for a few seconds.
func play_mine(instrument: String, genre: String, quality: float, seconds: float) -> void:
	_mine = {"id": "player", "instrument": instrument, "genre": genre, "quality": quality, "db": -4.0, "until": Time.get_ticks_msec() + int(seconds * 1000.0)}


func _sounds(g: Dictionary, now: int) -> Array:
	var out: Array = []
	if int(_mine.get("until", 0)) > now:
		out.append(_mine)
	var m: int = w.clock.minute_of_day()
	for id: String in w._views:
		var v: Node2D = w._views[id]
		if not is_instance_valid(v) or not w.people_by_id.has(id):
			continue
		var p: Dictionary = w.people_by_id[id]
		var s := {}
		if _is_on(g, m) and id == g["id"] and g.has("quality") and v.visible and not v.is_walking():
			s = {"instrument": g["instrument"], "genre": g["genre"], "quality": g["quality"]}
		elif not w.visit.is_empty() and p.has("art") and not is_painter(p) and "obj_" + str(p["art"]["id"]) in p.get("gear", []) and m >= 1020 and m < 1200:
			s = {"instrument": p["art"]["id"], "genre": _genre(p), "quality": desk.art.playing(w._skills, p, p["art"]["id"])}  # practising at home
		_hold(v, str(s.get("instrument", "")))
		if s.is_empty():
			continue
		s["id"] = id
		s["db"] = -5.0 - (1.6 * (w._cell_of(v) - w.player_cell()).length() if w.current_zone.kind == "exterior" else 0.0)
		if s["db"] > -30.0:
			out.append(s)
	return out


## The instrument in the hands of who plays.
func _hold(v: Node2D, instrument: String) -> void:
	var s: Sprite2D = v.get_node_or_null("instrument")
	if s != null and s.get_meta("id") != instrument:
		v.remove_child(s)
		s.queue_free()
		s = null
	var path := "res://assets/sprites/furniture/item_%s.png" % instrument
	if s == null and instrument != "" and ResourceLoader.exists(path):
		s = Sprite2D.new()
		s.name = "instrument"
		s.set_meta("id", instrument)
		s.texture = load(path)
		s.scale = Vector2.ONE * 18.0 / s.texture.get_width()
		s.position = Vector2(0, 2)
		v.add_child(s)


# --- talking about it ----------------------------------------------------------------

func topic(p: Dictionary) -> Dictionary:
	if not p.has("art") or w._on_call != "":
		return {}
	return {"id": "art", "label": "Parliamo dei tuoi quadri" if is_painter(p) else "Parliamo della tua musica", "keywords": []}


func talk(p: Dictionary) -> void:
	if not p.has("art"):
		return
	var id: String = p["art"]["id"]
	var title := NpcCard.title_of(p, w.knows(p["id"], "name"))
	var thing: String = str(w._skills.def(id)["name"]).to_lower()
	if not ("obj_paintbrush" if id == "painting" else "obj_" + id) in p.get("gear", []):
		w._hud.dialogue_panel.add_line(title, "Mi piacerebbe cominciare (%s), ma per ora costa troppo." % thing, false)
		return
	var l: float = w._skills.level(p, id)
	w._hud.dialogue_panel.add_line(title, "%s: %s" % [str(w._skills.def(id)["name"]), "sono agli inizi." if l < 20.0 else "me la cavo, ma ho da imparare." if l < 45.0 else "ci lavoro da anni, e si sente." if l < 70.0 else "è la cosa che mi riesce meglio."], false)
	var options: Array = []
	var g := gig()
	if _is_on(g, w.clock.minute_of_day()) and g["id"] == p["id"]:
		options.append({"id": "tip:" + p["id"], "label": "Lascia una mancia\n%s" % Purse.money(tip_cents())})
	if int(p["age"]) >= 18:
		for a: Dictionary in desk.works():
			if a["owner"] == p["id"] and a["author"] == p["id"] and options.size() < 12:
				options.append({"id": "buy:" + a["id"], "label": "%s\n%s" % [desk.art.describe(a), Purse.money(price(a))], "texture": desk.Picture.texture(a, desk.art.data["lights"])})
	if not options.is_empty():
		w._ask("art", title, "Vuoi comprare?" if is_painter(p) else "", options)


func tip_cents() -> int:
	return int(float(desk.art.data["tips"]["love"]) * w._cpi() / 50.0) * 50


## What the painter wants from the player: what the town would give today.
func price(a: Dictionary) -> int:
	return maxi(int(desk.best_offer(a).get("cents", 0)), int(float(desk.art.data["villagers"]["least"]) * w._cpi() / 100.0) * 100)


func buy(a: Dictionary) -> void:
	var p: Dictionary = w.people_by_id.get(a.get("owner", ""), {})
	if p.is_empty():
		return
	var cents := price(a)
	if w._charge(str(p["household"]), cents, "quadro"):
		desk.hand_over(a, w.PLAYER_ID, cents)
		w.save_world()
		w._hud.dialogue_panel.add_line("Gioco", "Hai comprato \"%s\" per %s. È tra i tuoi quadri." % [a["title"], Purse.money(cents)], true)


func tip(id: String) -> void:
	var g := gig()
	if _is_on(g, w.clock.minute_of_day()) and g["id"] == id and not g.get("tipped", false) and w._charge(str(w.people_by_id[id]["household"]), tip_cents(), "mancia"):
		g["tipped"] = true
		w._hud.dialogue_panel.add_line(NpcCard.title_of(w.people_by_id[id], w.knows(id, "name")), "Grazie!", false)
