extends "res://tests/framework/test_case.gd"
## P5, block B1: the evenings of firms (scripts/enterprise/evenings.gd) in
## the fake town. Proofs E1-E6, E21a, E22 and the part of E26 of block B1
## (P5_PIANO_TECNICO.md, rev. 4, section 7), with the decisions D1-D7 of
## B1_PREPARAZIONE.md. Week 0 starts on a Monday, today is its first day.

const Caps := preload("res://scripts/enterprise/capabilities.gd")
const FakeTown := preload("res://tests/support/fake_town.gd")
const Drive := preload("res://tests/support/services_drive.gd")
const Evenings := preload("res://scripts/enterprise/evenings.gd")
const Hours := preload("res://scripts/enterprise/hours.gd")
const Crew := preload("res://scripts/enterprise/crew.gd")
const Registry := preload("res://scripts/enterprise/registry.gd")

const CAP := 48.0
const LIKE := 80
const EVE := 19 * 60

var caps: RefCounted
var town: RefCounted
var d: RefCounted
var me := "p_1"
var fid := ""
var off_was := false


func before_each() -> void:
	off_was = Hours.off  # a static flag shared by every test, given back when this test is freed
	Hours.off = false
	caps = Caps.new()
	caps.load_default()
	town = FakeTown.new(12, 5)
	town.now = 0
	d = Drive.new(town, caps)
	town.money["hh_p"] = 400000
	town.people[me] = {"account": "hh_p", "age": 35, "skills": {"music": 60.0}, "busy": 0.0, "fame": 50.0}


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		Hours.off = off_was


## `owner` (E24): someone else owns the firm and `me` is its employee.
func _show(hours: float = 20.0, owner: String = "") -> void:
	var def := {"title": "Intrattenimento", "need": "leisure", "steps": [{"do": "travel", "to": "client"}, {"do": "entertain", "skill": "music"}]}
	var f: Dictionary = d.found([def], [[me if owner == "" else owner, 10000, hours]], 0)
	assert_false(f.is_empty(), "impresa aperta")
	fid = f["id"]
	if owner != "":
		d.s["firms"][fid]["crew"].append({"who": me, "role": "helper", "hours": hours, "since": 0})
	Hours.advance(d.s, town)


func _wk() -> Dictionary:
	return Hours.week_of(d.s, town.date())


func _state() -> String:
	return JSON.stringify([d.reg, d.s], "", true)


func _used(who: String = me) -> float:
	return float(d.s["firms"][fid].get("used", {}).get(who, 0.0))


func _at(day: int) -> Dictionary:
	return {"week": int(_wk()["start"]), "day": day, "from": Evenings.FROM, "to": Evenings.TO}


func _lesson(day: int) -> String:
	return Hours.book(d.s, _wk(), {"what": "lesson", "of": "c1", "day": day, "from": EVE, "to": EVE + 120, "hours": {me: 2.0}}, CAP, town)


func _evening_out(days: Array) -> void:
	var out: Array = []
	for day: int in days:
		out.append([day, EVE, 23 * 60])
	town.people[me]["out"] = out


## E1: propose writes nothing and gives the evening only, from 19:00 for 90
## minutes; free mornings and afternoons are never proposed (D1).
func test_e1_propose_reads_only_and_keeps_to_the_evening() -> void:
	_show()
	var before := _state()
	var at := Evenings.propose(d.reg, d.s, fid, me, CAP, town)
	assert_eq(at, {"week": 0, "day": 0, "from": 1140, "to": 1230}, "la prima sera libera, 19:00-20:30")
	assert_eq(_state(), before, "lo stato è identico dopo la proposta")
	assert_false((_wk()["load"] as Dictionary).has(me), "nemmeno il carico del performer viene scritto")
	_evening_out([0, 1, 2])
	at = Evenings.propose(d.reg, d.s, fid, me, CAP, town)
	assert_eq([at.get("day"), at.get("from"), at.get("to")], [3, 1140, 1230], "sere occupate: la prima libera, sempre 19:00-20:30")
	_evening_out([0, 1, 2, 3, 4, 5, 6])
	assert_true(town.free_for(me, 0, 8 * 60, 9 * 60 + 30) and town.free_for(me, 0, 15 * 60, 16 * 60 + 30), "mattina e pomeriggio liberi")
	assert_eq(Evenings.propose(d.reg, d.s, fid, me, CAP, town), {}, "con le sere occupate nessuna proposta, mai un'altra fascia")
	assert_eq(_state(), before, "e lo stato resta identico")


## E1 (D1): book refuses a stretch outside 19:00-20:30 and writes nothing.
func test_e1_book_refuses_other_stretches() -> void:
	_show()
	var before := _state()
	for bad: Array in [[480, 570], [EVE, EVE + 120], [EVE + 30, EVE + 120], [900, 990]]:
		var at := {"week": 0, "day": 0, "from": bad[0], "to": bad[1]}
		assert_eq(Evenings.book(d.reg, d.s, fid, me, at, LIKE, CAP, town), "", "rifiutato %s" % [bad])
	assert_eq(_state(), before, "nessuna scrittura")


## E2: all or nothing. Not free: nothing is written anywhere. Free: every
## field of the booking.
func test_e2_book_all_or_nothing() -> void:
	_show()
	_evening_out([0])
	var before := _state()
	assert_eq(Evenings.book(d.reg, d.s, fid, me, _at(0), LIKE, CAP, town), "", "sera occupata: niente")
	assert_eq(_state(), before, "registro, used ed evenings intatti")
	var id := Evenings.book(d.reg, d.s, fid, me, _at(1), LIKE, CAP, town)
	assert_true(id != "", "sera libera: prenotata")
	var b: Dictionary = Hours.booking(d.s, id)["b"]
	assert_eq([b["what"], b["of"], b["day"], b["from"], b["to"], b["hours"], b["slot_only"], b["state"]],
		["evening", fid, 1, 1140, 1230, {me: 1.5}, [me], "booked"], "tutti i campi della prenotazione")
	assert_eq(str(_wk()["slots"][me]["1:3"]), id, "la fascia serale del giorno 1 è sua")
	assert_near(_used(), 1.5, 0.0001, "le ore dell'impresa contano la serata (D2)")
	assert_eq(d.s["evenings"]["booked"][id], {"firm": fid, "who": me, "week": 0, "day": 1, "ticket": 80, "state": "booked", "on": 0}, "la serata registrata, con la data della prenotazione (B2)")
	assert_near(float(_wk()["load"][me]["lessons"]), 0.0, 0.0001, "slot_only: nessuna ora in più nel carico")


## E3: the fixed evenings of art take the slot: the evening goes to another
## night, or is not proposed.
func test_e3_fixed_art_takes_the_evening() -> void:
	town.people[me]["art"] = 3.0  # placed on the first evening, 19-22 (nobody is out later in the fake town)
	_show(10.0)
	var at := Evenings.propose(d.reg, d.s, fid, me, CAP, town)
	assert_eq(at.get("day"), 1, "la sera dell'arte è presa: la seguente")
	assert_true(Evenings.book(d.reg, d.s, fid, me, at, LIKE, CAP, town) != "", "prenotata")
	assert_eq(Evenings.book(d.reg, d.s, fid, me, _at(0), LIKE, CAP, town), "", "la sera dell'arte non si prenota")
	town.people[me]["art"] = 28.0  # every evening of the week, and the rest at the weekend
	var t2: RefCounted = FakeTown.new(12, 5)
	t2.now = 0
	t2.people = town.people
	t2.money["hh_p"] = 400000
	d = Drive.new(t2, caps)
	town = t2
	_show(10.0)
	assert_true(CAP - 28.0 - 10.0 >= 1.5, "le ore ci sarebbero: 48 meno arte e impresa")
	assert_eq(Evenings.propose(d.reg, d.s, fid, me, CAP, town), {}, "ma nessuna sera libera")


## E4: total_room under 1.5 gives no evening, even if 48 less the job is enough.
func test_e4_total_room_short() -> void:
	town.people[me]["busy"] = 30.0  # out 8-13 only: the evenings free
	_show(17.5)
	assert_true(CAP - 30.0 >= 1.5, "48 meno il lavoro basterebbe")
	assert_true(float(Crew.hours_left_peek(d.s, fid, town, CAP)[me]) >= 1.5, "e anche le ore dell'impresa")
	var before := _state()
	assert_eq(Evenings.propose(d.reg, d.s, fid, me, CAP, town), {}, "total_room 0.5: nessuna proposta")
	assert_eq(Evenings.book(d.reg, d.s, fid, me, _at(0), LIKE, CAP, town), "", "né prenotazione")
	assert_eq(_state(), before, "nessuna scrittura")


## E5: an evening and a lesson of the same person in the same slot: the
## second booking fails, either way round.
func test_e5_evening_and_lesson_same_slot() -> void:
	_show()
	assert_true(Evenings.book(d.reg, d.s, fid, me, _at(0), LIKE, CAP, town) != "", "serata il giorno 0")
	assert_eq(_lesson(0), "", "la lezione nella stessa sera fallisce")
	assert_true(_lesson(1) != "", "lezione il giorno 1")
	assert_eq(Evenings.book(d.reg, d.s, fid, me, _at(1), LIKE, CAP, town), "", "la serata nella sera della lezione fallisce")


