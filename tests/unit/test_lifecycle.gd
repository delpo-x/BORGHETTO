extends "res://tests/framework/test_case.gd"
## D-051: birthdays, status changes and births, one week per played day.

const Lifecycle := preload("res://scripts/simulation/lifecycle.gd")
const PopulationGenerator := preload("res://scripts/simulation/population_generator.gd")

var lc: RefCounted
var gen: RefCounted


func before_each() -> void:
	lc = Lifecycle.new()
	lc.load_default()
	gen = PopulationGenerator.new()
	gen.load_default()


func _index(people: Array) -> Dictionary:
	var d := {}
	for p: Dictionary in people:
		d[p["id"]] = p
	return d


func test_data_loads() -> void:
	assert_true(lc.errors.is_empty(), ", ".join(lc.errors))


func test_a_year_ages_everyone_once() -> void:
	var pop: Dictionary = gen.generate(42)
	var before := {}
	for p: Dictionary in pop["people"]:
		before[p["id"]] = int(p["age"])
	var by := _index(pop["people"])
	for day in range(1, 53):
		lc.week(pop["people"], by, pop["households"], day, 42, gen)
	for id: String in before:
		if by[id].get("deceased", false):
			continue
		assert_eq(int(by[id]["age"]), int(before[id]) + 1, "un compleanno l'anno: %s" % id)


func test_status_changes() -> void:
	var by := {}
	var kid := {"id": "k", "age": 5, "status": "child", "job": "", "first_name": "A", "surname": "B", "gender": "F"}
	var old := {"id": "o", "age": 66, "status": "worker", "job": "baker", "first_name": "C", "surname": "D", "gender": "M"}
	var people := [kid, old]
	for p: Dictionary in people:
		by[p["id"]] = p
	var wk := func(id: String) -> int: return Lifecycle.birthday_week(1, id)
	lc.week(people, by, [], wk.call("k"), 1, null)
	assert_eq(kid["status"], "student")
	var out: Dictionary = lc.week(people, by, [], wk.call("o"), 1, null)
	assert_eq(old["status"], "retired")
	assert_eq(old["job"], "", "il posto resta libero")
	assert_true(" ".join(out["news"]).contains("pensione"))


## Who is still at work past the age (the generator gives jobs to them too)
## retires at the next birthday.
func test_workers_past_the_age_retire_at_their_birthday() -> void:
	for c: Array in [[65, "worker", "worker"], [66, "worker", "retired"], [67, "worker", "retired"], [72, "worker", "retired"], [70, "commuter", "retired"], [70, "unemployed", "unemployed"], [70, "homemaker", "homemaker"]]:
		var p := {"id": "o", "age": c[0], "status": c[1], "job": "baker" if c[1] in ["worker", "commuter"] else "", "first_name": "C", "surname": "D", "gender": "M"}
		var birthday: int = Lifecycle.birthday_week(1, "o")
		lc.week([p], {"o": p}, [], birthday % 52 + 1, 1, null)
		assert_eq([p["age"], p["status"]], [c[0], c[1]], "prima del compleanno non cambia nulla")
		var out: Dictionary = lc.week([p], {"o": p}, [], birthday, 1, null)
		if p.get("deceased", false):
			continue
		assert_eq(p["status"], c[2], "%s di %d anni" % [c[1], c[0]])
		assert_eq(p["job"], "baker" if c[2] == "worker" else "", "il posto resta libero")
		assert_eq((out["events"] as Array).filter(func(e: Dictionary) -> bool: return e["kind"] == "pensione").size(), 1 if c[2] == "retired" else 0)


func test_retirement_happens_once() -> void:
	var p := {"id": "o", "age": 70, "status": "worker", "job": "baker", "first_name": "C", "surname": "D", "gender": "M"}
	var birthday: int = Lifecycle.birthday_week(1, "o")
	var times := 0
	for year in 3:
		for e: Dictionary in lc.week([p], {"o": p}, [], birthday + 52 * year, 1, null)["events"]:
			times += int(e["kind"] == "pensione")
	assert_eq(times, 1)


func test_births_for_couples_living_apart_too() -> void:
	var m := {"id": "m", "gender": "F", "age": 30, "partner": "f", "household": "h1"}
	var f := {"id": "f", "gender": "M", "age": 32, "partner": "m", "household": "h1"}
	var by := {"m": m, "f": f}
	assert_true(lc.birth_chance(m, by) > 0.0)
	assert_eq(lc.birth_chance(f, by), 0.0, "conta la madre")
	f["household"] = "h2"
	assert_true(lc.birth_chance(m, by) > 0.0, "anche senza vivere insieme (D-095)")
	f["household"] = "h1"
	m["age"] = 50
	assert_eq(lc.birth_chance(m, by), 0.0, "fuori età")


