extends "res://tests/framework/test_case.gd"
## The player's divorce (Complete SP, chapter 3, SPECIFICA_DIVORZIO): the
## player asks for the separation from their spouse and pays the fee; the
## marriage holds for 182 calendar days, then ends in a divorce. Meanwhile a
## reconciliation at warmth 70 brings the pair back to married; a death leaves
## a widow(er) with the inheritance; a move out of town changes nothing.
## anna is the player's wife: she lives in h1 (her own home) with her son kid;
## bea lives alone in h2, rented. The player lives in flat casa#5.

const World := preload("res://scripts/world/world.gd")
const Courtship := preload("res://scripts/social/courtship.gd")
const Calendar := preload("res://scripts/simulation/calendar.gd")

const PlayerScript := preload("res://scripts/world/player.gd")
const FEE := 120000

var w: Node
var panel: RefCounted
var _span0: int
var _aday0: int
var _adate0: int


func _fake(src: String) -> Object:
	var s := GDScript.new()
	s.source_code = src
	s.reload()
	return s.new()


func _load(src: String) -> GDScript:
	var s := GDScript.new()
	s.source_code = src
	s.reload()
	return s


func before_each() -> void:
	if is_instance_valid(w):
		w.free()
	_span0 = Calendar.span
	_aday0 = Calendar.anchor_day
	_adate0 = Calendar.anchor_date
	Calendar.span = 7
	Calendar.anchor_day = 1
	Calendar.anchor_date = 0
	w = World.new()
	w._courtship.load_default()
	w._couples.load_default()
	w._ops.load_default()
	w._housing.load_default()
	w._lifecycle.load_default()
	w._purse.load_default()
	w._market.load_default()
	w._vmoney.load_default()
	w._legal.load_default()
	w.economy = {"accounts": {"player": 500000, "h1": 1000, "h2": 500, "fuori": 0, "comune": 0, "bld_palazzo_uffici": 0}, "ledger": []}
	panel = _fake("extends RefCounted\nvar npc_id := \"\"\nvar lines: Array = []\nvar court: Array = []\nfunc add_line(who: String, text: String, mine: bool) -> void:\n\tlines.append([who, text])\nfunc set_courtship(c: Array, _s: String) -> void:\n\tcourt = c.map(func(a: Dictionary) -> String: return a[\"id\"])\nfunc set_actions(_a: Array, _b: Array, _c: Array) -> void:\n\tpass\n")
	var hud := CanvasLayer.new()
	hud.set_script(_load("extends CanvasLayer\nvar dialogue_panel: RefCounted\nvar shown: Array = []\nfunc show_message(t: String, b: String) -> void:\n\tshown.append(b)\n"))
	hud.dialogue_panel = panel
	w._hud = hud
	w._gen = _fake("extends RefCounted\nvar jobs_cat := {\"jobs\": [{\"id\": \"lawyer\", \"workplace\": \"bld_palazzo_uffici\"}]}\nvar attraction := Love.new()\nclass Love:\n\tfunc attraction(_a: Dictionary, _b: Dictionary) -> int:\n\t\treturn 100\n")
	w.player = {"gender": "M", "age": 30}
	w.clock.total_minutes = 1440 * 10 + 600
	w.population = {"seed": 1, "people": [], "households": [{"id": "h1", "kind": "family", "members": [], "home": "casa", "unit": 0, "renter": false},
		{"id": "h2", "kind": "single", "members": [], "home": "casa", "unit": 1, "renter": true}]}
	w.owned_units = {"casa#5": true}
	w.residence = {"home": "casa#5", "next": "", "here": ""}
	_person("anna", "h1", 30)
	_person("kid", "h1", 8)
	_person("bea", "h2", 30)
	w.people_by_id["kid"]["parents"] = ["anna", "zed"]
	w.relations["anna"] = {"warmth": 50, "familiarity": 100, "romance": "married", "peak": 4}
	w.knowledge["anna"] = ["name"]


func after_each() -> void:
	Calendar.span = _span0
	Calendar.anchor_day = _aday0
	Calendar.anchor_date = _adate0


func _person(id: String, hh: String, age: int) -> void:
	var p := {"id": id, "first_name": id, "surname": "X", "gender": "F", "age": age, "household": hh, "home": "casa", "unit": 0,
		"partner": "", "parents": [], "traits": {"honesty": 0}, "job": "", "status": "worker"}
	w.people_by_id[id] = p
	w.population["people"].append(p)
	for h: Dictionary in w.population["households"]:
		if h["id"] == hh:
			h["members"].append(id)


func _court(id: String, action: String) -> void:
	panel.npc_id = id
	w._on_courtship_requested(action)