## E6: cancel gives back the slot and the firm's hours exactly, moves no
## money; a second cancel gives back nothing (D2).
func test_e6_cancel_gives_back_once() -> void:
	_show()
	var used0 := _used()
	var money0: int = town.total()
	var paid0: int = town.paid.size()
	var id := Evenings.book(d.reg, d.s, fid, me, _at(2), LIKE, CAP, town)
	assert_true(id != "", "prenotata")
	var left0 := float(Crew.hours_left_peek(d.s, fid, town, CAP)[me])
	assert_true(Evenings.cancel(d.s, id), "annullata")
	assert_eq(_used(), used0, "used torna esattamente come prima")
	assert_near(float(Crew.hours_left_peek(d.s, fid, town, CAP)[me]), left0 + 1.5, 0.0001, "le ore tornano all'impresa")
	assert_false((_wk()["slots"].get(me, {}) as Dictionary).has("2:3"), "la fascia è libera")
	assert_eq(Hours.booking(d.s, id)["b"]["state"], "cancelled", "nel registro: annullata")
	assert_eq(d.s["evenings"]["booked"][id]["state"], "cancelled", "nelle serate: annullata")
	assert_eq([town.total(), town.paid.size()], [money0, paid0], "nessun movimento di denaro")
	var after := _state()
	assert_false(Evenings.cancel(d.s, id), "un secondo annullamento non fa niente")
	assert_eq(_state(), after, "nessun doppio rimborso di ore")
	assert_false(Evenings.cancel(d.s, "b999"), "una serata che non c'è")
	assert_true(Evenings.book(d.reg, d.s, fid, me, _at(2), LIKE, CAP, town) != "", "la sera si prenota di nuovo")


## D2: firm hours booked and given back symmetrically, booking after booking.
func test_crew_hours_symmetric() -> void:
	_show()
	var a := Evenings.book(d.reg, d.s, fid, me, _at(0), LIKE, CAP, town)
	var b := Evenings.book(d.reg, d.s, fid, me, _at(3), LIKE, CAP, town)
	assert_near(_used(), 3.0, 0.0001, "due serate, tre ore")
	assert_true(Evenings.cancel(d.s, a), "la prima annullata")
	assert_near(_used(), 1.5, 0.0001, "ne resta una")
	assert_true(Evenings.cancel(d.s, b), "la seconda annullata")
	assert_near(_used(), 0.0, 0.0001, "nessuna")
	assert_false(Evenings.cancel(d.s, b), "di nuovo: niente")
	assert_near(_used(), 0.0, 0.0001, "mai sotto zero né due volte")


## E21a: the ticket is round(like * cpi / 10) * 10, saved with the booking.
func test_e21a_ticket() -> void:
	_show()
	var cases := [[1.0, 80], [1.13, 90], [2.37, 190], [1.06, 80], [1.07, 90]]
	var day := 0
	for c: Array in cases:
		town.cpi_value = c[0]
		assert_eq(Evenings.ticket(LIKE, town), c[1], "cpi %s" % c[0])
		var id := Evenings.book(d.reg, d.s, fid, me, _at(day), LIKE, CAP, town)
		assert_eq(int(d.s["evenings"]["booked"][id]["ticket"]), c[1], "salvato nella prenotazione, cpi %s" % c[0])
		day += 1
	assert_eq(Evenings.ticket(250, town), 270, "like dal chiamante: 250 a cpi 1.07")


## E22: a lesson already booked in the evening is neither moved nor
## cancelled: the evening goes to another night, or is not proposed.
func test_e22_lesson_stays() -> void:
	_show()
	var lid := _lesson(0)
	assert_true(lid != "", "lezione il giorno 0, sera")
	var lesson := JSON.stringify(Hours.booking(d.s, lid)["b"])
	var at := Evenings.propose(d.reg, d.s, fid, me, CAP, town)
	assert_eq(at.get("day"), 1, "la serata va alla sera dopo")
	assert_true(Evenings.book(d.reg, d.s, fid, me, at, LIKE, CAP, town) != "", "prenotata")
	assert_eq(JSON.stringify(Hours.booking(d.s, lid)["b"]), lesson, "la lezione è identica")
	assert_eq(str(_wk()["slots"][me]["0:3"]), lid, "e tiene la sua fascia")


## E26 (B1): the ticket is fixed once, with no chance: the same inputs give
## the same ticket, a later change of prices does not touch it, and the
## module reads no data file and draws no random number.
func test_e26_ticket_once_no_chance() -> void:
	_show()
	town.cpi_value = 1.13
	assert_eq([Evenings.ticket(LIKE, town), Evenings.ticket(LIKE, town), Evenings.ticket(LIKE, town)], [90, 90, 90], "stesso ingresso, stesso prezzo")
	var id := Evenings.book(d.reg, d.s, fid, me, _at(0), LIKE, CAP, town)
	town.cpi_value = 2.37
	assert_eq(int(d.s["evenings"]["booked"][id]["ticket"]), 90, "fissato alla prenotazione")
	var src := FileAccess.get_file_as_string("res://scripts/enterprise/evenings.gd").to_lower()
	for word: String in ["rand", "seed", "json", "fileaccess", "res://data"]:
		assert_false(src.contains(word), "evenings.gd non contiene «%s»" % word)


## performers: only an open firm with an entertainment service; members
## alive and adult; the caller's filter gets the firm's skills and decides.
func test_performers() -> void:
	_show()
	var crew: Array = d.s["firms"][fid]["crew"]
	for p: Array in [["p_2", 40], ["p_3", 16], ["p_4", 50]]:
		town.people[p[0]] = {"account": "hh_p", "age": p[1], "skills": {}, "busy": 0.0, "fame": 50.0}
		crew.append({"who": p[0], "role": "helper", "hours": 10.0, "since": 0})
	town.people["x_1"] = {"account": "hh_p", "age": 30, "skills": {"music": 90.0}, "busy": 0.0, "fame": 50.0}
	town.people.erase("p_4")  # dead
	var seen := []
	var ok := func(who: String, sk: Array) -> bool:
		seen.append([who, sk])
		return who != "p_2"
	assert_eq(Evenings.performers(d.reg, d.s, fid, town, ok), [me], "membri vivi e adulti, filtrati dal chiamante")
	assert_eq(seen, [[me, ["music"]], ["p_2", ["music"]]], "il filtro riceve le abilità del servizio, solo per i candidati")
	var all := func(_w: String, _s: Array) -> bool: return true
	assert_eq(Evenings.performers(d.reg, d.s, fid, town, all), [me, "p_2"], "senza il no, anche p_2")
	assert_eq(Evenings.propose(d.reg, d.s, fid, "x_1", CAP, town), {}, "chi non è membro non ha serate")
	assert_eq(Evenings.propose(d.reg, d.s, fid, "p_3", CAP, town), {}, "un minorenne non ha serate")
	Registry.firm(d.reg, fid)["state"] = "closed"
	assert_eq(Evenings.performers(d.reg, d.s, fid, town, all), [], "impresa chiusa: nessuno")
	assert_eq(Evenings.propose(d.reg, d.s, fid, me, CAP, town), {}, "e nessuna serata")


## A firm without an "entertain" step has no evenings.
func test_firm_without_entertain() -> void:
	var def := {"title": "Lezioni", "need": "learn", "steps": [{"do": "teach", "skill": "music"}]}
	var f: Dictionary = d.found([def], [[me, 10000, 20.0]], 0)
	fid = f["id"]
	Hours.advance(d.s, town)
	var all := func(_w: String, _s: Array) -> bool: return true
	assert_eq(Evenings.skills(d.reg, fid), [], "nessuna abilità di spettacolo")
	assert_eq(Evenings.performers(d.reg, d.s, fid, town, all), [], "nessun performer")
	var before := _state()
	assert_eq(Evenings.propose(d.reg, d.s, fid, me, CAP, town), {}, "nessuna proposta")
	assert_eq(Evenings.book(d.reg, d.s, fid, me, _at(0), LIKE, CAP, town), "", "nessuna prenotazione")
	assert_eq(_state(), before, "nessuna scrittura")


## With the register off (D-180 alone) there are no evenings.
func test_register_off() -> void:
	_show()
	Hours.off = true
	assert_eq(Evenings.propose(d.reg, d.s, fid, me, CAP, town), {}, "nessuna proposta")
	assert_eq(Evenings.book(d.reg, d.s, fid, me, {"week": 0, "day": 0, "from": 1140, "to": 1230}, LIKE, CAP, town), "", "nessuna prenotazione")


## An evening is never proposed or booked on a day of the week already gone.
func test_no_evening_in_the_past() -> void:
	_show()
	town.now = 3  # Thursday of the same open week
	assert_eq(int(_wk()["start"]), 0, "la settimana aperta è ancora la stessa")
	var at := Evenings.propose(d.reg, d.s, fid, me, CAP, town)
	assert_eq(at.get("day"), 3, "la prima sera è oggi")
	var before := _state()
	assert_eq(Evenings.book(d.reg, d.s, fid, me, _at(1), LIKE, CAP, town), "", "una sera passata non si prenota")
	assert_eq(_state(), before, "nessuna scrittura")


