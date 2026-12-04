extends Control
## Short character creation at the start of a new game (D-035): sex, age and
## looks. Physical abilities by points (GDD "Creazione del personaggio") are
## not here yet. Keyboard, mouse and touch; scrolls at 200% text.

signal created(choice: Dictionary)

const A11y := preload("res://scripts/ui/a11y.gd")
const PlayerProfile := preload("res://scripts/simulation/player_profile.gd")

var _looks: RefCounted
var _choice: Dictionary = PlayerProfile.default_choice()
var _box: VBoxContainer
var _error: Label
var _first: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.85)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var panel := PanelContainer.new()
	var style := A11y.panel_style()
	style.bg_color = Color(A11y.PANEL_BG, 1.0)
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
	margin.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 12)
	scroll.add_child(_box)


## Opens the screen; `looks` is the appearance catalog (appearance.gd).
func open(looks: RefCounted) -> void:
	_looks = looks
	_rebuild()
	visible = true


func _rebuild() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	var f := 1 if _choice["gender"] == "F" else 0
	var title := _text(28, A11y.TEXT_ACCENT)
	title.text = "Chi sei?"
	_box.add_child(title)
	var hint := _text(18, A11y.TEXT)
	hint.text = "Gli abitanti ti vedranno così. Puoi giocare solo un personaggio adulto."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(hint)
	_first = _choices("Sesso", "gender", [["M", "Uomo"], ["F", "Donna"]], true)
	_stepper("Età", "age", PlayerProfile.MIN_AGE, PlayerProfile.MAX_AGE, 1, " anni")
	_choices("Carnagione", "skin", _colors("skin", f))
	_choices("Capelli", "hair", _colors("hair", f))
	_choices("Occhi", "eyes", _colors("eyes", f))
	_stepper("Statura", "height_cm", PlayerProfile.MIN_HEIGHT, PlayerProfile.MAX_HEIGHT, 1, " cm")
	_choices("Corporatura", "build", _pairs(PlayerProfile.BUILD_LABELS))
	if _choice["gender"] == "M":
		_choices("Barba", "beard", [["none", "Rasato"], ["stubble", "Di qualche giorno"], ["short", "Corta"], ["full", "Folta"]])
	else:
		_choices("Seno", "chest", _pairs(PlayerProfile.SIZE_LABELS))
	_choices("Glutei", "hips", _pairs(PlayerProfile.SIZE_LABELS))
	_error = _text(18, A11y.TEXT_ERROR)
	_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_error)
	var start := _button("Inizia", 24)
	start.pressed.connect(_confirm)
	_box.add_child(start)
	if _first != null:
		_first.grab_focus.call_deferred()


func _confirm() -> void:
	var errs := PlayerProfile.validate(_choice, _looks)
	if not errs.is_empty():
		_error.text = "Da sistemare: " + ", ".join(errs) + "."
		return
	visible = false
	created.emit(_choice.duplicate())


## A row of toggle-like buttons; the chosen one shows a check mark, so the
## state reads by shape, not only by colour.
func _choices(heading: String, key: String, options: Array, rebuild: bool = false) -> Control:
	_box.add_child(_heading(heading))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	_box.add_child(row)
	var first: Control = null
	for o: Array in options:
		var picked: bool = str(_choice[key]) == str(o[0])
		var b := _button(("☑ " if picked else "☐ ") + str(o[1]), 18)
		var value: String = o[0]
		b.pressed.connect(func() -> void:
			_choice[key] = value
			if rebuild:
				_rebuild()
			else:
				for other: Button in row.get_children():
					other.text = "☐ " + other.text.substr(2)
				b.text = "☑ " + b.text.substr(2))
		row.add_child(b)
		if first == null:
			first = b
	return first


func _stepper(heading: String, key: String, lo: int, hi: int, step: int, unit: String) -> void:
	_box.add_child(_heading(heading))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var value := _text(22, A11y.TEXT)
	value.custom_minimum_size.x = 120
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.text = "%d%s" % [int(_choice[key]), unit]
	var minus := _button("−", 22)
	minus.tooltip_text = heading + ": meno"
	var plus := _button("+", 22)
	plus.tooltip_text = heading + ": più"
	for pair in [[minus, -step], [plus, step]]:
		var delta: int = pair[1]
		(pair[0] as Button).pressed.connect(func() -> void:
			_choice[key] = clampi(int(_choice[key]) + delta, lo, hi)
			value.text = "%d%s" % [int(_choice[key]), unit])
	row.add_child(minus)
	row.add_child(value)
	row.add_child(plus)
	_box.add_child(row)


func _colors(section: String, f: int) -> Array:
	var out: Array = []
	for id: String in _looks.cat[section]["colors"]:
		var label := str(_looks.cat[section]["colors"][id]["label"][f])
		out.append([id, label.left(1).to_upper() + label.substr(1)])
	return out


static func _pairs(d: Dictionary) -> Array:
	var out: Array = []
	for k: String in d:
		out.append([k, d[k]])
	return out


func _heading(t: String) -> Label:
	var l := _text(20, A11y.TEXT_ACCENT)
	l.text = t
	return l


static func _text(base: int, color: Color) -> Label:
	var l := Label.new()
	A11y.set_font(l, base)
	l.add_theme_color_override("font_color", color)
	return l


static func _button(t: String, base: int) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(0, 48)
	A11y.style_button(b, base)
	return b
