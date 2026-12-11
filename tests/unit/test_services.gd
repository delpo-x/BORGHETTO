extends "res://tests/framework/test_case.gd"
## Phase 2: service firms made of steps (FASE_2_SERVIZI.md). The firm of
## proof A is written here, as a villager would propose it: it is not in the
## game's data or code.

const Caps := preload("res://scripts/enterprise/capabilities.gd")
const Compiler := preload("res://scripts/enterprise/compiler.gd")
const Stock := preload("res://scripts/enterprise/stock.gd")
const Orders := preload("res://scripts/enterprise/orders.gd")
const Registry := preload("res://scripts/enterprise/registry.gd")
const FakeTown := preload("res://tests/support/fake_town.gd")
const Drive := preload("res://tests/support/services_drive.gd")

## Proof A: mobile workshop that recovers and restores.
const LAB_FIX := {"title": "Laboratorio itinerante: riparazione a domicilio", "need": "broken_thing", "steps": [
	{"do": "travel", "to": "client"}, {"do": "inspect", "on": "piece", "skill": "observation"}, {"do": "repair", "on": "piece", "skill": "wood"}]}
const LAB_REDO := {"title": "Laboratorio itinerante: restauro", "need": "worn_thing", "steps": [
	{"do": "travel", "to": "client"}, {"do": "inspect", "on": "piece", "skill": "observation"}, {"do": "collect", "on": "piece"},
	{"do": "travel", "to": "base"}, {"do": "repair", "on": "piece", "skill": "wood"}, {"do": "restore", "on": "piece", "skill": "creativity"},
	{"do": "travel", "to": "client"}, {"do": "deliver", "on": "piece", "to": "client"}]}
const LAB_SELL := {"title": "Laboratorio itinerante: mobili recuperati", "need": "want_thing", "steps": [
	{"do": "acquire", "on": "piece"}, {"do": "travel", "to": "base"}, {"do": "inspect", "on": "piece", "skill": "observation"},
	{"do": "repair", "on": "piece", "skill": "wood"}, {"do": "restore", "on": "piece", "skill": "creativity"},
	{"do": "sell", "on": "piece"}, {"do": "travel", "to": "client"}, {"do": "deliver", "on": "piece", "to": "client"}]}

var caps: RefCounted
var town: RefCounted


func before_each() -> void:
	caps = Caps.new()
	caps.load_default()
	town = FakeTown.new()


func check(def: Dictionary, ctx: Dictionary = {}) -> Dictionary:
	return Compiler.check(def, caps, town, ctx)


func test_data_loads() -> void:
	assert_eq(caps.data["capabilities"].size(), 12)
	for t: String in town.things:
		assert_true(town.things[t].has("field") and town.things[t].has("new"), t)


func test_the_lab_is_valid() -> void:
	assert_eq(check(LAB_FIX)["status"], "ready", str(check(LAB_FIX)))
	assert_eq(check(LAB_SELL)["status"], "ready", str(check(LAB_SELL)))
	assert_eq(check(LAB_REDO)["status"], "ready", str(check(LAB_REDO)))
	assert_eq(Compiler.label(LAB_REDO, caps), "Perizia, ritiro, riparazione, restauro e consegna")