## Only a "leisure" service counts: an "entertain" step under another need
## gives no evenings.
func test_only_leisure_counts() -> void:
	var def := {"title": "Lezioni", "need": "learn", "steps": [{"do": "teach", "skill": "music"}, {"do": "entertain", "skill": "stage"}]}
	var f: Dictionary = d.found([def], [[me, 10000, 20.0]], 0)
	fid = f["id"]
	Hours.advance(d.s, town)
	assert_eq(Evenings.skills(d.reg, fid), [], "nessuna abilità di spettacolo")
	assert_eq(Evenings.propose(d.reg, d.s, fid, me, CAP, town), {}, "nessuna proposta")


## B2, why_not alone (D8-D12): every reason, one case each, and the order.
func _artist(extra: Dictionary = {}) -> Dictionary:
	var p := {"id": "p_9", "age": 30, "art": {"id": "guitar"}, "gear": ["obj_guitar"]}
	p.merge(extra, true)
	return p


func _art() -> Dictionary:
	return {"bar_min": 20, "instruments": {"guitar": ["rock"], "violin": ["classica"]}}


func test_b2_why_not_each_reason() -> void:
	var m := ["music"]
	assert_eq(Evenings.why_not(_artist(), m, _art(), 20.0, false), "", "chitarrista qualificato (E7a)")
	assert_eq(Evenings.why_not({}, m, _art(), 50.0, false), "dead", "nessuno")
	assert_eq(Evenings.why_not(_artist({"deceased": true}), m, _art(), 50.0, false), "dead", "morto")
	assert_eq(Evenings.why_not(_artist({"age": 17}), m, _art(), 50.0, false), "minor", "minorenne")
	assert_eq(Evenings.why_not(_artist(), ["stage"], _art(), 50.0, false), "no_rule", "solo la musica ha uno spettacolo (E7e)")
	var none := _artist()
	none.erase("art")
	assert_eq(Evenings.why_not(none, m, _art(), 50.0, false), "no_art", "senza arte (E7b)")
	assert_eq(Evenings.why_not(_artist({"art": {"id": "harp"}}), m, _art(), 50.0, false), "no_art", "arte sconosciuta")
	assert_eq(Evenings.why_not(_artist({"art": {"id": "painting"}, "gear": ["obj_paintbrush"]}), m, _art(), 50.0, false), "painter", "pittore (E7b)")
	var bare := _artist({"gear": ["obj_violin"]})
	assert_eq(Evenings.why_not(bare, m, _art(), 50.0, false), "no_gear", "senza la sua chitarra (E7d)")
	assert_eq(bare["gear"], ["obj_violin"], "niente comprato")
	assert_eq(Evenings.why_not(_artist(), m, _art(), 19.99, false), "level", "sotto bar_min (E7c)")
	assert_eq(Evenings.why_not(_artist({"mourning_until": 40}), m, _art(), 50.0, false), "mourning", "in lutto (E10)")
	assert_eq(Evenings.why_not(_artist(), m, _art(), 50.0, true), "sick", "malato oggi (E10)")


func test_b2_why_not_order() -> void:
	var worst := _artist({"deceased": true, "age": 10, "gear": [], "mourning_until": 9})
	var order := ["dead", "minor", "no_rule", "no_gear", "level", "mourning", "sick"]
	var got := []
	var p := worst
	got.append(Evenings.why_not(p, ["stage"], _art(), 0.0, true))
	p.erase("deceased")
	got.append(Evenings.why_not(p, ["stage"], _art(), 0.0, true))
	p["age"] = 30
	got.append(Evenings.why_not(p, ["stage"], _art(), 0.0, true))
	got.append(Evenings.why_not(p, ["music"], _art(), 0.0, true))
	p["gear"] = ["obj_guitar"]
	got.append(Evenings.why_not(p, ["music"], _art(), 0.0, true))
	got.append(Evenings.why_not(p, ["music"], _art(), 50.0, true))
	p.erase("mourning_until")
	got.append(Evenings.why_not(p, ["music"], _art(), 50.0, true))
	assert_eq(got, order, "sempre il primo motivo, in ordine fisso (E7f)")
	var two := _artist({"art": {"id": "painting"}})
	two.erase("gear")
	assert_eq(Evenings.why_not(two, ["music"], _art(), 0.0, true), "painter", "pittore prima di attrezzo, livello e malattia")
	var no := _artist()
	no.erase("art")
	assert_eq(Evenings.why_not(no, ["music"], _art(), 0.0, true), "no_art", "senza arte prima del resto")


## why_not reads only: the villager is the same after the call.
func test_b2_why_not_pure() -> void:
	var p := _artist({"gear": []})
	var before := JSON.stringify(p)
	Evenings.why_not(p, ["music"], _art(), 50.0, false)
	assert_eq(JSON.stringify(p), before, "nessuna scrittura")
	var src := FileAccess.get_file_as_string("res://scripts/enterprise/evenings.gd")
	assert_false(src.contains("_gear(") or src.contains("_buy("), "nessun acquisto")


## B2, E28: a week over, an evening still booked is missed, its slot free,
## no money; once only; a past day of the open week, today and the future
## stay booked; a cancelled one is never missed; the audience of the weeks
## over goes, the rest stays.
func test_b2_settle_missed() -> void:
	_show()
	town.cpi_value = 1.0
	var a := Evenings.book(d.reg, d.s, fid, me, _at(1), LIKE, CAP, town)
	var b := Evenings.book(d.reg, d.s, fid, me, _at(2), LIKE, CAP, town)
	assert_true(Evenings.cancel(d.s, b, 0), "la seconda annullata il giorno stesso")
	d.s["evenings"]["audience"] = {"1": {"x_1": a}, "9": {"x_2": "b99"}}
	var money0: int = town.total()
	var paid0: int = town.paid.size()
	town.now = 3  # Thursday: day 1 is gone, the week is open
	Evenings.settle(d.s, town)
	assert_eq(d.s["evenings"]["booked"][a]["state"], "booked", "giorno passato, settimana aperta: resta prenotata")
	var used0 := _used()
	town.now = 7  # the week is over
	Evenings.settle(d.s, town)
	assert_eq(d.s["evenings"]["booked"][a]["state"], "missed", "settimana finita: persa")
	assert_eq(Hours.booking(d.s, a)["b"]["state"], "missed", "anche nel registro")
	assert_false((Hours.booking(d.s, a)["week"]["slots"].get(me, {}) as Dictionary).has("1:3"), "la fascia è libera")
	assert_eq(_used(), used0, "le ore dell'impresa non si toccano un altro giorno: la settimana dell'impresa è ricominciata")
	assert_eq(d.s["evenings"]["booked"][b]["state"], "cancelled", "un'annullata non diventa mai persa")
	assert_eq([town.total(), town.paid.size()], [money0, paid0], "nessun pagamento")
	assert_eq(d.s["evenings"]["audience"], {"9": {"x_2": "b99"}}, "via solo il pubblico delle settimane finite")
	var after := _state()
	Evenings.settle(d.s, town)
	assert_eq(_state(), after, "una seconda chiusura non cambia niente")


## E28: an evening of today, or of a later day, is not missed.
func test_b2_settle_keeps_today_and_later() -> void:
	_show()
	var a := Evenings.book(d.reg, d.s, fid, me, _at(0), LIKE, CAP, town)
	var b := Evenings.book(d.reg, d.s, fid, me, _at(5), LIKE, CAP, town)
	Evenings.settle(d.s, town)
	assert_eq([d.s["evenings"]["booked"][a]["state"], d.s["evenings"]["booked"][b]["state"]], ["booked", "booked"], "oggi e dopo: prenotate")
	var s2 := {"v": 4, "firms": {}}
	Evenings.settle(s2, town)
	assert_eq(s2, {"v": 4, "firms": {}}, "senza serate: niente")


## done: played, the slot and the hours stay spent; it ends once.
func test_b2_done_once() -> void:
	_show()
	var a := Evenings.book(d.reg, d.s, fid, me, _at(0), LIKE, CAP, town)
	var used0 := _used()
	assert_true(Evenings.done(d.s, a), "eseguita")
	assert_eq([d.s["evenings"]["booked"][a]["state"], Hours.booking(d.s, a)["b"]["state"]], ["done", "done"], "eseguita ovunque")
	assert_eq(str(_wk()["slots"][me]["0:3"]), a, "la fascia resta usata")
	assert_eq(_used(), used0, "le ore restano spese")
	assert_false(Evenings.cancel(d.s, a, 0), "un'eseguita non si annulla")
	assert_false(Evenings.done(d.s, a), "né si esegue due volte")
	town.now = 7
	Evenings.settle(d.s, town)
	assert_eq(d.s["evenings"]["booked"][a]["state"], "done", "né diventa persa")


