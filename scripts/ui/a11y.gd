extends RefCounted
## Accessibility toolkit for the game UI (WCAG 2.2 level AA, see
## docs/ACCESSIBILITY.md): the UI palette, contrast maths, text scaling and
## the reduced-motion switch. Every UI colour comes from here, so the
## contrast test (tests/unit/test_accessibility.gd) checks what is drawn.

# --- palette -------------------------------------------------------------
## Panels sit on top of the world: nearly opaque, so the worst tile behind
## them cannot pull text contrast below AA.
const PANEL_BG := Color(0.06, 0.06, 0.08, 0.92)
const TEXT := Color("#ffffff")
const TEXT_ACCENT := Color("#f3d58a")       # titles inside panels
const TEXT_ERROR := Color("#ffb4ab")        # errors, always inside a panel
const BUTTON_BG := Color("#1f2430")
const BUTTON_BG_PRESSED := Color("#323a4d")
const BUTTON_BORDER := Color("#f3d58a")     # 1.4.11: control boundary at 3:1 or more
const FOCUS_RING := Color("#ffffff")       # keyboard focus, outside the button
const OUTLINE := Color("#000000")           # map labels and markers
const MARKER_PLAYER := Color("#4fc3f7")
const MARKER_PLACE := Color("#f3d58a")
const JOYSTICK_RING := Color(1, 1, 1, 0.85)
const JOYSTICK_EDGE := Color(0, 0, 0, 0.9)  # dark edge keeps the ring visible on light ground

const AA_TEXT := 4.5
const AA_LARGE_TEXT := 3.0
const AA_NON_TEXT := 3.0
## Smallest font size the UI may use, before text scaling.
const MIN_FONT := 14


## WCAG relative luminance of an opaque colour.
static func luminance(c: Color) -> float:
	var ch := func(v: float) -> float:
		return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * ch.call(c.r) + 0.7152 * ch.call(c.g) + 0.0722 * ch.call(c.b)


## Contrast ratio between two opaque colours, from 1 to 21.
static func contrast(a: Color, b: Color) -> float:
	var la := luminance(a)
	var lb := luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## A translucent colour as it appears over an opaque background.
static func over(fg: Color, bg: Color) -> Color:
	return Color(fg.r * fg.a + bg.r * (1.0 - fg.a), fg.g * fg.a + bg.g * (1.0 - fg.a),
		fg.b * fg.a + bg.b * (1.0 - fg.a), 1.0)


## Lowest contrast of `text` on a translucent `panel` over any of `grounds`.
static func worst_contrast(text: Color, panel: Color, grounds: Array) -> float:
	var worst := 21.0
	for g: Color in grounds:
		worst = minf(worst, contrast(text, over(panel, g)))
	return worst


# --- user settings (config ui.text_scale, ui.reduce_motion) ---------------

## 1.4.4: text can be enlarged up to 200% from the settings.
static func text_scale() -> float:
	return clampf(Config.get_float("ui.text_scale", 1.0), 1.0, 2.0)


## Font size in pixels: never below MIN_FONT, then scaled by the user setting.
static func font(base: int) -> int:
	return int(round(maxi(base, MIN_FONT) * text_scale()))


## Reduced motion: no fades, scaling or pulsing; state changes stay instant.
static func reduce_motion() -> bool:
	return Config.get_bool("ui.reduce_motion", false)


## Sets a scaled font size and remembers the base size, so refresh_fonts()
## can re-apply it when the player changes the text size in the settings.
static func set_font(c: Control, base: int) -> void:
	c.set_meta("a11y_font", base)
	c.add_theme_font_size_override("font_size", font(base))


## Re-applies the current text scale to every control under `node`.
static func refresh_fonts(node: Node) -> void:
	if node is Control and node.has_meta("a11y_font"):
		(node as Control).add_theme_font_size_override("font_size", font(int(node.get_meta("a11y_font"))))
	for child in node.get_children():
		refresh_fonts(child)


## Panel style shared by the HUD and the map.
static func panel_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = PANEL_BG
	s.set_corner_radius_all(8)
	s.set_content_margin_all(12)
	return s


## Opaque buttons with a visible border and a pressed state, so text and
## boundary keep AA contrast over any part of the world.
static func style_button(b: Button, font_base: int) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var s := StyleBoxFlat.new()
		s.bg_color = BUTTON_BG_PRESSED if state == "pressed" else BUTTON_BG
		s.border_color = BUTTON_BORDER
		s.set_border_width_all(2)
		s.set_corner_radius_all(10)
		s.set_content_margin_all(10)
		b.add_theme_stylebox_override(state, s)
	# 2.4.7 / 2.4.11: keyboard focus is a white ring drawn outside the
	# button, so it stands out from the yellow border and is never hidden.
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = FOCUS_RING
	ring.set_border_width_all(4)
	ring.set_corner_radius_all(13)
	ring.set_expand_margin_all(4)
	b.add_theme_stylebox_override("focus", ring)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, TEXT)
	set_font(b, font_base)
