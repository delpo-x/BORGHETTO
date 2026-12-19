extends "res://tests/framework/test_case.gd"
## The player's wedding (Complete SP, marriage chapter 1, M1 A, C1): the yes
## to the proposal makes the pair promised, not married; the banns at the town
## hall cost one revenue stamp; the civil wedding is held at the first wake-up
## once 8 days of posting and 4 more have passed on the calendar; the banns
## lapse 180 days after the posting. A break-up, a death or a move cancels.
## anna is the player's fiancée; Calendar.span is 7 days per played day.

const World := preload("res://scripts/world/world.gd")
const Courtship := preload("res://scripts/social/courtship.gd")
const Calendar := preload("res://scripts/simulation/calendar.gd")

var w: Node
var panel: RefCounted
var _span := 7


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
	_span = Calendar.span
	Calendar.span = 7
	w = World.new()
	w._courtship.load_default()
	w._courtship.data["exceptions"] = {}  # no surprises: the norm only
	w._purse.load_default()
	w._ops.load_default()
	w._couples.load_default()
	w.economy = {"accounts": {"player": 10000, "h1": 1000}, "ledger": []}
	panel = _fake("extends RefCounted\nvar npc_id := \"\"\nvar lines: Array = []\nvar court: Array = []\nfunc add_line(who: String, text: String, mine: bool) -> void:\n\tlines.append([who, text])\nfunc set_courtship(c: Array, _s: String) -> void:\n\tcourt = c.map(func(a: Dictionary) -> String: return a[\"id\"])\nfunc set_actions(_a: Array, _b: Array, _c: Array) -> void:\n\tpass\n")
	var hud := CanvasLayer.new()
	hud.set_script(_load("extends CanvasLayer\nvar dialogue_panel: RefCounted\nvar shown: Array = []\nfunc show_message(t: String, b: String) -> void:\n\tshown.append(b)\n"))
	hud.dialogue_panel = panel
	w._hud = hud
	w._gen = _fake("extends RefCounted\nvar attraction := Love.new()\nclass Love:\n\tfunc attraction(_a: Dictionary, _b: Dictionary) -> int:\n\t\treturn 100\n")
	w.player = {"gender": "M", "age": 30}
	_day(10)
	var p := {"id": "anna", "first_name": "anna", "surname": "X", "gender": "F", "age": 30, "household": "h1", "home": "casa", "unit": 0,
		"partner": "", "parents": [], "traits": {"honesty": 0}, "job": "", "status": "worker"}
	w.people_by_id["anna"] = p
	w.population = {"seed": 1, "people": [p], "households": [{"id": "h1", "kind": "single", "members": ["anna"], "home": "casa", "unit": 0}]}
	w.relations["anna"] = {"warmth": 100, "familiarity": 100, "romance": "couple"}


func after_all() -> void:
	Calendar.span = _span


func _day(d: int) -> void:
	w.clock.total_minutes = 1440 * d + 600


func _promise() -> void:
	panel.npc_id = "anna"
	w._on_courtship_requested("propose")


func test_the_yes_makes_them_promised_not_married() -> void:
	_promise()
	var rel: Dictionary = w.relations["anna"]
	assert_eq(Courtship.stage(rel), "couple", "il sì non sposa")
	assert_true(w._is_promised(rel), "promessi")
	assert_eq(w._bond_label(rel, w.people_by_id["anna"]), "promessi sposi")
	assert_false(panel.court.has("propose"), "la proposta non si ripete")
	assert_true(w.diary["notes"].any(func(n: Variant) -> bool: return str(n).contains("promessi sposi")) if w.diary.has("notes") else true)


func test_living_together_stays_living_when_promised() -> void:
	w.relations["anna"]["romance"] = "living"
	_promise()
	assert_eq(Courtship.stage(w.relations["anna"]), "living")
	assert_true(w._is_promised(w.relations["anna"]))


func test_town_hall_offers_banns_then_the_wedding() -> void:
	assert_eq(w._wedding_options(), [], "senza promessa nulla")
	_promise()
	assert_eq(w._wedding_options()[0]["id"], "banns")
	assert_ne(w._wedding_step("banns"), "")
	assert_eq(int(w.economy["accounts"]["player"]), 10000 - 1600, "una marca da 16 euro")
	assert_eq(w._wedding_options()[0]["id"], "wed")
	assert_ne(w._wedding_step("wed"), "")
	assert_eq(w._wedding_options(), [], "nozze fissate")