## D14 and the firm's week: cancelled on the day it was booked, the hours go
## back to the firm once; on a later day (the firm's week begun again) the
## slot goes back, the hours are not taken from the new week.
func test_b2_cancel_later_day() -> void:
	_show()
	var a := Evenings.book(d.reg, d.s, fid, me, _at(3), LIKE, CAP, town)
	var b := Evenings.book(d.reg, d.s, fid, me, _at(4), LIKE, CAP, town)
	assert_near(_used(), 3.0, 0.0001, "due serate")
	assert_true(Evenings.cancel(d.s, a, 0), "annullata il giorno della prenotazione")
	assert_near(_used(), 1.5, 0.0001, "ore restituite")
	assert_true(Evenings.cancel(d.s, b, 4), "annullata il giorno della serata")
	assert_near(_used(), 1.5, 0.0001, "ore non tolte alla nuova settimana")
	assert_false((_wk()["slots"].get(me, {}) as Dictionary).has("4:3"), "fascia restituita")
	assert_false(Evenings.cancel(d.s, b, 4), "una volta sola")
	assert_near(_used(), 1.5, 0.0001, "mai due volte")


## ---- B2 in the town: artists.gd and enterprise_desk.gd on a small world ----

const ArtDesk := preload("res://scripts/world/art_desk.gd")
const Artists := preload("res://scripts/world/artists.gd")
const Calendar := preload("res://scripts/simulation/calendar.gd")


class FakeClock extends RefCounted:
	var d := 1
	var total_minutes := 0.0
	func day() -> int:
		return d
	func minute_of_day() -> int:
		return 600


class FakeSkills extends RefCounted:
	func level(p: Dictionary, id: String) -> float:
		return float(p.get("skills", {}).get(id, 0.0))


class FakeFirms extends RefCounted:
	var w: Node
	var caps: RefCounted
	var on := true
	func services_on() -> bool:
		return on
	func _work() -> Dictionary:
		return w.enterprise.get("work", {})


## Only what artists.gd, art_desk.gd and the services port read.
class FakeWorld extends Node:
	const PLAYER_ID := "player"
	const NpcInteractions := preload("res://scripts/social/npc_interactions.gd")
	const Lifecycle := preload("res://scripts/simulation/lifecycle.gd")
	const Business := preload("res://scripts/economy/business.gd")
	var _purse: RefCounted  # B3: money moves through the purse, as in the game
	var cpi := 1.0
	var people_by_id := {}
	var links := {}
	var relations := {}
	var estate := {"income": {}}
	var enterprise := {}
	var economy := {}
	var population := {"seed": 7}
	var town_event := {}
	var clock := FakeClock.new()
	var _skills := FakeSkills.new()
	var _firms: RefCounted
	var _artists: RefCounted  # V3: the desk books the evenings through it
	func living() -> Array:
		return people_by_id.values().filter(func(p: Dictionary) -> bool: return not p.get("deceased", false))
	func quirk_today(p: Dictionary) -> String:
		return str(p.get("quirk", ""))
	func npc_where(p: Dictionary, _m: int) -> String:
		return str(p.get("where", p.get("home", "")))
	func routine_where(p: Dictionary, m: int, _day: int) -> String:
		return str(p.get("route", {}).get(m, p.get("home", "")))
	func sky(_m: int) -> int:
		return 0
	func _estate() -> Dictionary:
		return estate
	func _cpi() -> float:
		return cpi


var fw: Node
var ar: RefCounted
var span0 := 7


func _villager(id: String, hh: String, extra: Dictionary = {}) -> Dictionary:
	var p := {"id": id, "home": "h_" + hh, "household": hh, "age": 35, "first_name": "N", "surname": id, "skills": {}, "traits": {}}
	p.merge(extra, true)
	return p


## The firm of B1 with `me` a guitarist, in a small town of the fake world.
func _town_world(owner: String = "") -> void:
	span0 = Calendar.span
	_show(20.0, owner)
	fw = FakeWorld.new()
	var f := FakeFirms.new()
	f.w = fw
	f.caps = caps
	fw._firms = f
	fw.enterprise = d.reg
	d.reg["work"] = d.s
	fw.people_by_id[me] = _villager(me, "hh_p", {"art": {"id": "guitar"}, "gear": ["obj_guitar"], "skills": {"guitar": 60.0, "music": 60.0}})
	for i in 12:
		var id := "v_%d" % i
		fw.people_by_id[id] = _villager(id, "hh_v%d" % i)
		town.people[id] = {"account": "hh_v%d" % i, "age": 35, "skills": {}, "busy": 0.0, "fame": 50.0}
		town.money["hh_v%d" % i] = 400000
	ar = Artists.new(fw, ArtDesk.new(fw))
	fw._artists = ar


func _free_world() -> void:
	Calendar.span = span0
	if fw != null:
		fw.free()
		fw = null


func _ev(id: String) -> Dictionary:
	return d.s["evenings"]["booked"][id]


## Booking from artists.gd: the qualified member gets the first free evening;
## the player, a member too, never; a member who may not play, never.
func test_b2_book_from_artists() -> void:
	_town_world()
	d.s["firms"][fid]["crew"].append({"who": "player", "role": "owner", "hours": 10.0, "since": 0})
	town.people["player"] = {"account": "hh_p", "age": 30, "skills": {"music": 90.0}, "busy": 0.0, "fame": 50.0}
	d.s["firms"][fid]["crew"].append({"who": "v_0", "role": "helper", "hours": 10.0, "since": 0})
	_book()
	var ev: Dictionary = d.s["evenings"]["booked"]
	assert_eq(ev.size(), 1, "una sola serata")
	var id: String = ev.keys()[0]
	assert_eq([ev[id]["who"], ev[id]["day"], ev[id]["ticket"], ev[id]["on"]], [me, 0, 80, 0], "al chitarrista, la prima sera, biglietto da tips.like")
	_book()
	assert_eq(d.s["evenings"]["booked"].size(), 1, "una serata in attesa per volta")
	_free_world()


## D13, rule 2 (E7m): who played their own evening today gets no evening of a
## firm today, and nothing is written: register, bookings, the firm's hours.
## The next played day stays possible.
func test_b2_d13_personal_first() -> void:
	_town_world()
	var before := _state()
	_book({me: true})
	assert_eq(_state(), before, "nessuna scrittura: registro, serate, ore dell'impresa")
	assert_false(Artists.may_book({"week": 0, "day": 0}, me, 0, {me: true}), "oggi no")
	assert_true(Artists.may_book({"week": 0, "day": 1}, me, 0, {me: true}), "un altro giorno sì")
	assert_true(Artists.may_book({"week": 0, "day": 0}, me, 0, {}), "chi non ha suonato, sì")
	town.now = 1  # the next day played (one day a night)
	_book({})
	var ev: Dictionary = d.s["evenings"]["booked"]
	assert_eq(ev.size(), 1, "il giorno dopo, sì")
	assert_eq(int(ev[ev.keys()[0]]["day"]), 1, "per quel giorno")
	_free_world()


## D13, rule 1 (E7h, E7i, E7n): an evening of a firm booked or played today
## keeps the performer from their own evening today only; cancelled, it
## keeps nobody.
func test_b2_d13_firm_first() -> void:
	_town_world()
	_book()
	var id: String = d.s["evenings"]["booked"].keys()[0]
	assert_eq(Artists.busy_on(d.s["evenings"]["booked"], 0), {me: true}, "lunedì: niente serata personale")
	assert_eq(Artists.busy_on(d.s["evenings"]["booked"], 1), {}, "martedì: possibile")
	Evenings.done(d.s, id)
	assert_eq(Artists.busy_on(d.s["evenings"]["booked"], 0), {me: true}, "eseguita: lunedì resta occupato")
	var e := _ev(id)
	e["state"] = "cancelled"
	assert_eq(Artists.busy_on(d.s["evenings"]["booked"], 0), {}, "annullata: non blocca più")
	var src := FileAccess.get_file_as_string("res://scripts/world/artists.gd")
	assert_true(src.contains("not firms[\"busy\"].has(p[\"id\"])"), "artists.week toglie dalle serate personali chi è occupato")
	_free_world()


## D14 (E6b): booked, then ill on the evening: cancelled, slot and hours
## back once, no money, the reason in the log; it no longer keeps the day.
func test_b2_recheck_cancels() -> void:
	_town_world()
	_book()
	var id: String = d.s["evenings"]["booked"].keys()[0]
	var money0: int = town.total()
	var paid0: int = town.paid.size()
	fw.people_by_id[me]["quirk"] = "sick"
	var out: Dictionary = _night()
	assert_eq(_ev(id)["state"], "cancelled", "annullata")
	assert_eq(Hours.booking(d.s, id)["b"]["state"], "cancelled", "nel registro")
	assert_false((_wk()["slots"].get(me, {}) as Dictionary).has("0:3"), "fascia restituita")
	assert_near(_used(), 0.0, 0.0001, "ore restituite all'impresa, una volta")
	assert_eq([town.total(), town.paid.size()], [money0, paid0], "nessun pagamento")
	assert_false(out["busy"].has(me), "la giornata è libera per la serata personale")
	assert_false(out["seen"], "nessuna serata vista")
	_night()
	assert_near(_used(), 0.0, 0.0001, "mai due volte")
	_free_world()


