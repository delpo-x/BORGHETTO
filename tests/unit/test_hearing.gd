extends "res://tests/framework/test_case.gd"
## D-029: who hears a spoken line, normal voice and whisper.

const Hearing := preload("res://scripts/social/hearing.gd")
const NpcMemory := preload("res://scripts/social/npc_memory.gd")

var h: RefCounted


func before_each() -> void:
	h = Hearing.new()
	h.load_default()


func test_data_loads_and_rejects_a_whisper_louder_than_the_voice() -> void:
	assert_true(h.errors.is_empty(), ", ".join(h.errors))
	assert_false(Hearing.new().load_text('{"schema_version": 1, "metres_per_tile": 1, "normal_m": 1, "whisper_m": 5, "whisper_prefixes": []}'))


func test_voice_reaches_five_metres_whisper_one() -> void:
	var cells := {"a": Vector2i(10, 15), "b": Vector2i(13, 14), "c": Vector2i(11, 10), "d": Vector2i(11, 11), "e": Vector2i(16, 10), "partner": Vector2i(10, 11)}
	var at := Vector2i(10, 10)
	assert_eq(h.listeners(at, cells, false, ["partner"]), ["a", "b", "c", "d"], "5 m: a a 5, b a 5, c a 1, d a 1,4; e a 6 no")
	assert_eq(h.listeners(at, cells, true, ["partner"]), ["c"], "sussurro: solo chi è entro 1 m (la diagonale è 1,4)")


func test_whisper_prefix_is_stripped() -> void:
	assert_eq(h.parse("Sussurra: ho un segreto"), {"text": "ho un segreto", "whisper": true})
	assert_eq(h.parse("(sussurra) ciao"), {"text": "ciao", "whisper": true})
	assert_eq(h.parse("Ciao a tutti"), {"text": "Ciao a tutti", "whisper": false})
	assert_eq(h.parse("sussurra"), {"text": "sussurra", "whisper": false}, "senza testo non è un sussurro")


func test_an_overheard_talk_is_remembered() -> void:
	var m := NpcMemory.new()
	m.load_default()
	var mem: Dictionary = m.add(NpcMemory.empty(), 2, "overheard", 1, "", "npc_002")
	assert_false(NpcMemory.has_met(mem), "sentire non è conoscersi")
	assert_true(m.recall_line(mem, 3, {"npc_002": "Anna Rossi"}).contains("Anna Rossi"))
	assert_true(m.describe(mem, {"npc_002": "Anna Rossi"})[0].contains("sentito"))