## Every cause of refusal is reached, and says what is missing.
func test_every_refusal_has_its_cause() -> void:
	var cases := [
		[{"need": "broken_thing", "steps": LAB_FIX["steps"]}, "invalid", "no_title"],
		[{"title": "Cura degli animali", "need": "broken_thing", "steps": [{"do": "heal", "on": "piece"}]}, "missing_engine", "capability:heal"],
		[{"title": "Prova", "need": "nothing", "steps": LAB_FIX["steps"]}, "invalid", "need:nothing"],
		[{"title": "Prova", "need": "broken_thing", "steps": []}, "invalid", "no_steps"],
		[{"title": "Prova", "need": "broken_thing", "steps": [{"do": "repair", "on": "piece"}]}, "invalid", "missing:repair:skill"],
		[{"title": "Prova", "need": "broken_thing", "steps": [{"do": "repair", "on": "piece", "skill": "wood", "colour": "red"}]}, "invalid", "param:repair:colour"],
		[{"title": "Prova", "need": "broken_thing", "steps": [{"do": "repair", "on": "piece", "skill": "juggling"}]}, "missing_means", "skill_unknown:juggling"],
		[{"title": "Prova", "need": "broken_thing", "steps": [{"do": "deliver", "on": "piece", "to": "client"}]}, "invalid", "deliver_without_thing"],
		[{"title": "Prova", "need": "broken_thing", "steps": [{"do": "travel", "to": "client"}, {"do": "collect", "on": "piece"}, {"do": "travel", "to": "base"}, {"do": "repair", "on": "piece", "skill": "wood"}]}, "invalid", "keeps_client_thing"],
		[{"title": "Prova", "need": "broken_thing", "steps": [{"do": "travel", "to": "client"}, {"do": "clean", "on": "piece"}]}, "invalid", "no_effect:fixed"],
		[{"title": "Prova", "need": "want_thing", "steps": [{"do": "acquire", "on": "piece"}, {"do": "travel", "to": "client"}, {"do": "deliver", "on": "piece", "to": "client"}]}, "invalid", "deliver_unsold"],
		[{"title": "Prova", "need": "learn", "steps": [{"do": "repair", "on": "piece", "skill": "wood"}]}, "invalid", "no_piece:repair"],
		[{"title": "Prova", "need": "broken_thing", "steps": [{"do": "travel", "to": "client"}, {"do": "restore", "on": "piece", "skill": "wood"}]}, "invalid", "restore_away_from_bench"],
		[{"title": "Prova", "need": "want_thing", "steps": [{"do": "travel", "to": "client"}, {"do": "make", "skill": "wood", "thing": "chair"}]}, "invalid", "make_away_from_bench"],
		[{"title": "Lezioni di sesso a scolari", "need": "learn", "steps": [{"do": "teach", "skill": "culture"}]}, "invalid", "content:"],
	]
	for c: Array in cases:
		var r := check(c[0])
		assert_eq(r["status"], c[1], str(c[0].get("steps")) + " " + str(r))
		assert_true(str(r["cause"]).begins_with(c[2]), "%s invece di %s" % [r["cause"], c[2]])


func test_means_are_checked_before_every_order() -> void:
	var nobody := check(LAB_FIX, {"crew": [], "cash": 0})
	assert_eq(nobody["cause"], "people")
	var poor := check(LAB_FIX, {"crew": ["p_00_0"], "cash": 0, "space": true, "kind": "chair"})
	assert_eq(poor["status"], "missing_means")
	var no_room := check(LAB_REDO, {"crew": ["craft_wood"], "cash": 10000000, "space": false, "kind": "chair"})
	assert_eq(no_room["cause"], "space:bench", str(no_room))


## Every capability, on its own where it can be: the effect it promises.
func test_each_capability_does_what_it_says() -> void:
	var learn := {"title": "Lezioni di falegnameria", "need": "learn", "steps": [{"do": "teach", "skill": "wood"}]}
	var show := {"title": "Musica in piazza", "need": "leisure", "steps": [{"do": "travel", "to": "client"}, {"do": "entertain", "skill": "creativity"}]}
	var make := {"title": "Sedie nuove", "need": "want_thing", "steps": [{"do": "make", "skill": "wood", "thing": "chair"}, {"do": "sell", "on": "piece"}, {"do": "travel", "to": "client"}, {"do": "deliver", "on": "piece", "to": "client"}]}
	var clean := {"title": "Pulizia a casa", "need": "worn_thing", "steps": [{"do": "travel", "to": "client"}, {"do": "clean", "on": "piece"}, {"do": "repair", "on": "piece", "skill": "wood"}]}
	for d: Dictionary in [learn, show, make, clean]:
		assert_eq(check(d)["status"], "ready", d["title"] + " " + str(check(d)))
	var d := Drive.new(town, caps)
	town.money["craft_wood"] = 600000
	var f := d.found([learn, show, make], [["craft_wood", 10000, 30]], 500000)
	town.people["craft_wood"]["skills"]["creativity"] = 50.0
	var before: float = town.skill("p_01_0", "wood")
	var r := Orders.ask(d.s, {f["id"]: {"services": [learn], "fame": 50.0}}, caps, town, "hh_01", "p_01_0", "learn", "", {f["id"]: 30.0})
	assert_eq(r["by"], "firm", str(r))
	var r2 := Orders.ask(d.s, {f["id"]: {"services": [make], "fame": 50.0}}, caps, town, "hh_02", "", "want_thing", "chair", {f["id"]: 30.0})
	assert_eq(r2["by"], "firm", str(r2))
	d.week()
	d.week()
	assert_true(town.skill("p_01_0", "wood") > before, "ha imparato")
	assert_eq(d.s["done"].filter(func(o: Dictionary) -> bool: return o["id"] in [r["order"]["id"], r2["order"]["id"]] and o["state"] == "paid").size(), 2, str(d.s["done"]))
	assert_true(town.wear("hh_02", "chair") < 0.1, "sedia nuova a casa")
	assert_true(Stock.scraps(d.s, "chair").size() >= 1, "la vecchia è scartata, non sparita")
	assert_eq(d.faults.size(), 0, ", ".join(d.faults))


