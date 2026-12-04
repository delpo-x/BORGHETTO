extends "res://tests/framework/test_case.gd"
## ConfigStore: layering, validation, CLI parsing.

const ConfigStore := preload("res://scripts/core/config_store.gd")

const DEFAULTS := """{
	"schema_version": 1,
	"time": { "rate": 0.4, "tick": 5 },
	"net": { "port": 24680, "mode": "offline" },
	"log": { "file_enabled": true }
}"""

var store: ConfigStore


func before_each() -> void:
	store = ConfigStore.new()
	store.load_defaults_text(DEFAULTS)


func test_defaults_load_and_flatten() -> void:
	assert_true(store.errors.is_empty(), str(store.errors))
	assert_near(store.get_float("time.rate"), 0.4)
	assert_eq(store.get_int("net.port"), 24680)
	assert_eq(store.get_string("net.mode"), "offline")
	assert_true(store.get_bool("log.file_enabled"))
	assert_eq(store.source_of("time.rate"), "default")
	assert_false(store.has_key("schema_version"), "schema_version non è una chiave di configurazione")


func test_keys_sorted() -> void:
	assert_eq(store.keys(), PackedStringArray(["log.file_enabled", "net.mode", "net.port", "time.rate", "time.tick"]))


func test_defaults_reject_wrong_schema() -> void:
	var s := ConfigStore.new()
	assert_false(s.load_defaults_text('{"schema_version": 99, "a": 1}'))
	assert_contains_text(s.errors, "schema_version")


func test_defaults_reject_invalid_json() -> void:
	var s := ConfigStore.new()
	assert_false(s.load_defaults_text("{ non json"))
	assert_contains_text(s.errors, "JSON non valido")


func test_defaults_reject_non_object_root() -> void:
	var s := ConfigStore.new()
	assert_false(s.load_defaults_text("[1, 2]"))


func test_user_override_applies_and_records_source() -> void:
	var n := store.apply_override_text('{"schema_version": 1, "time": {"rate": 2.0}}', "user")
	assert_eq(n, 1)
	assert_near(store.get_float("time.rate"), 2.0)
	assert_eq(store.source_of("time.rate"), "user")
	assert_eq(store.source_of("time.tick"), "default")


func test_unknown_key_rejected_value_untouched() -> void:
	var n := store.apply_override_dict({"time": {"speed": 9}}, "user")
	assert_eq(n, 0)
	assert_contains_text(store.errors, "chiave sconosciuta 'time.speed'")


func test_type_mismatch_rejected() -> void:
	assert_false(store.set_value("net.port", "abc", "test"))
	assert_eq(store.get_int("net.port"), 24680)
	assert_contains_text(store.errors, "tipo non valido")


func test_int_and_float_are_same_kind() -> void:
	assert_true(store.set_value("time.rate", 3, "test"))
	assert_near(store.get_float("time.rate"), 3.0)


func test_override_newer_schema_rejected() -> void:
	var n := store.apply_override_text('{"schema_version": 2, "time": {"rate": 9}}', "user")
	assert_eq(n, 0)
	assert_near(store.get_float("time.rate"), 0.4)


func test_override_missing_schema_rejected() -> void:
	assert_eq(store.apply_override_text('{"time": {"rate": 9}}', "user"), 0)
	assert_contains_text(store.errors, "schema_version mancante")


func test_empty_override_is_noop() -> void:
	assert_eq(store.apply_override_text("   ", "user"), 0)
	assert_true(store.errors.is_empty())


func test_cli_both_forms() -> void:
	var n := store.apply_cli_args(PackedStringArray([
		"--set=time.rate=1.5", "--smoke", "--set", "net.mode=lan", "--set=log.file_enabled=false"]))
	assert_eq(n, 3)
	assert_near(store.get_float("time.rate"), 1.5)
	assert_eq(store.get_string("net.mode"), "lan")
	assert_false(store.get_bool("log.file_enabled"))
	assert_eq(store.source_of("net.mode"), "cli")


func test_cli_malformed_reported() -> void:
	assert_eq(store.apply_cli_args(PackedStringArray(["--set=senza_uguale", "--set"])), 0)
	assert_contains_text(store.errors, "formato non valido")
	assert_contains_text(store.errors, "--set senza valore")


func test_cli_value_parsing() -> void:
	assert_eq(ConfigStore.parse_cli_value("TRUE"), true)
	assert_eq(ConfigStore.parse_cli_value("12"), 12.0)
	assert_eq(ConfigStore.parse_cli_value("res://x.tscn"), "res://x.tscn")


func test_getters_fallback_on_missing_or_wrong_type() -> void:
	assert_eq(store.get_int("manca", 7), 7)
	assert_eq(store.get_string("net.port", "fb"), "fb")
	assert_eq(store.get_value("manca"), null)


func test_project_defaults_file_is_valid() -> void:
	var s := ConfigStore.new()
	assert_true(s.load_defaults_text(FileAccess.get_file_as_string("res://data/defaults/config.json")), str(s.errors))
	assert_true(s.errors.is_empty(), str(s.errors))
	for key in ["game.start_scene", "time.game_minutes_per_real_second", "simulation.rng_seed",
			"network.max_players", "ai.provider", "log.level"]:
		assert_true(s.has_key(key), "chiave predefinita mancante: " + key)
	# GDD §7.1: 1 game day = 1 real hour  ->  1440 game min / 3600 real s.
	assert_near(s.get_float("time.game_minutes_per_real_second"), 0.5)
	# GDD §8.2: base game must run without any AI provider.
	assert_eq(s.get_string("ai.provider"), "none")
