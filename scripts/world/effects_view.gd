extends Node2D
## Particles of the outdoor map (D-137): chimney smoke, rain, snow, dust under
## the player's feet, sparks of a blow. CPUParticles2D only, so phones draw
## them too. With reduced motion nothing moves: rain and snow stay as a tint.

const Weather := preload("res://scripts/simulation/weather.gd")
const A11y := preload("res://scripts/ui/a11y.gd")
const MARGIN := 48.0       # px around the screen, so walking finds no gap
const TINTS := {Weather.RAIN: Color(0.08, 0.13, 0.3, 0.2), Weather.SNOW: Color(0.8, 0.88, 1.0, 0.14)}
const DUST := Color("#cdb78f")
const SPRAY := Color("#b9d3ea")
const FLAKES := Color("#f4f8ff")

var weather := Weather.CLEAR
var chimneys: Array[CPUParticles2D] = []
var rain: CPUParticles2D
var snow: CPUParticles2D
var dust: CPUParticles2D
var _view := Rect2()


func _ready() -> void:
	z_index = 6
	rain = _make(260, 0.45, _dot(1, 6), Vector2(-25, 300), Color(0.75, 0.86, 1.0, 0.6))
	snow = _make(220, 2.5, _dot(2, 2), Vector2(-6, 26), FLAKES)
	snow.spread = 25.0
	snow.initial_velocity_min *= 0.6
	snow.color_ramp = _fade(0.15)
	for p: CPUParticles2D in [rain, snow]:
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust = _make(8, 0.45, _dot(2, 2), Vector2(0, -9), DUST)
	dust.spread = 70.0
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(3, 1)
	dust.color_ramp = _fade(0.0)


## New map: one smoke for each chimney.
func set_chimneys(spots: Array[Vector2]) -> void:
	for c in chimneys:
		remove_child(c)
		c.queue_free()
	chimneys.clear()
	for at in spots:
		var p := _make(9, 3.0, _dot(4, 4), Vector2(5, -11), Color(0.93, 0.92, 0.94, 0.6))
		p.position = at
		p.spread = 14.0
		p.scale_amount_min = 0.7
		p.scale_amount_max = 1.1
		var grow := Curve.new()
		grow.max_value = 2.0
		grow.add_point(Vector2(0, 0.6))
		grow.add_point(Vector2(1, 2.0))
		p.scale_amount_curve = grow
		p.color_ramp = _fade(0.1)
		chimneys.append(p)


## Every frame. view: what the camera sees; lit: one bool per chimney;
## feet: where the player steps.
func refresh(outdoors: bool, now: String, view: Rect2, lit: Array, feet: Vector2, walking: bool) -> void:
	visible = outdoors
	var moves := outdoors and not A11y.reduce_motion()
	if now != weather or view != _view:
		weather = now
		_view = view
		queue_redraw()
	for p: CPUParticles2D in [rain, snow]:
		p.position = view.get_center()
		p.emission_rect_extents = view.size / 2.0 + Vector2.ONE * MARGIN
	_run(rain, moves and now == Weather.RAIN)
	_run(snow, moves and now == Weather.SNOW)
	for i in chimneys.size():
		_run(chimneys[i], moves and bool(lit[i]))
	dust.position = feet
	dust.color = {Weather.RAIN: SPRAY, Weather.SNOW: FLAKES}.get(now, DUST)
	_run(dust, moves and walking)


## A blow lands at `at`, indoors too.
func sparks(at: Vector2) -> void:
	if A11y.reduce_motion():
		return
	var p := _make(10, 0.3, _dot(2, 2), Vector2(0, -55), Color("#ffe08a"))
	p.z_index = z_index
	p.position = at
	p.spread = 180.0
	p.explosiveness = 1.0
	p.one_shot = true
	p.color_ramp = _fade(0.0)
	# Out of this node, which is hidden indoors.
	remove_child(p)
	get_parent().add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true


func _draw() -> void:
	if TINTS.has(weather):
		draw_rect(_view.grow(MARGIN), TINTS[weather])


func _run(p: CPUParticles2D, on: bool) -> void:
	if p.emitting != on:
		p.emitting = on


func _make(amount: int, seconds: float, tex: Texture2D, velocity: Vector2, color: Color) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.emitting = false
	p.amount = amount
	p.lifetime = seconds
	p.texture = tex
	p.local_coords = false
	p.gravity = Vector2.ZERO
	p.direction = velocity.normalized()
	p.spread = 0.0
	p.initial_velocity_min = velocity.length()
	p.initial_velocity_max = velocity.length()
	p.color = color
	add_child(p)
	return p


static func _dot(w: int, h: int) -> Texture2D:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	if w >= 4:   # round the corners
		for c: Vector2i in [Vector2i.ZERO, Vector2i(w - 1, 0), Vector2i(0, h - 1), Vector2i(w - 1, h - 1)]:
			img.set_pixelv(c, Color.TRANSPARENT)
	return ImageTexture.create_from_image(img)


## Appears within `rise` of its life, then fades out.
static func _fade(rise: float) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, maxf(rise, 0.01), 0.6, 1.0])
	var clear := Color(1, 1, 1, 0)
	g.colors = PackedColorArray([clear if rise > 0.0 else Color.WHITE, Color.WHITE, Color(1, 1, 1, 0.7), clear])
	return g