## D14: dead after booking, or out of the house that evening: cancelled.
func test_b2_recheck_dead_or_away() -> void:
	for how: String in ["dead", "away"]:
		_town_world()
		_book()
		var id: String = d.s["evenings"]["booked"].keys()[0]
		if how == "dead":
			fw.people_by_id[me]["deceased"] = true
		else:
			fw.people_by_id[me]["where"] = "bld_altrove"
		_night()
		assert_eq(_ev(id)["state"], "cancelled", "annullata: %s" % how)
		_free_world()


## The evening played: the first of the day is tonight's evening, seen; the
## audience only among who knows of it; played once, then done.
func test_b2_play_seen() -> void:
	_town_world()
	_book()
	var id: String = d.s["evenings"]["booked"].keys()[0]
	for i in 12:  # everyone knows of it: a direct link with the performer
		fw.links[FakeWorld.NpcInteractions.key("v_%d" % i, me)] = {"warmth": {"v_%d" % i: 100}}
	var out: Dictionary = _night()
	assert_true(out["seen"], "la serata vista è quella d'impresa")
	var g: Dictionary = fw.estate["gig"]
	assert_eq([g["id"], g["booking"], g["start"], g["end"], g["place"]], [me, id, 1140, 1230, "bar"], "serata vista dalle 19:00 alle 20:30")
	assert_eq(_ev(id)["state"], "booked", "ancora da suonare")
	assert_eq(d.s["evenings"]["audience"].get("0", {}).size(), out["there"].size(), "il pubblico annotato per la data")
	assert_true(out["there"].size() > 0, "qualcuno viene (%d)" % out["there"].size())
	fw.people_by_id[me]["where"] = Artists.BAR
	ar._settle()
	assert_eq(_ev(id)["state"], "done", "suonata")
	assert_eq(Hours.booking(d.s, id)["b"]["state"], "done", "nel registro")
	ar._settle()
	assert_eq(_ev(id)["state"], "done", "una volta")
	_free_world()


## E20: two evenings of firms on one date: a listener is at one only, the
## first by id; and is passed on as `there` to the personal evening.
func test_b2_one_evening_a_day_each() -> void:
	_town_world()
	fw.people_by_id["p_2"] = _villager("p_2", "hh_q", {"art": {"id": "guitar"}, "gear": ["obj_guitar"], "skills": {"guitar": 60.0, "music": 60.0}})
	town.people["p_2"] = {"account": "hh_q", "age": 40, "skills": {}, "busy": 0.0, "fame": 50.0}
	d.s["firms"][fid]["crew"].append({"who": "p_2", "role": "helper", "hours": 10.0, "since": 0})
	_book()
	assert_eq(d.s["evenings"]["booked"].size(), 2, "due serate lo stesso giorno")
	for i in 12:
		fw.links[FakeWorld.NpcInteractions.key("v_%d" % i, me)] = {"warmth": {"v_%d" % i: 100}}
	fw.economy = {}
	var out: Dictionary = _night()
	var aud: Dictionary = d.s["evenings"]["audience"]["0"]
	var seen := {}
	for p: Dictionary in out["there"]:
		assert_false(seen.has(p["id"]), "%s una volta sola" % p["id"])
		seen[p["id"]] = true
	assert_eq(aud.size(), seen.size(), "ognuno a una sola serata")
	assert_true(seen.size() > 0, "un pubblico c'è (%d)" % seen.size())
	var firsts := {}
	for k: String in aud:
		firsts[aud[k]] = true
	assert_eq(firsts.size() >= 1, true, "serate con pubblico: %s" % [firsts.keys()])
	_free_world()


## Section 3.4: who knows of an evening. Criterion 1 (direct link), 2 (the
## family of one), 3 (passing by the bar 8-19); a friend of that family,
## with no link nor passage, does not (E23).
func test_b2_aware() -> void:
	var know := {"direct": {"a": true}, "families": {"hh_a": true}}
	var home := func(_m: int) -> String: return "h"
	assert_true(Artists.knows_of({"id": "a", "household": "hh_x"}, know, home), "legame diretto")
	assert_true(Artists.knows_of({"id": "b", "household": "hh_a"}, know, home), "la sua famiglia")
	assert_false(Artists.knows_of({"id": "c", "household": "hh_c"}, know, home), "un amico di quella famiglia, senza legami né passaggi")
	var bar := func(m: int) -> String: return Artists.BAR if m == 600 else "h"
	assert_true(Artists.knows_of({"id": "c", "household": "hh_c"}, know, bar), "passa dal bar alle 10")
	var late := func(m: int) -> String: return Artists.BAR if m >= 1140 else "h"
	assert_false(Artists.knows_of({"id": "c", "household": "hh_c"}, know, late), "dopo le 19 non conta")


## The audience of an evening of a firm: only who knows of it, can afford
## the ticket and has no lesson that evening; drop_in with no `also` gives
## exactly the listeners of today.
func test_b2_audience() -> void:
	_town_world()
	_book()
	var id: String = d.s["evenings"]["booked"].keys()[0]
	var e := _ev(id)
	fw.links[FakeWorld.NpcInteractions.key("v_0", me)] = {"warmth": {}}
	fw.links[FakeWorld.NpcInteractions.key("v_1", me)] = {"warmth": {}}
	town.money["hh_v1"] = 0
	var know: Dictionary = ar._aware(fw.people_by_id[me], fid, d.s)
	assert_true(ar._listens(fw.people_by_id["v_0"], e, know, d.s, town), "al corrente e può pagare")
	assert_false(ar._listens(fw.people_by_id["v_1"], e, know, d.s, town), "non può pagare il biglietto")
	assert_false(ar._listens(fw.people_by_id["v_2"], e, know, d.s, town), "non al corrente")
	(_wk()["slots"].get_or_add("v_0", {}) as Dictionary)["0:3"] = "b77"
	assert_false(ar._listens(fw.people_by_id["v_0"], e, know, d.s, town), "ha una lezione quella sera")
	var desk: RefCounted = ar.desk
	var plain: Array = desk.drop_in(fw.people_by_id[me], "bar", 1140)
	var none: Array = desk.drop_in(fw.people_by_id[me], "bar", 1140, [], Callable())
	var all: Array = desk.drop_in(fw.people_by_id[me], "bar", 1140, [], func(_p: Dictionary) -> bool: return true)
	assert_eq(none, plain, "senza criterio, come oggi")
	assert_eq(all, plain, "un criterio che ammette tutti, come oggi")
	var no_v3: Array = desk.drop_in(fw.people_by_id[me], "bar", 1140, [], func(p: Dictionary) -> bool: return p["id"] != "v_3")
	assert_eq(no_v3, plain.filter(func(p: Dictionary) -> bool: return p["id"] != "v_3"), "il criterio toglie solo chi esclude")
	_free_world()


## A3, E28: the week of the evening over, enterprise_desk closes it as
## missed before anything else, even with no economy.
func test_b2_settle_from_the_desk_without_economy() -> void:
	_town_world()
	_book()
	var id: String = d.s["evenings"]["booked"].keys()[0]
	const Store := preload("res://scripts/core/config_store.gd")
	var store: Store = (Engine.get_main_loop() as SceneTree).root.get_node("Config").get("store")
	var was: Variant = store.get_value("enterprise.services")
	var from := store.source_of("enterprise.services")
	var span0 := Calendar.span
	var day0 := Calendar.anchor_day
	var date0 := Calendar.anchor_date
	store.set_value("enterprise.services", true, "test")
	Calendar.span = 1
	Calendar.anchor_day = 1
	Calendar.anchor_date = 0
	fw.clock.d = 8  # date 7: the week of the evening is over
	fw.economy = {}
	var Desk: GDScript = load("res://scripts/world/enterprise_desk.gd")
	var desk: RefCounted = Desk.new(fw)
	desk._services_week()
	var state: String = _ev(id)["state"]
	var again := _state()
	desk._services_week()
	var same := _state() == again
	store.set_value("enterprise.services", was, from)
	Calendar.span = span0
	Calendar.anchor_day = day0
	Calendar.anchor_date = date0
	assert_eq(state, "missed", "persa anche senza economia")
	assert_true(same, "una seconda volta non cambia niente")
	_free_world()


## Books as the game does: for today, date 0, the evening it then plays.
func _book(played: Dictionary = {}) -> void:
	ar._book_firms(d.s, town, int(town.now), played)


## The port of a town where one night of play is `span` days of calendar,
## as Calendar.weeks() gives it to Hours.advance.
class SpanTown extends "res://tests/support/fake_town.gd":
	var span := 7
	func weeks() -> float:
		return span / 7.0


