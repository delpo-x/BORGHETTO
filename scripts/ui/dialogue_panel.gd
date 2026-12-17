extends Control
## Dialogue channel (GDD §18.9): the player speaks aloud to a villager who
## is present. A banner names the channel, so it is never mistaken for an
## intention or a phone call. The player writes a line or picks a topic;
## the world answers through add_line(). Keyboard: Tab moves between the
## text box and the buttons, Enter sends, Esc closes. Usable by touch.

signal line_sent(topic: String, text: String)
signal card_requested
signal closed
## A social operation composed from the menu (GDD §18.5): verb, the person
## it is about, and the levers the player picked.
signal action_requested(op: String, target_id: String, levers: Array)
## A courtship step (D-035) towards the villager in the dialogue.
signal courtship_requested(action: String)

const A11y := preload("res://scripts/ui/a11y.gd")
const MAX_LINES := 40

var _title: Label
var _log: VBoxContainer
var _scroll: ScrollContainer
var _input: LineEdit
var _topics: HFlowContainer
var _send: Button
var _whisper: Button
var _hearers: Label
var _channel: Label
var npc_id := ""
var _actions_btn: Button
var _composer: VBoxContainer
var _op: OptionButton
var _target: OptionButton
var _levers: HFlowContainer
var _do: Button
var _composer_ops: Array = []
var _composer_targets: Array = []
var _shown_targets: Array = []  # those the chosen operation allows
var _court_head: Label
var _composer_scroll: ScrollContainer
var _court: HFlowContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	# Bottom panel: the villager and the player stay visible above it.
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 24
	panel.offset_right = -24
	panel.offset_bottom = -16
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var style := A11y.panel_style()
	style.bg_color = Color(A11y.PANEL_BG, 1.0)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	_channel = _text(18, A11y.TEXT_ACCENT)
	var channel := _channel
	channel.text = "DIALOGO · parli a voce"
	head.add_child(channel)
	_title = _text(22, A11y.TEXT)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Long names at 200% text wrap instead of pushing the buttons off screen.
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.custom_minimum_size = Vector2(80, 0)
	head.add_child(_title)
	_actions_btn = _button("Azioni", 20)
	_actions_btn.pressed.connect(_open_composer)
	head.add_child(_actions_btn)
	var card := _button("Scheda", 20)
	card.pressed.connect(func() -> void: card_requested.emit())
	head.add_child(card)
	var close := _button("Chiudi", 20)
	close.pressed.connect(hide_dialogue)
	head.add_child(close)
	box.add_child(head)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size = Vector2(0, 150)
	_log = VBoxContainer.new()
	_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_log)
	box.add_child(_scroll)

	_build_composer(box)

	_topics = HFlowContainer.new()
	_topics.add_theme_constant_override("h_separation", 8)
	_topics.add_theme_constant_override("v_separation", 8)
	box.add_child(_topics)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_input = LineEdit.new()
	_input.placeholder_text = "Scrivi cosa dici…"
	_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input.custom_minimum_size = Vector2(0, 52)
	_input.max_length = 200
	A11y.set_font(_input, 20)
	_input.add_theme_color_override("font_color", A11y.TEXT)
	_input.add_theme_color_override("font_placeholder_color", Color("#c8c8c8"))
	var field := StyleBoxFlat.new()
	field.bg_color = A11y.BUTTON_BG
	field.border_color = A11y.BUTTON_BORDER
	field.set_border_width_all(2)
	field.set_corner_radius_all(8)
	field.set_content_margin_all(10)
	_input.add_theme_stylebox_override("normal", field)
	var ring := field.duplicate()
	ring.border_color = A11y.FOCUS_RING
	ring.set_border_width_all(4)
	_input.add_theme_stylebox_override("focus", ring)
	_input.text_submitted.connect(func(_t: String) -> void: _submit())
	row.add_child(_input)
	# Whisper toggle (D-029): only who is within 1 m hears.
	_whisper = _button("☐ Sussurra", 18)
	_whisper.toggle_mode = true
	_whisper.tooltip_text = "Sussurrando ti sente solo chi è entro 1 metro"
	_whisper.toggled.connect(func(on: bool) -> void:
		_whisper.text = ("☑" if on else "☐") + " Sussurra"
		_channel.text = "DIALOGO · sussurri" if on else "DIALOGO · parli a voce")
	row.add_child(_whisper)
	_send = _button("Di'", 20)
	_send.pressed.connect(_submit)
	row.add_child(_send)
	_hearers = _text(16, A11y.TEXT)
	_hearers.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_hearers)
	box.add_child(row)


