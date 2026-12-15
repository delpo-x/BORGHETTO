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
