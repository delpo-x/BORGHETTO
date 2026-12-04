extends "res://tests/framework/test_case.gd"
## D-060: offering a coffee or a hand to villagers.

const GoodDeeds := preload("res://scripts/social/good_deeds.gd")
const Reputation := preload("res://scripts/social/reputation.gd")

var g: RefCounted


func before_each() -> void:
	g = GoodDeeds.new()
	g.load_default()


func test_data_loads() -> void:
	assert_true(g.errors.is_empty(), ", ".join(g.errors))
	var rep := Reputation.new()
	rep.load_default()
	for k: String in g.data["kinds"]:
		assert_true(rep.is_deed(g.data["kinds"][k]["deed"]), "voce per " + k)


func test_never_with_minors() -> void:
	var bar := {"at_bar": true, "barista": true}
	assert_eq(g.verdict("treat", {"age": 15}, {"warmth": 50}, 3, bar), "minor")
	assert_eq(g.verdict("help", {"age": 12}, {"warmth": 50}, 3, {"doing": "shopping"}), "minor")


func test_coffee_only_at_the_bar() -> void:
	var p := {"age": 40}
	assert_eq(g.verdict("treat", p, {}, 3, {"at_bar": false}), "not_bar")
	assert_eq(g.verdict("treat", p, {}, 3, {"at_bar": true, "barista": false}), "no_barista")
	assert_eq(g.verdict("treat", p, {}, 3, {"at_bar": true, "barista": true}), "yes")
	assert_eq(g.verdict("treat", p, {"warmth": -40}, 3, {"at_bar": true, "barista": true}), "not_you")


func test_help_only_who_needs_it_once_a_day() -> void:
	assert_eq(g.verdict("help", {"age": 40}, {}, 3, {"doing": ""}), "no_need")
	assert_eq(g.verdict("help", {"age": 40}, {}, 3, {"doing": "shopping"}), "yes")
	assert_eq(g.verdict("help", {"age": 78}, {}, 3, {"doing": ""}), "yes")
	var rel: Dictionary = g.accepted({"warmth": 10}, "help", 3)
	assert_eq(int(rel["warmth"]), 17)
	assert_eq(g.verdict("help", {"age": 78}, rel, 3, {}), "again")
	assert_eq(g.verdict("help", {"age": 78}, rel, 4, {}), "yes", "il giorno dopo sì")
	assert_true(g.text("help_yes", "warm") != "")