func test_the_wedding_waits_for_the_banns() -> void:
	_promise()
	w._wedding_step("banns")
	w._wedding_step("wed")
	_day(11)  # 7 days on the calendar: still posted
	w._wedding_wake()
	assert_eq(Courtship.stage(w.relations["anna"]), "couple", "prima di 12 giorni niente nozze")
	_day(12)  # 14 days
	var told: String = w._wedding_wake()
	var rel: Dictionary = w.relations["anna"]
	assert_eq(Courtship.stage(rel), "married", "sposati in Comune")
	assert_true(told.contains("sposati"), "la notizia del mattino")
	assert_false(rel.has("promised") or rel.has("banns") or rel.has("wedding"), "promessa chiusa")


func test_banns_without_a_date_do_not_marry() -> void:
	_promise()
	w._wedding_step("banns")
	_day(14)
	w._wedding_wake()
	assert_eq(Courtship.stage(w.relations["anna"]), "couple", "le nozze vanno fissate")


func test_the_banns_lapse() -> void:
	_promise()
	w._wedding_step("banns")
	_day(10 + 27)  # 189 days: beyond 8 + 180
	w._wedding_step("wed")
	assert_false(w.relations["anna"].get("wedding", false), "con pubblicazioni scadute non si fissa")
	var told: String = w._wedding_wake()
	assert_true(told.contains("scadute"))
	assert_false(w.relations["anna"].has("banns"))
	assert_true(w._is_promised(w.relations["anna"]), "la promessa resta")
	assert_eq(w._wedding_options()[0]["id"], "banns", "si richiedono di nuovo")


func test_a_death_cancels_the_wedding() -> void:
	_promise()
	w._wedding_step("banns")
	w._wedding_step("wed")
	w.people_by_id["anna"]["deceased"] = true
	w.relations["anna"]["romance"] = "lost_fiance"
	_day(12)
	w._wedding_wake()
	assert_ne(Courtship.stage(w.relations["anna"]), "married")
	assert_false(w.relations["anna"].has("promised"))


func test_a_move_away_cancels_the_wedding() -> void:
	_promise()
	w._wedding_step("banns")
	w._wedding_step("wed")
	w.people_by_id["anna"]["moved_away"] = true
	_day(12)
	w._wedding_wake()
	assert_ne(Courtship.stage(w.relations["anna"]), "married")
	assert_false(w.relations["anna"].has("wedding"))


func test_a_break_up_cancels_the_promise() -> void:
	_promise()
	w._wedding_step("banns")
	_day(11)
	panel.npc_id = "anna"
	w._on_courtship_requested("break_up")
	var rel: Dictionary = w.relations["anna"]
	assert_eq(Courtship.stage(rel), "ex")
	assert_false(rel.has("promised") or rel.has("banns"))


func test_old_saves_keep_their_marriage() -> void:
	w.relations["anna"] = {"warmth": 100, "familiarity": 100, "romance": "married"}
	assert_eq(w._wedding_options(), [])
	assert_eq(w._wedding_wake(), "")
	assert_eq(Courtship.stage(w.relations["anna"]), "married")
	assert_eq(w._bond_label(w.relations["anna"], w.people_by_id["anna"]), "sposati")


func _logged(text: String) -> int:
	return (w.diary["log"] as Array).filter(func(e: Dictionary) -> bool: return str(e["text"]).contains(text)).size()


## The wedding line is the morning news: the wake-up writes it in the diary
## once; _wedding_wake must not note it as well.
func test_the_wedding_line_is_written_once() -> void:
	_promise()
	w._wedding_step("banns")
	w._wedding_step("wed")
	_day(12)
	var told: String = w._wedding_wake()
	assert_eq(told.count("vi siete sposati"), 1, "una volta nella notizia del mattino")
	assert_eq(_logged("vi siete sposati"), 0, "non scritta di nuovo nel diario")
	w._diary_note(told)  # what the wake-up does with the morning news
	assert_eq(_logged("vi siete sposati"), 1, "una sola riga nel diario")


func test_the_lapse_line_is_written_once() -> void:
	_promise()
	w._wedding_step("banns")
	_day(10 + 27)
	var told: String = w._wedding_wake()
	assert_eq(told.count("scadute"), 1)
	assert_eq(_logged("scadute"), 0)
	w._diary_note(told)
	assert_eq(_logged("scadute"), 1)
