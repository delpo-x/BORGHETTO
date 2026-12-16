extends "res://tests/framework/test_case.gd"
## Who leaves the home after a break-up, and with which children (D-092).

const World := preload("res://scripts/world/world.gd")
const Couples := preload("res://scripts/social/couples.gd")
const Generator := preload("res://scripts/simulation/population_generator.gd")

var w: Node


## Nobody is attracted to anybody: no new couple gets in the way.
class NoAttraction:
	extends RefCounted
	func attraction(_a: Dictionary, _b: Dictionary) -> int:
		return 0


func before_each() -> void:
	w = World.new()
	w._couples = Couples.new()
	w._couples.load_default()
	w._gen = Generator.new()
	w._gen.attraction = NoAttraction.new()
	w._gen.pop_cat = {"homes": [{"id": "casa", "units": 8}]}
	w.economy = {"accounts": {}, "ledger": []}
	w.population = {"seed": 1, "people": [], "households": []}


## A household in unit `unit`: each person is [id, age, parents].
func _home(id: String, unit: int, who: Array) -> void:
	var h := {"id": id, "kind": "family", "members": [], "home": "casa", "unit": unit}
	for d: Array in who:
		var p := {"id": d[0], "age": d[1], "gender": "F", "partner": "", "parents": d[2], "household": id, "home": "casa", "unit": unit, "job": "", "status": "worker", "traits": {}}
		w.people_by_id[d[0]] = p
		w.population["people"].append(p)
		h["members"].append(d[0])
	w.economy["accounts"][id] = 0
	w.population["households"].append(h)


func _couple(a: String, b: String, warmth: int) -> void:
	w.people_by_id[a]["partner"] = b
	w.people_by_id[b]["partner"] = a
	w.links[w.NpcInteractions.key(a, b)] = {"familiarity": 60, "warmth": {a: warmth, b: warmth}}


func _at(id: String) -> String:
	return w.people_by_id[id]["household"]


func _together(ids: Array) -> bool:
	return ids.all(func(i: String) -> bool: return _at(i) == _at(ids[0]))


## Everyone is in one household only, at its address, and no minor is alone.
func _sound() -> void:
	for p: Dictionary in w.living():
		var mine: Array = w.population["households"].filter(func(h: Dictionary) -> bool: return h["members"].has(p["id"]))
		assert_eq(mine.size(), 1, "una sola famiglia: " + p["id"])
		assert_eq([mine[0]["id"], mine[0]["home"], mine[0]["unit"]], [p["household"], p["home"], p["unit"]], "dati d'accordo: " + p["id"])
		assert_true(mine[0]["members"].any(func(m: String) -> bool: return w.Lifecycle.is_alive(w.people_by_id[m]) and int(w.people_by_id[m]["age"]) >= 18), "un adulto in casa: " + p["id"])


func test_the_choice_is_fixed_for_the_pair_and_fair() -> void:
	var first := 0
	for i in 400:
		var a := {"id": "a%d" % i}
		var b := {"id": "b%d" % i}
		var out: String = w._couples.leaver(a, b, 1)
		assert_eq(w._couples.leaver(b, a, 1), out, "l'ordine non conta")
		first += int(out == a["id"])
	assert_true(first > 150 and first < 250, "ne' sempre il primo ne' sempre il secondo: %d" % first)
	var towns := {}
	for seed in 20:
		towns[w._couples.leaver({"id": "a"}, {"id": "b"}, seed)] = true
	assert_eq(towns.size(), 2, "dipende anche dal mondo")
	w.free()


func test_who_moved_in_is_the_one_who_leaves() -> void:
	for i in 20:
		assert_eq(w._couples.leaver({"id": "a%d" % i, "moved_in": true}, {"id": "b"}, 1), "a%d" % i)
		assert_eq(w._couples.leaver({"id": "a%d" % i}, {"id": "b", "moved_in": true}, 1), "b")
	w.free()


func test_a_couple_born_with_the_town_splits_for_real() -> void:
	_home("h1", 0, [["a", 40, []], ["b", 41, []], ["c", 10, ["a", "b"]]])
	_couple("a", "b", -50)
	w._couples_week()
	var out: String = w._couples.leaver({"id": "a"}, {"id": "b"}, 1)
	assert_false(_together(["a", "b"]), "due case")
	assert_eq(_at("a" if out == "b" else "b"), "h1", "uno resta")
	assert_true(_together(["c", "a" if out == "b" else "b"]), "il figlio comune resta con chi resta")
	assert_false(w.people_by_id[out].has("leaving"), "niente in sospeso")
	_sound()
	w.free()


