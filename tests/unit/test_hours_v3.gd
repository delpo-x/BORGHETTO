extends "res://tests/framework/test_case.gd"
## P5 B2 review, V3: the register of hours on a fixed grid of calendar weeks,
## the weekly hours of a member shared by fixed bookings (lessons, evenings)
## and ordinary work, the fixed bookings decided first, the ordinary hours of
## a night given to its weeks by largest remainder, wages on ordinary hours
## only, and the migration of a register of an older version.

const Caps := preload("res://scripts/enterprise/capabilities.gd")
const Drive := preload("res://tests/support/services_drive.gd")
const Services := preload("res://scripts/enterprise/services.gd")
const Lessons := preload("res://scripts/enterprise/lessons.gd")
const Hours := preload("res://scripts/enterprise/hours.gd")
const Crew := preload("res://scripts/enterprise/crew.gd")
const Manager := preload("res://scripts/enterprise/manager.gd")
const Evenings := preload("res://scripts/enterprise/evenings.gd")
const Stock := preload("res://scripts/enterprise/stock.gd")

const CAP := 48.0
const SPANS := [1, 7, 14, 30, 60]

## A town whose stretch is `span` days, as Calendar.weeks() gives it.
class SpanTown extends "res://tests/support/fake_town.gd":
	var span := 7
	func weeks() -> float:
		return float(span) / 7.0


var town: RefCounted
var s: Dictionary


func before_each() -> void:
	Hours.off = false
	town = SpanTown.new(4, 3)
	town.now = 0
	s = Stock.empty()


func after_each() -> void:
	Hours.off = false


## One member "a" of the firm "f1", `hours` a week, nothing else to do.
func _firm(hours: float = 10.0) -> void:
	town.people["a"] = {"account": "hh_00", "age": 40, "skills": {}, "busy": 0.0, "fame": 50.0}
	s["firms"]["f1"] = {"crew": [{"who": "a", "role": "helper", "hours": hours}], "used": {}}


## One night as Services.week runs it for one firm: the stretch opened, the
## firm reset, the fixed bookings first, then the ordinary work (all it may,
## or `take`), then the ordinary hours given to their weeks. Returns the
## ordinary hours done.
func _night(fixed: float = 0.0, take: float = -1.0) -> float:
	Hours.advance(s, town)
	Crew.reset(s, "f1")
	if fixed > 0.0:
		Crew.book_fixed(s, "f1", "a", fixed, Hours.grid(town.date()))
	var left := float(Crew.hours_left(s, "f1", town, CAP).get("a", 0.0))
	var x := left if take < 0.0 else minf(take, left)
	Crew.book(s, "f1", "a", x)
	Crew.record(s, "f1", town, CAP)
	return x


func _starts() -> Array:
	var out: Array = Hours.weeks(s).map(func(w: Dictionary) -> int: return int(w["start"]))
	out.sort()
	return out


## The grid: every open week starts on a Monday, they follow one another,
## the stretch is covered and no date is in two weeks, at every span.
func test_grid_at_every_span() -> void:
	for span: int in SPANS:
		s = Stock.empty()
		town.span = span
		town.now = 3
		Hours.advance(s, town)
		var st := _starts()
		assert_eq(int(st[0]), 0, "span %d: la settimana di oggi, dal suo lunedì" % span)
		for i in st.size():
			assert_eq(posmod(int(st[i]), 7), 0, "span %d: sulla griglia" % span)
			if i > 0:
				assert_eq(int(st[i]) - int(st[i - 1]), 7, "span %d: una dopo l'altra, mai sovrapposte" % span)
		assert_eq(int(st[-1]), Hours.grid(3 + span - 1), "span %d: fino all'ultimo giorno del tratto" % span)
		town.now = 3 + span
		Hours.advance(s, town)
		var st2 := _starts()
		assert_eq(int(st2[0]), Hours.grid(3 + span), "span %d: le settimane finite se ne vanno" % span)
		var seen := {}
		for w: int in st2:
			for d in 7:
				assert_false(seen.has(w + d), "span %d: data %d in una sola settimana" % [span, w + d])
				seen[w + d] = true


