extends Node2D
## What a fight looks like (D-133), drawn on the player without pictures:
## the weapon in hand, a ring under the target, the line of a shot.

var weapon := ""
var facing := Vector2.DOWN
var target: Variant = null    # position relative to the player, null = none
var health := 1.0             # the player's, 0..1; bars show only when hurt
var target_health := 1.0
var _shots: Array = []        # [[from, to, seconds left]], in world space


func shot(from: Vector2, to: Vector2) -> void:
	_shots.append([from, to, 0.18])


func _process(delta: float) -> void:
	for s: Array in _shots:
		s[2] -= delta
	_shots = _shots.filter(func(s: Array) -> bool: return s[2] > 0.0)
	queue_redraw()


func _bar(at: Vector2, part: float) -> void:
	if part < 1.0:
		draw_rect(Rect2(at + Vector2(-9, -29), Vector2(18, 4)), Color.BLACK)
		draw_rect(Rect2(at + Vector2(-8, -28), Vector2(16.0 * maxf(part, 0.0), 2)), Color("#7ed957") if part > 0.4 else Color("#ff6b5e"))


func _draw() -> void:
	_bar(Vector2.ZERO, health)
	if target != null:
		_bar(target, target_health)
	if target != null:
		draw_set_transform(target + Vector2(0, 7), 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, 8.0, 0.0, TAU, 24, Color.BLACK, 3.0)
		draw_arc(Vector2.ZERO, 8.0, 0.0, TAU, 24, Color("#ffd24a"), 1.5)
		draw_set_transform(Vector2.ZERO)
	if weapon != "":
		var hand := Vector2(4 if facing.x >= 0 else -4, 1)
		var size := 12.0 if weapon == "rifle" else 6.0
		draw_line(hand, hand + facing * size, Color.BLACK, 3.0)
		draw_line(hand, hand + facing * size, Color("#8a5a34") if weapon == "rifle" else Color("#dfe4ea"), 1.5)
	for s: Array in _shots:
		draw_line(to_local(s[0]), to_local(s[1]), Color("#fff2b0"), 1.5)
