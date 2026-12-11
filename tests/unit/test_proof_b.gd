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


## P2 step 2 (R6): the register of hours changes nothing in D-180. The same
## proof with and without it: every firm and member has the same hours left
## before every week, and after every week the firms are the same, hirings,
## orders taken or refused, hours used and outcomes included.
func test_hours_register_leaves_d180_as_it_was() -> void:
	for empty: bool in [false, true]:
		Hours.off = true
		trace = []
		_run(empty)
		var before := trace.duplicate()
		Hours.off = false
		trace = []
		checked = 0
		_run(empty)
		assert_eq(trace.size(), before.size(), "26 settimane in tutti e due i casi")
		for i in trace.size():
			assert_true(trace[i] == before[i], "settimana %d uguale con e senza registro (%s)" % [i + 1, "C" if empty else "B"])
		assert_true(checked > 0, "ore confrontate membro per membro")
		print("    registro ore: 26 settimane identiche, %d confronti di ore per membro" % checked)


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


## Before a week: for every firm and member, the hours left from the register
## and from the old reckoning are the same number.
func _same_hours(d: RefCounted, town: RefCounted) -> void:
	if not Hours.on(d.s):
		return
	var cap := float(caps.data["hours_cap"])
	for fid: String in d.s["firms"]:
		var with_reg := Crew.hours_left(d.s, fid, town, cap)
		Hours.off = true
		var old := Crew.hours_left(d.s, fid, town, cap)
		Hours.off = false
		assert_eq(with_reg, old, "ore rimaste di %s uguali con il registro" % fid)
		checked += with_reg.size()


## The firms' state with the register's own part left out.
func _state(d: RefCounted) -> String:
	var s: Dictionary = d.s.duplicate(true)
	s.erase("hours")
	s.erase("v")
	s.erase("evenings")  # P5 B4a: born empty with the register, like "hours" and "v"
	return JSON.stringify([s, d.reg, d.seen, d.closed, d.town.paid], "", true)