## Nights at every span from a date in the middle of a week, the member
## working all they may: never more than the weekly hours in any week, and
## every week the run covers whole gets exactly its weekly hours, in
## hundredths, whatever the span and however the weeks are cut by nights.
func test_whole_weeks_get_their_hours_at_every_span() -> void:
	for span: int in SPANS:
		s = Stock.empty()
		_firm(10.0)
		town.span = span
		town.now = 3
		var got := {}
		while town.now < 3 + 112:
			_night()
			for w: Dictionary in Hours.weeks(s):
				var ws := int(w["start"])
				var u := Hours.fixed_of(s, ws, "f1", "a") + Hours.ord_of(s, ws, "f1", "a")
				assert_true(u <= 10.0 + 0.001, "span %d: settimana %d entro 10 h (%.2f)" % [span, ws, u])
				got[ws] = Hours.ord_of(s, ws, "f1", "a")
			town.now += span
		for ws: int in got:
			if ws >= 7 and ws + 7 <= 3 + 112:
				assert_true(absf(float(got[ws]) - 10.0) < 0.001, "span %d: settimana %d intera, 10 h (%.2f)" % [span, ws, float(got[ws])])


## A night across two weeks, the first partly played: quotas by the days of
## each week in the stretch over the days of it left, the ordinary hours of
## the night split by largest remainder, the next night the rest.
func test_night_across_weeks_partly_played() -> void:
	_firm(10.0)
	town.span = 7
	town.now = 3  # days 3..9: four of week 0 (all it has left), three of week 7
	Hours.advance(s, town)
	Crew.reset(s, "f1")
	assert_eq(Crew.hours_left_peek(s, "f1", town, CAP).get("a"), 10.0 + 4.28, "10 della settimana 0, 3/7 di 10 della 7, per difetto")
	assert_eq(_night(0.0, 7.0), 7.0, "7 ore ordinarie")
	assert_eq([Hours.ord_of(s, 0, "f1", "a"), Hours.ord_of(s, 7, "f1", "a")], [4.9, 2.1], "700 × 1000/1428 = 490 r 280, 700 × 428/1428 = 209 r 1148: l'unità resta alla 7")
	town.now = 10  # days 10..16: what is left of week 7, three of week 14
	Hours.advance(s, town)
	Crew.reset(s, "f1")  # a new night: the quotas of the stretch are worked out again
	assert_eq(Crew.hours_left_peek(s, "f1", town, CAP).get("a"), 7.9 + 4.28, "10 − 2.10 della 7, 3/7 della 14")


## Hours.split: the parts add up to x, each within its quota, ties to the
## earlier week; the extreme case of the numeric check (0.99 and 0.01).
func test_split_largest_remainder() -> void:
	assert_eq(Hours.split({0: 0.99, 7: 0.01}, 0.5), {0: 0.5, 7: 0.0}, "50 × 99/100 = 49 r 50, 50 × 1/100 = 0 r 50: pari, alla prima")
	assert_eq(Hours.split({"14": 1.0, "7": 1.0}, 1.01), {"14": 0.5, "7": 0.51}, "chiavi salvate come testo, ordinate come numeri")
	var q := {0: 1.43, 7: 1.43, 14: 1.42, 21: 1.43, 28: 1.43, 35: 1.42, 42: 1.43, 49: 1.43, 56: 0.57}
	var p := Hours.split(q, 7.77)
	var sum := 0
	for w: int in p:
		assert_true(float(p[w]) <= float(q[w]) + 0.0001, "settimana %d entro la sua quota" % w)
		sum += roundi(float(p[w]) * 100.0)
	assert_eq(sum, 777, "la somma è proprio x")


## Fixed bookings before ordinary work: a lesson of 3 h of the week leaves
## the rest of it to the ordinary work of the stretch, never more.
func test_fixed_first_then_ordinary() -> void:
	_firm(10.0)
	town.span = 1
	town.now = 3  # one day of week 0, four days of it left
	assert_eq(_night(3.0), 1.75, "(10 − 3) × 1/4")
	assert_eq(Hours.fixed_of(s, 0, "f1", "a"), 3.0, "la lezione nelle ore fisse della settimana")
	assert_eq(Crew.fixed_room(s, "f1", "a", 0, town, CAP), 10.0 - 3.0 - 1.75, "altre fisse: quello che resta")
	assert_eq(s["firms"]["f1"]["used"]["a"], 4.75, "occupato: fisse e ordinarie")
	assert_eq(s["firms"]["f1"]["fixed"]["a"], 3.0, "di cui fisse")


