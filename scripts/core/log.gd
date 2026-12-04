extends Node
## Autoload "Log": technical log only (narrative logs are a separate system,
## GDD §13). Writes to the console and to user://logs/technical.log.

enum Level { DEBUG, INFO, WARN, ERROR }

const LEVEL_NAMES: PackedStringArray = ["DEBUG", "INFO", "WARN", "ERROR"]
const LOG_DIR := "user://logs"
const LOG_FILE := "user://logs/technical.log"
const MAX_LOG_BYTES := 1_048_576

var min_level: Level = Level.INFO
var _file: FileAccess


func _ready() -> void:
	min_level = parse_level(Config.get_string("log.level", "info"))
	if Config.get_bool("log.file_enabled", true):
		_open_file()


func _exit_tree() -> void:
	if _file:
		_file.close()
		_file = null


static func parse_level(level_name: String) -> Level:
	match level_name.to_lower():
		"debug":
			return Level.DEBUG
		"warn", "warning":
			return Level.WARN
		"error":
			return Level.ERROR
		_:
			return Level.INFO


func debug(tag: String, msg: String) -> void:
	write(Level.DEBUG, tag, msg)


func info(tag: String, msg: String) -> void:
	write(Level.INFO, tag, msg)


func warn(tag: String, msg: String) -> void:
	write(Level.WARN, tag, msg)


func error(tag: String, msg: String) -> void:
	write(Level.ERROR, tag, msg)


func write(level: Level, tag: String, msg: String) -> void:
	if level < min_level:
		return
	var line := "%s [%s] %s: %s" % [
		Time.get_datetime_string_from_system(false, true), LEVEL_NAMES[level], tag, msg]
	match level:
		Level.WARN:
			push_warning(line)
		Level.ERROR:
			push_error(line)
		_:
			print(line)
	if _file:
		_file.store_line(line)
		_file.flush()


func _open_file() -> void:
	DirAccess.make_dir_recursive_absolute(LOG_DIR)
	if FileAccess.file_exists(LOG_FILE):
		var existing := FileAccess.open(LOG_FILE, FileAccess.READ)
		var size := existing.get_length() if existing else 0
		existing = null
		if size > MAX_LOG_BYTES:
			DirAccess.rename_absolute(LOG_FILE, LOG_FILE + ".1")
	if FileAccess.file_exists(LOG_FILE):
		_file = FileAccess.open(LOG_FILE, FileAccess.READ_WRITE)
		if _file:
			_file.seek_end()
	else:
		_file = FileAccess.open(LOG_FILE, FileAccess.WRITE)
	if _file == null:
		push_warning("[Log] impossibile aprire %s (errore %d)" % [LOG_FILE, FileAccess.get_open_error()])
