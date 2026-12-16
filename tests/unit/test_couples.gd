extends "res://tests/framework/test_case.gd"
## Couples between villagers (D-092).

const Couples := preload("res://scripts/social/couples.gd")
const World := preload("res://scripts/world/world.gd")
const Generator := preload("res://scripts/simulation/population_generator.gd")

var cp: RefCounted


class FakeAttraction:
	extends RefCounted
	var score := 80
	func attraction(a: Dictionary, b: Dictionary) -> int:
		return 0 if int(a["age"]) < 18 or int(b["age"]) < 18 else score


func before_each() -> void:
	cp = Couples.new()
	cp.load_default()


func _pair(age_b: int) -> Dictionary:
	return {"a": {"id": "a", "age": 30, "gender": "M", "partner": "", "parents": [], "household": "h1"},
		"b": {"id": "b", "age": age_b, "gender": "F", "partner": "", "parents": [], "household": "h2"}}


func _formed_any(people: Dictionary, links: Dictionary, attr: RefCounted) -> bool:
	for w in 60:
		if not cp.formed(links, people, attr, 1, w).is_empty():
			return true
	return false


func test_close_adults_become_a_couple() -> void:
	var people := _pair(28)
	var links := {"a|b": {"familiarity": 60, "warmth": {"a": 50, "b": 50}}}
	assert_true(_formed_any(people, links, FakeAttraction.new()))
	links["a|b"]["warmth"]["b"] = 10
	assert_false(_formed_any(people, links, FakeAttraction.new()), "serve simpatia da entrambi")


func test_never_with_minors_tourists_or_family() -> void:
	var links := {"a|b": {"familiarity": 90, "warmth": {"a": 90, "b": 90}}}
	assert_false(_formed_any(_pair(17), links, FakeAttraction.new()), "mai con minorenni")
	var t := _pair(30)
	t["b"]["tourist"] = true
	assert_false(_formed_any(t, links, FakeAttraction.new()), "non con i turisti")
	var f := _pair(30)
	f["b"]["parents"] = ["a"]
	assert_false(_formed_any(f, links, FakeAttraction.new()), "mai in famiglia")


func test_break_up_and_move_in() -> void:
	var people := _pair(30)
	people["a"]["partner"] = "b"
	people["b"]["partner"] = "a"
	var links := {"a|b": {"familiarity": 60, "warmth": {"a": -30, "b": 40}}}
	assert_eq(cp.broken(links, people).size(), 1)
	links["a|b"]["warmth"]["a"] = 20
	assert_eq(cp.broken(links, people).size(), 0)
	var wait: int = cp.wait_weeks("a", "b", 1)
	assert_eq(cp.move_in(people["a"], people["b"], 10, 10 + wait - 1, {}, 1), [], "troppo presto")
	assert_eq(cp.move_in(people["a"], people["b"], 10, 10 + wait, {"h1": 1, "h2": 3}, 1), ["a", "b"], "si sposta chi vive con meno persone")


func test_move_in_time_varies_a_lot() -> void:
	var waits: Array = []
	for i in 400:
		waits.append(cp.wait_weeks("a%d" % i, "b", 1))
	waits.sort()
	assert_eq(cp.wait_weeks("a1", "b", 1), cp.wait_weeks("b", "a1", 1), "fisso per coppia")
	assert_true(abs(int(waits[200]) - int(cp.data["move_in_weeks"])) <= 2, "la mediana resta intorno a 8")
	assert_true(int(waits[40]) <= 3, "c'è chi va a vivere insieme subito")
	assert_true(int(waits[360]) >= 20, "e chi aspetta molto")


func test_affairs_need_two_willing_adults_and_a_partner() -> void:
	var people := {
		"a": {"id": "a", "age": 30, "gender": "F", "partner": "c", "traits": {"honesty": 0}},
		"b": {"id": "b", "age": 32, "gender": "M", "partner": "", "traits": {"honesty": 0}},
		"c": {"id": "c", "age": 31, "gender": "M", "partner": "a"},
		"k": {"id": "k", "age": 16, "gender": "M", "partner": ""},
	}
	var links := {"a|b": {"familiarity": 80, "warmth": {"a": 80, "b": 80}}, "a|k": {"familiarity": 80, "warmth": {"a": 80, "k": 80}}}
	var hits := 0
	for w in 200:
		var got: Array = cp.affairs_started(links, people, FakeAttraction.new(), 1, w, {})
		for pair: Array in got:
			assert_false("k" in pair, "mai minori")
		hits += got.size()
	assert_true(hits > 0, "con poca onestà capita")
	assert_eq(cp.affairs_started({"b|c": {"familiarity": 80, "warmth": {"b": 80, "c": 80}}}, {"b": people["b"], "c": {"id": "c", "age": 31, "partner": ""}}, FakeAttraction.new(), 1, 0, {}).size(), 0, "due single fanno coppia, non tradimento")


## One week of affairs in a small world: a and b are partners, e is single.
func _affairs_world(week: int, secret: Array) -> Dictionary:
	var w: Node = World.new()
	w._couples = cp
	w._gen = Generator.new()
	w._meetings.load_default()
	w._couple_round = week
	w.population = {"seed": 1, "people": [], "households": []}
	for d: Array in [["a", "M", "b"], ["b", "F", "a"], ["e", "F", ""]]:
		var p := {"id": d[0], "age": 50, "gender": d[1], "partner": d[2], "parents": [], "household": "h_" + str(d[0]), "job": "", "status": "worker", "traits": {"curiosity": 50, "honesty": 50}}
		w.people_by_id[d[0]] = p
		w.population["people"].append(p)
	for k: String in secret:
		w.lovers[k] = 1
	var events: Array = []
	w._affairs_week(events)
	var out := {"lovers": w.lovers.duplicate(), "links": w.links.duplicate(true), "events": events}
	w.free()
	return out


