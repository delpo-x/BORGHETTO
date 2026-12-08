extends RefCounted
## Pixel-art bodies for villagers and the player (D-064, D-065). One sheet:
## a row per body (four builds by three heights, men then women, see
## Appearance.body_sprite)
## and a column per still view (front, back, right, left), built by
## tools/sprites/build_villager_sheet.py. A mask lets a shader give each
## person their own clothes, hair, skin and trousers. While
## moving the legs alternate two step poses (D-123) and the body bobs and
## tilts a little, nothing at all with reduced motion. The last
## four columns are the seated pose.

const SHEET := preload("res://assets/sprites/villager/villager_sheet.png")
const MASK := preload("res://assets/sprites/villager/villager_mask.png")
const SHADER := preload("res://scripts/npc/villager_sprite.gdshader")
const FRAME_W := 80
const FRAME_H := 88
const BODIES := 26          # 12 men, 12 women, boy, girl (D-065..D-067); hair rows follow
## Frame row of the feet (the figures stand 2 px above the frame bottom).
const FEET_ROW := 86.0
## Source height of the average body and its height in the world, in px:
## short and tall bodies come out 2 px lower or higher.
const SOURCE_HEIGHT := 74.0
const WORLD_HEIGHT := 24.0
## The feet sit this far below the node origin, as the old placeholder did.
const FEET_Y := 6.0
const PANTS := [Color("#2c3731"), Color("#2b2f3a"), Color("#3d3228"), Color("#3a3a3a"), Color("#33405a")]

enum View { FRONT, BACK, RIGHT, LEFT }
## Column groups of the sheet: 4 views each.
enum Pose { STAND, STEP_A, STEP_B, SIT, RUN_A, RUN_B, CROUCH, UP_A, UP_B, ARMS, HIT, CARRY }
## Things a body can do (D-170): poses in turn, `hz` of them a second; turn =
## radians, lying on one side; lift px; hop px, sway radians. side: seen from
## the side only, when lying.
const ANIMS := {
	"run": {"poses": [Pose.RUN_A, Pose.STAND, Pose.RUN_B, Pose.STAND], "hz": 9.0, "hop": 1.6},
	"crouch": {"poses": [Pose.CROUCH]},
	"sneak": {"poses": [Pose.CROUCH], "hz": 3.0, "sway": 0.06},
	"crawl": {"poses": [Pose.UP_A, Pose.UP_B], "hz": 3.0, "turn": 1.45, "side": true},
	"lie": {"poses": [Pose.STAND], "turn": 1.57},
	"sleep": {"poses": [Pose.STAND], "turn": 1.57},
	"swim": {"poses": [Pose.UP_A, Pose.ARMS, Pose.UP_B, Pose.ARMS], "hz": 4.0, "turn": 1.3, "side": true},
	"sit": {"poses": [Pose.SIT]},
	"climb": {"poses": [Pose.UP_A, Pose.UP_B], "hz": 5.0},
	"jump": {"poses": [Pose.ARMS], "hz": 4.0, "hop": 9.0},
	"cheer": {"poses": [Pose.ARMS, Pose.STAND], "hz": 4.0, "hop": 2.0},
	"surrender": {"poses": [Pose.ARMS]},
	"wave": {"poses": [Pose.UP_A, Pose.STAND], "hz": 3.0},
	"dance": {"poses": [Pose.UP_A, Pose.STEP_B, Pose.UP_B, Pose.STEP_A], "hz": 4.0, "hop": 1.5, "sway": 0.12},
	"hit": {"poses": [Pose.HIT]},
	"clap": {"poses": [Pose.CARRY, Pose.HIT], "hz": 6.0},
	"work": {"poses": [Pose.HIT, Pose.UP_A], "hz": 2.5},
	"carry": {"poses": [Pose.CARRY]},
	"kneel": {"poses": [Pose.CROUCH]},
	"exercise": {"poses": [Pose.CROUCH, Pose.ARMS], "hz": 2.0},
	"shiver": {"poses": [Pose.CARRY], "hz": 12.0, "sway": 0.05},
}


## {pose, bob, tilt, view} of an action at time `t`.
static func act(name: String, t: float, view: int, still: bool) -> Dictionary:
	var a: Dictionary = ANIMS[name]
	var hz := 0.0 if still else float(a.get("hz", 0.0))
	var list: Array = a["poses"]
	var beat := t * hz
	var turn := float(a.get("turn", 0.0))
	if a.get("side", false) and view < View.RIGHT:
		view = View.RIGHT
	return {"pose": list[int(beat) % list.size()], "view": view, "bob": absf(sin(beat * PI)) * float(a.get("hop", 0.0)) if hz > 0.0 else 0.0,
		"tilt": (-turn if view == View.LEFT else turn) + sin(beat * PI) * float(a.get("sway", 0.0))}