## Opens the dialogue with a villager; `topics` are {id, label} entries.
func show_dialogue(id: String, title: String, topics: Array) -> void:
	npc_id = id
	set_title(title)
	for c in _log.get_children():
		_log.remove_child(c)
		c.queue_free()
	for c in _topics.get_children():
		_topics.remove_child(c)
		c.queue_free()
	for t: Dictionary in topics:
		if t["id"] == "other":
			continue  # needs a name: the player writes it
		var b := _button(str(t["label"]), 18)
		var topic_id: String = t["id"]
		var label: String = t["label"]
		b.pressed.connect(func() -> void: line_sent.emit(topic_id, label))
		_topics.add_child(b)
	visible = true
	_close_composer()
	_input.text = ""
	_focus_input()


## Fills the composer: `ops` and `targets` are {id, label}; a target with
## `gone` (dead or away) can only be told about (D-186); `levers` are
## {id, label} (true facts the player can use, plus the lie as the last).
func set_actions(ops: Array, targets: Array, levers: Array) -> void:
	_composer_ops = ops
	_composer_targets = targets
	_op.clear()
	for o: Dictionary in ops:
		_op.add_item(str(o["label"]))
	_shown_targets = []  # a new list starts from its first name
	_fill_targets()
	for c in _levers.get_children():
		_levers.remove_child(c)
		c.queue_free()
	for l: Dictionary in levers:
		# A bordered toggle with a check mark: the state shows by shape, not
		# only by colour, and the boundary keeps 3:1 contrast (1.4.1, 1.4.11).
		var label := str(l["label"])
		var cb := _button("☐  " + label, 18)
		cb.toggle_mode = true
		cb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		cb.custom_minimum_size = Vector2(0, 44)
		cb.set_meta("lever", l["id"])
		cb.toggled.connect(func(on: bool) -> void: cb.text = ("☑  " if on else "☐  ") + label)
		_levers.add_child(cb)


## The people the chosen operation allows; the one picked stays picked.
func _fill_targets(_index := 0) -> void:
	var was := str(_shown_targets[_target.selected]["id"]) if _target.selected >= 0 and _target.selected < _shown_targets.size() else ""
	var telling: bool = _op.selected >= 0 and _composer_ops[_op.selected]["id"] == "inform"
	_shown_targets = _composer_targets.filter(func(t: Dictionary) -> bool: return telling or not t.get("gone", false))
	_target.clear()
	for t: Dictionary in _shown_targets:
		_target.add_item(str(t["label"]))
		if t["id"] == was:
			_target.select(_target.item_count - 1)
	_do.disabled = _shown_targets.is_empty()


## Courtship steps available now ({id, label}) and the current stage.
func set_courtship(actions: Array, stage_label: String) -> void:
	for c in _court.get_children():
		_court.remove_child(c)
		c.queue_free()
	_court_head.visible = not actions.is_empty()
	_court.visible = not actions.is_empty()
	_court_head.text = "Corteggiamento · " + ("nessuna relazione" if stage_label in ["", "nessuna"] else stage_label)
	for a: Dictionary in actions:
		var b := _button(str(a["label"]), 18)
		var id: String = a["id"]
		b.pressed.connect(func() -> void:
			_close_composer()
			courtship_requested.emit(id))
		_court.add_child(b)


func open_composer() -> void:
	_open_composer()


func close_composer() -> void:
	_close_composer()


func composer_open() -> bool:
	return _composer_scroll.visible


func set_title(title: String) -> void:
	_title.text = title


## One line of the conversation; `speaker` is shown before the text.
func add_line(speaker: String, text: String, is_player: bool) -> void:
	var l := _text(20, A11y.TEXT_ACCENT if is_player else A11y.TEXT)
	l.text = "%s: %s" % [speaker, text]
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log.add_child(l)
	while _log.get_child_count() > MAX_LINES:
		var old := _log.get_child(0)
		_log.remove_child(old)
		old.queue_free()
	await get_tree().process_frame
	_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


## Rewrites the text of `label` (from last_line()) if it is still shown.
func set_line_text(label: Label, speaker: String, text: String) -> bool:
	if not is_instance_valid(label) or label.get_parent() != _log:
		return false
	label.text = "%s: %s" % [speaker, text]
	return true