## Without the tools the work does not start; it starts when they are bought.
func test_no_tools_no_work() -> void:
	var d := Drive.new(town, caps)
	var f := d.found([LAB_FIX], [["craft_wood", 10000, 30]], 0)
	town.people["craft_wood"]["skills"]["observation"] = 40.0
	town.people["craft_wood"]["skills"]["creativity"] = 40.0
	town.wear_of["hh_03"]["chair"] = 1.0
	var o := Orders.open(d.s, f["id"], LAB_FIX, "hh_03", "", "broken_thing", "chair", 5000, 4.0, town)
	d.week()
	assert_true(o["state"] in ["accepted", "refused"] and o.get("paid", false) == false, o["state"])
	assert_true(town.wear("hh_03", "chair") >= 1.0)


## Save and load in every state of an order: the same town as without.
func test_save_and_load_in_every_state() -> void:
	var plain := _lab_town(false)
	var saved := _lab_town(true)
	assert_eq(saved.town.money, plain.town.money, "stessi soldi")
	assert_eq(saved.s["done"].size(), plain.s["done"].size())
	assert_eq(saved.faults.size(), 0, ", ".join(saved.faults))


func _lab_town(save: bool) -> RefCounted:
	var t := FakeTown.new(60, 11)
	var d := Drive.new(t, caps)
	d.save_each_week = save
	t.people["p_00_0"]["skills"].merge({"wood": 55.0, "observation": 40.0}, true)
	t.people["p_00_1"]["skills"].merge({"creativity": 60.0}, true)
	t.money["hh_00"] = 800000
	d.found([LAB_FIX, LAB_SELL], [["p_00_0", 6000, 30], ["p_00_1", 4000, 20]], 400000)
	for i in 10:
		d.week()
	return d


## Proof A: 26 weeks run by its villagers, the test does nothing but time.
func test_proof_a_mobile_lab_26_weeks() -> void:
	var t := FakeTown.new(60, 5)
	t.crafts.erase("wood")  # no carpenter in town: wood is repaired from out of town
	var d := Drive.new(t, caps)
	t.people["p_00_0"]["skills"].merge({"wood": 55.0, "observation": 40.0}, true)
	t.people["p_00_1"]["skills"].merge({"creativity": 60.0}, true)
	t.money["hh_00"] = 800000
	var start: int = t.total()
	var f := d.found([LAB_FIX, LAB_SELL], [["p_00_0", 6000, 30], ["p_00_1", 4000, 20]], 400000)
	assert_true(f["sites"].is_empty(), "senza locale")
	var workers := {}
	var custody_ok := true
	for i in 26:
		d.week()
		if d.s["firms"].has(f["id"]):
			for who: String in d.s["firms"][f["id"]]["used"]:
				workers[who] = true
		for id: String in d.s["pieces"]:
			var p: Dictionary = d.s["pieces"][id]
			if p["at"] == "firm" and p["owner"].begins_with("hh_") and p["keeper"] != f["id"]:
				custody_ok = false
	assert_eq(t.total(), start, "nessun soldo creato o perso")
	assert_eq(d.faults.size(), 0, ", ".join(d.faults))
	assert_true(custody_ok, "custodia del laboratorio, proprietà del cliente")
	var paid: Array = []
	paid.resize(int(d.s["firms"].get(f["id"], {}).get("paid_n", 0)))
	var charged: Array = t.paid.filter(func(x: Array) -> bool: return x[2] == f["account"] and str(x[4]).begins_with("servizio"))
	assert_eq(charged.size(), paid.size(), "ogni ordine pagato una volta")
	assert_true(workers.size() >= 2, "passi a persone diverse: %s" % [workers.keys()])
	print("  prova A: ordini pagati %d, chiusa %s, esiti %s" % [paid.size(), str(d.closed), str(d.seen)])


