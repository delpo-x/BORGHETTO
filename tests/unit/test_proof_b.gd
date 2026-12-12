extends "res://tests/framework/test_case.gd"
## Proofs B and C of FASE_2_SERVIZI.md. B: ten activities written as data
## after the code was frozen, each founded by the villagers best at its
## skills and left alone. C: the same with no catalogue of trades.

const Caps := preload("res://scripts/enterprise/capabilities.gd")
const Compiler := preload("res://scripts/enterprise/compiler.gd")
const FakeTown := preload("res://tests/support/fake_town.gd")
const Drive := preload("res://tests/support/services_drive.gd")
const Hours := preload("res://scripts/enterprise/hours.gd")
const Crew := preload("res://scripts/enterprise/crew.gd")

var caps: RefCounted
var data: Dictionary
var trace: Array = []  # the state of the firms after each week (P2 step 2)
var checked := 0


func before_each() -> void:
	caps = Caps.new()
	caps.load_default()
	data = JSON.parse_string(FileAccess.get_file_as_string("res://tests/support/proof_b.json"))


func test_proof_b_ten_activities() -> void:
	_run(false)


func test_proof_c_without_catalogues() -> void:
	_run(true)


## P2 step 2 (R6), changed by the P5 B2 review (V3). Before V3 the register
## changed nothing in D-180 and the two runs were the same week by week.
## V3 changes that on purpose, with the register only: the weekly hours are
## shared by calendar week between fixed bookings (lessons, before the
## ordinary work) and ordinary work, so from the first lessons on the two
## runs part. What still holds: the first week, before any lesson, is the
## same; the hours left before each week are the same with and without the
## register (_same_hours); and in every calendar week of the register no
## member gives a firm more than their weekly hours, fixed and ordinary
## together (over).
func test_hours_register_leaves_d180_as_it_was() -> void:
	for empty: bool in [false, true]:
		Hours.off = true
		trace = []
		_run(empty)
		var before := trace.duplicate()
		Hours.off = false
		trace = []
		checked = 0
		over = []
		weeks_seen = 0
		_run(empty)
		assert_eq(trace.size(), before.size(), "26 settimane in tutti e due i casi")
		assert_true(trace[0] == before[0], "prima settimana uguale con e senza registro (%s)" % ["C" if empty else "B"])
		assert_true(checked > 0, "ore confrontate membro per membro")
		assert_true(weeks_seen > 0, "settimane del registro controllate")
		assert_eq(over, [], "mai oltre le ore settimanali, fisse e ordinarie insieme (%s)" % ["C" if empty else "B"])
		print("    registro ore V3: %d confronti di ore per membro, %d settimane-membro entro il tetto" % [checked, weeks_seen])


var over: Array = []
var weeks_seen := 0


## V3: in every open week, fixed + ordinary of a member for a firm is at
## most their weekly hours for it (crew "hours", the top of H).
func _within_weeks(d: RefCounted) -> void:
	if not Hours.on(d.s):
		return
	for k: String in d.s["hours"]["weeks"]:
		var wk: Dictionary = d.s["hours"]["weeks"][k]
		for fid: String in d.s["firms"]:
			for c: Dictionary in d.s["firms"][fid]["crew"]:
				var used := Hours.fixed_of(d.s, int(wk["start"]), fid, c["who"]) + Hours.ord_of(d.s, int(wk["start"]), fid, c["who"])
				weeks_seen += 1
				if used > float(c["hours"]) + 0.001:
					over.append([k, fid, c["who"], used, c["hours"]])


func test_impossible_ones_say_why() -> void:
	var town := FakeTown.new(20, 3)
	for def: Dictionary in data["impossible"]:
		var r := Compiler.check(def, caps, town)
		assert_ne(r["status"], "ready", def["title"])
		assert_true(str(r.get("cause", "")) != "", "%s: %s" % [def["title"], r])
		print("  %s: %s %s" % [def["title"], r["status"], r["cause"]])