## The newest line's label, or null.
func last_line() -> Label:
	return _log.get_child(_log.get_child_count() - 1) as Label if _log.get_child_count() > 0 else null


## True while the whisper toggle is on.
func whispering() -> bool:
	return _whisper.button_pressed


## Who else can hear: `names` are the people within earshot (D-029).
func set_hearers(names: PackedStringArray, whisper: bool) -> void:
	if names.is_empty():
		_hearers.text = "Sussurri: non ti sente nessun altro." if whisper else "Non ti sente nessun altro."
	else:
		_hearers.text = "%s anche: %s." % ["Ti sentono" if not whisper else "Pur sussurrando ti sentono", ", ".join(names)]


func lines() -> PackedStringArray:
	var out := PackedStringArray()
	for l: Label in _log.get_children():
		out.append(l.text)
	return out


func hide_dialogue() -> void:
	if not visible:
		return
	visible = false
	npc_id = ""
	closed.emit()


func _build_composer(box: VBoxContainer) -> void:
	# Fixed-height scroll area: at 200% text the composer would otherwise
	# push the dialogue header off the top of the screen.
	_composer_scroll = ScrollContainer.new()
	_composer_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_composer_scroll.custom_minimum_size = Vector2(0, 300)
	_composer_scroll.visible = false
	box.add_child(_composer_scroll)
	_composer = VBoxContainer.new()
	_composer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_composer.add_theme_constant_override("separation", 6)
	_composer_scroll.add_child(_composer)
	# Courtship (D-035): the steps open with this villager, one button each.
	_court_head = _text(18, A11y.TEXT_ACCENT)
	_court_head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_composer.add_child(_court_head)
	_court = HFlowContainer.new()
	_court.add_theme_constant_override("h_separation", 8)
	_court.add_theme_constant_override("v_separation", 6)
	_composer.add_child(_court)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_op = _option()
	_op.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_op.tooltip_text = "Cosa chiedi"
	_op.item_selected.connect(_fill_targets)
	row.add_child(_op)
	_target = _option()
	_target.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_target.tooltip_text = "Di chi parli"
	row.add_child(_target)
	_composer.add_child(row)
	var hint := _text(16, A11y.TEXT_ACCENT)
	hint.text = "Leve: contano solo i fatti veri che sai di questa persona."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_composer.add_child(hint)
	# Levers wrap side by side, so large text still fits on screen.
	_levers = HFlowContainer.new()
	_levers.add_theme_constant_override("h_separation", 8)
	_levers.add_theme_constant_override("v_separation", 6)
	_composer.add_child(_levers)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	_do = _button("Fai", 20)
	_do.pressed.connect(_send_action)
	buttons.add_child(_do)
	var cancel := _button("Annulla", 20)
	cancel.pressed.connect(_close_composer)
	buttons.add_child(cancel)
	_composer.add_child(buttons)


func _open_composer() -> void:
	# The log hides while composing, so the panel fits at 200% text.
	_composer_scroll.visible = true
	_composer_scroll.scroll_vertical = 0
	_hearers.visible = false
	_topics.visible = false
	_scroll.visible = false
	_op.grab_focus()


func _close_composer() -> void:
	_composer_scroll.visible = false
	_hearers.visible = true
	_topics.visible = true
	_scroll.visible = true
	if visible:
		_focus_input()


func _send_action() -> void:
	if _op.selected < 0 or _target.selected < 0:
		return
	var picked: Array = []
	for cb: Button in _levers.get_children():
		if cb.button_pressed:
			picked.append(cb.get_meta("lever"))
	var op: String = _composer_ops[_op.selected]["id"]
	var target: String = _shown_targets[_target.selected]["id"]
	_close_composer()
	action_requested.emit(op, target, picked)


static func _option() -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_ALL
	o.custom_minimum_size = Vector2(0, 48)
	o.fit_to_longest_item = false
	o.clip_text = true
	A11y.style_button(o, 18)
	return o


func _submit() -> void:
	var t := _input.text.strip_edges()
	if t.is_empty():
		return
	_input.text = ""
	line_sent.emit("", t)
	_focus_input()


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


## On a phone the focus would open the keyboard over the dialogue: there the
## player taps the field to write.
func _focus_input() -> void:
	if not OS.has_feature("mobile"):
		_input.grab_focus()
