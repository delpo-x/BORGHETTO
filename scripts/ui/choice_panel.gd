extends CenterContainer
## A short list of choices (D-054): what to order at the bar, what to take
## from the pocket. Big touch targets, keyboard focus on the first choice,
## a "Chiudi" button always last. No time limit (WCAG 2.2.1).

signal chosen(id: String)

const A11y := preload("res://scripts/ui/a11y.gd")
const MapPanelScript := preload("res://scripts/ui/map_panel.gd")

var _title: Label
var _text: Label
var _list: VBoxContainer
var _scroll: ScrollContainer
var _panel: PanelContainer


func _ready() -> void:
	# Full screen and modal: the panel sits in the middle, taps outside
	# do not reach the world.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", A11y.panel_style())
	add_child(panel)
	_panel = panel
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_title = Label.new()
	A11y.set_font(_title, 24)
	_title.add_theme_color_override("font_color", A11y.TEXT_ACCENT)
	_text = Label.new()
	A11y.set_font(_text, 20)
	_text.add_theme_color_override("font_color", A11y.TEXT)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	box.add_child(_title)
	box.add_child(_text)
	box.add_child(_list)
	# Large text (WCAG 1.4.4) can make the title, the text and the list taller
	# than the screen: they scroll together, so every choice can be reached by
	# pointer, touch and keyboard, and keyboard focus scrolls with it.
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(box)
	panel.add_child(_scroll)
	visible = false


## Picture of a choice (D-138): item_<icon>.png, null when there
## is none.
static func icon_of(o: Dictionary) -> Texture2D:
	if o.get("texture") is Texture2D:  # a painting (D-175)
		return o["texture"]
	var path := "res://assets/sprites/furniture/item_%s.png" % str(o.get("icon", ""))
	if str(o.get("icon", "")).begins_with("cloth_"):
		path = "res://assets/sprites/furniture/%s.png" % o["icon"]
	return load(path) if o.get("icon", "") != "" and ResourceLoader.exists(path) else null


## `options` are {id, label, icon optional, texture optional}; a close button ("Chiudi" unless
## `close_label` says otherwise) is added at the end.
func show_choices(title: String, text: String, options: Array, close_label: String = "Chiudi") -> void:
	_title.text = title
	_text.text = text
	_text.visible = text != ""
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	for o: Dictionary in options + [{"id": "", "label": close_label}]:
		var b := Button.new()
		b.text = str(o["label"])
		b.custom_minimum_size = Vector2(0, 56)
		# Long labels wrap inside the panel instead of widening it (1.4.10).
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		A11y.style_button(b, 20)
		b.icon = icon_of(o)
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		MapPanelScript.press_feedback(b)
		var id: String = o["id"]
		b.pressed.connect(func() -> void:
			visible = false
			chosen.emit(id))
		_list.add_child(b)
	var vw := get_viewport_rect().size.x
	_panel.custom_minimum_size = Vector2(minf(vw - 48.0, maxf(420.0, 360.0 * A11y.text_scale())), 0)
	var lines := 1.0
	for o: Dictionary in options:
		lines = maxf(lines, float(str(o["label"]).count("
") + 1))
	var row := float(A11y.font(20)) * 1.4 * lines + 28.0
	var head := float(A11y.font(24) + A11y.font(20)) * 1.5
	var room := get_viewport_rect().size.y - 80.0
	_scroll.custom_minimum_size = Vector2(0, minf(head + row * float(_list.get_child_count()), maxf(60.0, room)))
	visible = true
	_fit.call_deferred()
	# The first time the panel opens, wrapped text has no width yet and looks
	# very tall: measure again once it has been laid out.
	if not get_tree().process_frame.is_connected(_fit):
		get_tree().process_frame.connect(_fit, CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	_focus_first.call_deferred()


## Deferred: the list may have changed again, or closed, in the meantime.
## The panel opens at the top, so the text is read first. Keyboard focus goes
## to the first choice when it is in view; otherwise to the scroll itself, so
## Enter never picks a choice the player cannot see and Tab or the arrows
## bring the choices into view one by one.
func _focus_first() -> void:
	if not is_visible_in_tree() or _list.get_child_count() == 0:
		return
	var first := _list.get_child(0) as Button
	var above := _title.get_combined_minimum_size().y + 10.0
	if _text.visible:
		above += _text.get_combined_minimum_size().y + 10.0
	if above + first.get_combined_minimum_size().y <= _scroll.custom_minimum_size.y:
		_scroll.focus_mode = Control.FOCUS_NONE
		first.grab_focus()
	else:
		_scroll.focus_mode = Control.FOCUS_ALL
		_scroll.grab_focus()
	_scroll.scroll_vertical = 0


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		visible = false
		get_viewport().set_input_as_handled()
		chosen.emit("")


## Once laid out: title, text and list get the room left on screen by the
## panel's border, never more than they need.
func _fit() -> void:
	var vh := get_viewport_rect().size.y
	var border := _panel.get_combined_minimum_size().y - _scroll.custom_minimum_size.y
	var need := (_scroll.get_child(0) as Control).get_combined_minimum_size().y
	_scroll.custom_minimum_size.y = clampf(need, 60.0, maxf(60.0, vh - 32.0 - border))
	_focus_first()
