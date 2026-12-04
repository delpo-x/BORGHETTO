extends Node
## Boot scene: reports versions and configuration state, then hands off to
## the scene named by "game.start_scene" (default: debug scene).

const FALLBACK_SCENE := "res://scenes/debug/debug.tscn"


func _ready() -> void:
	var version: String = ProjectSettings.get_setting("application/config/version", "0.0.0")
	Log.info("Boot", "Borghetto %s — Godot %s" % [version, Engine.get_version_info().string])
	Log.info("Boot", "user dir: %s" % OS.get_user_data_dir())
	var errs := Config.errors()
	if not errs.is_empty():
		Log.warn("Boot", "%d problemi di configurazione (dettagli sopra)" % errs.size())
	var target := Config.get_string("game.start_scene", FALLBACK_SCENE)
	if not ResourceLoader.exists(target):
		Log.error("Boot", "scena iniziale inesistente: %s — uso %s" % [target, FALLBACK_SCENE])
		target = FALLBACK_SCENE
	get_tree().change_scene_to_file.call_deferred(target)
