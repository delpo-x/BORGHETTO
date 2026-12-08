extends Node2D
## One villager on the map, walking along a path of
## points. No collision: villagers must never trap the player or block a
## door. When `vanish_at_end` is set the villager goes indoors (or out of
## town) at the end of the path and the node frees itself. Drawn with the
## shared pixel-art body (D-064); children are smaller. Clothes and trousers
## come from the id, so the same person always looks the same; skin, hair and
## beard from the person's appearance (D-033) when it exists.

signal vanished(npc_id: String)

const SPEED := 40.0          # px/s, a little slower than the player
const CLOTHES := [Color("#8c3b3b"), Color("#3b7d4f"), Color("#7a5a2e"), Color("#5b4b8a"),
	Color("#2f6f73"), Color("#9a6a1f"), Color("#6b6b6b"), Color("#a04f7a")]
const SKIN := Color("#e8bf98")
const OUTLINE := Color("#1a1a1a")
const A11y := preload("res://scripts/ui/a11y.gd")
const VillagerSprite := preload("res://scripts/npc/villager_sprite.gd")
const BUBBLE_MAX_WIDTH := 300.0  # screen pixels, before the camera zoom

var npc_id := ""
var place_id := ""           # where the routine sends this villager now
var _path: Array[Vector2] = []
var _vanish_at_end := false
var _small := false
var _clothes := CLOTHES[0]
var _skin := SKIN
var _hair := Color(0, 0, 0, 0)
var _beard := false
var _body := 0               # row of the body sheet (D-065)
var _hairstyle := ""         # hair layer over the body (D-068)
var _bubble: PanelContainer
var _bubble_left := 0.0
## Street manners (D-044): the body shifts sideways from the path line and
## a walker may wait; the position stays on the path.
var side_target := Vector2.ZERO
var side_speed := 30.0
var waiting := false
var _side := Vector2.ZERO
## D-054: a villager who has drunk too much sways where they stand.
var drunk := false
var _wobble_t := 0.0
var _view := 0
var _step_t := 0.0
var act := ""                # what they are doing while still (D-170), VillagerSprite.ANIMS
var _act_t := 0.0
var hurry := false           # running away
var seated := -1             # view when sitting down at the end of the path, -1 = stands (D-123)


func setup(person: Dictionary, looks: RefCounted = null) -> void:
	npc_id = person["id"]
	name = npc_id
	_small = int(person["age"]) < 12
	_clothes = CLOTHES[absi(hash(npc_id)) % CLOTHES.size()]
	var a: Dictionary = person.get("appearance", {})
	if looks != null and not a.is_empty():
		_skin = looks.skin_color(a)
		_hair = looks.hair_color(a, float(person["age"]))
		_beard = str(a.get("beard", "none")) in ["short", "full"] and int(person["age"]) >= 17
		_body = looks.body_sprite(person)
		_hairstyle = looks.hairstyle(person)
	var pants: Color = VillagerSprite.PANTS[absi(hash(npc_id + "p")) % VillagerSprite.PANTS.size()]
	material = VillagerSprite.material(_clothes, _hair if _hair.a > 0.0 else Color("#3a2a20"), _skin, pants, _beard)
	queue_redraw()


func walk(points: Array[Vector2], vanish_at_end: bool) -> void:
	_path = points.duplicate()
	_vanish_at_end = vanish_at_end
	if _path.is_empty() and vanish_at_end:
		_vanish()


func is_walking() -> bool:
	return not _path.is_empty()


## Unit direction towards the next path point, zero when standing.
func heading() -> Vector2:
	if _path.is_empty() or position.distance_to(_path[0]) < 0.01:
		return Vector2.ZERO
	return (_path[0] - position).normalized()


func side() -> Vector2:
	return _side


## Moves along the path; public so tests can drive it without a frame loop.
func step(delta: float) -> void:
	_shift(delta)
	if waiting:
		return
	var budget := SPEED * delta * (2.0 if hurry else 1.0)
	while budget > 0.0 and not _path.is_empty():
		var to := _path[0]
		var d := position.distance_to(to)
		if d <= budget:
			position = to
			budget -= d
			_path.pop_front()
		else:
			position += (to - position) / d * budget
			budget = 0.0
	if _path.is_empty() and _vanish_at_end:
		_vanish()


func _shift(delta: float) -> void:
	var goal := side_target if not _path.is_empty() else Vector2.ZERO
	if _side != goal:
		_side = _side.move_toward(goal, side_speed * delta)
		queue_redraw()
		_place_bubble()