## The calendar (P5 B2 review): live_week runs the day a night of play lands
## on, its evening included, and Hours.advance opens the register from that
## day. So a firm books today's evening only, whatever days_per_played_day
## is (1, 7, 14, 30, 60): never a later date, never a day jumped over.
func test_b2_books_today_for_every_span() -> void:
	for span: int in Calendar.SPANS:
		before_each()
		_town_world()
		var st := SpanTown.new()
		st.span = span
		st.now = 0
		st.people = town.people
		st.money = town.money
		town = st
		d.s["hours"]["weeks"] = {}
		d.s["hours"]["upto"] = -1
		Hours.advance(d.s, town)
		Calendar.span = span
		ar._book_firms(d.s, town, 0, {})
		var ev: Dictionary = d.s["evenings"]["booked"]
		assert_eq(ev.size(), 1, "giorni per notte %d: una serata" % span)
		var e: Dictionary = ev[ev.keys()[0]]
		assert_eq([int(e["week"]) + int(e["day"]), int(e["on"])], [0, 0], "giorni per notte %d: per oggi, prenotata oggi" % span)
		var dates := []
		for wk: Dictionary in d.s["hours"]["weeks"].values():
			for b: Dictionary in (wk["books"] as Dictionary).values():
				dates.append(int(wk["start"]) + int(b["day"]))
		assert_eq(dates, [0], "giorni per notte %d: nel registro solo oggi, nessuna data futura" % span)
		_free_world()


## Booked before it is played: one call of the day books today's evening and
## plays it as tonight's evening; the next call does not book or play again.
func test_b2_book_then_play_same_day() -> void:
	_town_world()
	var out: Dictionary = _night()
	var ev: Dictionary = d.s["evenings"]["booked"]
	assert_eq(ev.size(), 1, "prenotata")
	var id: String = ev.keys()[0]
	assert_true(out["seen"], "e già la serata di stasera")
	assert_eq(fw.estate["gig"]["booking"], id, "proprio quella")
	assert_true(out["busy"].has(me), "niente serata personale oggi (D13, regola 1)")
	var used := _used()
	var money0: int = town.total()
	_night()
	assert_eq(d.s["evenings"]["booked"].size(), 1, "nessuna seconda prenotazione")
	assert_eq([_used(), town.total()], [used, money0], "né ore né soldi due volte")
	fw.people_by_id[me]["where"] = Artists.BAR
	ar._settle()
	ar._settle()
	assert_eq(_ev(id)["state"], "done", "suonata una volta")
	assert_eq(_used(), used, "ore spese una volta")
	_free_world()


## No week of the register holds today: nothing at all is written.
func test_b2_no_register_week_no_write() -> void:
	_town_world()
	d.s["hours"]["weeks"] = {}
	var before := _state()
	_book()
	assert_eq(_state(), before, "nessuna settimana aperta: niente scritto")
	assert_true(Artists.evening_of(d.s, 0).is_empty(), "nessuna serata possibile")
	_free_world()


## Services off: no booking, no playing, nothing written; artists.week as it
## was (the personal evenings are not kept from anyone).
func test_b2_services_off_nothing() -> void:
	_town_world()
	fw._firms.on = false
	var before := _state()
	var out: Dictionary = _night()
	assert_eq(out, {"busy": {}, "there": [], "seen": false}, "nessun effetto")
	assert_eq(_state(), before, "nessuna scrittura")
	_free_world()


## P5 B2 review (V3): one night as the game runs it: the evenings of today
## booked in the cycle of the services, then played by artists.
func _night() -> Dictionary:
	ar.book_firms_today(town)
	return ar._firms_today(PackedStringArray(), town)


## ---- B3: the money of the evenings of firms (A1-A5, P1-P3) ----

const Manager := preload("res://scripts/enterprise/manager.gd")
const Purse := preload("res://scripts/economy/purse.gd")

var acc := ""  # the firm's account


## The town of B2 with money: every family 4000 euro, the firm and the bar at
## zero, and p_fam in the performer's family. Everyone knows of the evening.
func _b3(owner: String = "") -> String:
	_town_world(owner)
	fw._purse = Purse.new()
	fw._purse.load_default()
	fw.people_by_id["p_fam"] = _villager("p_fam", "hh_p")
	town.people["p_fam"] = {"account": "hh_p", "age": 35, "skills": {}, "busy": 0.0, "fame": 50.0}
	_book()
	var id: String = d.s["evenings"]["booked"].keys()[0]
	for o: String in ["p_fam"] + range(12).map(func(i: int) -> String: return "v_%d" % i):
		fw.links[FakeWorld.NpcInteractions.key(o, me)] = {"warmth": {o: 100}}
	acc = str(Registry.firm(d.reg, fid)["account"])
	var a := {"hh_p": 400000, acc: 0, ArtDesk.BAR: 0}
	for i in 12:
		a["hh_v%d" % i] = 400000
	fw.economy = {"accounts": a, "ledger": []}
	return id


## Tonight's evening, seen: who listens goes to the bar, then it is played.
func _play() -> Dictionary:
	var out: Dictionary = _night()
	fw.people_by_id[me]["where"] = Artists.BAR
	for o: Dictionary in out["there"]:
		fw.people_by_id[o["id"]]["where"] = Artists.BAR
	ar._settle()
	return out


func _sum() -> int:
	var n := 0
	for k: String in fw.economy["accounts"]:
		n += int(fw.economy["accounts"][k])
	return n


func _rows(f: Callable) -> Array:
	return (fw.economy["ledger"] as Array).filter(f)


func _bal(a: String) -> int:
	return Purse.balance(fw.economy, a)


func _in() -> int:
	return int(d.s["firms"][fid].get("evenings_in", 0))


## E12, E13, E14, E21b, E26: ticket and tips to the firm, the round to the bar,
## 40% of the rounds from the bar to the firm; no money made; the ticket of the
## booking whatever the CPI is now, in the family's budget; evenings_in is what
## the firm really got.
func test_b3_e12_e13_money() -> void:
	var id := _b3()
	var ticket := int(_ev(id)["ticket"])
	fw.cpi = 2.0  # E26: the price stays the one of the booking
	var before := _sum()
	var out := _play()
	assert_eq(_ev(id)["state"], "done", "suonata")
	assert_eq(_sum(), before, "E13: nessun denaro creato né perso")
	var tk := _rows(func(r: Dictionary) -> bool: return r["reason"] == "biglietto")
	var listeners: Array = out["there"].filter(func(o: Dictionary) -> bool: return o["household"] != "hh_p")
	assert_true(listeners.size() > 0, "pubblico (%d)" % listeners.size())
	assert_eq(tk.size(), listeners.size(), "un biglietto per spettatore")
	for r: Dictionary in tk:
		assert_eq([r["to"], int(r["cents"])], [acc, ticket], "E12, E21b: al conto dell'impresa, al prezzo della prenotazione")
	var tips := _rows(func(r: Dictionary) -> bool: return r["reason"] == "mancia")
	for r: Dictionary in tips:
		assert_eq(r["to"], acc, "E12: mance all'impresa")
	var rounds := 0
	for r: Dictionary in _rows(func(r: Dictionary) -> bool: return r["reason"] == "un giro al bar"):
		assert_eq(r["to"], ArtDesk.BAR, "E12: giro al bar")
		rounds += int(r["cents"])
	var fee := int(rounds * 0.4 / 10.0) * 10
	var fees := _rows(func(r: Dictionary) -> bool: return r["reason"] == "serata di musica")
	if rounds > 0:
		assert_eq([fees.size(), fees[0]["from"], fees[0]["to"], int(fees[0]["cents"])], [1, ArtDesk.BAR, acc, fee], "quota del bar: 40% dal bar all'impresa")
	assert_eq(_bal(ArtDesk.BAR), rounds - fee, "al bar resta il resto")
	var t_tips := 0
	for r: Dictionary in tips:
		t_tips += int(r["cents"])
	assert_eq(_bal(acc), ticket * tk.size() + t_tips + fee, "cassa dell'impresa subito")
	assert_eq(_in(), _bal(acc), "A1: evenings_in uguale all'incassato")
	assert_eq(_rows(func(r: Dictionary) -> bool: return r["to"] == "hh_p").size(), 0, "nessun compenso alla famiglia del performer (E24)")
	var spent: Dictionary = d.s.get("spent", {})
	for o: Dictionary in listeners:
		assert_eq(spent.get(o["household"], []).map(func(x: Array) -> int: return int(x[1])), [ticket], "E14: biglietto nello spent di %s" % o["household"])
	assert_false(spent.has("hh_p"), "P1: le mance non entrano nello spent")
	_free_world()


## A3: the performer's family pays no ticket and no tips; its rounds stay.
func test_b3_a3_family() -> void:
	var id := _b3()
	var out: Dictionary = _night()
	d.s["evenings"]["audience"]["0"]["p_fam"] = id  # even counted in the audience
	for o: Dictionary in out["there"]:
		fw.people_by_id[o["id"]]["where"] = Artists.BAR
	fw.people_by_id["p_fam"]["where"] = Artists.BAR
	fw.people_by_id["p_fam"]["traits"] = {"generosity": 100}
	fw.people_by_id[me]["where"] = Artists.BAR
	ar._settle()
	assert_true(_rows(func(r: Dictionary) -> bool: return r["reason"] == "biglietto").size() > 0, "gli altri pagano il biglietto")
	for r: Dictionary in _rows(func(r: Dictionary) -> bool: return r["from"] == "hh_p"):
		assert_eq(r["reason"], "un giro al bar", "solo giri al bar dalla famiglia del performer")
	_free_world()


