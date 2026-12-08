extends Control
## In-game settings (docs/ACCESSIBILITY.md): text size, reduced motion and
## how long a played day lasts in town (D-062).
## Opened from the HUD "Impostazioni" button; Esc or "Chiudi" closes it.
## Every change is applied at once and saved to user://config.json.
## Fully usable by keyboard (Tab / arrows / Enter) and by touch.

signal closed
## Emitted after a setting changed, so the HUD can re-apply font sizes.
signal changed
signal new_game_pressed

const A11y := preload("res://scripts/ui/a11y.gd")
const Calendar := preload("res://scripts/simulation/calendar.gd")
const NEW_GAME := "Ricomincia da capo"
const NEW_GAME_SURE := "Sicuro? Premi ancora"
const HELP := """Muoviti: WASD, frecce o joystick. Interagisci: E, Spazio o il pulsante grande.
Mappa M, diario J, attacca F. Rotellina o due dita: zoom.
Lavoro e soldi: bacheca del Municipio. Letto: dalle 21, a casa tua.
Dalla tasca: vestiti, armi, il tuo gruppo, la tua idea per il paese.
La partita si salva da sola."""
const SCALE_MIN := 1.0
const SCALE_MAX := 2.0
const SCALE_STEP := 0.25

var _scale_value: Label
var _smaller: Button
var _bigger: Button
var _motion: Button
var _sound: Button
var _span_value: Label
var _shorter: Button
var _longer: Button
var _close: Button
var _new_game: Button
var _help: Label
var _scroll: ScrollContainer
var _box: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	var style := A11y.panel_style()
	style.bg_color = Color(A11y.PANEL_BG, 1.0)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	# With big text the panel can be taller than the screen: it scrolls (D-062).
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	panel.add_child(_scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	_scroll.add_child(box)
	_box = box

	var title := _text(28, A11y.TEXT_ACCENT)
	title.text = "Impostazioni"
	box.add_child(title)

	box.add_child(_heading("Dimensione del testo"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_smaller = _button("A−", 24)
	_smaller.tooltip_text = "Testo più piccolo"
	_smaller.pressed.connect(func() -> void: _set_scale(step_scale(A11y.text_scale(), -1)))
	row.add_child(_smaller)
	_scale_value = _text(24, A11y.TEXT)
	_scale_value.custom_minimum_size.x = 96
	_scale_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_scale_value)
	_bigger = _button("A+", 24)
	_bigger.tooltip_text = "Testo più grande"
	_bigger.pressed.connect(func() -> void: _set_scale(step_scale(A11y.text_scale(), 1)))
	row.add_child(_bigger)
	box.add_child(row)

	box.add_child(_heading("Animazioni ridotte"))
	_motion = _button("", 22)
	_motion.toggle_mode = true
	_motion.toggled.connect(_set_motion)
	box.add_child(_motion)
	var hint := _text(16, A11y.TEXT)
	hint.text = "Toglie dissolvenze, ingrandimenti e pulsazioni."
	box.add_child(hint)

	box.add_child(_heading("Musica degli strumenti"))
	_sound = _button("", 22)
	_sound.toggle_mode = true
	_sound.toggled.connect(func(on: bool) -> void:
		Config.set_user("ui.sound", on)
		_after_change())
	box.add_child(_sound)

	box.add_child(_heading("Una giornata di gioco vale"))
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 12)
	_shorter = _button("−", 24)
	_shorter.tooltip_text = "Giornata più breve"
	_shorter.pressed.connect(func() -> void: _set_span(-1))
	srow.add_child(_shorter)
	_span_value = _text(24, A11y.TEXT)
	_span_value.custom_minimum_size.x = 180
	_span_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	srow.add_child(_span_value)
	_longer = _button("+", 24)
	_longer.tooltip_text = "Giornata più lunga"
	_longer.pressed.connect(func() -> void: _set_span(1))
	srow.add_child(_longer)
	box.add_child(srow)
	var shint := _text(16, A11y.TEXT)
	shint.text = "Quanto tempo passa in paese per ogni giornata giocata.\nVale dal prossimo risveglio."
	box.add_child(shint)

	box.add_child(_heading("Come si gioca"))
	_help = _text(16, A11y.TEXT)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help.text = HELP
	box.add_child(_help)

	box.add_child(_heading("Nuova partita"))
	_new_game = _button(NEW_GAME, 22)
	_new_game.pressed.connect(_on_new_game)
	box.add_child(_new_game)

	_close = _button("Chiudi", 24)
	_close.pressed.connect(hide_settings)
	box.add_child(_close)
	_refresh()


## Next text scale one step up (dir 1) or down (dir -1), inside 100–200%.
static func step_scale(current: float, dir: int) -> float:
	var steps := roundi((current - SCALE_MIN) / SCALE_STEP) + dir
	return clampf(SCALE_MIN + steps * SCALE_STEP, SCALE_MIN, SCALE_MAX)


## Two presses: the first only asks.
func _on_new_game() -> void:
	if _new_game.text != NEW_GAME_SURE:
		_new_game.text = NEW_GAME_SURE
		return
	hide_settings()
	new_game_pressed.emit()


func show_settings() -> void:
	_new_game.text = NEW_GAME
	_refresh()
	visible = true
	_fit.call_deferred()
	if _smaller.disabled:
		_bigger.grab_focus()
	else:
		_smaller.grab_focus()


## The scroll area takes the content's size, up to the screen's height.
func _fit() -> void:
	_help.custom_minimum_size.x = minf(get_viewport_rect().size.x - 120.0, 480.0 * A11y.text_scale())
	var need := _box.get_combined_minimum_size()
	_scroll.custom_minimum_size = Vector2(need.x + 12.0, minf(need.y, get_viewport_rect().size.y - 96.0))


func hide_settings() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _set_scale(value: float) -> void:
	Config.set_user("ui.text_scale", value)
	_after_change()


func _set_motion(on: bool) -> void:
	if on == A11y.reduce_motion():
		return
	Config.set_user("ui.reduce_motion", on)
	_after_change()


static func current_span() -> int:
	return Calendar.clean_span(Config.get_int("time.days_per_played_day", 7))


func _set_span(dir: int) -> void:
	var i := clampi(Calendar.SPANS.find(current_span()) + dir, 0, Calendar.SPANS.size() - 1)
	Config.set_user("time.days_per_played_day", int(Calendar.SPANS[i]))
	_after_change()


func _after_change() -> void:
	_refresh()
	if visible:
		_fit.call_deferred()
	changed.emit()


func _refresh() -> void:
	if _scale_value == null:
		return
	var s := A11y.text_scale()
	_scale_value.text = "%d%%" % roundi(s * 100.0)
	_smaller.disabled = s <= SCALE_MIN
	_bigger.disabled = s >= SCALE_MAX
	_motion.set_pressed_no_signal(A11y.reduce_motion())
	_sound.set_pressed_no_signal(Config.get_bool("ui.sound", true))
	_sound.text = "Sì" if _sound.button_pressed else "No"
	_motion.text = "Sì" if _motion.button_pressed else "No"
	var sp := current_span()
	_span_value.text = str(Calendar.SPAN_LABELS[sp])
	_shorter.disabled = sp == Calendar.SPANS[0]
	_longer.disabled = sp == Calendar.SPANS[Calendar.SPANS.size() - 1]
	# Keep focus usable when the focused button just became disabled.
	if _smaller.disabled and _smaller.has_focus():
		_bigger.grab_focus()
	elif _bigger.disabled and _bigger.has_focus():
		_smaller.grab_focus()


func _heading(t: String) -> Label:
	var l := _text(20, A11y.TEXT)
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
	b.custom_minimum_size = Vector2(96, 56)
	A11y.style_button(b, base)
	return b