func test_each_child_follows_their_own_parent() -> void:
	_home("h1", 0, [["a", 40, []], ["ka", 9, ["a"]]])
	_home("h2", 1, [["b", 41, []], ["kb", 8, ["b"]], ["z", 70, []]])
	_couple("a", "b", 50)
	w._join_home(w.people_by_id["a"], w.people_by_id["b"])
	assert_true(_together(["a", "ka", "b", "kb"]), "tutti insieme")
	w.people_by_id["kc"] = {"id": "kc", "age": 1, "partner": "", "parents": ["a", "b"], "household": "h2", "home": "casa", "unit": 1}
	w.population["people"].append(w.people_by_id["kc"])
	w._household("h2")["members"].append("kc")
	_couple("a", "b", -50)
	w._couples_week()
	assert_true(_together(["a", "ka"]) and _at("a") != "h2", "chi si era trasferito esce con il proprio figlio")
	assert_true(_together(["b", "kb", "kc", "z"]) and _at("b") == "h2", "gli altri restano")
	assert_eq(w._household(_at("a"))["kind"], "family")
	_sound()
	w.free()


func test_with_no_free_home_they_try_again_every_week() -> void:
	_home("h1", 0, [["a", 40, []], ["b", 41, []]])
	_couple("a", "b", -50)
	w._gen.pop_cat = {"homes": [{"id": "casa", "units": 1}]}
	for i in 5:
		w._couples_week()
		assert_true(_together(["a", "b"]), "non c'e' posto")
	w._gen.pop_cat = {"homes": [{"id": "casa", "units": 2}]}
	w._couples_week()
	assert_false(_together(["a", "b"]), "appena c'e' posto esce")
	_sound()
	w.free()


func test_waiting_stops_if_they_make_up_or_the_ex_dies() -> void:
	for made_up: bool in [true, false]:
		w.free()
		before_each()
		_home("h1", 0, [["a", 40, []], ["b", 41, []]])
		w.people_by_id["a"]["leaving"] = "b"
		if made_up:
			_couple("a", "b", 50)
		else:
			w.people_by_id["b"]["deceased"] = true
		w._couples_week()
		assert_eq(_at("a"), "h1", "resta a casa")
		assert_false(w.people_by_id["a"].has("leaving"))
	w.free()


func test_the_money_is_shared_and_none_is_lost() -> void:
	_home("h1", 0, [["a", 40, []], ["b", 41, []]])
	w._purse.load_default()
	w.economy["accounts"]["h1"] = 900
	_couple("a", "b", -50)
	w._couples_week()
	var sums: Array = w.economy["accounts"].values()
	sums.sort()
	assert_eq(sums, [300, 600], "un terzo a chi esce")
	w.free()


func test_moving_in_leaves_no_minor_alone() -> void:
	_home("h1", 0, [["a", 20, []], ["s", 12, ["morto"]]])
	_home("h2", 1, [["b", 25, []]])
	_couple("a", "b", 50)
	w._join_home(w.people_by_id["a"], w.people_by_id["b"])
	assert_true(_together(["a", "b", "s"]), "il fratello minore non resta solo")
	_sound()
	w.free()


func test_the_couple_ends_when_one_family_leaves_town() -> void:
	_home("h1", 0, [["a", 40, []]])
	_home("h2", 1, [["b", 41, []]])
	_home("h3", 2, [["c", 41, []], ["d", 41, []]])
	_couple("a", "b", 50)
	_couple("c", "d", 50)
	w.couple_since["a|b"] = 1
	w._move_away(w._household("h2"), [w.people_by_id["b"]])
	assert_eq([w.people_by_id["a"]["partner"], w.people_by_id["b"]["partner"]], ["", ""])
	assert_false(w.couple_since.has("a|b"))
	w._move_away(w._household("h3"), [w.people_by_id["c"], w.people_by_id["d"]])
	assert_eq(w.people_by_id["c"]["partner"], "d", "chi parte insieme resta insieme")
	w.free()


func test_the_bond_with_the_player_is_not_touched() -> void:
	_home("h1", 0, [["a", 40, []], ["b", 41, []]])
	_couple("a", "b", -50)
	w.relations["a"] = {"warmth": 80, "familiarity": 80, "romance": "living"}
	var before: Dictionary = w.relations.duplicate(true)
	var home: Dictionary = w.residence.duplicate(true)
	w._couples_week()
	w._move_away(w._household(_at("a")), [w.people_by_id["a"]])
	assert_eq(w.relations, before)
	assert_eq(w.residence, home)
	w.free()
