extends "res://tests/framework/test_case.gd"
## D-038: encounters between villagers.

const NpcInteractions := preload("res://scripts/social/npc_interactions.gd")
const PopulationGenerator := preload("res://scripts/simulation/population_generator.gd")

var m: RefCounted


func before_each() -> void:
	m = NpcInteractions.new()
	m.load_default()


func _p(id: String, extra: Dictionary = {}) -> Dictionary:
	var p := {"id": id, "age": 40, "gender": "M", "parents": [], "partner": "", "household": "h_" + id,
		"job": "", "traits": {"extraversion": 50, "empathy": 50, "competitiveness": 50, "honesty": 50}}
	p.merge(extra, true)
	return p


func test_data_loads() -> void:
	assert_true(m.errors.is_empty(), ", ".join(m.errors))


func test_baselines() -> void:
	var dad := _p("a")
	var kid := _p("b", {"parents": ["a"], "age": 10})
	var wife := _p("c", {"partner": "a"})
	dad["partner"] = "c"
	var people := {"a": dad, "b": kid, "c": wife}
	assert_eq(int(m.link({}, dad, kid, people, {})["familiarity"]), 80)
	assert_eq(int(m.link({}, dad, wife, people, {})["warmth"]["a"]), 60)
	assert_eq(int(m.link({}, _p("x"), _p("y"), {}, {})["familiarity"]), 0)
	var w := {"baker": "bld_forno"}
	assert_eq(int(m.link({}, _p("x", {"job": "baker"}), _p("y", {"job": "baker"}), {}, w)["familiarity"]), 30)
	assert_true(NpcInteractions.close_family(kid, _p("d", {"parents": ["a"]}), people), "fratelli")


func test_tick_is_fixed_and_only_at_same_place() -> void:
	var people := {}
	var where := {}
	for i in 20:
		var id := "npc_%03d" % i
		people[id] = _p(id)
		where[id] = "bld_bar" if i < 10 else ("" if i < 15 else "bld_%d" % i)
	var r1: Dictionary = m.tick({}, people, where, 50, 3)
	var r2: Dictionary = m.tick({}, people, where, 50, 3)
	assert_eq(r1, r2)
	for k: String in r1["links"]:
		for id: String in k.split("|"):
			assert_eq(where[id], "bld_bar", "solo chi sta nello stesso posto")


func test_many_quarters_mostly_friendly() -> void:
	var people := {}
	var where := {}
	for i in 12:
		var id := "npc_%03d" % i
		people[id] = _p(id)
		where[id] = "bld_bar"
	var links := {}
	var kinds := {}
	for q in 400:
		var r: Dictionary = m.tick(links, people, where, q, 9)
		links = r["links"]
		for ev: Dictionary in r["events"]:
			kinds[ev["kind"]] = int(kinds.get(ev["kind"], 0)) + 1
	assert_true(int(kinds.get("chat", 0)) > int(kinds.get("argue", 0)) * 3, str(kinds))
	assert_eq(int(kinds.get("flirt", 0)), 0, "senza attrazione caricata nessun corteggiamento")
	var warm := 0
	for k: String in links:
		for id: String in links[k]["warmth"]:
			warm += 1 if int(links[k]["warmth"][id]) > 0 else 0
	assert_true(warm > links.size(), "la norma: si diventa amici")


func test_no_flirting_with_minors_or_family() -> void:
	var gen := PopulationGenerator.new()
	gen.load_default()
	var pop: Dictionary = gen.generate(42)
	var mm := NpcInteractions.new()
	mm.load_default(gen.attraction)
	var people := {}
	var where := {}
	for p: Dictionary in pop["people"]:
		people[p["id"]] = p
		where[p["id"]] = "bld_piazza"
	var links := {}
	var flirts := 0
	for q in 60:
		var r: Dictionary = mm.tick(links, people, where, q, 42)
		links = r["links"]
		for ev: Dictionary in r["events"]:
			if ev["kind"] == "flirt":
				flirts += 1
				var a: Dictionary = people[ev["a"]]
				var b: Dictionary = people[ev["b"]]
				assert_true(int(a["age"]) >= 18 and int(b["age"]) >= 18, "mai con minori")
				assert_false(NpcInteractions.close_family(a, b, people), "mai in famiglia")
	assert_true(flirts > 0, "qualche corteggiamento tra adulti")


func test_save_roundtrip() -> void:
	var links := {"a|b": {"familiarity": 12.0, "warmth": {"a": 5.0, "b": -3.0}, "log": [{"day": 2.0, "kind": "chat", "by": "a"}]},
		"broken": 3}
	var clean := NpcInteractions.from_saved(JSON.parse_string(JSON.stringify(links)))
	assert_eq(clean.size(), 1)
	assert_eq(int(clean["a|b"]["warmth"]["b"]), -3)
	assert_true(m.describe("a", clean, {"b": "Bruno"}).contains("Bruno"))


func test_bubble_words_near_sign_far() -> void:
	var kinds: Array = []
	for k: Dictionary in m.data["kinds"] + m.data["rare"]:
		kinds.append(k["id"])
	for kind: String in kinds:
		for role in ["a", "b"]:
			var near: String = m.bubble(kind, role, true, 7)
			assert_true(near.length() > 3, "battuta per %s/%s" % [kind, role])
			assert_eq(near, m.bubble(kind, role, true, 7))
		assert_true(m.bubble(kind, "a", false, 7).length() <= 6, "da lontano solo un segno")


func test_view_bubble_shows_and_expires() -> void:
	var NpcView := load("res://scripts/npc/npc_view.gd")
	var v: Node2D = NpcView.new()
	v.setup({"id": "npc_001", "age": 30})
	(Engine.get_main_loop() as SceneTree).root.add_child(v)
	v.say("Come va?", 1.0, 3.0)
	assert_true(v.has_bubble())
	assert_eq(v.bubble_text(), "Come va?")
	v._process(0.5)
	assert_true(v.has_bubble(), "ancora visibile")
	v._process(0.6)
	assert_false(v.has_bubble(), "sparito dopo il tempo")
	v.free()


func test_half_stored_link_is_completed() -> void:
	var links := {NpcInteractions.key("a", "b"): {"familiarity": 10, "warmth": {"a": -40}}}
	var l: Dictionary = m.link(links, _p("a"), _p("b"), {}, {})
	assert_eq(l["warmth"], {"a": -40, "b": 0})
	assert_eq(l["log"], [])
