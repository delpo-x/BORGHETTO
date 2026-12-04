extends Control
## On-screen joystick for touch screens (GDD §9.5). Tracks one finger by
## index, so the finger may leave the circle while still steering.
## With "emulate_touch_from_mouse" it also works with a mouse.

const A11y := preload("res://scripts/ui/a11y.gd")

var vector := Vector2.ZERO
var _finger := -1
var _knob := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _finger == -1 and get_global_rect().has_point(touch.position):
			_finger = touch.index
			_steer(touch.position)
			get_viewport().set_input_as_handled()
		elif not touch.pressed and touch.index == _finger:
			_release()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _finger:
			_steer(drag.position)
			get_viewport().set_input_as_handled()


func _radius() -> float:
	return minf(size.x, size.y) * 0.5 - 8.0


func _steer(screen_pos: Vector2) -> void:
	_knob = (screen_pos - get_global_rect().get_center()).limit_length(_radius())
	vector = _knob / _radius()
	if vector.length() < 0.15:
		vector = Vector2.ZERO
	queue_redraw()


func _release() -> void:
	_finger = -1
	_knob = Vector2.ZERO
	vector = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	# WCAG 1.4.11: a light ring with a dark edge stays at 3:1 or more on any ground.
	draw_circle(c, _radius(), Color(0, 0, 0, 0.18))
	draw_arc(c, _radius(), 0.0, TAU, 48, A11y.JOYSTICK_EDGE, 6.0)
	draw_arc(c, _radius(), 0.0, TAU, 48, A11y.JOYSTICK_RING, 3.0)
	draw_circle(c + _knob, _radius() * 0.4 + 2.0, A11y.JOYSTICK_EDGE)
	draw_circle(c + _knob, _radius() * 0.4, A11y.JOYSTICK_RING)