## An evening refused when fixed + ordinary + 1.5 > H of its week, at span 1
## too: the 1.5 hours come from the week, not from a day's slice of it.
func test_evening_room_from_the_week_at_span_1() -> void:
	_firm(10.0)
	town.span = 1
	town.now = 0
	Hours.advance(s, town)
	assert_true(Crew.fixed_room(s, "f1", "a", 0, town, CAP) >= Evenings.HOURS, "10 h della settimana: c'è posto, anche a span 1")
	Crew.book_fixed(s, "f1", "a", 8.6, 0)
	assert_false(Crew.fixed_room(s, "f1", "a", 0, town, CAP) >= Evenings.HOURS, "8.6 già fisse: 1.4 < 1.5, rifiutata")


## Same night: a booking called off gives everything back. Later night: it
## stays in the week's fixed hours, nothing given back, nothing taken from
## the new stretch.
func test_cancel_same_night_and_later() -> void:
	_firm(10.0)
	town.span = 1
	town.now = 1
	Hours.advance(s, town)
	Crew.reset(s, "f1")
	var id := _evening(2)
	assert_eq(Hours.fixed_of(s, 0, "f1", "a"), 1.5, "prenotata: 1.5 fisse")
	assert_true(Evenings.cancel(s, id, 1), "annullata la sera stessa")
	assert_eq([Hours.fixed_of(s, 0, "f1", "a"), s["firms"]["f1"]["used"]["a"], s["firms"]["f1"]["fixed"]["a"]], [0.0, 0.0, 0.0], "tutto restituito")
	var id2 := _evening(3)
	town.now = 2
	Hours.advance(s, town)
	Crew.reset(s, "f1")
	assert_true(Evenings.cancel(s, id2, 2), "annullata il giorno dopo")
	assert_eq(Hours.fixed_of(s, 0, "f1", "a"), 1.5, "resta nelle fisse della settimana")
	assert_eq([float(s["firms"]["f1"]["used"].get("a", 0.0)), float(s["firms"]["f1"]["fixed"].get("a", 0.0))], [0.0, 0.0], "il tratto nuovo non perde niente")


## An evening of "a" for f1 on `day` of week 0, booked as Evenings.book
## writes it (the leisure firm of the registry is not needed here).
func _evening(day: int) -> String:
	var wk := Hours.week_of(s, 0)
	var id := Hours.book(s, wk, {"what": "evening", "of": "f1", "day": day, "from": Evenings.FROM, "to": Evenings.TO, "hours": {"a": Evenings.HOURS}, "slot_only": ["a"]}, CAP, town)
	assert_true(id != "", "serata nel registro")
	Crew.book_fixed(s, "f1", "a", Evenings.HOURS, 0)
	var ev: Dictionary = s.get_or_add("evenings", {"booked": {}, "audience": {}})
	ev["booked"][id] = {"firm": "f1", "who": "a", "week": 0, "day": day, "ticket": 0, "state": "booked", "on": int(town.date())}
	return id


## Wages on ordinary hours only: fixed hours are never paid, also with a
## booking and its cancellation in the same night.
func test_wages_on_ordinary_hours() -> void:
	var caps := Caps.new()
	caps.load_default()
	_firm(10.0)
	town.money["acc_f1"] = 1000000
	var firm := {"id": "f1", "account": "acc_f1"}
	var one := int(3.0 * town.hour_value("", town.skill("a", "")))
	Crew.reset(s, "f1")
	Crew.book(s, "f1", "a", 3.0)
	Crew.book_fixed(s, "f1", "a", 1.5, 0)
	assert_eq(Manager._wages(s, firm, caps, town), one, "3 ordinarie pagate, 1.5 fisse no")
	Crew.reset(s, "f1")
	Crew.book(s, "f1", "a", 3.0)
	Crew.book_fixed(s, "f1", "a", 1.5, 0)
	Crew.unbook_fixed(s, "f1", "a", 1.5, 0)
	assert_eq(Manager._wages(s, firm, caps, town), one, "prenotata e annullata la stessa notte: ancora 3")


