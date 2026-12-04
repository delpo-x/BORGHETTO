extends Node
## Autoload "Config" (first autoload: others may read it in _ready).
## Loads, in order: res:// defaults -> user://config.json -> CLI "--set".
## Logic lives in config_store.gd so it can be tested without the engine tree.

const ConfigStore := preload("res://scripts/core/config_store.gd")
const DEFAULTS_PATH := "res://data/defaults/config.json"
const USER_PATH := "user://config.json"

var store: ConfigStore = ConfigStore.new()


func _init() -> void:
	reload()


func reload() -> void:
	store = ConfigStore.new()
	if not store.load_defaults_text(FileAccess.get_file_as_string(DEFAULTS_PATH)):
		push_error("[Config] impossibile caricare %s: %s" % [DEFAULTS_PATH, ", ".join(store.errors)])
		return
	if FileAccess.file_exists(USER_PATH):
		store.apply_override_text(FileAccess.get_file_as_string(USER_PATH), "user")
	store.apply_cli_args(OS.get_cmdline_user_args())
	for e in store.errors:
		push_warning("[Config] " + e)


## Changes one setting now and saves it to user://config.json (never res://).
## Returns false if the key or type is not accepted by the defaults.
func set_user(key: String, value: Variant) -> bool:
	if not store.set_value(key, value, "user"):
		return false
	var old := FileAccess.get_file_as_string(USER_PATH) if FileAccess.file_exists(USER_PATH) else ""
	var f := FileAccess.open(USER_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("[Config] impossibile salvare %s" % USER_PATH)
		return true
	f.store_string(ConfigStore.merge_user_text(old, key, value))
	return true


func get_value(key: String, fallback: Variant = null) -> Variant:
	return store.get_value(key, fallback)


func get_float(key: String, fallback: float = 0.0) -> float:
	return store.get_float(key, fallback)


func get_int(key: String, fallback: int = 0) -> int:
	return store.get_int(key, fallback)


func get_bool(key: String, fallback: bool = false) -> bool:
	return store.get_bool(key, fallback)


func get_string(key: String, fallback: String = "") -> String:
	return store.get_string(key, fallback)


func errors() -> PackedStringArray:
	return store.errors
