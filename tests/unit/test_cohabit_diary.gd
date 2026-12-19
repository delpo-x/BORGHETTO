extends "res://tests/framework/test_case.gd"
## The partner's moving in is morning news: the wake-up writes it in the
## diary once, also when the flat is lost the same night (then the moves are
## dropped from the morning news, and the moving in is still written once).
## Same setting as test_cohabitation.gd: anna moves into the flat casa#5.

const World := preload("res://scripts/world/world.gd")
const Courtship := preload("res://scripts/social/courtship.gd")
const Lifecycle := preload("res://scripts/simulation/lifecycle.gd")

var w: Node
var panel: RefCounted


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
	w = World.new()
	w._courtship.load_default()
	w._couples.load_default()
	w._ops.load_default()
	w._housing.load_default()
	w._lifecycle.load_default()
	w._purse.load_default()
	w.economy = {"accounts": {"h1": 1000, "h2": 500}, "ledger": []}
	panel = _fake("extends RefCounted\nvar npc_id := \"\"\nvar lines: Array = []\nvar court: Array = []\nfunc add_line(who: String, text: String, mine: bool) -> void:\n\tlines.append([who, text])\nfunc set_courtship(c: Array, _s: String) -> void:\n\tcourt = c.map(func(a: Dictionary) -> String: return a[\"id\"])\nfunc set_actions(_a: Array, _b: Array, _c: Array) -> void:\n\tpass\n")
	var hud := CanvasLayer.new()
	hud.set_script(_load("extends CanvasLayer\nvar dialogue_panel: RefCounted\nvar shown: Array = []\nfunc show_message(t: String, b: String) -> void:\n\tshown.append(b)\n"))
	hud.dialogue_panel = panel
	w._hud = hud
	w._gen = _fake("extends RefCounted\nvar attraction := Love.new()\nclass Love:\n\tfunc attraction(_a: Dictionary, _b: Dictionary) -> int:\n\t\treturn 100\n")
	w.player = {"gender": "M", "age": 30}
	w.clock.total_minutes = 1440 * 10 + 600
	w.population = {"seed": 1, "people": [], "households": [{"id": "h1", "kind": "family", "members": [], "home": "casa", "unit": 0, "renter": false},
		{"id": "h2", "kind": "single", "members": [], "home": "casa", "unit": 1, "renter": true}]}
	w.owned_units = {"casa#5": true}
	w.residence = {"home": "casa#5", "next": "", "here": ""}
	_person("anna", "h1", 30)
	_person("kid", "h1", 8)
	_person("nonna", "h1", 70)
	_person("bea", "h2", 30)
	w.people_by_id["kid"]["parents"] = ["anna", "zed"]


func _person(id: String, hh: String, age: int) -> void:
	var p := {"id": id, "first_name": id, "surname": "X", "gender": "F", "age": age, "household": hh, "home": "casa", "unit": 0,
		"partner": "", "parents": [], "traits": {"honesty": 0}, "job": "", "status": "worker"}
	w.people_by_id[id] = p
	w.population["people"].append(p)
	for h: Dictionary in w.population["households"]:
		if h["id"] == hh:
			h["members"].append(id)


func _rel(id: String, stage: String) -> void:
	w.relations[id] = {"warmth": 100, "familiarity": 100, "romance": stage}


func _court(id: String, action: String) -> void:
	panel.npc_id = id
	w._on_courtship_requested(action)


func _open(id: String) -> Array:
	panel.court = []
	w._refresh_actions(id)
	return panel.court


func _home_of(id: String) -> Dictionary:
	return w._household(str(w.people_by_id[id]["household"]))


func _logged(text: String) -> int:
	return (w.diary["log"] as Array).filter(func(e: Dictionary) -> bool: return str(e["text"]).contains(text)).size()


func _anna_says_yes() -> void:
	_rel("anna", "couple")
	_court("anna", "move_in")


func test_the_moving_in_is_written_once() -> void:
	_anna_says_yes()
	var told: String = w._cohabit_wake()
	assert_eq(told.count("vive con te"), 1, "una volta nella notizia del mattino")
	assert_eq(_logged("vive con te"), 0, "_cohabit_wake non la scrive da sola")
	var moved: String = w._morning_moves(told, told, false)
	assert_eq(moved, told, "senza casa persa la notizia resta nel mattino")
	w._diary_note(moved)  # what the wake-up does with the morning news
	assert_eq(_logged("vive con te"), 1, "una sola riga nel diario")
	w.free()


func test_the_moving_in_stays_once_when_the_flat_is_lost_that_night() -> void:
	_anna_says_yes()
	var told: String = w._cohabit_wake()
	var moved: String = w._morning_moves("Altro. " + told, told, true)
	assert_eq(moved, "", "la casa persa toglie gli spostamenti dal mattino")
	w._diary_note(moved)  # the wake-up writes the (empty) morning moves
	assert_eq(_logged("vive con te"), 1, "la notizia della convivenza resta, una volta")
	assert_eq(_logged("Altro."), 0, "gli altri spostamenti no")
	w.free()
