extends RefCounted
## Buildings (data/definitions/buildings/buildings.json) and the access rule
## used when an actor tries a door. The rule is a pure function so the future
## authoritative server (Phase 7) can run exactly the same check (GDD §6.3).

const SCHEMA_VERSION := 1
const ACCESS: PackedStringArray = ["public", "private", "locked"]

var errors: PackedStringArray = PackedStringArray()
var _by_id: Dictionary = {}


func load_text(text: String) -> bool:
	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		errors.append("edifici: JSON non valido")
		return false
	var data: Dictionary = json.data
	if int(data.get("schema_version", -1)) != SCHEMA_VERSION:
		errors.append("edifici: schema_version non supportata")
		return false
	var list: Variant = data.get("buildings")
	if typeof(list) != TYPE_ARRAY:
		errors.append("edifici: manca l'elenco 'buildings'")
		return false
	for b: Variant in list:
		_add(b)
	return errors.is_empty()


func _add(b: Variant) -> void:
	if typeof(b) != TYPE_DICTIONARY:
		errors.append("edifici: voce non valida")
		return
	var b_id := str(b.get("id", ""))
	if b_id.is_empty() or _by_id.has(b_id):
		errors.append("edifici: id mancante o duplicato '%s'" % b_id)
		return
	var access := str(b.get("access", ""))
	if not ACCESS.has(access):
		errors.append("edifici: accesso non valido '%s' per '%s'" % [access, b_id])
		return
	var owner: Variant = b.get("owner")
	if owner != null and typeof(owner) != TYPE_STRING:
		errors.append("edifici: owner non valido per '%s'" % b_id)
		return
	if str(b.get("name", "")).is_empty() or str(b.get("interior_zone", "")).is_empty():
		errors.append("edifici: nome o interior_zone mancante per '%s'" % b_id)
		return
	var hours: Array = []
	for h: Variant in b.get("hours", []):
		if typeof(h) != TYPE_ARRAY or (h as Array).size() != 2 or int(h[0]) >= int(h[1]) or int(h[0]) < 0 or int(h[1]) > 1440:
			errors.append("edifici: orario non valido per '%s'" % b_id)
			return
		hours.append([int(h[0]), int(h[1])])
	var holiday: Variant = null
	if b.has("holiday_hours"):
		holiday = []
		for h: Variant in b["holiday_hours"]:
			if typeof(h) != TYPE_ARRAY or (h as Array).size() != 2 or int(h[0]) >= int(h[1]):
				errors.append("edifici: orario festivo non valido per '%s'" % b_id)
				return
			holiday.append([int(h[0]), int(h[1])])
	_by_id[b_id] = {"id": b_id, "hours": hours, "holiday_hours": holiday, "name": str(b["name"]), "at": str(b.get("at", "a " + str(b["name"]))), "category": str(b.get("category", "")),
		"owner": owner if owner != null else "", "access": access, "interior_zone": str(b["interior_zone"])}


func has(b_id: String) -> bool:
	return _by_id.has(b_id)


func get_building(b_id: String) -> Dictionary:
	return _by_id.get(b_id, {})


func ids() -> PackedStringArray:
	return PackedStringArray(_by_id.keys())


## Open at `minute` of the day (D-047). No hours: always open.
## On a holiday (D-050) holiday_hours apply; without them it stays closed.
static func is_open(building: Dictionary, minute: int, holiday: bool = false) -> bool:
	var hours: Array = building.get("hours", [])
	if hours.is_empty():
		return true
	if holiday:
		var hh: Variant = building.get("holiday_hours")
		hours = hh if typeof(hh) == TYPE_ARRAY else []
	for h: Array in hours:
		if minute >= int(h[0]) and minute < int(h[1]):
			return true
	return false


## "8:00–13:00, 16:00–19:30"
static func hours_label(building: Dictionary, holiday: bool = false) -> String:
	var parts := PackedStringArray()
	var list: Variant = building.get("holiday_hours") if holiday else building.get("hours", [])
	if holiday and typeof(list) != TYPE_ARRAY or holiday and (list as Array).is_empty():
		return "chiuso nei giorni festivi"
	for h: Array in list:
		parts.append("%d:%02d–%d:%02d" % [int(h[0]) / 60, int(h[0]) % 60, int(h[1]) / 60, int(h[1]) % 60])
	return ", ".join(parts)


## Returns {"allowed": bool, "reason": String}. `reason` is player-facing.
## With `minute` >= 0 a public building is also checked against its hours;
## the owner enters anyway.
static func can_enter(building: Dictionary, actor_id: String, minute: int = -1, holiday: bool = false) -> Dictionary:
	if building.is_empty():
		return {"allowed": false, "reason": "Non si entra da qui."}
	var owner_here := not actor_id.is_empty() and str(building.get("owner", "")) == actor_id
	if minute >= 0 and not owner_here and str(building.get("access", "")) == "public" and not is_open(building, minute, holiday):
		if holiday and str(building.get("holiday_hours", null)) in ["<null>", "[]"]:
			return {"allowed": false, "reason": "Oggi è festivo: è chiuso. Nei giorni feriali: %s." % hours_label(building)}
		return {"allowed": false, "reason": "È chiuso. Orari: %s." % hours_label(building, holiday)}
	match str(building.get("access", "")):
		"public":
			return {"allowed": true, "reason": ""}
		"private":
			if not actor_id.is_empty() and str(building.get("owner", "")) == actor_id:
				return {"allowed": true, "reason": ""}
			return {"allowed": false, "reason": "È una casa privata: senza un invito non entri."}
		"locked":
			return {"allowed": false, "reason": "È chiuso a chiave."}
		_:
			return {"allowed": false, "reason": "Non si entra da qui."}
