extends CanvasLayer
## In-game HUD: place name, interaction button (large, touch-friendly),
## message panel, virtual joystick, error overlay, fade for transitions.
## Built in code; no hover or keyboard-only affordances (GDD §9.5).

signal interact_pressed
signal attack_pressed
signal map_pressed
signal settings_pressed
signal pocket_pressed
signal moves_pressed
signal phone_pressed
signal diary_pressed
signal message_shown(title: String, text: String)

const JoystickScript := preload("res://scripts/ui/virtual_joystick.gd")
const MapPanelScript := preload("res://scripts/ui/map_panel.gd")
const A11y := preload("res://scripts/ui/a11y.gd")
const SettingsPanelScript := preload("res://scripts/ui/settings_panel.gd")
const NpcCardScript := preload("res://scripts/ui/npc_card.gd")
const DialoguePanelScript := preload("res://scripts/ui/dialogue_panel.gd")
const PlayerCreationScript := preload("res://scripts/ui/player_creation.gd")
const DiaryPanelScript := preload("res://scripts/ui/diary_panel.gd")
const ChoicePanelScript := preload("res://scripts/ui/choice_panel.gd")

var last_message := ""

var _place: Label
var _clock: Label
var _money: Label
var _button: Button
var _attack: Button
var _msg_panel: PanelContainer
var _msg_title: Label
var _msg_text: Label
var _msg_scroll: ScrollContainer
var _msg_press := Vector2.INF
var _errors: Label
var _errors_panel: PanelContainer
var _fade: ColorRect
var _joystick: Control
var map_panel: Control
var settings_panel: Control
var npc_card: Control
var dialogue_panel: Control
var player_creation: Control
var choice_panel: Control
var challenge_panel: Control
var diary_panel: Control
var _root: Control
var _place_panel: PanelContainer
var _corner: Control


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_root = root

	var place_panel := _panel()
	place_panel.position = Vector2(16, 16)
	var place_box := VBoxContainer.new()
	_place = _label(28)
	place_box.add_child(_place)
	_clock = _label(20)
	place_box.add_child(_clock)
	# D-055: the player's money, always in sight with the time.
	_money = _label(20)
	_money.visible = false
	place_box.add_child(_money)
	place_panel.add_child(place_box)
	root.add_child(place_panel)
	_place_panel = place_panel

	_msg_panel = _panel()
	# Top centre: never covers the player, the joystick or the action button.
	_msg_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_msg_panel.offset_left = -330
	_msg_panel.offset_right = 330
	_msg_panel.offset_top = 16
	_msg_panel.offset_bottom = 36
	_msg_panel.grow_vertical = Control.GROW_DIRECTION_END
	var box := VBoxContainer.new()
	_msg_title = _label(22)
	_msg_title.add_theme_color_override("font_color", A11y.TEXT_ACCENT)
	_msg_text = _label(22)
	_msg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_msg_title)
	# 1.4.4: a message taller than the free space scrolls (wheel, finger,
	# Page Up / Page Down) instead of running off screen.
	_msg_scroll = ScrollContainer.new()
	_msg_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_msg_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_msg_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_msg_scroll.add_child(_msg_text)
	box.add_child(_msg_scroll)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	_msg_panel.add_child(box)
	_msg_panel.visible = false
	# WCAG 2.2.1: no time limit. The message stays until the player taps it,
	# interacts again or walks away (world.gd).
	_msg_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_msg_panel.gui_input.connect(_on_message_input)
	root.add_child(_msg_panel)

	_button = Button.new()
	_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_button.offset_left = -284
	_button.offset_top = -124
	_button.offset_right = -24
	_button.offset_bottom = -24
	_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_button.focus_mode = Control.FOCUS_NONE
	A11y.style_button(_button, 24)
	_button.visible = false
	_button.pressed.connect(func() -> void: interact_pressed.emit())
	MapPanelScript.press_feedback(_button)
	root.add_child(_button)

	_attack = Button.new()
	_attack.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_attack.offset_left = -314
	_attack.offset_top = -224
	_attack.offset_right = -24
	_attack.offset_bottom = -140
	_attack.focus_mode = Control.FOCUS_NONE
	_attack.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_attack.grow_vertical = Control.GROW_DIRECTION_BEGIN
	A11y.style_button(_attack, 22)
	_attack.visible = false
	_attack.pressed.connect(func() -> void: attack_pressed.emit())
	MapPanelScript.press_feedback(_attack)
	root.add_child(_attack)

	_joystick = JoystickScript.new()
	_joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joystick.offset_left = 24
	_joystick.offset_top = -244
	_joystick.offset_right = 244
	_joystick.offset_bottom = -24
	_joystick.visible = false
	root.add_child(_joystick)

	# Errors sit in their own panel: on bare ground they could fall below AA.
	_errors_panel = _panel()
	_errors_panel.position = Vector2(16, 96)
	_errors = _label(20)
	_errors.add_theme_color_override("font_color", A11y.TEXT_ERROR)
	_errors_panel.add_child(_errors)
	_errors_panel.visible = false
	root.add_child(_errors_panel)

	# Top-right column: grows to the left and down with the text size, so
	# large text never pushes the buttons off screen.
	var corner := VBoxContainer.new()
	corner.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	corner.offset_top = 16
	corner.offset_right = -24
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.add_theme_constant_override("separation", 12)
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(corner)
	_corner = corner

	var map_button := Button.new()
	map_button.text = "Mappa"
	map_button.custom_minimum_size = Vector2(156, 60)
	map_button.focus_mode = Control.FOCUS_NONE
	A11y.style_button(map_button, 24)
	map_button.pressed.connect(func() -> void: map_pressed.emit())
	MapPanelScript.press_feedback(map_button)
	corner.add_child(map_button)

	var settings_button := Button.new()
	settings_button.text = "Impostazioni"
	settings_button.custom_minimum_size = Vector2(156, 60)
	settings_button.focus_mode = Control.FOCUS_NONE
	A11y.style_button(settings_button, 24)
	settings_button.pressed.connect(func() -> void: settings_pressed.emit())
	MapPanelScript.press_feedback(settings_button)
	corner.add_child(settings_button)

	var pocket_button := Button.new()
	pocket_button.text = "Tasca"
	pocket_button.custom_minimum_size = Vector2(156, 60)
	pocket_button.focus_mode = Control.FOCUS_NONE
	A11y.style_button(pocket_button, 24)
	pocket_button.pressed.connect(func() -> void: pocket_pressed.emit())
	MapPanelScript.press_feedback(pocket_button)
	corner.add_child(pocket_button)

	var moves_button := Button.new()
	moves_button.text = "Movimenti"
	moves_button.custom_minimum_size = Vector2(156, 60)
	moves_button.focus_mode = Control.FOCUS_NONE
	A11y.style_button(moves_button, 24)
	moves_button.pressed.connect(func() -> void: moves_pressed.emit())
	MapPanelScript.press_feedback(moves_button)
	corner.add_child(moves_button)

	var phone_button := Button.new()
	phone_button.text = "Telefono"
	phone_button.custom_minimum_size = Vector2(156, 60)
	phone_button.focus_mode = Control.FOCUS_NONE
	A11y.style_button(phone_button, 24)
	phone_button.pressed.connect(func() -> void: phone_pressed.emit())
	MapPanelScript.press_feedback(phone_button)
	corner.add_child(phone_button)

	var diary_button := Button.new()
	diary_button.text = "Diario"
	diary_button.custom_minimum_size = Vector2(156, 60)
	diary_button.focus_mode = Control.FOCUS_NONE
	A11y.style_button(diary_button, 24)
	diary_button.pressed.connect(func() -> void: diary_pressed.emit())
	MapPanelScript.press_feedback(diary_button)
	corner.add_child(diary_button)

	map_panel = MapPanelScript.new()
	root.add_child(map_panel)

	settings_panel = SettingsPanelScript.new()
	settings_panel.changed.connect(refresh_fonts)
	root.add_child(settings_panel)

	dialogue_panel = DialoguePanelScript.new()
	root.add_child(dialogue_panel)

	choice_panel = ChoicePanelScript.new()
	root.add_child(choice_panel)

	challenge_panel = preload("res://scripts/ui/challenge_panel.gd").new()
	root.add_child(challenge_panel)

	diary_panel = DiaryPanelScript.new()
	root.add_child(diary_panel)

	# The card opens on top of the dialogue and the diary.
	npc_card = NpcCardScript.new()
	root.add_child(npc_card)

	# Character creation covers everything else until it is done.
	player_creation = PlayerCreationScript.new()
	root.add_child(player_creation)

	_fade = ColorRect.new()
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fade)
	root.resized.connect(_arrange)