func _open(id: String) -> Array:
	panel.court = []
	w._refresh_actions(id)
	return panel.court


func _stage(id: String) -> String:
	return Courtship.stage(w.relations.get(id, {}))


func _money(acc: String) -> int:
	return int(w.economy["accounts"].get(acc, 0))


func _days(n: int) -> void:
	w.clock.total_minutes += 1440 * n


func _lawyer() -> void:
	_person("avv", "h2", 50)
	w.people_by_id["avv"]["job"] = "lawyer"


func _separate() -> void:
	_court("anna", "separate")


func _done() -> void:
	w._hud.free()
	w.free()


# --- Avvio -------------------------------------------------------------------

func test_1_separation_from_married() -> void:
	w._gossip.load_default()
	_person("nonna", "h1", 70)
	var before := JSON.stringify(w.gossip)
	_separate()
	var rel: Dictionary = w.relations["anna"]
	assert_eq(_stage("anna"), "separated")
	assert_eq(int(rel["sep_date"]), Calendar.date_of(w.clock.day()), "la data di calendario di oggi")
	assert_eq(int(rel["sep_fee"]), FEE)
	assert_eq(_money("player"), 500000 - FEE, "la parcella è pagata")
	assert_eq(int(rel["warmth"]), 50, "la separazione non toglie calore")
	assert_eq(int(rel["peak"]), 4, "la storia resta")
	assert_false(rel.has("cold_until"), "nessuna freddezza alla separazione")
	assert_ne(JSON.stringify(w.gossip), before)
	assert_true(JSON.stringify(w.gossip).contains("separazione"), "il paese ne parla")
	var notes: Array = (w.diary["log"] as Array).filter(func(e: Dictionary) -> bool: return e["text"] == "Tra te e anna X: separati.")
	assert_eq(notes.size(), 1, "nel diario, una volta")
	_done()


func test_2_fee_to_the_town_lawyer_or_outside() -> void:
	_separate()
	assert_eq(_money("fuori"), FEE, "senza avvocato in paese: tutto a fuori")
	assert_eq(_money("bld_palazzo_uffici") + _money("comune"), 0)
	_done()
	before_each()
	_lawyer()
	_separate()
	assert_eq(_money("fuori"), 0)
	assert_eq(_money("bld_palazzo_uffici") + _money("comune"), FEE, "all'ufficio dell'avvocato")
	_done()


func test_2b_fee_follows_cpi_vat_and_no_refund() -> void:
	for g: String in w._market.data["goods"]:
		w.market[g] = {"price": float(w._market.data["goods"][g]["anchor"]) * 1.5}
	var fee := int(FEE * w._market.cpi(w.market))
	assert_ne(fee, FEE, "il cpi del giorno cambia l'importo")
	_lawyer()
	_separate()
	assert_eq(_money("player"), 500000 - fee)
	assert_eq(int(w.relations["anna"]["sep_fee"]), fee)
	var vat: int = w._vmoney.vat("bld_palazzo_uffici", fee)  # the office is exempt (villager_money.json)
	assert_eq(_money("comune"), vat, "l'IVA al Comune secondo la regola di _vat")
	assert_eq(_money("bld_palazzo_uffici"), fee - vat, "il resto all'ufficio")
	w.relations["anna"]["warmth"] = 80
	_court("anna", "reconcile")
	assert_eq(_stage("anna"), "married")
	assert_eq(_money("player"), 500000 - fee, "nessun rimborso")
	_done()


func test_3_not_enough_money_changes_nothing() -> void:
	w.economy["accounts"]["player"] = FEE - 1
	w._player = PlayerScript.new()
	var rel := JSON.stringify(w.relations)
	_separate()
	assert_eq(JSON.stringify(w.relations), rel)
	assert_eq(_money("player"), FEE - 1)
	assert_eq(w._hud.shown.size(), 1, "il messaggio del portafoglio")
	assert_eq(_home("anna")["id"], "h1")
	w._player.free()
	_done()


func test_4_no_break_up_on_a_spouse() -> void:
	assert_false(_open("anna").has("break_up"), "su un coniuge «Lascia» non c'è")
	assert_true(_open("anna").has("separate"))
	_court("anna", "break_up")
	assert_eq(_stage("anna"), "married", "nemmeno forzando")
	for s: String in ["couple", "living"]:
		w.relations["bea"] = {"warmth": 100, "familiarity": 100, "romance": s}
		w.relations.erase("anna")
		assert_true(_open("bea").has("break_up"), s)
		assert_false(_open("bea").has("separate"), s)
	_done()