func test_ten_years_of_town_are_plausible_and_fixed() -> void:
	var run := func() -> Dictionary:
		var pop: Dictionary = gen.generate(42)
		var by := _index(pop["people"])
		var n := 0
		for day in range(1, 521):
			n += (lc.week(pop["people"], by, pop["households"], day, 42, gen)["births"] as Array).size()
		return {"births": n, "size": (pop["people"] as Array).size(), "pop": pop}
	var a: Dictionary = run.call()
	var b: Dictionary = run.call()
	assert_eq(a["births"], b["births"], "stesso mondo, stesse nascite")
	print("  nascite in 10 anni (seed 42): ", a["births"], " su ", a["size"])
	assert_true(int(a["births"]) > 0, "qualcuno nasce")
	var pop: Dictionary = a["pop"]
	var ids := {}
	var names := {}
	for i in (pop["people"] as Array).size():
		var p: Dictionary = pop["people"][i]
		assert_eq(p["id"], "npc_%03d" % (i + 1), "id contigui")
		ids[p["id"]] = true
	for p: Dictionary in pop["people"]:
		if int(p["age"]) < 10 and (p["parents"] as Array).size() == 2:
			for par: String in p["parents"]:
				assert_true(ids.has(par))
			assert_true(p.has("genome") and p.has("physical") and p.has("traits") and p.has("appearance"))


func test_mortality_rises_with_age_and_spares_minors() -> void:
	assert_eq(lc.yearly_mortality(10), 0.0, "nessun minore muore nella simulazione")
	assert_true(lc.yearly_mortality(85) > lc.yearly_mortality(60))
	assert_true(lc.yearly_mortality(60) > lc.yearly_mortality(30))


func test_death_leaves_home_job_partner_and_family_mourns() -> void:
	var a := {"id": "a", "gender": "M", "age": 80, "partner": "b", "household": "h", "job": "baker", "parents": [], "first_name": "A", "surname": "Z"}
	var b := {"id": "b", "gender": "F", "age": 78, "partner": "a", "household": "h", "job": "", "parents": []}
	var c := {"id": "c", "gender": "F", "age": 50, "partner": "", "household": "h2", "job": "", "parents": ["a", "b"]}
	var by := {"a": a, "b": b, "c": c}
	var hh := [{"id": "h", "members": ["a", "b"]}]
	var line: String = lc.die(a, by, hh, 7)
	assert_true(line.contains("morto"))
	assert_false(Lifecycle.is_alive(a))
	assert_eq(a["job"], "")
	assert_eq(hh[0]["members"], ["b"])
	assert_eq(b["partner"], "")
	assert_eq(b["late_partner"], "a")
	assert_eq(int(b["mourning_until"]), 7 + int(lc.data["mourning_weeks"]))
	assert_true(c.has("mourning_until"), "anche i figli")
	var Needs := load("res://scripts/npc/needs.gd")
	var n: RefCounted = Needs.new()
	n.load_default()
	for act: Dictionary in n.data["activities"]:
		if act["id"] == "bar":
			assert_false(Needs.available(act, b, 600), "in lutto niente bar")
		if act["id"] == "church":
			assert_true(Needs.available(act, b, 600), "in chiesa sì")
	lc.week([b], by, [], 7 + int(lc.data["mourning_weeks"]) + 1, 1, null)
	assert_false(b.has("mourning_until"), "il lutto finisce")


func test_twenty_years_deaths_are_plausible() -> void:
	var pop: Dictionary = gen.generate(42)
	var by := _index(pop["people"])
	var deaths := 0
	for day in range(1, 1041):
		var out: Dictionary = lc.week(pop["people"], by, pop["households"], day, 42, gen)
		deaths += (out["deaths"] as Array).size()
	print("  morti in 20 anni (seed 42): ", deaths, " su ", (pop["people"] as Array).size())
	assert_true(deaths > 5 and deaths < 80, "%d morti" % deaths)
	for p: Dictionary in pop["people"]:
		if p.get("deceased", false):
			assert_true(int(p["age"]) >= 18)


func test_wanted_or_by_chance() -> void:
	var want := 0
	var chances := {}
	for age in range(25, 45):
		var m := {"id": "m", "gender": "F", "age": age, "partner": "f", "household": "h1"}
		var f := {"id": "f", "gender": "M", "age": 32, "partner": "m", "household": "h1"}
		if lc.wants_child(m, f):
			want += 1
		chances[lc.birth_chance(m, {"m": m, "f": f})] = true
	assert_true(want > 6 and want < 20, "a volte lo vogliono, a volte no")
	var m2 := {"id": "x", "gender": "F", "age": 30, "partner": "y", "household": "h1"}
	var f2 := {"id": "y", "gender": "M", "age": 30, "partner": "x", "household": "h1"}
	var c: float = lc.birth_chance(m2, {"x": m2, "y": f2})
	var full := 0.67
	assert_true(is_equal_approx(c, full) or is_equal_approx(c, full * float(lc.data["accident_share"])), "voluto o per caso")
