extends "res://tests/framework/test_case.gd"
## Stories passed on by the player (D-072).

const Gossip := preload("res://scripts/social/gossip.gd")


func test_about_and_pass_on_keep_the_story() -> void:
	var rec := {"day": 3, "minute": 600, "kind": "lite", "who": ["a", "b"]}
	var s := Gossip.learn({}, "x", rec, 3, true)
	s = Gossip.learn(s, "x", {"day": 5, "minute": 0, "kind": "furto", "who": ["b"]}, 5, true)
	assert_eq(Gossip.about(s, "x", "a"), Gossip.story_id(rec))
	assert_eq(Gossip.about(s, "x", "c"), "")
	var sid := Gossip.about(s, "x", "b")
	s = Gossip.pass_on(s, "x", "player", sid, 6)
	assert_true(s["player"].has(sid))
	assert_false(s["player"][sid]["seen"])
	assert_eq(Gossip.talked_about(s, "b"), 1, "quello che sa il giocatore non conta come chiacchiera")