## A2: one payment for each booking: played again, or again after saving and
## loading, the evening moves no money.
func test_b3_a2_once_and_after_load() -> void:
	var id := _b3()
	var out := _play()
	var money := JSON.stringify(fw.economy)
	var got := _in()
	var g: Dictionary = fw.estate["gig"]
	var firm_cash := _bal(acc)
	ar.desk.perform(fw.people_by_id[me], g["instrument"], g["genre"], "bar", out["there"], 1140)
	assert_eq(_in(), got, "seconda esecuzione: niente nel libro")
	assert_eq(_bal(acc), firm_cash, "seconda esecuzione: niente all'impresa")
	assert_eq(JSON.stringify(fw.economy), money, "seconda esecuzione: nessun movimento, nemmeno come serata personale")
	assert_eq(_rows(func(r: Dictionary) -> bool: return r["reason"] == "biglietto").size(),
		(JSON.parse_string(money)["ledger"] as Array).filter(func(r: Dictionary) -> bool: return r["reason"] == "biglietto").size(), "seconda esecuzione: nessun biglietto")
	d.reg["work"] = JSON.parse_string(JSON.stringify(d.s))  # saved and loaded
	d.s = d.reg["work"]
	var after := JSON.stringify(fw.economy["accounts"])
	ar.desk.perform(fw.people_by_id[me], g["instrument"], g["genre"], "bar", out["there"], 1140)
	assert_eq(_ev(id)["state"], "done", "ancora suonata")
	assert_eq(_bal(acc), firm_cash, "dopo il caricamento: nessun incasso")
	assert_eq(int(d.s["firms"][fid].get("evenings_in", 0)), got, "dopo il caricamento: libro invariato")
	assert_true(after != "", "conti letti")
	_free_world()


## P2: a ticket that cannot be paid is not written: the family emptied after
## the audience was chosen pays nothing and the firm gets nothing for it.
func test_b3_p2_failed_payment_is_zero() -> void:
	var id := _b3()
	var out: Dictionary = _night()
	var poor: String = out["there"][0]["household"]
	fw.economy["accounts"][poor] = 0
	fw.people_by_id[me]["where"] = Artists.BAR
	for o: Dictionary in out["there"]:
		fw.people_by_id[o["id"]]["where"] = Artists.BAR
	var before := _sum()
	ar._settle()
	assert_eq(_rows(func(r: Dictionary) -> bool: return r["from"] == poor).size(), 0, "nessuna riga dalla famiglia senza soldi")
	assert_false(d.s.get("spent", {}).has(poor), "nessuno spent")
	assert_eq(_in(), _bal(acc), "nel libro solo il pagato")
	assert_eq(_sum(), before, "conservazione")
	assert_eq(_ev(id)["state"], "done", "suonata comunque")
	_free_world()


## E27: who fails the budget check is not in the audience and pays nothing.
func test_b3_e27_budget() -> void:
	_b3()
	town.money["hh_v0"] = 0
	var out := _play()
	assert_false(out["there"].any(func(o: Dictionary) -> bool: return o["id"] == "v_0"), "fuori dal pubblico")
	assert_eq(_rows(func(r: Dictionary) -> bool: return r["from"] == "hh_v0").size(), 0, "nessuna riga di pagamento")
	_free_world()


## E15: nobody comes: no money, evenings_in 0, the evening is done.
func test_b3_e15_empty() -> void:
	var id := _b3()
	fw.links = {}
	var before := JSON.stringify(fw.economy)
	_night()
	fw.people_by_id[me]["where"] = Artists.BAR
	ar._settle()
	assert_eq(_ev(id)["state"], "done", "suonata")
	assert_eq(JSON.stringify(fw.economy), before, "nessun denaro inventato")
	assert_eq(_in(), 0, "evenings_in 0")
	_free_world()


## A1, E16: the firm's next week reads evenings_in into its sales, clears it,
## and so the firm does not close for no_clients.
func test_b3_e16_next_week() -> void:
	_show()
	d.s["firms"][fid]["evenings_in"] = 5000
	for i in 6:
		d.week()
		if i == 0:
			assert_eq(int((d.s["firms"][fid]["book"] as Array)[-1]["sales"]), 5000, "nel libro della settimana dopo")
			assert_false(d.s["firms"][fid].has("evenings_in"), "letto e azzerato")
		if d.s["firms"].has(fid):
			d.s["firms"][fid]["evenings_in"] = 5000
	assert_true(d.s["firms"].has(fid), "aperta: niente no_clients")


## P3: the firm closes with evenings not yet in the book: its cash goes to the
## owners once, nothing made or lost; later money is not written anywhere.
func test_b3_p3_close_pending() -> void:
	_show()
	var a := str(Registry.firm(d.reg, fid)["account"])
	d.s["firms"][fid]["evenings_in"] = 3000
	var before: int = town.total()
	var cash: int = town.balance(a)
	var mine: int = town.balance("hh_p")
	Manager.close(d.s, Registry.firm(d.reg, fid), caps, town, "test")
	assert_eq(town.total(), before, "nessun denaro creato né perso")
	assert_eq(town.balance(a), 0, "cassa vuota")
	assert_eq(town.balance("hh_p") - mine, cash, "la cassa ai titolari, una volta")
	assert_false(d.s["firms"].has(fid), "impresa chiusa")
	Evenings.earn(d.s, fid, 1000)
	assert_false(d.s["firms"].has(fid), "il conteggio pendente non torna")


## A3, deterministic: the first town seed where the performer's family stands
## a round. The round goes to the bar and its 40% to the firm, with the others.
func test_b3_a3_family_round() -> void:
	var found := false
	for sd in range(1, 200):
		before_each()
		var id := _b3()
		fw.population["seed"] = sd
		var out: Dictionary = _night()
		for o: Dictionary in out["there"]:
			fw.people_by_id[o["id"]]["where"] = Artists.BAR
		fw.people_by_id["p_fam"]["where"] = Artists.BAR
		fw.people_by_id[me]["where"] = Artists.BAR
		ar._settle()
		var mine := _rows(func(r: Dictionary) -> bool: return r["from"] == "hh_p")
		if mine.is_empty():
			_free_world()
			continue
		found = true
		print("giro della famiglia al seme %d" % sd)
		assert_eq(mine.map(func(r: Dictionary) -> String: return r["reason"]).filter(func(x: String) -> bool: return x != "un giro al bar"), [], "solo giri")
		assert_eq(mine[0]["to"], ArtDesk.BAR, "il giro della famiglia va al bar")
		var rounds := 0
		for r: Dictionary in _rows(func(r: Dictionary) -> bool: return r["reason"] == "un giro al bar"):
			rounds += int(r["cents"])
		var fee := _rows(func(r: Dictionary) -> bool: return r["reason"] == "serata di musica")
		assert_eq([fee[0]["from"], fee[0]["to"], int(fee[0]["cents"])], [ArtDesk.BAR, acc, int(rounds * 0.4 / 10.0) * 10], "40% dei giri, famiglia compresa, all'impresa")
		assert_eq(_ev(id)["state"], "done", "suonata")
		_free_world()
		break
	assert_true(found, "un seme con il giro della famiglia")


## ---- B4b: evenings through a save and a load (E17, E18) ----

## The register as the game saves and loads it: JSON text, then
## Registry.from_saved (enterprise_desk.loaded), the work state inside the
## register as in the game. The fake town is not saved.
func _reload() -> void:
	var reg: Dictionary = d.reg.duplicate()
	reg["work"] = d.s  # in the game the work state lives in the register
	var r := Registry.from_saved(JSON.parse_string(JSON.stringify(reg)))
	d.s = r["work"]
	r.erase("work")  # the drive keeps them apart, as before the load
	d.reg = r


## JSON reads every number as a float: compared as numbers, nothing else
## normalised (null, strings, booleans, keys and array order all count).
func _num(v: Variant) -> Variant:
	match typeof(v):
		TYPE_INT, TYPE_FLOAT:
			return float(v)
		TYPE_DICTIONARY:
			var o := {}
			for k: Variant in v:
				o[str(k)] = _num(v[k])
			return o
		TYPE_ARRAY:
			return v.map(_num)
	return v


## E17 (with the price after the load, A9): a booked evening and its ticket
## come back identical; played after the load, it is paid at the saved price
## even if the CPI changed, once.
func test_b4b_e17_booked_survives_load() -> void:
	_show()
	town.cpi_value = 1.0
	var id := Evenings.book(d.reg, d.s, fid, me, _at(1), LIKE, CAP, town)
	assert_true(id != "", "prenotata")
	var ev: Variant = _num(d.s["evenings"])
	var bk: Variant = _num(Hours.booking(d.s, id))
	var ticket := int(d.s["evenings"]["booked"][id]["ticket"])
	_reload()
	assert_eq(_num(d.s["evenings"]), ev, "serate identiche dopo il caricamento")
	assert_eq(_num(Hours.booking(d.s, id)), bk, "registro delle ore identico")
	assert_eq(int(d.s["evenings"]["booked"][id]["ticket"]), ticket, "stesso biglietto")
	town.cpi_value = 3.0
	var p := Evenings.play(d.reg, d.s, id)
	assert_eq([p["ticket"], p["firm"]], [ticket, fid], "suonata dopo il caricamento al prezzo salvato")
	assert_eq(Evenings.play(d.reg, d.s, id), {}, "una volta sola")
	_reload()
	assert_eq(d.s["evenings"]["booked"][id]["state"], "done", "done dopo un altro caricamento")
	assert_eq(Evenings.play(d.reg, d.s, id), {}, "done caricata: non si paga più")


