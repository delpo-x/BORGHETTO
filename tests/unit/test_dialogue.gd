extends "res://tests/framework/test_case.gd"
## Deterministic dialogue v1 and what the player learns from it.

const Generator := preload("res://scripts/simulation/population_generator.gd")
const Dialogue := preload("res://scripts/social/dialogue.gd")
const NpcCard := preload("res://scripts/ui/npc_card.gd")
const Routine := preload("res://scripts/npc/routine.gd")

var gen: RefCounted
var dia: RefCounted
var by_id: Dictionary = {}
var people: Array = []


func before_each() -> void:
	gen = Generator.new()
	gen.load_default()
	dia = Dialogue.new()
	dia.load_default()
	people = gen.generate(20261202)["people"]
	by_id = {}
	for p: Dictionary in people:
		by_id[p["id"]] = p


func _ctx(text: String = "", turn: int = 1) -> Dictionary:
	return {"people_by_id": by_id, "home_title": "Casa n. 1", "occupation": "Fornaio",
		"place": "home", "text": text, "turn": turn, "seed": 1,
		"workplaces": Routine.workplaces_from(gen.jobs_cat)}


func test_lines_load() -> void:
	assert_true(dia.errors.is_empty(), ", ".join(dia.errors))


func test_topics_from_free_text() -> void:
	assert_eq(dia.topic_from_text("Ciao!", by_id), "greet")
	assert_eq(dia.topic_from_text("Come ti chiami?", by_id), "name")
	assert_eq(dia.topic_from_text("Che lavoro fai?", by_id), "job")
	assert_eq(dia.topic_from_text("Dove abiti?", by_id), "home")
	assert_ne(dia.topic_from_text("Lavora molto?", by_id), "now", "\"ora\" dentro \"lavora\" non conta")
	assert_eq(dia.topic_from_text("Qual è il senso della vita?", by_id), "unknown")
	var p: Dictionary = people[5]
	assert_eq(dia.topic_from_text("Conosci %s %s?" % [p["first_name"], p["surname"]], by_id), "other")


func test_reply_says_name_and_teaches_it() -> void:
	var p: Dictionary = people[0]
	var r: Dictionary = dia.reply(p, "name", _ctx())
	assert_true(str(r["text"]).contains(p["first_name"]), str(r["text"]))
	assert_eq(r["learned"], PackedStringArray(["name"]))
	assert_eq(dia.reply(p, "greet", _ctx())["learned"], PackedStringArray())


func test_parent_knows_child_stranger_does_not() -> void:
	var wp: Dictionary = Routine.workplaces_from(gen.jobs_cat)
	var child: Dictionary = {}
	for p: Dictionary in people:
		if not (p["parents"] as Array).is_empty():
			child = p
			break
	var parent: Dictionary = by_id[child["parents"][0]]
	var rel := Dialogue.relation(parent, child, by_id, wp)
	assert_true(rel.begins_with("mi"), rel)
	var full := "%s %s" % [child["first_name"], child["surname"]]
	var r: Dictionary = dia.reply(parent, "other", _ctx("Conosci " + full + "?"))
	assert_true(str(r["text"]).contains(rel), str(r["text"]))
	var stranger: Dictionary = {}
	for p: Dictionary in people:
		if p["id"] != child["id"] and Dialogue.relation(p, child, by_id, wp).is_empty():
			stranger = p
			break
	assert_false(stranger.is_empty(), "nessuno sconosciuto in paese")
	var r2: Dictionary = dia.reply(stranger, "other", _ctx("Conosci " + full + "?"))
	assert_false(str(r2["text"]).contains("{"), str(r2["text"]))


func test_family_text_names_partner() -> void:
	for p: Dictionary in people:
		if p["partner"] != "":
			assert_true(Dialogue.family_text(p, by_id).contains(by_id[p["partner"]]["first_name"]))


func test_same_turn_same_words_and_tone_follows_personality() -> void:
	var p: Dictionary = people[3]
	assert_eq(dia.reply(p, "greet", _ctx("", 4))["text"], dia.reply(p, "greet", _ctx("", 4))["text"])
	var warm := p.duplicate(true)
	warm["traits"]["extraversion"] = 90
	var cold := p.duplicate(true)
	cold["traits"]["extraversion"] = 10
	assert_eq(Dialogue.tone(warm), "warm")
	assert_eq(Dialogue.tone(cold), "cold")


func test_card_hides_what_the_player_did_not_learn() -> void:
	var p: Dictionary = people[0]
	var none: Array = NpcCard.describe(p, by_id, gen, "Casa n. 1", false, PackedStringArray())
	for s: Array in none.slice(1):
		if s[0] == "Aspetto":
			continue
		assert_true(str(s[1]).begins_with("Non lo sai"), "%s visibile senza averlo saputo" % s[0])
	var some: Array = NpcCard.describe(p, by_id, gen, "Casa n. 1", false, PackedStringArray(["home"]))
	assert_eq(NpcCard.section(some, "Abita"), "Casa n. 1")
	assert_false(NpcCard.title_of(p, false).contains(str(p["first_name"])))


func test_job_lines_are_grammatical_for_everyone() -> void:
	var re := RegEx.create_from_string("(come|faccio) [A-Z]")
	for p: Dictionary in people:
		var occ: String = NpcCard.section(NpcCard.describe(p, by_id, gen, "Casa n. 1", true), "Occupazione")
		var ctx := _ctx()
		ctx["occupation"] = occ
		for turn in 4:
			ctx["turn"] = turn
			for tone in ["warm", "plain", "cold"]:
				ctx["tone"] = tone
				var t: String = dia.reply(p, "job", ctx)["text"]
				assert_true(re.search(t) == null, "%s: %s" % [p["id"], t])
				if p["job"] == "":
					assert_false(t.contains(occ + ","), "%s: %s" % [p["id"], t])
