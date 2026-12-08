extends "res://tests/framework/test_case.gd"
## Reserve copy, seed and new game (D-145).

const WorldSave := preload("res://scripts/persistence/world_save.gd")
const PATH := "user://test_saves/reserve.json"


func _clean() -> void:
	for f: String in [".tmp", "", ".bak", ".old", ".bak.old"]:
		DirAccess.remove_absolute(PATH + f)


func test_reserve_and_set_aside() -> void:
	_clean()
	var s := WorldSave.new()
	assert_eq(WorldSave.usable(PATH), "")
	assert_true(s.save(PATH, {"world_seed": 5}))
	assert_true(s.save(PATH, {"world_seed": 6}))
	assert_eq(WorldSave.seed_of(WorldSave.usable(PATH)), 6)
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("{rotto")
	f.close()
	assert_eq(WorldSave.usable(PATH), PATH + ".bak", "file rotto: si usa la riserva")
	assert_eq(WorldSave.seed_of(WorldSave.usable(PATH)), 5)
	assert_true(WorldSave.set_aside(PATH, "old"))
	assert_eq(WorldSave.usable(PATH), "")
	assert_eq(WorldSave.seed_of(PATH + ".bak.old"), 5, "niente va perso")
	_clean()