func _process(delta: float) -> void:
	if (act != "" or hurry) and not A11y.reduce_motion():
		_act_t += delta
		queue_redraw()
	if drunk and not A11y.reduce_motion():
		_wobble_t += delta
		queue_redraw()
	if not _path.is_empty():
		var v := VillagerSprite.view_for(heading(), _view)
		if v != _view:
			_view = v
		if not waiting:
			_step_t += delta
		queue_redraw()
		step(delta)
		if _path.is_empty():
			queue_redraw()
	elif _side != Vector2.ZERO:
		_shift(delta)
	if _bubble != null:
		_bubble_left -= delta
		if _bubble_left <= 0.0:
			hide_bubble()


## Speech bubble above the head (D-039), kept for `seconds`. `zoom` is the
## camera zoom: the bubble is scaled down by it so its text has the same
## size on screen as the rest of the UI (A11y.font, text scaling included).
## Without reduced motion it fades in quickly; otherwise it just appears.
func say(text: String, seconds: float, zoom: float) -> void:
	hide_bubble()
	_bubble = PanelContainer.new()
	_bubble.name = "Bubble"
	var style := A11y.panel_style()
	style.set_content_margin_all(6)
	style.set_corner_radius_all(6)
	style.border_color = A11y.TEXT_ACCENT
	style.set_border_width_all(1)
	_bubble.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", A11y.TEXT)
	A11y.set_font(label, A11y.MIN_FONT)
	var full := label.get_theme_font("font").get_string_size(text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, A11y.font(A11y.MIN_FONT)).x + 2.0
	if full <= BUBBLE_MAX_WIDTH * A11y.text_scale():
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
	else:
		label.custom_minimum_size.x = BUBBLE_MAX_WIDTH * A11y.text_scale()
	_bubble.add_child(label)
	_bubble.scale = Vector2.ONE / maxf(zoom, 0.1)
	_bubble.z_index = 50
	add_child(_bubble)
	_place_bubble()
	# Wrapped text knows its height only after layout.
	_bubble.resized.connect(_place_bubble)
	_bubble_left = seconds
	if not A11y.reduce_motion():
		_bubble.modulate.a = 0.0
		create_tween().tween_property(_bubble, "modulate:a", 1.0, 0.15)


func _place_bubble() -> void:
	if _bubble != null:
		_bubble.position = _side + Vector2(-_bubble.size.x * _bubble.scale.x / 2.0, -20.0 - _bubble.size.y * _bubble.scale.y)


func has_bubble() -> bool:
	return _bubble != null


func bubble_text() -> String:
	return (_bubble.get_child(0) as Label).text if _bubble != null else ""


func hide_bubble() -> void:
	if _bubble != null:
		_bubble.queue_free()
		_bubble = null


## Does something for `seconds` (0 = until told otherwise).
func do(what: String, seconds: float = 0.0) -> void:
	act = what
	queue_redraw()
	if seconds > 0.0:
		get_tree().create_timer(seconds).timeout.connect(func() -> void:
			if is_instance_valid(self) and act == what:
				act = ""
				queue_redraw())


func _vanish() -> void:
	_vanish_at_end = false
	vanished.emit(npc_id)
	queue_free()


func _draw() -> void:
	var k := 0.7 if _small else 1.0
	var at := _side + (Vector2(sin(_wobble_t * 2.0) * 1.5, 0.0) if drunk else Vector2.ZERO)
	var m := Vector2.ZERO if A11y.reduce_motion() else VillagerSprite.step_motion(_step_t, is_walking() and not waiting)
	if act != "" and not is_walking() or hurry and is_walking():
		VillagerSprite.draw_act(self, "run" if is_walking() else act, _act_t, _view, at, k, _body, _hairstyle, A11y.reduce_motion())
		return
	if seated >= 0 and not is_walking():
		# On a bench seen from behind the head must show over its back.
		VillagerSprite.draw(self, seated, at - Vector2(0.0, 9.0 if seated == VillagerSprite.View.BACK else 3.0), k, 0.0, 0.0, _body, _hairstyle, VillagerSprite.Pose.SIT)
		return
	var pose := VillagerSprite.Pose.STAND if A11y.reduce_motion() else VillagerSprite.step_pose(_step_t, is_walking() and not waiting)
	VillagerSprite.draw(self, _view, at, k, m.x, m.y, _body, _hairstyle, pose)
