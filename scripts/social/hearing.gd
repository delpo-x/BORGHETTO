extends RefCounted
## Who hears a spoken line (D-029, GDD §18.9). Anyone, player or villager,
## within normal_m metres of the speaker hears it; when the speaker whispers
## (toggle in the dialogue or a "sussurra" prefix) only within whisper_m.
## Same zone only; distance is straight-line between tiles. Pure.

const PATH := "res://data/definitions/social/hearing.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var d: Variant = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or int(d.get("schema_version", -1)) != 1:
		errors.append("udito: JSON non valido o schema_version non supportata")
		return false
	for k in ["metres_per_tile", "normal_m", "whisper_m", "whisper_prefixes"]:
		if not d.has(k):
			errors.append("udito: manca '%s'" % k)
	if errors.is_empty() and float(d["whisper_m"]) > float(d["normal_m"]):
		errors.append("udito: il sussurro non può arrivare più lontano della voce")
	if not errors.is_empty():
		return false
	data = d
	return true


## Hearing radius in tiles.
func radius_tiles(whisper: bool) -> float:
	return float(data["whisper_m" if whisper else "normal_m"]) / float(data["metres_per_tile"])


## {text, whisper}: strips a leading whisper marker ("sussurra: ciao").
func parse(text: String) -> Dictionary:
	var t := text.strip_edges()
	var low := t.to_lower()
	for p: String in data["whisper_prefixes"]:
		if low.begins_with(p):
			var rest := t.substr(p.length()).strip_edges().trim_prefix(":").strip_edges()
			if not rest.is_empty():
				return {"text": rest, "whisper": true}
	return {"text": t, "whisper": false}


## Ids in `cells` (id -> Vector2i, same zone) that hear a line said at
## `speaker`, except those in `exclude` (speaker, addressee). Sorted.
func listeners(speaker: Vector2i, cells: Dictionary, whisper: bool, exclude: Array = []) -> Array:
	var r := radius_tiles(whisper)
	var out: Array = []
	for id: String in cells:
		if id in exclude:
			continue
		if Vector2(cells[id] - speaker).length() <= r + 0.001:
			out.append(id)
	out.sort()
	return out