## E18: an evening closed missed (B2) survives a save and a load with the same
## state and the same hours given back; settling again changes nothing.
func test_b4b_e18_missed_survives_load() -> void:
	_show()
	town.cpi_value = 1.0
	var id := Evenings.book(d.reg, d.s, fid, me, _at(1), LIKE, CAP, town)
	town.now = 7  # the week is over
	Evenings.settle(d.s, town)
	assert_eq(d.s["evenings"]["booked"][id]["state"], "missed", "persa")
	var ev: Variant = _num(d.s["evenings"])
	var bk: Variant = _num(Hours.booking(d.s, id))
	var used := _used()
	_reload()
	assert_eq(_num(d.s["evenings"]), ev, "stessa serata persa")
	assert_eq(_num(Hours.booking(d.s, id)), bk, "stesso registro")
	assert_eq(Hours.booking(d.s, id)["b"]["state"], "missed", "persa anche nel registro")
	assert_false((Hours.booking(d.s, id)["week"]["slots"].get(me, {}) as Dictionary).has("1:3"), "fascia ancora libera")
	assert_eq(_used(), used, "stesse ore restituite")
	var after := _state()
	Evenings.settle(d.s, town)
	assert_eq(_state(), after, "chiudere di nuovo non cambia niente")
	assert_eq(Evenings.play(d.reg, d.s, id), {}, "una persa non si paga mai")


## ---- Before B5: integrated scenarios for E8, E11, E24, E25 ----

## E24: the performer is an employee. The evening pays the firm; the
## employee gets no row for it, only the existing wage on ordinary hours
## (the 1.5 fixed hours of the evening are not paid), and no share of the
## profit, which goes to the owners only.
func test_pre_b5_e24_employee_performer() -> void:
	town.people["p_o"] = {"account": "hh_o", "age": 50, "skills": {}, "busy": 0.0, "fame": 0.0}
	town.money["hh_o"] = 400000
	var id := _b3("p_o")
	assert_eq(Crew.members(d.s, fid).filter(func(c: Dictionary) -> bool: return c["who"] == me)[0]["role"], "helper", "me è dipendente")
	assert_eq(_ev(id)["who"], me, "la serata è del dipendente")
	var out := _play()
	assert_true(out["there"].size() > 0, "pubblico")
	assert_eq(_ev(id)["state"], "done", "suonata")
	assert_true(_bal(acc) > 0, "l'impresa incassa")
	assert_eq(_rows(func(r: Dictionary) -> bool: return r["to"] == "hh_p").size(), 0, "nessuna riga di compenso al dipendente per la serata")
	assert_near(float(d.s["firms"][fid]["fixed"].get(me, 0.0)), 1.5, 0.001, "1,5 ore fisse della serata")
	var firm := Registry.firm(d.reg, fid)
	town.money[firm["account"]] = 1000000
	assert_eq(Manager._wages(d.s, firm, caps, town), 0, "le ore della serata non si pagano")
	Crew.book(d.s, fid, me, 3.0)
	assert_eq(Manager._wages(d.s, firm, caps, town), int(3.0 * town.hour_value(Manager._main_skill(d.s, fid, town, me), town.skill(me, Manager._main_skill(d.s, fid, town, me)))), "solo il salario delle ore ordinarie")
	assert_eq(Registry.split(firm, 10000).map(func(x: Array) -> String: return x[0]), ["p_o"], "gli utili vanno solo ai titolari")
	_free_world()


## E8: who does not know of the evening is not in its audience and pays no
## ticket, even at the bar; who knows of it may be.
func test_pre_b5_e8_unaware_not_in_audience() -> void:
	var id := _b3()
	for i in range(6, 12):  # v_6..v_11: no link, no family of a member, never at the bar by day
		fw.links.erase(FakeWorld.NpcInteractions.key("v_%d" % i, me))
	var out: Dictionary = _night()
	var aud: Dictionary = d.s["evenings"]["audience"].get("0", {})
	for i in range(6, 12):
		assert_false(aud.has("v_%d" % i), "v_%d non al corrente: fuori dal pubblico" % i)
	assert_true(aud.keys().any(func(k: String) -> bool: return int(k.substr(2)) < 6), "chi è al corrente può esserci")
	for i in 12:  # everyone at the bar when it is played
		fw.people_by_id["v_%d" % i]["where"] = Artists.BAR
	fw.people_by_id[me]["where"] = Artists.BAR
	ar._settle()
	for i in range(6, 12):
		var hh := "hh_v%d" % i
		assert_eq(_rows(func(r: Dictionary) -> bool: return r["from"] == hh and r["reason"] == "biglietto").size(), 0, "%s: nessun biglietto" % hh)
	assert_eq(_ev(id)["state"], "done", "suonata")
	assert_true(out["there"].size() > 0, "pubblico (%d)" % out["there"].size())
	_free_world()


## E11: the seen evening pays only who is really there at its hour
## (npc_where), once: a listener of the audience gone home pays nothing.
func test_pre_b5_e11_seen_pays_only_present_once() -> void:
	var id := _b3()
	var out: Dictionary = _night()
	assert_true(out["there"].size() >= 2, "almeno due spettatori (%d)" % out["there"].size())
	var gone: Dictionary = out["there"][0]
	fw.people_by_id[me]["where"] = Artists.BAR
	for o: Dictionary in out["there"]:
		fw.people_by_id[o["id"]]["where"] = Artists.BAR
	fw.people_by_id[gone["id"]]["where"] = gone["home"]  # in the audience, but at home at 19:00
	ar._settle()
	assert_eq(_rows(func(r: Dictionary) -> bool: return r["from"] == gone["household"]).size(), 0, "assente: nessuna riga")
	var present: Array = out["there"].slice(1)
	assert_true(present.all(func(o: Dictionary) -> bool: return _rows(func(r: Dictionary) -> bool: return r["from"] == o["household"] and r["reason"] == "biglietto").size() == 1), "presenti: un biglietto ciascuno")
	var n: int = (fw.economy["ledger"] as Array).size()
	ar._settle()
	assert_eq((fw.economy["ledger"] as Array).size(), n, "una volta sola")
	assert_eq(_ev(id)["state"], "done", "suonata")
	_free_world()


## E25: who is in the audience of a firm's evening is never chosen for a
## personal evening of the same date, even where drop_in would choose them;
## with no firm evening the personal evening has today's audience.
## The first town seed where drop_in would pick for the personal evening
## someone of the firm's audience (deterministic order of seeds).
func test_pre_b5_e25_personal_evening_audience() -> void:
	var found := false
	for sd in range(1, 200):
		before_each()
		_b3()
		fw.population["seed"] = sd
		fw.people_by_id["p_s"] = _villager("p_s", "hh_s", {"art": {"id": "guitar"}, "gear": ["obj_guitar"], "skills": {"guitar": 60.0}})
		for i in 12:
			fw.links[FakeWorld.NpcInteractions.key("v_%d" % i, "p_s")] = {"warmth": {"v_%d" % i: 100}}
		var desk: RefCounted = ar.desk
		var free: Array = desk.drop_in(fw.people_by_id["p_s"], "bar", 1140)  # today's audience, no firm evening counted
		var out: Dictionary = _night()
		var taken: Array = out["there"]
		if not free.any(func(p: Dictionary) -> bool: return p in taken):
			_free_world()
			continue
		found = true
		print("E25: seme %d" % sd)
		var mine: Array = desk.drop_in(fw.people_by_id["p_s"], "bar", 1140, taken)
		assert_false(mine.any(func(p: Dictionary) -> bool: return p in taken), "nessuno del pubblico d'impresa nella serata personale")
		assert_eq(mine, free.filter(func(p: Dictionary) -> bool: return not p in taken), "tolti solo loro")
		_free_world()
		break
	assert_true(found, "un seme in cui drop_in avrebbe scelto qualcuno del pubblico d'impresa")
	before_each()
	_town_world()  # no firm evening booked today
	fw.people_by_id["p_s"] = _villager("p_s", "hh_s", {"art": {"id": "guitar"}, "gear": ["obj_guitar"], "skills": {"guitar": 60.0}})
	for i in 12:
		fw.links[FakeWorld.NpcInteractions.key("v_%d" % i, "p_s")] = {"warmth": {"v_%d" % i: 100}}
	var none: Dictionary = ar._firms_today(PackedStringArray(), town)
	assert_eq(none["there"], [], "nessuna serata d'impresa: nessuno tolto")
	assert_eq(ar.desk.drop_in(fw.people_by_id["p_s"], "bar", 1140, none["there"]), ar.desk.drop_in(fw.people_by_id["p_s"], "bar", 1140), "stesso pubblico di oggi")
	_free_world()
