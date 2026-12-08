extends "res://tests/framework/test_case.gd"
## D-049: witnesses and gossip.

const Gossip := preload("res://scripts/social/gossip.gd")
const Dialogue := preload("res://scripts/social/dialogue.gd")

var g: RefCounted
var rec := {"day": 3, "minute": 600, "kind": "furto", "who": ["thief"], "place": "bld_alimentari", "outcome": "arrested"}


func before_each() -> void:
	g = Gossip.new()
	g.load_default()


func _p(id: String, extraversion: int = 50) -> Dictionary:
	return {"id": id, "traits": {"extraversion": extraversion}}


func test_data_loads() -> void:
	assert_true(g.errors.is_empty(), ", ".join(g.errors))


func test_witnesses_are_those_present() -> void:
	var where := {"thief": "bld_alimentari", "w1": "bld_alimentari", "w2": "bld_alimentari", "far": "bld_bar_campanile"}
	assert_eq(Gossip.witnesses(rec, where), ["w1", "w2"])


func test_story_travels_in_friendly_talk_only() -> void:
	var st := Gossip.learn({}, "w1", rec, 3, true)
	assert_eq(Gossip.learn(st, "w1", rec, 4, false), st, "già saputo")
	var argue: Dictionary = g.spread(st, _p("w1"), _p("b"), "argue", 3, 0)
	assert_true(argue["story"].is_empty(), "litigando non si racconta")
	var chat: Dictionary = g.spread(st, _p("w1"), _p("b"), "chat", 4, 0)
	assert_eq(chat["story"]["who"], ["thief"])
	var b: Dictionary = chat["state"]["b"].values()[0]
	assert_false(b["seen"], "b l'ha solo sentito dire")
	assert_true(g.spread(st, _p("w1", 0), _p("b"), "chat", 4, 0)["story"].is_empty(), "chi è chiuso non racconta")
	assert_true(g.spread(st, _p("w1"), _p("thief"), "chat", 4, 0)["story"].is_empty(), "non lo si racconta al colpevole")
	assert_eq(Gossip.talked_about(chat["state"], "thief"), 2)


func test_forget_and_save() -> void:
	var st := Gossip.learn({}, "w1", rec, 3, true)
	assert_eq(g.forget(st, 5), st)
	assert_eq(g.forget(st, 6), {}, "dopo due giornate (settimane) si dimentica")
	var clean := Gossip.from_saved(JSON.parse_string(JSON.stringify(st)))
	assert_eq(clean, st)
	assert_eq(Gossip.from_saved({"x": {"s": {"bad": 1}}, "y": 3}), {})


func test_villager_tells_the_news() -> void:
	var d := Dialogue.new()
	d.load_default()
	var npc := {"id": "n", "first_name": "Ada", "surname": "Neri", "job": "", "traits": {"extraversion": 50}}
	var ctx := {"people_by_id": {}, "story": "ieri Bruno Riva ha rubato in negozio. L'hanno arrestato.", "tone": "plain"}
	assert_eq(d.topic_from_text("che si dice in giro?", {}), "news")
	assert_eq(d.reply(npc, "news", ctx)["text"], "Si dice che ieri Bruno Riva ha rubato in negozio. L'hanno arrestato.")
	ctx["story_seen"] = true
	assert_true(d.reply(npc, "news", ctx)["text"].begins_with("L'ho visto io"))
	assert_eq(d.reply(npc, "news", {"people_by_id": {}, "tone": "plain"})["text"], "Niente di nuovo.")


func test_any_story_travels_but_only_blame_lowers_opinion() -> void:
	assert_true(g.blames("furto") and g.blames("tradimento"))
	assert_false(g.blames("nascita") or g.blames("morte") or g.blames("lite"))
	var rec := {"day": 3, "minute": 0, "kind": "nascita", "who": ["m", "f"], "extra": ["baby"], "place": "", "outcome": ""}
	var st := Gossip.learn({}, "w1", rec, 3, false)
	var told: Dictionary = g.spread(st, _p("w1"), _p("b"), "chat", 4, 0)
	assert_eq(told["story"]["kind"], "nascita")
	assert_eq(told["story"]["extra"], ["baby"])
	assert_true(g.spread(st, _p("w1"), _p("m"), "chat", 4, 0)["story"].is_empty(), "non si racconta ai genitori")
	var back := Gossip.from_saved(JSON.parse_string(JSON.stringify(told["state"])))
	assert_eq(back["b"].values()[0]["extra"], ["baby"])


func test_only_who_betrays_is_to_blame() -> void:
	var G := load("res://scripts/social/gossip.gd")
	assert_eq(G.guilty({"kind": "tradimento", "who": ["a", "b"]}), ["a"])
	assert_eq(G.guilty({"kind": "rissa", "who": ["a", "b"]}), ["a"], "chi ha cominciato (D-177)")