## 6b: the weekly hours fall after ordinary work was given to the week: no
## new hours until the rest is positive again, the overrun only recorded.
func test_hours_fall_after_use() -> void:
	_firm(10.0)
	town.span = 1
	for d in 3:
		town.now = d
		_night()
	var o := Hours.ord_of(s, 0, "f1", "a")
	assert_true(o > 4.0, "tre notti di lavoro: %.2f" % o)
	s["firms"]["f1"]["crew"][0]["hours"] = 3.0
	town.now = 3
	assert_eq(_night(), 0.0, "niente ore nuove")
	assert_eq(Crew.fixed_room(s, "f1", "a", 0, town, CAP), 0.0, "né per una prenotazione fissa")
	assert_eq(Hours.ord_of(s, 0, "f1", "a"), o, "lo sforamento resta scritto, nessun recupero")


## A register of the older version (weeks from the date of each turn) moved
## on the grid: bookings, slots, evenings and sessions of lessons follow
## their dates; a second call changes nothing.
func test_migration_of_overlapping_weeks() -> void:
	_firm(10.0)
	var h := Hours.ensure(s)
	h["weeks"]["3"] = {"start": 3, "load": {}, "slots": {}, "books": {}, "unplaced": {}}
	h["weeks"]["5"] = {"start": 5, "load": {}, "slots": {}, "books": {}, "unplaced": {}}
	h["upto"] = 5
	town.now = 2
	var ev_id := Hours.book(s, h["weeks"]["3"], {"what": "evening", "of": "f1", "day": 5, "from": Evenings.FROM, "to": Evenings.TO, "hours": {"a": Evenings.HOURS}, "slot_only": ["a"]}, CAP, town)
	town.people["b"] = {"account": "hh_01", "age": 30, "skills": {}, "busy": 0.0, "fame": 50.0}
	var le_id := Hours.book(s, h["weeks"]["5"], {"what": "lesson", "of": ["c1"], "day": 0, "from": 9 * 60, "to": 11 * 60, "hours": {"b": 2.0}}, CAP, town)
	assert_true(ev_id != "" and le_id != "", "due prenotazioni nel registro vecchio")
	s["evenings"] = {"booked": {ev_id: {"firm": "f1", "who": "a", "week": 3, "day": 5, "ticket": 0, "state": "booked", "on": 2}}, "audience": {}}
	s["lessons"] = {"cycles": {"c1": {"weeks": {"5": {"book": le_id, "state": "booked"}}}}}
	town.span = 7
	town.now = 3
	Hours.advance(s, town)
	var st := _starts()
	assert_true(st.all(func(w: int) -> bool: return posmod(w, 7) == 0), "tutte sulla griglia: %s" % [st])
	var at := Hours.booking(s, ev_id)
	assert_eq([int(at["week"]["start"]), int(at["b"]["day"])], [7, 1], "la serata del giorno 8: settimana 7, martedì")
	assert_eq(str(at["week"]["slots"]["a"]["1:%d" % Hours.slot_of(Evenings.FROM)]), ev_id, "con il suo posto")
	assert_eq([s["evenings"]["booked"][ev_id]["week"], s["evenings"]["booked"][ev_id]["day"]], [7, 1], "e la serata la segue")
	var le := Hours.booking(s, le_id)
	assert_eq([int(le["week"]["start"]), int(le["b"]["day"])], [0, 5], "la lezione del giorno 5: settimana 0")
	assert_true((s["lessons"]["cycles"]["c1"]["weeks"] as Dictionary).has("0"), "il ciclo la ritrova nella sua settimana")
	assert_eq(float(Hours.person(s, le["week"], "b", town)["lessons"]), 2.0, "le ore della lezione nel carico della settimana nuova")
	var before := JSON.stringify(s["hours"])
	Hours.advance(s, town)
	assert_eq(JSON.stringify(s["hours"]), before, "una seconda volta non cambia niente")


## Save and load between nights: the same hours, the same weeks.
func test_save_and_load_between_nights() -> void:
	for span: int in [1, 7, 30]:
		var a := Stock.empty()
		var b := Stock.empty()
		town.span = span
		for state: Dictionary in [a, b]:
			s = state
			_firm(10.0)
		var taken := [3.0, 9.5, 2.25, 40.0, 0.5, 7.0]
		for i in taken.size():
			town.now = 2 + i * span
			s = a
			var xa := _night(0.0, taken[i])
			s = JSON.parse_string(JSON.stringify(b))
			var xb := _night(0.0, taken[i])
			b = s
			assert_eq(xa, xb, "span %d, notte %d: stesse ore" % [span, i])
		assert_eq(JSON.stringify(_ord(a)), JSON.stringify(_ord(b)), "span %d: stesse ore nelle settimane" % span)


