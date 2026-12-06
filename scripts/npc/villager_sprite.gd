extends RefCounted
## Pixel-art bodies for villagers and the player (D-064, D-065). One sheet:
## a row per body (four builds by three heights, men then women, see
## Appearance.body_sprite)
## and a column per still view (front, back, right, left), built by
## tools/sprites/build_villager_sheet.py. A mask lets a shader give each
## person their own clothes, hair, skin and trousers. There is no walk
## animation: while moving the body bobs and tilts a little, nothing at all
## with reduced motion.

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
static func draw(item: CanvasItem, view: int, offset: Vector2, k: float = 1.0, bob: float = 0.0, tilt: float = 0.0, body: int = 0, hair: String = "") -> void:
	body = clampi(body, 0, BODIES - 1)
	var s := WORLD_HEIGHT / SOURCE_HEIGHT * k
	# Soft shadow on the ground, so the figure stands on the tiles.
	item.draw_set_transform(offset + Vector2(0.0, FEET_Y), 0.0, Vector2(1.0, 0.4))
	item.draw_circle(Vector2.ZERO, 6.0 * k, Color(0, 0, 0, 0.25))
	item.draw_set_transform(offset + Vector2(0.0, FEET_Y - bob), tilt, Vector2(s, s))
	item.draw_texture_rect_region(SHEET, Rect2(-FRAME_W / 2.0, -FEET_ROW, FRAME_W, FRAME_H),
		Rect2(view * FRAME_W, body * FRAME_H, FRAME_W, FRAME_H))
	var row := hair_row(hair, body)
	if row >= 0:
		var shift: Array = hair_data()["heads"][body][view]
		item.draw_texture_rect_region(SHEET, Rect2(-FRAME_W / 2.0 + float(shift[0]), -FEET_ROW + float(shift[1]), FRAME_W, FRAME_H),
			Rect2(view * FRAME_W, row * FRAME_H, FRAME_W, FRAME_H))
	item.draw_set_transform(Vector2.ZERO)


## Small step bounce and sway while walking; zero when still.
static func step_motion(t: float, moving: bool) -> Vector2:
	if not moving:
		return Vector2.ZERO
	return Vector2(absf(sin(t * 9.0)) * 1.2, sin(t * 9.0) * 0.06)
