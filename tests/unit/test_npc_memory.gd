extends "res://tests/framework/test_case.gd"
## Villagers' memories of the player: pinning, forgetting, recalling.

const NpcMemory := preload("res://scripts/social/npc_memory.gd")
const WorldSave := preload("res://scripts/persistence/world_save.gd")

const PATH := "user://test_memory/world.json"
const NAMES := {"npc_002": "Anna Rossi"}

var m: RefCounted


func before_each() -> void:
	m = NpcMemory.new()
	m.load_default()


func test_data_loads() -> void:
	assert_true(m.errors.is_empty(), ", ".join(m.errors))


func test_important_memories_stay_ordinary_ones_fade() -> void:
	var mem := NpcMemory.empty()
	mem = m.add(mem, 1, "met", 3)
	mem = m.add(mem, 1, "lie_caught", 3)
	mem = m.add(mem, 1, "asked", 1, "job")
	assert_true(NpcMemory.has_met(mem))
	mem = m.consolidate(mem, 1 + int(m.data["keep_days"]))
	assert_eq((mem["recent"] as Array).size(), 1, "ancora nei giorni di memoria")
	mem = m.consolidate(mem, 2 + int(m.data["keep_days"]))
	assert_eq((mem["recent"] as Array).size(), 0, "dimenticato")
	assert_true(NpcMemory.has(mem, "lie_caught"), "una bugia scoperta non si dimentica")


func test_same_thing_same_day_is_kept_once_and_recent_is_capped() -> void:
	var mem := NpcMemory.empty()
	mem = m.add(mem, 1, "asked", 1, "job")
	mem = m.add(mem, 1, "asked", 1, "job")
	assert_eq((mem["recent"] as Array).size(), 1)
	for i in 20:
		mem = m.add(mem, 2, "asked_about", 1, "", "npc_%03d" % i)
	assert_eq((mem["recent"] as Array).size(), int(m.data["max_recent"]))


func test_recall_prefers_the_lie_then_the_latest() -> void:
	var mem: Dictionary = m.add(NpcMemory.empty(), 1, "met", 3)
	assert_eq(m.recall_line(mem, 1, NAMES), "", "lo stesso giorno non c'è niente da richiamare")
	assert_true(m.recall_line(mem, 2, NAMES).contains("ieri"))
	mem = m.add(mem, 2, "asked_about", 1, "", "npc_002")
	var line: String = m.recall_line(mem, 3, NAMES)
	assert_true(line.contains("Anna Rossi") and line.contains("ieri"), line)
	mem = m.add(mem, 1, "lie_caught", 3)
	assert_true(m.recall_line(mem, 3, NAMES).contains("bugia"))


func test_told_today_and_card() -> void:
	var mem: Dictionary = m.add(NpcMemory.empty(), 4, "asked", 1, "family")
	assert_true(NpcMemory.told_today(mem, "family", 4))
	assert_false(NpcMemory.told_today(mem, "family", 5))
	assert_false(NpcMemory.told_today(mem, "job", 4))
	assert_eq(m.describe(NpcMemory.empty(), NAMES), PackedStringArray(["Non ricorda niente di te."]))
	mem = m.add(mem, 5, "good_word_ok", 2, "", "npc_002")
	assert_true(m.describe(mem, NAMES)[0].contains("Anna Rossi"))


func test_memories_survive_save_and_load() -> void:
	var mems := {"npc_001": m.add(m.add(NpcMemory.empty(), 2, "met", 3), 2, "asked", 1, "job")}
	var saver := WorldSave.new()
	assert_true(saver.save(PATH, {"world_seed": 5, "generator_version": 3, "people": [], "households": [], "memories": mems}))
	var back := NpcMemory.from_saved(saver.load_for(PATH, 5, 3)["memories"])
	assert_eq(back, mems)
	assert_eq(NpcMemory.from_saved({"x": {"recent": [{"kind": "asked"}, 4]}}), {"x": NpcMemory.empty()})
	DirAccess.remove_absolute(PATH)
