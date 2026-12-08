extends CenterContainer
## A small challenge at work (D-158): "timing" (press when the mark is in the
## green), "sequence" (press the directions shown) or "effort" (press quickly).
## Keyboard and touch. "Con calma" skips it without gain or loss (WCAG 2.2.1).

signal done(kind: String)

const A11y := preload("res://scripts/ui/a11y.gd")
const ROUNDS := 4
const ARROWS := ["left", "up", "down", "right"]
const SIGNS := {"left": "Sinistra", "up": "Su", "down": "Giù", "right": "Destra"}
const HELP := {"timing": "Premi quando il segno è nella zona verde.", "sequence": "Premi le direzioni nell'ordine.", "effort": "Premi più volte, in fretta."}
const EFFORT := 15
const EFFORT_SECONDS := 6.0
const SEQUENCE_SECONDS := 12.0
const ZONE := 0.13
const GREEN := Color("#2f7d4f")
const DARK := Color("#2b2f3a")

var mode := ""
var hits := 0
var errors := 0
var round_no := 0
var time := 0.0
var zone := 0.5
var steps: Array = []
var _title: Label
var _text: Label
var _board: Control
var _main: Button
var _pad: HBoxContainer
var _icon: Texture2D
var _kick := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", A11y.panel_style())
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	_title = Label.new()
	A11y.set_font(_title, 24)
	_title.add_theme_color_override("font_color", A11y.TEXT_ACCENT)
	box.add_child(_title)
	_text = Label.new()
	A11y.set_font(_text, 20)
	_text.add_theme_color_override("font_color", A11y.TEXT)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(460, 0)
	box.add_child(_text)
	_board = Control.new()
	_board.custom_minimum_size = Vector2(460, 130)
	_board.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_board.draw.connect(_draw_board)
	box.add_child(_board)
	_main = _button("Adesso!", press)
	box.add_child(_main)
	_pad = HBoxContainer.new()
	box.add_child(_pad)
	for a: String in ARROWS:
		var b := _button(SIGNS[a], arrow.bind(a))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		_pad.add_child(b)
	box.add_child(_button("Con calma: niente fretta, niente merito", _finish.bind("calm")))
	visible = false


func _button(label: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(0, 56)
	A11y.style_button(b, 20)
	b.pressed.connect(on_press)
	return b


func start(new_mode: String, title: String, text: String, icon: String, seed: int) -> void:
	mode = new_mode
	hits = 0
	errors = 0
	round_no = 0
	time = 0.0
	_kick = 0.0
	zone = 0.25 + float(seed % 50) / 100.0
	steps.clear()
	for i in 5:
		steps.append(ARROWS[absi(hash([seed, i])) % 4])
	var path := "res://assets/sprites/furniture/item_%s.png" % icon
	_icon = load(path) if ResourceLoader.exists(path) else null
	_title.text = title
	_text.text = text + "\n" + HELP[mode]
	_main.visible = mode != "sequence"
	_pad.visible = mode == "sequence"
	visible = true
	if _main.visible:
		_main.grab_focus()
	elif get_viewport().gui_get_focus_owner() != null:
		get_viewport().gui_get_focus_owner().release_focus()


## Where the mark is, 0..1.
func mark() -> float:
	return pingpong(time * 0.6, 1.0)


func press() -> void:
	if not visible:
		return
	_kick = 1.0
	if mode == "effort":
		hits += 1
		if hits >= EFFORT:
			_finish("good")
	elif mode == "timing":
		if absf(mark() - zone) <= ZONE:
			hits += 1
		_next_round()


func arrow(a: String) -> void:
	if not visible or mode != "sequence":
		return
	_kick = 1.0
	if a == steps[hits]:
		hits += 1
	else:
		errors += 1
	if hits >= steps.size():
		_finish("good" if errors <= 1 else "sloppy")


func _next_round() -> void:
	round_no += 1
	time = 0.0
	zone = 0.25 + float(absi(hash([zone, round_no])) % 60) / 100.0
	if round_no >= ROUNDS:
		_finish("good" if hits >= ROUNDS - 1 else ("sloppy" if hits > 0 else "bad"))


func _process(delta: float) -> void:
	if not visible:
		return
	time += delta
	_kick = maxf(0.0, _kick - delta * 5.0)
	_board.queue_redraw()
	if mode == "timing" and time > 6.0:
		_next_round()
	elif mode == "effort" and time > EFFORT_SECONDS:
		_finish("sloppy" if hits * 2 >= EFFORT else "bad")
	elif mode == "sequence" and time > SEQUENCE_SECONDS:
		_finish("sloppy" if hits >= 3 else "bad")


func _input(event: InputEvent) -> void:
	if not visible or event.is_echo():
		return
	if event.is_action_pressed("ui_cancel"):
		_finish("calm")
	elif mode == "sequence":
		var hit := ""
		for a: String in ARROWS:
			if event.is_action_pressed("ui_" + a) or (InputMap.has_action("move_" + a) and event.is_action_pressed("move_" + a)):
				hit = a
		if hit == "":
			return
		arrow(hit)
	elif event.is_action_pressed("interact") and not event.is_action("ui_accept"):
		press()  # ui_accept already presses the focused button
	else:
		return
	get_viewport().set_input_as_handled()


func _finish(kind: String) -> void:
	if visible:
		visible = false
		done.emit(kind)


func _draw_board() -> void:
	var w := _board.size.x
	var kick := 0.0 if A11y.reduce_motion() else sin(_kick * PI)
	if _icon != null:
		var s := _icon.get_size() * minf(64.0 / _icon.get_height(), 100.0 / _icon.get_width())
		_board.draw_set_transform(Vector2(w / 2.0, 44.0 - kick * 14.0), kick * -0.6)
		_board.draw_texture_rect(_icon, Rect2(-s / 2.0, s), false)
		_board.draw_set_transform(Vector2.ZERO)
	var bar := Rect2(10, 92, w - 20, 24)
	if mode == "sequence":
		var font := _board.get_theme_default_font()
		var cell := bar.size.x / steps.size()
		for i in steps.size():
			var x := bar.position.x + i * cell
			_board.draw_rect(Rect2(x + 2, 86, cell - 4, 36), GREEN if i < hits else (Color("#8a5a00") if i == hits else DARK))
			_board.draw_string(font, Vector2(x, 111), SIGNS[steps[i]], HORIZONTAL_ALIGNMENT_CENTER, cell, 18, Color.WHITE)
		return
	_board.draw_rect(bar, DARK)
	if mode == "timing":
		_board.draw_rect(Rect2(bar.position.x + (zone - ZONE) * bar.size.x, 92, 2.0 * ZONE * bar.size.x, 24), GREEN)
		_board.draw_rect(Rect2(bar.position.x + mark() * bar.size.x - 3, 86, 6, 36), Color.WHITE)
	else:
		_board.draw_rect(Rect2(bar.position, Vector2(bar.size.x * hits / EFFORT, 24)), GREEN)
