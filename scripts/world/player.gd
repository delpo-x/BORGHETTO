extends CharacterBody2D
## Player avatar: top-down movement with collisions. Drawn with the shared
## pixel-art body (D-064), dressed by set_look().
## Input sources, strongest wins: keyboard actions, `touch_input` (virtual
## joystick), `scripted_input` (automated checks). Movement is local for now;
## in Phase 7 the host will validate final positions (GDD §9.1).

const SPEED := 72.0          # px/s = 4.5 tiles/s
const RADIUS := 5.0
const VillagerSprite := preload("res://scripts/npc/villager_sprite.gd")
const A11y := preload("res://scripts/ui/a11y.gd")

var touch_input := Vector2.ZERO
var scripted_input := Vector2.ZERO
var input_enabled := true
var facing := Vector2i.DOWN
## D-054: 0..1, drunk or high walking sways and slows; `slow` multiplies the
## speed (hangover). Set by the world each frame.
var sway := 0.0
var slow := 1.0
var _t := 0.0
var action := ""             # crouch, crawl, lie, dance... (D-170), VillagerSprite.ANIMS
var running := false         # on until pressed again; Shift runs while held
var _act_until := INF
var _moving := false
var _body := 0               # row of the body sheet (D-065)
var _hairstyle := ""         # hair layer over the body (D-068)


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)
	set_look(Color("#2b4c7e"), Color("#3a2a20"), Color("#f1c9a5"), false)


## Colours of the body: clothes, hair, skin; beard on or off; which body
## of the sheet (D-065).
func set_look(clothes: Color, hair: Color, skin: Color, beard: bool, body: int = 0, hairstyle: String = "", pants: Color = Color("#2b2f3a")) -> void:
	material = VillagerSprite.material(clothes, hair, skin, pants, beard)
	_body = body
	_hairstyle = hairstyle
	queue_redraw()


func _physics_process(_delta: float) -> void:
	_t += _delta
	var v := Vector2.ZERO
	if input_enabled:
		v = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		for other in [touch_input, scripted_input]:
			if other.length() > v.length():
				v = other
	v = v.limit_length(1.0)
	if sway > 0.0 and v.length() > 0.1:
		# Weaving walk: the heading swings slowly, more the drunker.
		v = v.rotated(sin(_t * 2.3) * 0.7 * sway + sin(_t * 5.1) * 0.25 * sway)
	if _t > _act_until or action != "" and v.length() > 0.1 and not action in ["crouch", "crawl"]:
		do("")
	_fast = (running or Input.is_action_pressed("run")) and action == "" and sway <= 0.0
	velocity = v * SPEED * slow * (1.0 - 0.35 * sway) * (1.6 if _fast else 0.45 if action == "crouch" else 0.25 if action == "crawl" else 1.0)
	move_and_slide()
	var was := _moving
	_moving = velocity.length() > 1.0
	if _moving or was or action != "":
		queue_redraw()
	if v.length() > 0.2:
		var new_facing := Vector2i(signi(roundi(v.x)), 0) if absf(v.x) > absf(v.y) else Vector2i(0, signi(roundi(v.y)))
		if new_facing != facing and new_facing != Vector2i.ZERO:
			facing = new_facing
			queue_redraw()


var _fast := false


## Starts an action, for `seconds` if given; "" stops.
func do(what: String, seconds: float = INF) -> void:
	action = what
	_act_until = _t + seconds
	queue_redraw()


## Low and slow: harder to notice (D-170).
func is_low() -> bool:
	return action in ["crouch", "crawl", "lie"]


func _draw() -> void:
	var view := VillagerSprite.view_for(Vector2(facing), 0)
	if action != "" or _fast and _moving:
		var name := "run" if action == "" else "sneak" if action == "crouch" and _moving else action
		VillagerSprite.draw_act(self, name, _t, view, Vector2.ZERO, 1.0, _body, _hairstyle, A11y.reduce_motion() or action == "crawl" and not _moving)
		return
	var m := Vector2.ZERO if A11y.reduce_motion() else VillagerSprite.step_motion(_t, _moving)
	var pose := VillagerSprite.Pose.STAND if A11y.reduce_motion() else VillagerSprite.step_pose(_t, _moving)
	VillagerSprite.draw(self, VillagerSprite.view_for(Vector2(facing), 0), Vector2.ZERO, 1.0, m.x, m.y, _body, _hairstyle, pose)