func test_lovers_who_become_a_couple_do_not_betray_themselves() -> void:
	for week in 80:
		var r := _affairs_world(week, ["a|b"])
		assert_true((r["lovers"] as Dictionary).is_empty(), "la coppia non e' piu' una relazione segreta")
		assert_true((r["links"] as Dictionary).is_empty(), "nessun sospetto ne' legame con se' stessi")
		assert_true((r["events"] as Array).is_empty(), "nessun tradimento scoperto")


func test_another_affair_of_the_couple_is_still_found_out() -> void:
	var found := 0
	var kept := 0
	for week in 80:
		var r := _affairs_world(week, ["a|b", "a|e"])
		assert_false(r["lovers"].has("a|b"), "si chiude solo a|b")
		assert_false(r["links"].has("a|a") or r["links"].has("b|b"), "nessuno tradisce se' stesso")
		kept += int(r["lovers"].has("a|e"))
		for e: Dictionary in r["events"]:
			assert_eq([e["kind"], e["who"], e["extra"]], ["tradimento scoperto", ["b", "a"], ["e"]])
			found += 1
	assert_true(found > 0, "il tradimento vero si scopre")
	assert_true(kept > 0, "e finche' non si scopre resta")


func test_together_needs_both_sides() -> void:
	var people := {"a": {"id": "a", "partner": "b"}, "b": {"id": "b", "partner": "a"}, "e": {"id": "e", "partner": "a"}}
	assert_true(Couples.together("a|b", people))
	assert_false(Couples.together("a|e", people), "solo da una parte")
	assert_false(Couples.together("a|player", people), "il giocatore non e' tra gli abitanti")


## A town of singles: a and b, c and d are close enough to become couples.
## stages: person id -> the stage of their bond with the player.
## Lives 60 weeks of couples and returns who is whose partner at the end.
func _town_couples(stages: Dictionary) -> Dictionary:
	var w: Node = World.new()
	w._couples = cp
	w._gen = Generator.new()
	w._gen.attraction = FakeAttraction.new()
	w.population = {"seed": 1, "people": [], "households": []}
	for d: Array in [["a", "F", 30], ["b", "M", 63], ["c", "F", 40], ["d", "M", 41]]:
		var p := {"id": d[0], "age": d[2], "gender": d[1], "partner": "", "parents": [], "household": "h_" + str(d[0]), "job": "", "status": "worker", "traits": {"curiosity": 50, "honesty": 50}}
		w.people_by_id[d[0]] = p
		w.population["people"].append(p)
	w.links = {"a|b": {"familiarity": 45, "warmth": {"a": 35, "b": 39}}, "c|d": {"familiarity": 60, "warmth": {"c": 50, "d": 50}}}
	for id: String in stages:
		w.relations[id] = {"warmth": 60, "familiarity": 60, "romance": stages[id]}
	for week in 60:
		w._couple_round = week
		w._couples_week()
	var out := {}
	for id: String in w.people_by_id:
		out[id] = w.people_by_id[id]["partner"]
	w.free()
	return out


func test_nobody_bound_to_the_player_is_paired_by_the_town() -> void:
	for stage: String in ["dating", "couple", "living", "married"]:
		for id: String in ["a", "b"]:
			var got := _town_couples({id: stage})
			assert_eq([got["a"], got["b"]], ["", ""], "%s con il giocatore: %s" % [id, stage])
			assert_eq([got["c"], got["d"]], ["d", "c"], "gli altri si mettono insieme lo stesso")


func test_who_has_no_bond_or_broke_up_with_the_player_is_free() -> void:
	var all := {"a": "b", "b": "a", "c": "d", "d": "c"}
	assert_eq(_town_couples({}), all, "nessun legame")
	assert_eq(_town_couples({"a": "", "b": ""}), all, "solo conoscenti")
	assert_eq(_town_couples({"a": "ex"}), all, "dopo la rottura")


func test_bonds_with_the_player_change_no_other_pair() -> void:
	var people := {}
	var links := {}
	for i in 12:
		people["p%02d" % i] = {"id": "p%02d" % i, "age": 30, "partner": "", "parents": []}
	for i in 12:
		for j in range(i + 1, 12):
			links["p%02d|p%02d" % [i, j]] = {"familiarity": 60, "warmth": {"p%02d" % i: 50, "p%02d" % j: 50}}
	var out := false
	for week in 40:
		var plain: Array = cp.formed(links, people, FakeAttraction.new(), 1, week)
		assert_eq(cp.formed(links, people, FakeAttraction.new(), 1, week, {}, {}), plain, "senza legami tutto come prima")
		assert_eq(cp.formed(links, people, FakeAttraction.new(), 1, week, {}, {"altro": true}), plain, "chi non c'entra non conta")
		for pair: Array in cp.formed(links, people, FakeAttraction.new(), 1, week, {}, {"p00": true}):
			assert_false("p00" in pair, "chi e' del giocatore resta fuori")
			out = true
	assert_true(out, "le altre coppie nascono")
