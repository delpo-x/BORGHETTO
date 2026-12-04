extends "res://tests/framework/test_case.gd"
## How villagers see the player, and its save round trip with knowledge.

const PR := preload("res://scripts/social/player_relations.gd")
const WorldSave := preload("res://scripts/persistence/world_save.gd")

const PATH := "user://test_relations/world.json"


func _npc(agree: int) -> Dictionary:
	return {"id": "npc_001", "traits": {"empathy": agree, "extraversion": 50}}


func test_talking_builds_familiarity_with_a_daily_cap() -> void:
	var r := PR.empty()
	for i in 20:
		r = PR.after_line(r, _npc(50), "job", 1)
	assert_eq(int(r["familiarity"]), PR.DAILY_FAMILIARITY)
	r = PR.after_line(r, _npc(50), "job", 2)
	assert_true(int(r["familiarity"]) > PR.DAILY_FAMILIARITY, "il giorno dopo si riprende")


func test_greeting_counts_once_a_day_and_nonsense_hurts() -> void:
	var r := PR.after_line(PR.empty(), _npc(50), "greet", 1)
	assert_eq(int(r["warmth"]), 2)
	r = PR.after_line(r, _npc(50), "greet", 1)
	assert_eq(int(r["warmth"]), 2)
	r = PR.after_line(r, _npc(50), "bye", 1)
	assert_eq(int(r["warmth"]), 3)
	r = PR.after_line(r, _npc(50), "unknown", 1)
	assert_eq(int(r["warmth"]), 2)


func test_pestering_cools_and_agreeable_people_warm_faster() -> void:
	var r := PR.empty()
	for i in PR.PESTER_LINES + 3:
		r = PR.after_line(r, _npc(50), "job", 1)
	assert_eq(int(r["warmth"]), -3)
	var kind := PR.after_line(PR.empty(), _npc(100), "greet", 1)
	var grumpy := PR.after_line(PR.empty(), _npc(0), "greet", 1)
	assert_true(int(kind["warmth"]) > int(grumpy["warmth"]))


func test_tone_and_card_follow_warmth() -> void:
	assert_eq(PR.shifted_tone("plain", {"warmth": 25}), "warm")
	assert_eq(PR.shifted_tone("plain", {"warmth": -25}), "cold")
	assert_eq(PR.shifted_tone("warm", {"warmth": 90}), "warm")
	assert_eq(PR.describe({}), "Non vi siete mai parlati.")
	assert_true(PR.describe({"familiarity": 60, "warmth": 30}).contains("bene"))


func test_knowledge_and_relations_survive_save_and_load() -> void:
	var rel := {"npc_001": PR.after_line(PR.empty(), _npc(50), "greet", 3)}
	var saver := WorldSave.new()
	assert_true(saver.save(PATH, {"world_seed": 5, "generator_version": 2, "people": [], "households": [],
		"knowledge": {"npc_001": ["name", "job"]}, "relations": rel}), ", ".join(saver.errors))
	var back := saver.load_for(PATH, 5, 2)
	assert_eq(back["knowledge"]["npc_001"], ["name", "job"])
	var r2 := PR.from_saved(back["relations"])
	assert_eq(r2, rel)
	assert_eq(typeof(r2["npc_001"]["warmth"]), TYPE_INT)
	DirAccess.remove_absolute(PATH)


func test_broken_saved_relations_are_dropped() -> void:
	assert_eq(PR.from_saved("x"), {})
	assert_eq(PR.from_saved({"a": 3}), {})
