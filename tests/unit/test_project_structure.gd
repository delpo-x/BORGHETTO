extends "res://tests/framework/test_case.gd"
## Phase 0 invariants: folder layout, entry scenes, autoloads, docs.

const REQUIRED_DIRS: PackedStringArray = [
	"res://scenes/world", "res://scenes/zones", "res://scenes/interiors", "res://scenes/ui",
	"res://scripts/core", "res://scripts/simulation", "res://scripts/npc", "res://scripts/economy",
	"res://scripts/social", "res://scripts/networking", "res://scripts/ai", "res://scripts/persistence",
	"res://data/definitions/items", "res://data/definitions/jobs", "res://data/definitions/buildings",
	"res://data/definitions/actions", "res://data/defaults", "res://tests/unit",
]

const REQUIRED_DOCS: PackedStringArray = [
	"res://docs/GDD.md", "res://docs/TECHNICAL_ARCHITECTURE.md", "res://docs/ROADMAP.md",
	"res://docs/DECISIONS.md", "res://docs/CONVENTIONS.md", "res://CHANGELOG.md", "res://README.md",
]


func test_required_directories_exist() -> void:
	for d in REQUIRED_DIRS:
		assert_true(DirAccess.dir_exists_absolute(d), "cartella mancante: " + d)


func test_required_docs_exist() -> void:
	for f in REQUIRED_DOCS:
		assert_true(FileAccess.file_exists(f), "documento mancante: " + f)


func test_main_scene_is_boot_and_loads() -> void:
	var main: String = ProjectSettings.get_setting("application/run/main_scene", "")
	assert_eq(main, "res://scenes/boot/boot.tscn")
	assert_true(load(main) is PackedScene, "boot.tscn non caricabile")


func test_debug_scene_loads() -> void:
	assert_true(load("res://scenes/debug/debug.tscn") is PackedScene, "debug.tscn non caricabile")
	assert_true(load("res://scenes/world/world.tscn") is PackedScene, "world.tscn non caricabile")


func test_autoloads_declared_in_order() -> void:
	assert_eq(ProjectSettings.get_setting("autoload/Config", ""), "*res://scripts/core/config.gd")
	assert_eq(ProjectSettings.get_setting("autoload/Log", ""), "*res://scripts/core/log.gd")
	var order := PackedStringArray()
	for p in ProjectSettings.get_property_list():
		var n: String = p["name"]
		if n.begins_with("autoload/"):
			order.append(n)
	assert_true(order.find("autoload/Config") < order.find("autoload/Log"),
		"Config deve precedere Log (Log legge Config in _ready)")


func test_user_dir_is_not_res() -> void:
	# GDD §14.1.8: runtime data never in res://
	assert_false(OS.get_user_data_dir().begins_with(ProjectSettings.globalize_path("res://")))


## Every script of the game parses: a broken file not loaded by any other
## test would otherwise go unnoticed until the game starts.
func test_every_script_compiles() -> void:
	for path in _scripts("res://scripts"):
		var script: Variant = load(path)
		assert_true(script is GDScript and (script as GDScript).can_instantiate(), "script non valido: " + path)


func _scripts(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out