## Too much work: someone is taken on by the firm, not by the test.
func test_a_helper_comes_for_too_much_work() -> void:
	var t := FakeTown.new(140, 9)
	for hh: String in t.wear_of:
		t.wear_of[hh]["chair"] = 0.99
		t.wear_of[hh]["table"] = 0.99
	t.crafts.erase("wood")
	var d := Drive.new(t, caps)
	t.people["p_00_0"]["skills"].merge({"wood": 60.0, "observation": 50.0, "creativity": 50.0}, true)
	t.people["p_00_0"]["busy"] = 38.0
	t.money["hh_00"] = 800000
	var f := d.found([LAB_FIX], [["p_00_0", 10000, 10]], 600000)
	for i in 6:
		d.week()
	var hired: Array = d.s["firms"].get(f["id"], {}).get("hired", [])
	assert_false(hired.is_empty(), "nessuno assunto: " + str(d.s["firms"].get(f["id"], {}).get("book", []).slice(-2)))
	for p: String in t.people:
		var h := t.busy(p)
		for fid: String in d.s["firms"]:
			for c: Dictionary in d.s["firms"][fid]["crew"]:
				if c["who"] == p:
					h += float(c["hours"])
		assert_true(h <= 48.0, "%s oltre 48 ore" % p)


## Custody: a client's thing collected, worked at the bench and brought back;
## it stays the client's all the time.
func test_collected_thing_stays_the_clients() -> void:
	var d := Drive.new(town, caps)
	town.money["hh_00"] = 800000
	town.people["p_00_0"]["skills"].merge({"wood": 60.0, "observation": 50.0, "creativity": 50.0}, true)
	var f := d.found([LAB_REDO], [["p_00_0", 10000, 30]], 400000)
	town.wear_of["hh_05"]["chair"] = 0.9
	var o := Orders.open(d.s, f["id"], LAB_REDO, "hh_05", "", "worn_thing", "chair", 4000, 6.0, town)
	var pc: String = o["piece"]
	var states := {}
	for i in 3:
		if d.s["pieces"].has(pc):
			assert_eq(d.s["pieces"][pc]["owner"], "hh_05")
		states[o["state"]] = true
		d.week()
	assert_eq(o["state"], "paid", str(o["log"]))
	assert_true(town.wear("hh_05", "chair") < 0.5, "riparata")
	assert_false(d.s["pieces"].has(pc), "tornata a casa")
	assert_eq(d.faults.size(), 0, ", ".join(d.faults))


## No catalogue of trades or firms is a dependency of the engine (§1).
func test_engine_names_no_catalogue_or_trade() -> void:
	var words := {"jobs.json": true, "business.json": true, "professioni": true, "type_of": true}
	var jobs: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/definitions/procgen/jobs.json"))
	for j: Dictionary in jobs["jobs"]:
		words[str(j["id"])] = true
	var biz: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/definitions/economy/business.json"))
	for t: Dictionary in biz["types"]:
		words[str(t["id"])] = true
	var sk: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/definitions/simulation/skills.json"))
	for k: String in sk["jobs"]:
		words[k] = true
	var re := RegEx.create_from_string("[A-Za-z_][A-Za-z_0-9.]*")
	for file: String in ["capabilities", "compiler", "stock", "orders", "crew", "manager", "services", "port", "career", "founder", "hours", "lessons"]:
		var text := FileAccess.get_file_as_string("res://scripts/enterprise/%s.gd" % file)
		assert_false(text.is_empty(), file)
		for m: RegExMatch in re.search_all(text):
			assert_false(words.has(m.get_string()), "%s.gd nomina %s" % [file, m.get_string()])


## P5 B0: Services.to_v3 and migrate. A town whose stretch is two calendar weeks, as in
## test_hours.gd: weeks() is exactly 2, no rounding involved.
const Services := preload("res://scripts/enterprise/services.gd")
const Hours := preload("res://scripts/enterprise/hours.gd")


class TwoWeeks extends "res://tests/support/fake_town.gd":
	func weeks() -> float:
		return 2.0