func test_5_no_surprise_on_separate_and_reconcile() -> void:
	var c: RefCounted = w._courtship
	var anna: Dictionary = w.people_by_id["anna"]
	for seed in 60:
		for day in 10:
			var ctx := {"rel": {"warmth": -100, "familiarity": 0, "romance": "married"}, "attraction": 100, "seed": seed, "day": day}
			var r: Dictionary = c.resolve("separate", anna, ctx)
			assert_true(r["ok"] and r["exception"] == "", "separare riesce sempre")
			ctx["rel"] = {"warmth": 69, "familiarity": 100, "romance": "separated"}
			r = c.resolve("reconcile", anna, ctx)
			assert_true(r["valid"] and not r["ok"] and r["exception"] == "", "sotto soglia mai")
			ctx["rel"] = {"warmth": 70, "familiarity": 0, "romance": "separated"}
			r = c.resolve("reconcile", anna, ctx)
			assert_true(r["ok"] and r["exception"] == "", "sopra soglia sempre")
	_done()


# --- Vincoli e interazioni ---------------------------------------------------

func test_6_separated_player_has_no_new_official_bond() -> void:
	_separate()
	assert_eq(_stage("anna"), "separated", "il vincolo viene dalla separazione, non dal matrimonio")
	w.relations["bea"] = {"warmth": 100, "familiarity": 100, "romance": ""}
	_court("bea", "invite")
	assert_eq(_stage("bea"), "dating", "frequentare altri si può")
	var steps: Array = _open("bea")
	assert_false(steps.has("declare"), "dichiararsi no")
	assert_true(steps.has("night"), "la notte sì")
	for s: String in ["couple", "living"]:
		w.relations["bea"]["romance"] = s
		var o: Array = _open("bea")
		assert_false(o.has("move_in") or o.has("propose"), s)
	_done()


func test_6b_with_the_separated_spouse() -> void:
	_separate()
	var o: Array = _open("anna")
	o.sort()
	assert_eq(o, ["compliment", "date", "night", "reconcile"], "nient'altro")
	for a: String in ["compliment", "date", "night"]:
		var before: Dictionary = w.relations["anna"].duplicate()
		_court("anna", a)
		var rel: Dictionary = w.relations["anna"]
		assert_eq(_stage("anna"), "separated", a)
		assert_true(int(rel["warmth"]) > int(before["warmth"]), a + ": il calore cresce")
		w._tried.clear()
	assert_eq(int(w.relations["anna"]["sep_date"]), Calendar.date_of(w.clock.day()), "la procedura continua")
	_done()


func test_7_the_separated_spouse_binds_even_away() -> void:
	_separate()
	assert_eq(w._official_partner(), "anna")
	w._move_away(w._household("h1"), [w.people_by_id["anna"], w.people_by_id["kid"]])
	assert_true(w.people_by_id["anna"].get("moved_away", false))
	assert_eq(w._official_partner(), "anna", "anche partita")
	_done()


func test_8_the_separated_spouse_forms_no_npc_couple() -> void:
	_separate()
	assert_true(w._bound_to_player().has("anna"), "esclusa dalle nuove coppie")
	w.relations["anna"]["romance"] = "ex"
	assert_false(w._bound_to_player().has("anna"), "da ex torna libera")
	_done()


# --- Casa ----------------------------------------------------------------------

func _home(id: String) -> Dictionary:
	return w._household(str(w.people_by_id[id]["household"]))


## anna and kid live with the player; h1 stays anna's own home.
func _live_together() -> void:
	w.relations["anna"]["romance"] = "living"
	w.relations["anna"]["warmth"] = 100
	_court("anna", "come_live")
	w._cohabit_wake()
	w.relations["anna"]["romance"] = "married"
	w.relations["anna"]["warmth"] = 50
	w._tried.clear()


func test_9_back_to_her_own_home_nothing_else_changes() -> void:
	_live_together()
	assert_true(_home("anna").get("with_player", false))
	w.mortgages = {"casa#5": {"left": 100}}
	w.player_shares = {"x": 1}
	w.successions = {"casa#3": {"n": 1}}
	var keep := JSON.stringify([w.owned_units, w.mortgages, w.player_shares, w.successions])
	_separate()
	assert_eq(_home("anna")["id"], "h1", "torna nella sua casa")
	assert_eq(_home("anna")["members"], ["anna", "kid"])
	assert_eq(JSON.stringify([w.owned_units, w.mortgages, w.player_shares, w.successions]), keep, "nessun effetto patrimoniale")
	_done()


