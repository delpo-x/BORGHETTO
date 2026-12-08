extends "res://tests/framework/test_case.gd"
## Trust and dislike (D-172).

const Feelings := preload("res://scripts/social/feelings.gd")
const NpcInteractions := preload("res://scripts/social/npc_interactions.gd")


func _p(id: String, traits: Dictionary) -> Dictionary:
	return {"id": id, "age": 40, "gender": "M", "parents": [], "partner": "", "household": "h_" + id, "job": "", "traits": traits}


func test_trust_grows_slowly_and_breaks_at_once() -> void:
	var l := {"familiarity": 80, "warmth": {"a": 60, "b": 60}, "trust": {"a": 20, "b": 76}}
	Feelings.week_link(l, 1.0)
	assert_eq(l["trust"]["a"], 23)
	Feelings.hit_link(l, "b", -Feelings.BETRAYAL)
	assert_eq(l["trust"]["b"], 16)
	assert_eq(l["trust"]["a"], 23, "è di una sola direzione")
	assert_eq(NpcInteractions.from_saved({"a|b": l})["a|b"]["trust"]["b"], 16)


func test_same_dislike_different_people() -> void:
	assert_eq(Feelings.style(_p("a", {"impulsiveness": 90, "prudence": 20})), "open")
	assert_eq(Feelings.style(_p("a", {"impulsiveness": 20, "prudence": 80})), "avoid")
	assert_eq(Feelings.style(_p("a", {"honesty": 20})), "sly")
	assert_eq(Feelings.style(_p("a", {})), "cold")


func test_who_hates_acts_by_character() -> void:
	var m := NpcInteractions.new()
	m.load_default()
	for c: Array in [[{"impulsiveness": 90, "prudence": 20}, "provoke"], [{"honesty": 20}, "spite"], [{}, "snub"]]:
		var a := _p("a", c[0])
		var b := _p("b", {})
		var seen := 0
		for h in 400:
			var ev := m.meet({"a|b": {"familiarity": 40, "warmth": {"a": -80, "b": 0}, "log": []}}, a, b, {"a": a, "b": b}, {}, hash([h]), 1)
			if ev.get("kind", "") == c[1]:
				seen += 1
		assert_true(seen > 140 and seen < 260, "%s %d" % [c[1], seen])


func test_empathy_softens_quarrels() -> void:
	assert_true(Feelings.hurt(-20, _p("a", {"empathy": 90})) > Feelings.hurt(-20, _p("a", {"empathy": 10})))
	assert_eq(Feelings.hurt(5, _p("a", {"empathy": 90})), 5)


func test_rumours_weigh_less_and_less() -> void:
	var l := {"familiarity": 10, "warmth": {"a": 0, "b": 0}}
	assert_eq(Feelings.blame(l, "a", "tradimento", "s1", 6), 6)
	assert_eq(Feelings.blame(l, "a", "tradimento", "s1", 6), 0, "voce già conosciuta")
	assert_eq(Feelings.blame(l, "a", "tradimento", "s2", 6), 3)
	l = NpcInteractions.from_saved(JSON.parse_string(JSON.stringify({"a|b": l})))["a|b"]
	assert_eq(Feelings.blame(l, "a", "tradimento", "s2", 6), 0, "anche dopo il salvataggio")
	assert_eq(Feelings.blame(l, "a", "furto", "s3", 6), 6, "un fatto diverso pesa per intero")
	var more := 0
	for i in 60:
		more += Feelings.blame(l, "a", "tradimento", "t%d" % i, 6)
	assert_true(more > 10 and more < 30, str(more))


func test_enemies_cool_down_until_a_new_reason() -> void:
	var m := NpcInteractions.new()
	m.load_default()
	var a := _p("a", {"impulsiveness": 90, "prudence": 20})
	var b := _p("b", {})
	var count := func(cool: Dictionary, day: int) -> Array:
		var n := [0, 0]
		for h in 1000:
			var l := {"familiarity": 40, "warmth": {"a": -60, "b": -60}, "log": []}
			l.merge(cool)
			var ev := m.meet({"a|b": l}, a, b, {"a": a, "b": b}, {}, hash([h]), day)
			if not ev.is_empty():
				n[0 if ev["kind"] in NpcInteractions.CLASHES else 1] += 1
		return n
	var fresh: Array = count.call({}, 1)
	var cooling: Array = count.call({"cool": 28}, 1)
	var later: Array = count.call({"cool": 28}, 6)
	assert_eq(cooling[0], 0)
	assert_true(cooling[1] > 250, "si può fare pace")
	assert_true(later[0] > 0 and later[0] < fresh[0] * 0.7, "%s %s" % [later, fresh])
	var links := {"a|b": {"familiarity": 40, "warmth": {"a": -60, "b": 0}, "log": []}}
	for h in 50:
		m.meet(links, a, b, {"a": a, "b": b}, {}, hash([h]), 1)
	assert_true(links["a|b"].has("cool"))
	Feelings.blame(links["a|b"], "a", "furto", "x", 6)
	assert_true(not links["a|b"].has("cool"), "nuovo motivo")