## Re-applies the text size chosen in the settings to the whole HUD.
func refresh_fonts() -> void:
	A11y.refresh_fonts(_root)
	_arrange.call_deferred()


func set_place(text: String) -> void:
	_place.text = text


func set_money(text: String) -> void:
	_money.text = text
	_money.visible = text != ""


func set_clock(text: String) -> void:
	_clock.text = text


func set_touch_enabled(enabled: bool) -> void:
	_joystick.visible = enabled


func joystick_vector() -> Vector2:
	return _joystick.vector if _joystick.visible else Vector2.ZERO


## The Attack button: shown only when there is someone to hit (D-133).
func set_attack(on: bool, target: String) -> void:
	_attack.visible = on and target != ""
	_attack.text = "Attacca\n" + target
	_arrange()


## `target` is an interactable dictionary, or empty to hide the button.
func set_prompt(target: Dictionary) -> void:
	if target.is_empty():
		_button.visible = false
		return
	_button.text = "%s\n%s" % [target["verb"], target["title"]]
	_button.visible = true
	_arrange()


func show_message(title: String, text: String) -> void:
	_msg_title.text = title
	_msg_text.text = text
	_msg_panel.visible = true
	last_message = text
	_msg_scroll.scroll_vertical = 0
	message_shown.emit(title, text)
	_arrange()
	_arrange.call_deferred()


