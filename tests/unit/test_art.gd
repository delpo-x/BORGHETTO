extends "res://tests/framework/test_case.gd"
## D-175: music and painting.

const Art := preload("res://scripts/social/art.gd")
const Picture := preload("res://scripts/social/art_picture.gd")
const Skills := preload("res://scripts/simulation/skills.gd")
var k: RefCounted
var art: RefCounted


func before_each() -> void:
	k = Skills.new()
	k.load_default()
	art = Art.new()
	art.load_default()


func _p(id: String = "a", level: float = -1.0) -> Dictionary:
	var p := {"id": id, "age": 30, "job": "", "household": "h_" + id, "traits": {"generosity": 100}, "social": {}}
	k.ensure(p, 1)
	if level >= 0.0:
		for s: String in ["painting", "creativity", "observation", "music", "guitar"]:
			p["skills"][s] = [level, level, level]
	return p


func _easel(sessions: int = 4, paint: String = "obj_oil_paints") -> Dictionary:
	return {"subject": "piazza", "style": "naive", "paint": paint, "sessions": sessions}


func test_one_instrument_does_not_teach_another() -> void:
	var p := _p()
	art.practise(k, p, "guitar", 2000.0)
	assert_true(k.level(p, "guitar") > 30.0, str(k.level(p, "guitar")))
	assert_eq(k.level(p, "violin"), 0.0)
	assert_true(art.playing(k, p, "violin") < art.playing(k, p, "guitar") * 0.4)
	assert_eq(k.level(p, "painting"), 0.0)


func test_talent_makes_learning_faster_and_old_saves_get_one() -> void:
	var a := _p()
	var b := _p()
	a["gift"]["guitar"] = 95
	b["gift"]["guitar"] = 5
	for p: Dictionary in [a, b]:
		art.practise(k, p, "guitar", 100.0)
	assert_true(k.level(a, "guitar") > k.level(b, "guitar") * 1.2)
	a["gift"].erase("painting")
	var had: Dictionary = a["skills"].duplicate(true)
	k.ensure(a, 1)
	assert_true(a["gift"].has("painting"))
	assert_eq(a["skills"], had)


func test_every_painting_is_its_own() -> void:
	var p := _p("a", 50.0)
	var seen := {}
	var images := {}
	for i in 12:
		var x: Dictionary = art.finish(k, p, "A", _easel(), "a_%d" % i, 10, 1)
		seen["%s|%s|%s" % [x["title"], x["mood"], x["quality"]]] = true
		images[Picture.draw(x, art.data["lights"]).get_data().hex_encode()] = true
		assert_eq(x["author"], "a")
	assert_eq(seen.size(), 12)
	assert_eq(images.size(), 12)
	var saved: Array = art.from_saved(JSON.parse_string(JSON.stringify([art.finish(k, p, "A", _easel(), "a_1", 10, 1), "rotto", {}])))
	assert_eq(saved.size(), 1)
	assert_true(images.has(Picture.draw(saved[0], art.data["lights"]).get_data().hex_encode()), "stessa immagine dopo il salvataggio")


func test_quality_needs_skill_time_and_materials() -> void:
	var avg := func(level: float, e: Dictionary) -> float:
		var sum := 0.0
		for i in 60:
			sum += float(art.finish(k, _p("a", level), "A", e, "a_%d" % i, 10, 1)["quality"])
		return sum / 60.0
	assert_true(avg.call(70.0, _easel()) > avg.call(30.0, _easel()) + 25.0)
	assert_true(avg.call(70.0, _easel(1)) < avg.call(70.0, _easel()) - 15.0)
	assert_true(avg.call(70.0, _easel(4, "obj_tempera")) < avg.call(70.0, _easel()) - 5.0)


func test_price_follows_demand() -> void:
	var a: Dictionary = art.finish(k, _p("a", 60.0), "A", _easel(), "a_1", 10, 1)
	var sum := func(fame: float, owned: int, money: int, recent: float) -> int:
		var s := 0
		for i in 40:
			s += art.would_pay({"id": "b%d" % i, "age": 40}, a, fame, owned, money, recent, 1.0, 1)
		return s
	var base: int = sum.call(0.0, 0, 5000000, 0.0)
	assert_true(sum.call(60.0, 0, 5000000, 0.0) > base)
	assert_true(sum.call(0.0, 2, 5000000, 0.0) < base and sum.call(0.0, 0, 5000000, 5.0) < base and sum.call(0.0, 0, 50000, 0.0) < base)
	assert_eq(sum.call(0.0, 0, -100, 0.0), 0)
	assert_eq(Art.sale([["x", 900], ["y", 500], ["z", 700]]), {"id": "x", "cents": 800})
	assert_eq(Art.sale([["x", 0]]), {})


func test_listeners_judge_by_skill_taste_and_moment() -> void:
	var count := func(q: float, minute: int) -> int:
		var n := 0
		for i in 100:
			if art.reaction({"id": "n%d" % i, "age": 40}, q, "rock", minute, 1) in ["love", "like"]:
				n += 1
		return n
	assert_true(count.call(70.0, 1100) > 90 and count.call(10.0, 1100) == 0)
	assert_true(count.call(40.0, 1100) > 20 and count.call(40.0, 1100) < 90, "dipende dai gusti")
	assert_true(count.call(60.0, 1400) < count.call(60.0, 1100))
	assert_true(art.tip(_p(), "love", 0.0, 1.0, 5099) > art.tip(_p(), "love", 3.0, 1.0, 5099))
	assert_eq(art.tip(_p(), "bear", 0.0, 1.0, 5099), 0)


func test_tunes_and_mistakes() -> void:
	var box := preload("res://scripts/audio/music_box.gd")
	var t := box.tune("a", "jazz")
	assert_eq(t, box.tune("a", "jazz"))
	assert_true(t != box.tune("b", "jazz") and t.size() == 32)
	for i: String in art.data["instruments"]:
		assert_true(box.BASE.has(i) and box.LOW.has(i) and ResourceLoader.exists("res://assets/audio/%s.wav" % i), i)
	for g: String in art.data["genres"]:
		assert_true(box.SCALES.has(g) and box.STEP.has(g), g)
	var wrong := func(q: float) -> int:
		var r := RandomNumberGenerator.new()
		r.seed = 5
		var n := 0
		for k in 500:
			var p := box.played(q, r)
			n += 1 if not p["on"] or p["semitone"] != 0 else 0
		return n
	assert_eq(wrong.call(100.0), 0)
	assert_true(wrong.call(10.0) > wrong.call(50.0) and wrong.call(50.0) > 10)
