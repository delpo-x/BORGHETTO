extends Node
## Scripted in-engine check of Phase 1 acceptance, driven through the real
## input path (Player.scripted_input) and physics. Start with:
##   godot --headless --path . -- --autotest
## Exits with 0 if every check passes, 1 otherwise.

const ZoneData := preload("res://scripts/world/zone_data.gd")
const BuildingRegistry := preload("res://scripts/world/building_registry.gd")
const MAX_WALK_FRAMES := 180

var _world: Node
var _failures := PackedStringArray()
var _checks := 0


func _ready() -> void:
	_world = get_parent()
	_run.call_deferred()


func _run() -> void:
	Log.info("Autotest", "inizio")
	await _frames(5)
	_check(_world.current_zone.id == "ext_borghetto", "avvio sulla mappa di Borghetto")

	# Movement through input.
	var player: CharacterBody2D = _world.get_player()
	var before := player.position
	await _walk(Vector2.DOWN, 30)
	_check(player.position.distance_to(before) > 8.0, "il giocatore si muove con l'input")

	# Collision: push against the wall of the player's house from below.
	_world.place_player(Vector2i(15, 13))
	await _walk(Vector2.UP, 60)
	_check(_world.player_cell().y >= 13 and _world.current_zone.id == "ext_borghetto",
		"il muro della casa blocca il movimento")

	# Each building: walk in through the door, then walk out again.
	var ext: ZoneData = _world.current_zone
	for door in ext.doors:
		await _round_trip(ext, door)

	# Contextual interaction: fountain in the piazza. Villagers gather there
	# (D-042) and one in front would win the focus: clear them first.
	_clear_villagers()
	_world.place_player(Vector2i(33, 23))
	await _walk(Vector2.UP, 20)
	_world.try_interact()
	_check(_world.get_hud().last_message.contains("Acqua"), "interazione con la fontanella")

	# Interaction out of reach does nothing.
	_world.get_hud().last_message = ""
	_world.place_player(Vector2i(46, 10))
	await _frames(3)
	_world.try_interact()
	_check(_world.get_hud().last_message.is_empty(), "nessuna interazione lontano dagli oggetti")

	# Adjustable zoom (D-069): the wheel zooms in, limits hold.
	var z0: float = _world.get("_camera").zoom.x
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	Input.parse_input_event(wheel)
	await _frames(2)
	_check(_world.get("_camera").zoom.x > z0, "la rotellina avvicina la telecamera")
	_world.set_zoom(100.0)
	_check(is_equal_approx(_world.get("_camera").zoom.x, Config.get_float("ui.camera_zoom_max", 8.0)), "zoom massimo rispettato")
	_world.set_zoom(0.1)
	_check(is_equal_approx(_world.get("_camera").zoom.x, Config.get_float("ui.camera_zoom_min", 2.0)), "zoom minimo rispettato")
	_world.set_zoom(z0)

	var ok := _failures.is_empty()
	Log.info("Autotest", "%d controlli, %d falliti" % [_checks, _failures.size()])
	for f in _failures:
		Log.error("Autotest", "FALLITO: " + f)
	if ok:
		Log.info("Autotest", "AUTOTEST OK")
	get_tree().quit(0 if ok else 1)


func _round_trip(ext: ZoneData, door: Dictionary) -> void:
	var interior: ZoneData = _world.data.zones[door["to_zone"]]
	var exit: Dictionary = interior.doors[0]
	var outside: Vector2i = ext.spawns[exit["to_spawn"]]
	var door_cell: Vector2i = door["cell"]
	_world.place_player(outside)
	await _frames(2)
	# Private or closed buildings refuse the player: check that, not entry.
	var building: Dictionary = _world.data.buildings.get_building(door["building"]) if not str(door["building"]).is_empty() else {}
	if not building.is_empty() and not BuildingRegistry.can_enter(building, _world.PLAYER_ID, _world.clock.minute_of_day(), _world.holiday())["allowed"]:
		await _walk(Vector2(door_cell - outside), 40)
		_check(_world.current_zone.id == ext.id, "%s: accesso negato" % door["id"])
		return
	var entered := await _walk_until_zone(Vector2(door_cell - outside), interior.id)
	_check(entered, "%s: entrata in %s" % [door["id"], interior.id])
	if not entered:
		return
	_check(_world.player_cell() == interior.spawns[door["to_spawn"]], "%s: posizione d'ingresso" % interior.id)
	var exit_cell: Vector2i = exit["cell"]
	var inside: Vector2i = _world.player_cell()
	var left := await _walk_until_zone(Vector2(exit_cell - inside), ext.id)
	_check(left, "%s: uscita su %s" % [interior.id, ext.id])
	_check(_world.player_cell() == outside, "%s: di nuovo davanti alla porta" % door["id"])


func _walk(direction: Vector2, frames: int) -> void:
	_world.get_player().scripted_input = direction
	await _frames(frames)
	_world.get_player().scripted_input = Vector2.ZERO
	await _frames(1)


func _walk_until_zone(direction: Vector2, zone_id: String) -> bool:
	var player: CharacterBody2D = _world.get_player()
	player.scripted_input = direction
	for i in MAX_WALK_FRAMES:
		await get_tree().physics_frame
		if _world.current_zone.id == zone_id and not _world.is_transitioning():
			player.scripted_input = Vector2.ZERO
			await _frames(1)
			return true
	player.scripted_input = Vector2.ZERO
	return false


func _clear_villagers() -> void:
	var views: Dictionary = _world.get("_views")
	for v: Variant in views.values():
		if is_instance_valid(v):
			v.queue_free()
	views.clear()
	await _frames(1)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _check(cond: bool, what: String) -> void:
	_checks += 1
	if cond:
		Log.info("Autotest", "ok   " + what)
	else:
		_failures.append(what)