func test_10_nowhere_to_go_she_waits_and_the_time_runs() -> void:
	_live_together()
	var h: Dictionary = _home("anna")
	(w.population["households"] as Array).erase(w._household("h1"))
	w._household("h2")["members"].append("nobody")
	w._gen = _fake("extends RefCounted\nvar pop_cat := {\"homes\": []}\nvar jobs_cat := {\"jobs\": []}\nvar attraction := Love.new()\nclass Love:\n\tfunc attraction(_a: Dictionary, _b: Dictionary) -> int:\n\t\treturn 100\n")
	_separate()
	assert_true(h.get("leaving", false), "aspetta una casa libera")
	assert_true(h.get("with_player", false))
	_days(26)
	w._divorce_wake()
	assert_eq(_stage("anna"), "ex", "l'attesa non sospende la procedura")
	_done()


func test_11_minors_follow_her() -> void:
	_live_together()
	_separate()
	assert_true(_home("kid")["id"] == "h1", "il figlio va con lei (D-092)")
	_done()


func test_12_moving_in_is_cancelled() -> void:
	w.relations["anna"]["moving_in"] = true
	_separate()
	assert_false(w.relations["anna"].has("moving_in"))
	assert_eq(w._cohabit_wake(), "")
	_done()


# --- Conclusione e riconciliazione --------------------------------------------

func test_13_divorce_exactly_at_the_deadline() -> void:
	_separate()
	_days(25)
	assert_eq(w._divorce_wake(), "")
	assert_eq(_stage("anna"), "separated", "non un risveglio prima")
	_days(1)
	var line: String = w._divorce_wake()
	assert_eq(_stage("anna"), "ex")
	assert_eq(line, "Da oggi tu e anna X siete divorziati.")
	var rel: Dictionary = w.relations["anna"]
	assert_false(rel.has("sep_date") or rel.has("sep_fee"))
	assert_eq(int(rel["cold_until"]), w.clock.day() + Calendar.played_days(28), "4 settimane di freddezza")
	assert_eq(w._divorce_wake(), "", "una volta sola")
	assert_eq(w._official_partner(), "")
	_done()


func test_13b_the_deadline_is_in_calendar_days() -> void:
	Calendar.span = 14
	Calendar.anchor_day = w.clock.day()
	Calendar.anchor_date = 0
	_separate()
	_days(12)
	w._divorce_wake()
	assert_eq(_stage("anna"), "separated")
	_days(1)
	w._divorce_wake()
	assert_eq(_stage("anna"), "ex", "13 giornate da 14 giorni")
	_done()
	before_each()
	_separate()
	_days(10)  # 70 days at 7 per played day
	Calendar.advance(w.clock.day(), 14)
	_days(7)  # 98 more: 168
	w._divorce_wake()
	assert_eq(_stage("anna"), "separated")
	_days(1)  # 182
	w._divorce_wake()
	assert_eq(_stage("anna"), "ex", "il cambio a metà non sposta la scadenza")
	_done()


func test_14_reconciliation_at_seventy() -> void:
	_separate()
	w.relations["anna"]["warmth"] = 69
	_court("anna", "reconcile")
	assert_eq(_stage("anna"), "separated", "sotto soglia no")
	assert_eq(int(w.relations["anna"]["warmth"]), 66, "il rifiuto costa come sempre")
	w._tried.clear()
	w.relations["anna"]["warmth"] = 70
	var paid := _money("player")
	_court("anna", "reconcile")
	var rel: Dictionary = w.relations["anna"]
	assert_eq(_stage("anna"), "married")
	assert_false(rel.has("sep_date") or rel.has("sep_fee"), "chiavi cancellate")
	assert_eq(int(rel["peak"]), 4)
	assert_eq(int(rel["familiarity"]), 100, "la storia resta")
	assert_eq(_money("player"), paid, "nessun rimborso")
	_days(30)
	assert_eq(w._divorce_wake(), "")
	assert_eq(_stage("anna"), "married")
	_done()


func test_14b_town_news() -> void:
	w._gossip.load_default()
	_person("nonna", "h1", 70)
	_separate()
	assert_true(JSON.stringify(w.gossip).contains("\"separazione\""))
	w.relations["anna"]["warmth"] = 70
	_court("anna", "reconcile")
	assert_true(JSON.stringify(w.gossip).contains("\"riconciliazione\""))
	w._tried.clear()
	_separate()
	_days(26)
	w._divorce_wake()
	assert_true(JSON.stringify(w.gossip).contains("\"divorzio\""))
	w.data = w.WorldData.new()
	var rec := {"who": ["anna", "player"], "extra": [], "crime_day": w.clock.day(), "place": ""}
	rec["kind"] = "riconciliazione"
	assert_eq(w.story_text(rec), "oggi anna X e te siete tornati insieme.")
	rec["kind"] = "divorzio"
	assert_eq(w.story_text(rec), "oggi anna X e te avete divorziato.")
	w._rep.load_default()  # as in the game
	assert_eq(w.story_text(rec), "oggi anna X e te avete divorziato.")
	rec["kind"] = "riconciliazione"
	assert_eq(w.story_text(rec), "oggi anna X e te siete tornati insieme.")
	_done()