## A D-181a work state (v 2, no register) moves to version 3: only "v"
## changes, everything else is exactly as it was; a second migration
## changes nothing. The state is a real one: the firm of proof A after
## eight weeks, open, with crew, at least one order (open or done), tools and its weekly accounts
## ("moves" records only closures, so it is empty while the firm is open).
func test_v2_work_state_moves_to_v3_and_nothing_else() -> void:
	var off_was: bool = Hours.off  # a static flag shared by every test
	Hours.off = false
	var t := FakeTown.new(60, 5)
	t.crafts.erase("wood")
	var d := Drive.new(t, caps)
	t.people["p_00_0"]["skills"].merge({"wood": 55.0, "observation": 40.0}, true)
	t.people["p_00_1"]["skills"].merge({"creativity": 60.0}, true)
	t.money["hh_00"] = 800000
	d.found([LAB_FIX, LAB_SELL], [["p_00_0", 6000, 30], ["p_00_1", 4000, 20]], 400000)
	for i in 8:
		d.week()
	var s: Dictionary = d.s
	assert_false((s["firms"] as Dictionary).is_empty(), "un'impresa nello stato")
	var crew := 0
	for fid: String in s["firms"]:
		crew += (s["firms"][fid]["crew"] as Array).size()
	assert_true(crew > 0, "personale nello stato")
	var book := 0
	for fid: String in s["firms"]:
		book += (s["firms"][fid]["book"] as Array).size()
	assert_true(book > 0, "libro settimanale dei conti nello stato")
	assert_false((s["tools"] as Dictionary).is_empty(), "attrezzi nello stato")
	assert_false((s["orders"] as Array).is_empty() and (s["done"] as Array).is_empty(), "ordini nello stato")
	s["v"] = 2
	s.erase("hours")  # a save of D-181a has no register
	var before := s.duplicate(true)
	Services.to_v3(s)
	assert_eq(int(s["v"]), 3, "versione 3")
	assert_false(s.has("hours"), "la migrazione non crea il registro")
	var a := s.duplicate(true)
	var b := before.duplicate(true)
	a.erase("v")
	b.erase("v")
	assert_eq(JSON.stringify(a, "", true), JSON.stringify(b, "", true), "tutto il resto identico")
	var once := JSON.stringify(s, "", true)
	Services.to_v3(s)
	assert_eq(JSON.stringify(s, "", true), once, "una seconda migrazione non cambia niente")
	Hours.off = off_was


## In the week the register is born after the migration, in Hours.advance,
## with the weeks its rule opens: one per calendar week of the stretch, the
## first at the date of the turn. Checked with a stretch of one week and of two.
func test_v2_week_makes_the_register_after_the_migration() -> void:
	var off_was: bool = Hours.off  # a static flag shared by every test
	Hours.off = false
	for t in [FakeTown.new(20, 4), TwoWeeks.new(20, 4)]:
		t.now = 14
		var n := int(t.weeks())  # 1 or 2, exact
		var r := Registry.empty()
		var s := Stock.empty()
		s["v"] = 2
		s.erase("hours")
		Services.week(r, s, caps, t)
		assert_eq(int(s["v"]), 4, "versione 4 (passando per la 3)")
		assert_true(s.has("hours"), "registro creato")
		var h: Dictionary = s["hours"]
		for k: String in ["next", "upto", "weeks"]:
			assert_true(h.has(k), "chiave del registro: " + k)
		var weeks: Dictionary = h["weeks"]
		var want: Array = []
		for i in n:
			want.append(str(14 + 7 * i))
		var got: Array = weeks.keys()
		got.sort()
		assert_eq(got, want, "settimane aperte (%d)" % n)
		assert_eq(int(h["upto"]), 14 + 7 * (n - 1), "upto all'ultima settimana aperta")
		assert_eq(int(h["next"]), 1, "nessuna prenotazione numerata")
		for k: String in weeks:
			var wk: Dictionary = weeks[k]
			for key: String in ["start", "load", "slots", "books", "unplaced"]:
				assert_true(wk.has(key), "chiave della settimana: " + key)
			assert_eq(int(wk["start"]), int(k), "inizio uguale alla chiave")
			assert_eq((wk["books"] as Dictionary).size(), 0, "nessuna prenotazione")
			assert_eq((wk["load"] as Dictionary).size(), 0, "nessun carico")
	Hours.off = off_was


