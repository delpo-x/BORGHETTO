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