func test_15_reconcile_then_separate_again() -> void:
	_separate()
	_days(10)
	w.relations["anna"]["warmth"] = 70
	_court("anna", "reconcile")
	_separate()
	assert_eq(_money("player"), 500000 - 2 * FEE, "si paga di nuovo")
	assert_eq(int(w.relations["anna"]["sep_date"]), Calendar.date_of(w.clock.day()), "il conteggio riparte")
	_days(25)
	w._divorce_wake()
	assert_eq(_stage("anna"), "separated")
	_done()


# --- Morte e partenza -----------------------------------------------------------

func _die(id: String) -> void:
	w._lifecycle.die(w.people_by_id[id], w.people_by_id, w.population["households"], w.clock.day())
	w._end_bonds([id], false)


func test_16_death_during_the_separation() -> void:
	_separate()
	_die("anna")
	assert_eq(_stage("anna"), "widowed")
	assert_false(w.relations["anna"].has("sep_date"))
	assert_eq(Array(w._bond_news), ["anna X era tua moglie: ora sei vedovo."])
	assert_true(["married", "widowed"].has(str(w.relations["anna"]["romance"])), "l'eredità passa al vedovo")
	w._funerals.load_default()
	w._credit.load_default()
	w.economy["accounts"]["h1"] = 1000000
	var had := _money("player")
	w._spouse_estate("anna")
	assert_true(_money("player") > had, "la sua parte di denaro")
	_days(30)
	assert_eq(w._divorce_wake(), "")
	assert_eq(_stage("anna"), "widowed")
	_done()


func test_17_death_on_the_night_of_the_deadline() -> void:
	_separate()
	_days(26)
	_die("anna")  # in live_week, before the divorce check
	w._divorce_wake()
	assert_eq(_stage("anna"), "widowed", "la morte prevale")
	_done()


func test_18_a_spouse_who_leaves_stays_separated() -> void:
	_separate()
	w._move_away(w._household("h1"), [w.people_by_id["anna"], w.people_by_id["kid"]])
	assert_eq(_stage("anna"), "separated")
	_days(26)
	assert_eq(w._divorce_wake(), "Da oggi tu e anna X siete divorziati.")
	assert_eq(_stage("anna"), "ex")
	_done()


func test_18b_leaving_is_not_dying() -> void:
	_separate()
	w._move_away(w._household("h1"), [w.people_by_id["anna"], w.people_by_id["kid"]])
	assert_true(w._bond_news.is_empty(), "nessuna fine del legame")
	w._end_bonds(["anna"], true)
	assert_eq(_stage("anna"), "separated")
	assert_false(Lifecycle_is_dead("anna"), "partita, non morta")
	assert_eq(w._official_partner(), "anna", "il vincolo resta")
	_done()


func Lifecycle_is_dead(id: String) -> bool:
	var p: Dictionary = w.people_by_id[id]
	return p.get("deceased", false) and not p.get("moved_away", false)


# --- Casi limite e salvataggi ---------------------------------------------------

func test_19_feast_planned_then_separation() -> void:
	w._projects.load_default()
	w.diary["plans"] = [{"title": "nozze", "project": {"id": "nozze", "stage": "set", "helpers": [], "asked": {}, "crowd": 0}}]
	_separate()
	assert_eq(w._project_today({}), {}, "nessuna festa da separati, nessun errore")
	_done()


func test_20_save_and_load_mid_wait() -> void:
	_separate()
	var saved: Variant = JSON.parse_string(JSON.stringify(w.relations))
	var back: Dictionary = w.PlayerRelations.from_saved(saved)
	assert_eq(Courtship.stage(back["anna"]), "separated")
	assert_eq(int(back["anna"]["sep_date"]), int(w.relations["anna"]["sep_date"]))
	assert_eq(int(back["anna"]["sep_fee"]), FEE)
	var old: Dictionary = w.PlayerRelations.from_saved({"bea": {"warmth": 10, "familiarity": 5, "romance": "married"}})
	assert_eq(Courtship.stage(old["bea"]), "married", "un vecchio salvataggio resta com'era")
	_done()