func _screen() -> Vector2:
	return _root.size if _root.size.x > 0.0 else Vector2(1280, 720)


## Buttons and message share the screen: first the buttons, then the message
## in the space they leave.
func _arrange() -> void:
	_place_actions()
	_place_message()


## Interact and Attack sit bottom right and grow with their text to the left
## and up; when large text brings them under the corner column, they move to
## its left (WCAG 1.4.4). A text wider than the free space wraps.
func _place_actions() -> void:
	var screen := _screen()
	var corner := _corner.get_global_rect()
	var right := screen.x - 24.0
	var bottom := screen.y - 24.0
	var hold := _fit_button(_button, 260.0, 100.0, right)
	var hit := _fit_button(_attack, 290.0, 84.0, right)
	var tall := hold.y + (hit.y + 16.0 if _attack.visible else 0.0)
	if bottom - tall < corner.end.y + 8.0:
		right = corner.position.x - 12.0
		hold = _fit_button(_button, 260.0, 100.0, right)
		hit = _fit_button(_attack, 290.0, 84.0, right)
	_set_box(_button, screen, right, bottom, hold)
	_set_box(_attack, screen, right, bottom - hold.y - 16.0, hit)


## Size `b` needs for its whole text, at least `w` x `h`, leaving the joystick free.
func _fit_button(b: Button, w: float, h: float, right: float) -> Vector2:
	var font := b.get_theme_font("font")
	var font_size := b.get_theme_font_size("font_size")
	var room := right - 256.0
	b.autowrap_mode = TextServer.AUTOWRAP_OFF
	var need := b.get_minimum_size()
	if need.x > room:
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		need = Vector2(room, font.get_multiline_string_size(b.text, HORIZONTAL_ALIGNMENT_CENTER, room - 20.0, font_size).y + 20.0)
	return Vector2(maxf(w, need.x), maxf(h, need.y))


static func _set_box(b: Control, screen: Vector2, right: float, bottom: float, box: Vector2) -> void:
	b.offset_left = right - box.x - screen.x
	b.offset_right = right - screen.x
	b.offset_top = bottom - box.y - screen.y
	b.offset_bottom = bottom - screen.y


## The message sits top centre. When large text makes the corner buttons reach
## into its column it moves left of them, and below the place box (WCAG 1.4.4).
## It ends above what lies under it: what does not fit scrolls.
func _place_message() -> void:
	var screen := _screen()
	var width := minf(660.0, screen.x - 48.0)
	var left := (screen.x - width) / 2.0
	var corner := _corner.get_global_rect()
	if corner.position.x < left + width:
		width = minf(width, corner.position.x - 36.0)
		left = corner.position.x - 12.0 - width
	var top := 16.0
	var place := _place_panel.get_global_rect()
	if place.end.x > left:
		top = maxf(top, place.end.y + 8.0)
	var bottom := screen.y - 16.0
	for c: Control in [_button, _attack, _joystick]:
		var r := c.get_global_rect()
		if c.visible and r.position.x < left + width and r.end.x > left:
			bottom = minf(bottom, r.position.y - 12.0)
	# Text height at this width, then at the width the scroll bar leaves.
	var head := 24.0 + _msg_title.get_minimum_size().y + 4.0
	var lines := _msg_text.get_line_height() * 2.0
	if bottom - top - head < lines:
		top = 16.0  # over the place box, never over a button
	var room := maxf(bottom - top - head, lines)
	_msg_text.size.x = width - 24.0
	var need := _msg_text.get_minimum_size().y
	_msg_scroll.custom_minimum_size.y = minf(need, room)
	_msg_panel.offset_left = left - screen.x / 2.0
	_msg_panel.offset_right = left + width - screen.x / 2.0
	_msg_panel.offset_top = top
	_msg_panel.offset_bottom = top + 20.0


## A tap closes the message; dragging it scrolls.
func _on_message_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_msg_press = e.position
		elif _msg_press.distance_to(e.position) < 12.0:
			hide_message()


## Page Up / Page Down scroll a long message (2.1.1).
func _unhandled_key_input(e: InputEvent) -> void:
	if not _msg_panel.visible or not e.is_pressed():
		return
	var page := int(_msg_scroll.size.y * 0.8)
	if e.keycode == KEY_PAGEDOWN:
		_msg_scroll.scroll_vertical += page
	elif e.keycode == KEY_PAGEUP:
		_msg_scroll.scroll_vertical -= page


func hide_message() -> void:
	_msg_panel.visible = false


func is_message_visible() -> bool:
	return _msg_panel.visible


func show_errors(lines: PackedStringArray) -> void:
	_errors.text = "Dati di gioco non validi:\n" + "\n".join(lines)
	_errors_panel.visible = true


func fade(alpha: float, seconds: float) -> Signal:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", alpha, 0.0 if A11y.reduce_motion() else seconds)
	return tween.finished


static func _label(font_size: int) -> Label:
	var l := Label.new()
	A11y.set_font(l, font_size)
	l.add_theme_color_override("font_color", A11y.TEXT)
	return l


static func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", A11y.panel_style())
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p
