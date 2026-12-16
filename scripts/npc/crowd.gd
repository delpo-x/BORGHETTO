extends RefCounted
## Villagers avoiding each other in the street, v1 (D-044). Pure steering on
## top of the grid paths: nobody collides or changes route (villagers must
## never trap the player or block a door, D-008). A walker who sees someone
## oncoming or standing in its lane steps to its right; one who catches up
## with someone going the same way waits. Input, one entry per villager:
##   {id, pos: Vector2, dir: Vector2 (zero when standing)}
## Output: {id: {side: Vector2, wait: bool}} for walkers only.
## `players`, same entries: villagers step aside for them on the freer side
## and never queue behind one, so a player cannot hold anybody up.

const PATH := "res://data/definitions/simulation/crowd.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var d: Variant = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or int(d.get("schema_version", -1)) != 1:
		errors.append("folla: JSON non valido o schema_version non supportata")
		return false
	for k in ["look_px", "lane_px", "side_px", "follow_px", "side_speed"]:
		if not d.has(k):
			errors.append("folla: manca '%s'" % k)
	if not errors.is_empty():
		return false
	data = d
	return true


## Right hand of someone heading `dir` (screen y grows downwards).
static func right_of(dir: Vector2) -> Vector2:
	return Vector2(-dir.y, dir.x)


func steer(walkers: Array, players: Array = []) -> Dictionary:
	var look := float(data["look_px"])
	var lane := float(data["lane_px"])
	var side := float(data["side_px"])
	var follow := float(data["follow_px"])
	var out := {}
	for a: Dictionary in walkers:
		var dir: Vector2 = a["dir"]
		if dir == Vector2.ZERO:
			continue
		dir = dir.normalized()
		var r := {"side": Vector2.ZERO, "wait": false}
		for b: Dictionary in walkers:
			if b["id"] == a["id"]:
				continue
			var rel: Vector2 = b["pos"] - a["pos"]
			var ahead := rel.dot(dir)
			if ahead <= 0.0 or ahead > look or absf(rel.cross(dir)) > lane:
				continue
			var bdir: Vector2 = b["dir"]
			if bdir != Vector2.ZERO and bdir.normalized().dot(dir) > 0.5:
				# Same way: keep a little distance behind, never sidestep.
				if ahead < follow:
					r["wait"] = true
			else:
				r["side"] = right_of(dir) * side
		for b: Dictionary in players:
			var rel: Vector2 = b["pos"] - a["pos"]
			var ahead := rel.dot(dir)
			if ahead > 0.0 and ahead <= look and absf(rel.cross(dir)) <= lane:
				r["side"] = right_of(dir) * (side if rel.dot(right_of(dir)) <= 0.0 else -side)
		out[a["id"]] = r
	return out