## Draws a body doing something. Who lies down is centred on the spot.
static func draw_act(item: CanvasItem, name: String, t: float, view: int, offset: Vector2, k: float, body: int, hair: String, still: bool) -> void:
	var a := act(name, t, view, still)
	if absf(float(a["tilt"])) > 1.0:
		offset += Vector2(-signf(a["tilt"]) * WORLD_HEIGHT * k / 2.0, -2.0)
	draw(item, a["view"], offset, k, a["bob"], a["tilt"], body, hair, a["pose"])


static func material(clothes: Color, hair: Color, skin: Color, pants: Color, beard: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("mask_tex", MASK)
	m.set_shader_parameter("clothes", Vector3(clothes.r, clothes.g, clothes.b))
	m.set_shader_parameter("hair", Vector3(hair.r, hair.g, hair.b))
	m.set_shader_parameter("skin", Vector3(skin.r, skin.g, skin.b))
	m.set_shader_parameter("pants", Vector3(pants.r, pants.g, pants.b))
	m.set_shader_parameter("beard", beard)
	return m


## View for a direction of movement; `current` when standing still.
static func view_for(dir: Vector2, current: int) -> int:
	if dir.length() < 0.1:
		return current
	if absf(dir.x) > absf(dir.y):
		return View.RIGHT if dir.x > 0.0 else View.LEFT
	return View.FRONT if dir.y > 0.0 else View.BACK


## Hairstyle layers (D-068), written by build_villager_sheet.py: style name ->
## sheet row, and per body and view the shift of its head from the reference
## head the layers were cut on. Empty until the bald bodies exist.
const HAIR_PATH := "res://assets/sprites/villager/hair.json"
static var _hair := {}


static func hair_data() -> Dictionary:
	if _hair.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(HAIR_PATH)) if FileAccess.file_exists(HAIR_PATH) else null
		_hair = d if typeof(d) == TYPE_DICTIONARY else {"rows": {}, "heads": []}
	return _hair


## Row of the sheet for `style`'s layer, -1 if there is none (the body keeps its hair).
static func hair_row(style: String, body: int) -> int:
	var d := hair_data()
	if style.is_empty() or not d["rows"].has(style) or body >= d["heads"].size() or d["heads"][body] == null:
		return -1
	return int(d["rows"][style])


## Draws one view of `body` on `item` around `offset`. `k` scales (children
## are smaller), `bob` lifts the body in px, `tilt` turns it in radians.
## `hair`, if the sheet has it, is drawn over the head (D-068).
static func draw(item: CanvasItem, view: int, offset: Vector2, k: float = 1.0, bob: float = 0.0, tilt: float = 0.0, body: int = 0, hair: String = "", pose: int = Pose.STAND) -> void:
	body = clampi(body, 0, BODIES - 1)
	var s := WORLD_HEIGHT / SOURCE_HEIGHT * k
	# Soft shadow on the ground, so the figure stands on the tiles.
	item.draw_set_transform(offset + Vector2(0.0, FEET_Y), 0.0, Vector2(1.0, 0.4))
	item.draw_circle(Vector2.ZERO, 6.0 * k, Color(0, 0, 0, 0.25))
	item.draw_set_transform(offset + Vector2(0.0, FEET_Y - bob), tilt, Vector2(s, s))
	item.draw_texture_rect_region(SHEET, Rect2(-FRAME_W / 2.0, -FEET_ROW, FRAME_W, FRAME_H),
		Rect2((pose * 4 + view) * FRAME_W, body * FRAME_H, FRAME_W, FRAME_H))
	var row := hair_row(hair, body)
	if row >= 0:
		var shift: Array = hair_data()["heads"][body][view]
		var down := float(hair_data()["sit" if pose == Pose.SIT else "crouch"][body]) if pose in [Pose.SIT, Pose.CROUCH] else 0.0
		item.draw_texture_rect_region(SHEET, Rect2(-FRAME_W / 2.0 + float(shift[0]), -FEET_ROW + float(shift[1]) + down, FRAME_W, FRAME_H),
			Rect2(view * FRAME_W, row * FRAME_H, FRAME_W, FRAME_H))
	item.draw_set_transform(Vector2.ZERO)


## Legs in time with step_motion: one leg, together, the other leg, together.
static func step_pose(t: float, moving: bool) -> int:
	var s := sin(t * 9.0) if moving else 0.0
	return Pose.STEP_A if s > 0.5 else Pose.STEP_B if s < -0.5 else Pose.STAND


## Small step bounce and sway while walking; zero when still.
static func step_motion(t: float, moving: bool) -> Vector2:
	if not moving:
		return Vector2.ZERO
	return Vector2(absf(sin(t * 9.0)) * 1.2, sin(t * 9.0) * 0.06)
