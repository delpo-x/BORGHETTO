extends Control
## Debug scene: engine/project info, live FPS, effective configuration with
## the source of each value. Large text, no hover: usable on touch screens.
##
## "--smoke" among user args (after "--") quits with code 0 once this scene
## has rendered a frame: used by the automated boot check.

const REFRESH_SECONDS := 0.5

@onready var _info: Label = %Info
@onready var _config: Label = %ConfigDump

var _elapsed := 0.0


func _ready() -> void:
	_config.text = _build_config_text()
	_refresh_info()
	Log.info("Debug", "scena di debug pronta")
	if "--smoke" in OS.get_cmdline_user_args():
		await get_tree().process_frame
		Log.info("Debug", "SMOKE OK")
		get_tree().quit(0)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= REFRESH_SECONDS:
		_elapsed = 0.0
		_refresh_info()


func _refresh_info() -> void:
	var lines := PackedStringArray()
	lines.append("BORGHETTO — scena di debug")
	lines.append("Versione %s  ·  Godot %s  ·  %s" % [
		ProjectSettings.get_setting("application/config/version", "?"),
		Engine.get_version_info().string, OS.get_name()])
	lines.append("FPS %d  ·  memoria statica %.1f MB" % [
		Engine.get_frames_per_second(), OS.get_static_memory_usage() / 1048576.0])
	lines.append("Dati utente: %s" % OS.get_user_data_dir())
	_info.text = "\n".join(lines)


func _build_config_text() -> String:
	var lines := PackedStringArray(["Configurazione effettiva (chiave = valore  [origine])"])
	for key in Config.store.keys():
		lines.append("  %s = %s  [%s]" % [key, _format_value(Config.get_value(key)), Config.store.source_of(key)])
	var errs := Config.errors()
	if not errs.is_empty():
		lines.append("")
		lines.append("Problemi di configurazione:")
		for e in errs:
			lines.append("  ! " + e)
	return "\n".join(lines)


## JSON numbers arrive as float: show whole numbers without ".0".
static func _format_value(v: Variant) -> String:
	if typeof(v) == TYPE_FLOAT and is_equal_approx(v, roundf(v)) and absf(v) < 1e15:
		return str(int(v))
	return str(v)