func _ord(st: Dictionary) -> Dictionary:
	var out := {}
	for k: String in st["hours"]["weeks"]:
		out[str(int(st["hours"]["weeks"][k]["start"]))] = snappedf(float(st["hours"]["weeks"][k].get("ord", {}).get("f1", {}).get("a", 0.0)), 0.01)
	return out


## Without the register (services off or Hours.off): hours as before, the
## weekly hours times the weeks of the stretch, less what was used.
func test_without_register_as_before() -> void:
	Hours.off = true
	_firm(10.0)
	town.span = 14
	s["firms"]["f1"]["used"] = {"a": 3.0}
	assert_eq(Crew.hours_left(s, "f1", town, CAP), {"a": 17.0}, "10 × 2 − 3")
	Crew.record(s, "f1", town, CAP)
	assert_false(s.has("hours"), "nessun registro nasce")


## The night of Services.week at every span, with a real cycle of lessons
## of a firm: the tutor's session is a fixed booking made before the firm's
## ordinary work, in the week's fixed hours and not paid; the caller's fixed
## bookings (commit) come after the lessons and before the work; no week
## gets more than the tutor's weekly hours.
func test_services_night_lessons_and_commit_first() -> void:
	for span: int in SPANS:
		Hours.off = false
		var caps := Caps.new()
		caps.load_default()
		var t := SpanTown.new(12, 5)
		t.span = span
		t.now = 0
		var d := Drive.new(t, caps)
		t.money["hh_t"] = 400000
		t.people["t_1"] = {"account": "hh_t", "age": 45, "skills": {"wood": 80.0}, "busy": 0.0, "fame": 60.0}
		var f: Dictionary = d.found([{"title": "Corso di legno", "need": "learn", "steps": [{"do": "teach", "skill": "wood"}]}], [["t_1", 10000, 8.0]], 0)
		t.money["hh_a"] = 400000
		t.people["a"] = {"account": "hh_a", "age": 30, "skills": {"wood": 20.0}, "busy": 0.0, "fame": 50.0}
		var way := Lessons.choose(d.reg, d.s, caps, t, "a", "wood")
		assert_eq(str(way.get("way", "")), "firm", "span %d: sceglie l'impresa" % span)
		var cid := Lessons.start(d.s, caps, t, "a", "wood", way)
		var order: Array = []
		var commit := func() -> void:
			order.append(float(d.s["firms"][f["id"]]["fixed"].get("t_1", 0.0)))
			order.append(float(d.s["firms"][f["id"]]["used"].get("t_1", 0.0)))
		var fixed_seen := 0.0
		for n in 4:
			t.now += span
			Services.week(d.reg, d.s, caps, t, commit)
			for k: String in d.s["hours"]["weeks"]:
				var ws := int(d.s["hours"]["weeks"][k]["start"])
				var u := Hours.fixed_of(d.s, ws, f["id"], "t_1") + Hours.ord_of(d.s, ws, f["id"], "t_1")
				assert_true(u <= 8.0 + 0.001, "span %d: settimana %d entro 8 h (%.2f)" % [span, ws, u])
				fixed_seen = maxf(fixed_seen, Hours.fixed_of(d.s, ws, f["id"], "t_1"))
		var cy: Dictionary = d.s["lessons"]["cycles"][cid]
		assert_true(cy["state"] == "open" or (cy["state"] == "done" and cy["why"] == "complete"), "span %d: il ciclo va avanti o è finito per intero (%s %s)" % [span, cy["state"], cy["why"]])
		assert_true(fixed_seen >= 1.0, "span %d: la sessione nelle ore fisse della settimana" % span)
		assert_eq(order.size(), 8, "span %d: commit una volta a notte" % span)
		var any_before := false
		for i in range(0, order.size(), 2):
			assert_eq(order[i], order[i + 1], "span %d: al commit l'impresa ha solo ore fisse, il lavoro viene dopo" % span)
			any_before = any_before or float(order[i]) > 0.0
		assert_true(any_before, "span %d: le lezioni prenotate prima del commit" % span)