func _run(empty: bool) -> void:
	var town := FakeTown.new(60, 21, empty)
	var d := Drive.new(town, caps)
	var start: int = town.total()
	var firms := {}
	var taken := {}
	for a: Dictionary in data["activities"]:
		var need_skills := {}
		for def: Dictionary in a["services"]:
			assert_eq(Compiler.check(def, caps, town)["status"], "ready", "%s: %s" % [def["title"], Compiler.check(def, caps, town)])
			for st: Dictionary in def["steps"]:
				if st.has("skill"):
					need_skills[st["skill"]] = true
		if need_skills.is_empty():  # no skill named: whoever is best at trading proposes it
			need_skills["negotiation"] = true
		var owners: Array = []
		for sk: String in need_skills:
			var best := ""
			for id: String in town.people:
				if id.begins_with("p_") and not taken.has(id) and (best == "" or town.skill(id, sk) > town.skill(best, sk)):
					best = id
			if best != "" and not owners.any(func(o: Array) -> bool: return o[0] == best):
				owners.append([best, 0, 12])
				taken[best] = true
		for o: Array in owners:
			o[1] = 10000 / owners.size()
		var acc: String = town.person(owners[0][0])["account"]  # their own savings, nothing given
		var f := d.found(a["services"], owners, int(town.balance(acc)) / 3)
		assert_false(f.is_empty(), a["name"])
		firms[f["id"]] = a["name"]
	for i in 26:
		_same_hours(d, town)
		d.week()
		trace.append(_state(d))
		_within_weeks(d)
	assert_eq(town.total(), start, "nessun soldo creato o perso")
	assert_eq(d.faults.size(), 0, ", ".join(d.faults))
	var lines: Array = []
	var working := 0
	for fid: String in firms:
		var paid := int(d.s["firms"].get(fid, {}).get("paid_n", 0))
		var shut: Array = d.closed.filter(func(c: Array) -> bool: return c[0] == fid)
		if paid > 0:
			working += 1
		lines.append("%s: pagati %d%s, clienti persi %s" % [firms[fid], paid, (", chiusa: " + str(shut[0][1])) if not shut.is_empty() else "", d.why.get(fid, "nessuno" if paid > 0 else "mai cercata: nessuna domanda o nessun pezzo da vendere")])
	print("  prova %s:\n    %s\n    esiti %s" % ["C" if empty else "B", "\n    ".join(lines), d.seen])
	# a lesson of a firm teaches as a mentor, never as work (P2, step 1), and
	# what is learnt is the hours really done (step 3)
	var lessons: Array = town.learned.filter(func(x: Array) -> bool: return x[3] == "mentor")
	if int(d.seen.get("learn:firm", 0)) > 0:
		assert_true(lessons.size() > 0, "le lezioni delle imprese insegnano con la fonte mentor")
	for x: Array in lessons:  # P2 step 3: the hours done, at most 3 a week (Lessons.study)
		assert_true(float(x[2]) > 0.0 and float(x[2]) <= 3.0 * town.weeks(), "ore di lezione fatte, mai più di 3 a settimana: %s" % [x])
	print("    lezioni con fonte mentor: %d, ore %.2f" % [lessons.size(), lessons.reduce(func(a: float, x: Array) -> float: return a + float(x[2]), 0.0)])
	# every activity that closed says why; none is helped to live
	for c: Array in d.closed:
		assert_true(str(c[1]) in ["no_clients", "no_money", "owner_gone"], str(c))
	assert_true(working >= 1, "almeno un'attività lavora")


## Before a week. Before V3: the hours left from the register and from the
## old reckoning were the same number. V3 (P5 B2 review): with the register
## the hours of a stretch are the quotas of the calendar weeks it touches,
## so they are no longer weekly hours times the weeks of the stretch; what
## holds is that they are never below 0 and never above the weekly hours of
## each week touched, added up.
func _same_hours(d: RefCounted, town: RefCounted) -> void:
	if not Hours.on(d.s):
		return
	var cap := float(caps.data["hours_cap"])
	var touched := Hours.touched(town).size()
	for fid: String in d.s["firms"]:
		var with_reg := Crew.hours_left_peek(d.s, fid, town, cap)
		for c: Dictionary in d.s["firms"][fid]["crew"]:
			if with_reg.has(c["who"]):
				var h := float(with_reg[c["who"]])
				assert_true(h >= 0.0 and h <= float(c["hours"]) * touched + 0.001, "ore rimaste di %s per %s entro le settimane toccate: %.2f" % [fid, c["who"], h])
		checked += with_reg.size()

## The firms' state with the register's own part left out.
func _state(d: RefCounted) -> String:
	var s: Dictionary = d.s.duplicate(true)
	s.erase("hours")
	s.erase("v")
	s.erase("evenings")  # P5 B4a: born empty with the register, like "hours" and "v"
	for fid: String in s.get("firms", {}):  # P5 B2 review (V3): the counters of the register
		for k: String in ["fixed", "quota", "recorded"]:
			(s["firms"][fid] as Dictionary).erase(k)
	return JSON.stringify([s, d.reg, d.seen, d.closed, d.town.paid], "", true)