## P5 B4a, E19a: a version 3 work state moves to version 4. Only "v" changes
## and an empty "evenings" is born; everything else is exactly as it was; a
## second migration changes nothing. A version 2 state gets there through
## version 3, and the register is still made by Hours.advance in the week.
func test_e19a_v3_work_state_moves_to_v4_and_only_evenings_is_born() -> void:
	var off_was: bool = Hours.off  # a static flag shared by every test
	Hours.off = false
	var t := FakeTown.new(60, 5)
	t.crafts.erase("wood")
	var d := Drive.new(t, caps)
	t.people["p_00_0"]["skills"].merge({"wood": 55.0, "observation": 40.0}, true)
	t.people["p_00_1"]["skills"].merge({"creativity": 60.0}, true)
	t.money["hh_00"] = 800000
	d.found([LAB_FIX, LAB_SELL], [["p_00_0", 6000, 30], ["p_00_1", 4000, 20]], 400000)
	for i in 8:
		d.week()
	var s: Dictionary = d.s
	assert_eq(int(s["v"]), 4, "lo stato in uso è già alla versione 4")
	s["v"] = 3
	s.erase("evenings")  # a save of P1 has no evenings
	var before := s.duplicate(true)
	Services.migrate(s)
	assert_eq(int(s["v"]), 4, "versione 4")
	assert_eq(s["evenings"], {"booked": {}, "audience": {}}, "serate vuote")
	var a := s.duplicate(true)
	var b := before.duplicate(true)
	for k: String in ["v", "evenings"]:
		a.erase(k)
		b.erase(k)
	assert_eq(JSON.stringify(a, "", true), JSON.stringify(b, "", true), "tutto il resto identico")
	var once := JSON.stringify(s, "", true)
	Services.migrate(s)
	assert_eq(JSON.stringify(s, "", true), once, "una seconda migrazione non cambia niente")
	var old := Stock.empty()
	old["v"] = 2
	old.erase("hours")
	var w := FakeTown.new(20, 4)
	w.now = 14
	Services.week(Registry.empty(), old, caps, w)
	assert_eq(int(old["v"]), 4, "da 2 a 4 passando per la 3")
	assert_eq(old["evenings"], {"booked": {}, "audience": {}}, "serate vuote anche da 2")
	assert_true(old.has("hours"), "il registro lo crea Hours.advance")
	Hours.off = off_was


class FakeWorld extends Node:
	var enterprise := {}


## P5 B4a, E19d: with the services off, services_on() leaves the register
## of enterprises as it was. A register with "work" (C2) keeps its versions
## and gets no evenings; one without it (C1, a town played with the services
## off) gets no "work" key at all. With the services on, enterprise.v
## becomes 4 and no evenings are written. The copy "pre-serate" made by
## world.gd is not checked here.
func test_e19d_services_off_write_nothing() -> void:
	var Desk: GDScript = load("res://scripts/world/enterprise_desk.gd")
	# The Config autoload (project.godot, /root/Config), reached as a node so
	# this file also compiles on its own; its store is typed as in config.gd.
	const Store := preload("res://scripts/core/config_store.gd")
	var store: Store = (Engine.get_main_loop() as SceneTree).root.get_node("Config").get("store")
	var was: Variant = store.get_value("enterprise.services")
	var from := store.source_of("enterprise.services")
	store.set_value("enterprise.services", false, "test")
	var with_work := {"firms": [], "services": {}, "lost": [], "v": 3, "work": {"v": 3, "firms": {}}}
	var without := {"firms": [], "services": {}, "lost": [], "v": 1}
	for e: Dictionary in [with_work, without]:
		var fw := FakeWorld.new()
		fw.enterprise = e.duplicate(true)
		var desk: RefCounted = Desk.new(fw)
		assert_false(desk.services_on(), "servizi spenti")
		assert_eq(fw.enterprise, e, "niente cambia: versioni, chiavi, nessuna serata")
		fw.free()
	store.set_value("enterprise.services", true, "test")
	var on := FakeWorld.new()
	on.enterprise = without.duplicate(true)
	assert_true((Desk.new(on) as RefCounted).services_on(), "servizi accesi")
	assert_eq(int(on.enterprise["v"]), 4, "acceso: enterprise.v a 4")
	assert_false((on.enterprise["work"] as Dictionary).has("evenings"), "le serate nascono solo in migrate")
	on.free()
	store.set_value("enterprise.services", was, from)
