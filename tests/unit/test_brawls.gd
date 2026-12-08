extends "res://tests/framework/test_case.gd"
## D-177: a brawl needs a cause, then relation, character and place.

const Brawls := preload("res://scripts/social/brawls.gd")
const Links := preload("res://scripts/social/npc_interactions.gd")
var b: RefCounted


func before_each() -> void:
	b = Brawls.new()
	assert_true(b.load_default())


func _p(id: String, impulse: int = 80, calm: int = 30, age: int = 40) -> Dictionary:
	return {"id": id, "age": age, "traits": {"impulsiveness": impulse, "assertiveness": impulse, "competitiveness": impulse, "prudence": calm, "empathy": calm, "honesty": 50}}


func _l(warmth: int, trust: int = 10) -> Dictionary:
	return {"familiarity": 30, "warmth": {"a": warmth, "b": warmth}, "trust": {"a": trust, "b": trust}, "log": []}


func _pct(l: Dictionary, a: Dictionary, o: Dictionary, scene: Dictionary, out: String = "brawl") -> int:
	var n := 0
	for i in 2000:
		n += 1 if b.decide(l, a, o, 500, scene, absi(hash([i, 1])) % 10000 / 100.0, absi(hash([i, 2])) % 10000 / 100.0).get("out", "") == out else 0
	return n


func test_hate_alone_is_not_enough() -> void:
	assert_eq(_pct(_l(-100, 0), _p("a", 100, 0), _p("b", 100, 0), {"event": "feud"}), 0)


func test_cause_relation_character_and_place() -> void:
	var l := _l(-50)
	Brawls.wrong(l, "a", "tradimento", 480)
	var base := _pct(l, _p("a"), _p("b"), {"event": "provoke"})
	assert_true(base > 100 and base < 1400, str(base))
	assert_true(_pct(l, _p("a", 20, 80), _p("b"), {"event": "provoke"}) < base * 0.7)
	assert_true(_pct(l, _p("a"), _p("b", 20, 90), {"event": "provoke"}) < base, "l'altro se ne va")
	assert_true(_pct(l, _p("a"), _p("b"), {"event": "provoke", "witnesses": 9, "kids": true}) < base)
	assert_true(_pct(l, _p("a"), _p("b"), {"event": "provoke", "police": true}) < base / 2)
	var fond := _l(40, 60)
	Brawls.wrong(fond, "a", "tradimento", 480)
	assert_true(_pct(fond, _p("a"), _p("b"), {"event": "provoke"}) < base)
	var old := _l(-50)
	Brawls.wrong(old, "a", "tradimento", 500 - 350)
	assert_eq(_pct(old, _p("a"), _p("b"), {"event": "provoke"}), 0, "il tempo toglie peso")
	assert_eq(_pct(l, _p("a"), _p("b", 80, 30, 17), {"event": "provoke"}), 0, "mai minori")


func test_provocations_add_up_and_today_does_not_count() -> void:
	var l := _l(-50)
	Brawls.clashed(l, "b", "feud", 500)
	assert_eq(b.cause(l, "a", 500)["weight"], 0.0)
	for d in [470, 480, 490]:
		Brawls.clashed(l, "b", "provoke", d)
	assert_eq(b.cause(l, "a", 500)["kind"], "provocazioni")
	assert_eq(b.cause(l, "b", 500)["weight"], 0.0, "chi provoca non ha ragioni")


func test_after_a_brawl_weeks_apart_then_peace() -> void:
	var l := _l(-30, 40)
	Brawls.wrong(l, "a", "tradimento", 490)
	b.aftermath(l, {"by": "a", "to": "b", "kind": "tradimento", "out": "brawl"}, 500)
	assert_true(l["warmth"]["b"] < l["warmth"]["a"] and l["trust"]["a"] == 20)
	assert_eq(b.decide(l, _p("a", 100, 0), _p("b", 100, 0), 510, {"event": "feud"}, 0.0, 99.0), {})
	assert_eq(b.cause(l, "b", 530)["kind"], "conto")
	var saved: Dictionary = Links.from_saved(JSON.parse_string(JSON.stringify({"a|b": l})))["a|b"]
	assert_eq(b.cause(saved, "b", 530), b.cause(l, "b", 530))
	assert_true(b.peace_pct(_p("a", 50, 90), _p("b", 50, 90), true) > b.peace_pct(_p("a", 50, 10), _p("b", 50, 10), false) * 3)
	b.make_peace(l)
	assert_eq(b.cause(l, "b", 530)["weight"], 0.0)
	assert_true(l["warmth"]["b"] >= -10)


func test_who_was_wronged_faces_the_other_once() -> void:
	var l := _l(-20)
	Brawls.wrong(l, "a", "gelosia", 490)
	assert_true(b.confront_pct(l, _p("a"), 500) > 0.0)
	assert_eq(b.confront_pct(l, _p("a"), 490), 0.0, "non lo stesso giorno")
	assert_eq(b.confront_pct(l, _p("b"), 500), 0.0)
	assert_eq(b.confront_pct(l, _p("a", 10, 95), 500), 0.0, "chi è schivo non affronta")
	l["why"]["a"]["told"] = true
	assert_eq(b.confront_pct(Links.from_saved(JSON.parse_string(JSON.stringify({"a|b": l})))["a|b"], _p("a"), 500), 0.0)
	assert_eq(b.decide(_l(0, 40), _p("a", 90), _p("b"), 500, {"event": "feud", "drunk": true}, 0.0, 99.0).get("kind", ""), "bicchieri")
