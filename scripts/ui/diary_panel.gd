extends Control
## The diary (D-122): missions, log, people and plans. Full screen; game
## time stands still while it is open. Every page scrolls; keyboard, mouse
## and touch. The world fills the content and answers the signals.

signal closed
signal person_pressed(id: String)
signal dream_pressed
signal plans_changed

const A11y := preload("res://scripts/ui/a11y.gd")
const Diary := preload("res://scripts/social/diary.gd")
const MapPanelScript := preload("res://scripts/ui/map_panel.gd")
const NpcView := preload("res://scripts/npc/npc_view.gd")
const PAGES := [["missions", "Missioni"], ["log", "Resoconto"], ["people", "Persone"], ["plans", "Piani"]]
const SCROLL_STEP := 64

var page := "missions"
var _content: Dictionary = {}
var _tabs: Dictionary = {}
var _scroll: ScrollContainer
var _body: VBoxContainer
var _only_met := false
var _deleting := -1
var _fixing := -1    # D-173: plan whose event is being corrected
var _renaming := -1
var _back_to: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var back := ColorRect.new()
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.color = Color(A11y.PANEL_BG, 1.0)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var panel := PanelContainer.new()
	var style := A11y.panel_style()
	style.bg_color = Color(A11y.PANEL_BG, 1.0)
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
	margin.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var bar := HFlowContainer.new()
	bar.add_theme_constant_override("h_separation", 12)
	bar.add_theme_constant_override("v_separation", 12)
	box.add_child(bar)
	for p: Array in PAGES:
		var b := _button(p[1], func() -> void: show_page(p[0]))
		_tabs[p[0]] = b
		bar.add_child(b)
	bar.add_child(_button("Chiudi", hide_diary))
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	box.add_child(_scroll)
	# Room for the focus ring and the scroll bar.
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 8)
	pad.add_theme_constant_override("margin_right", 20)
	_scroll.add_child(pad)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 10)
	pad.add_child(_body)


## content = {missions: [{title, text}], dream_label, diary, dates: Callable
## (date -> text), people: Diary.people(), person: Callable (id -> person),
## name: Callable (id -> text), looks, project: Callable (plan -> {text,
## action}), project_go: Callable (plan), hint}
func show_diary(content: Dictionary) -> void:
	_content = content
	visible = true
	show_page(page)
	(_tabs[page] as Button).grab_focus()


func hide_diary() -> void:
	if not visible:
		return
	visible = false
	_clear()
	closed.emit()


## Back from a person's card: the focus returns to that person.
func focus_back() -> void:
	if is_instance_valid(_back_to) and _back_to.is_inside_tree():
		_back_to.grab_focus()


func show_page(id: String) -> void:
	page = id
	_idle()
	_scroll.scroll_vertical = 0
	_fill()


func _idle() -> void:
	_deleting = -1
	_fixing = -1
	_renaming = -1


func _clear() -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()


func _fill() -> void:
	_clear()
	for p: Array in PAGES:
		var b: Button = _tabs[p[0]]
		var on: bool = p[0] == page
		# The open page is marked by the arrow as well as the colour.
		b.text = ("▸ " if on else "") + p[1]
		for key in ["font_color", "font_focus_color", "font_hover_color"]:
			b.add_theme_color_override(key, A11y.TEXT_ACCENT if on else A11y.TEXT)
	match page:
		"missions":
			_fill_missions()
		"log":
			_fill_log()
		"people":
			_fill_people()
		"plans":
			_fill_plans()


func _fill_missions() -> void:
	if _content["dream_label"] != "":
		var b := _button(_content["dream_label"], func() -> void: dream_pressed.emit())
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_body.add_child(b)
	for m: Dictionary in _content["missions"]:
		_text(m["title"], 22, A11y.TEXT_ACCENT)
		_text(m["text"], 20)


func _fill_log() -> void:
	var days := Diary.days(_content["diary"])
	if days.is_empty():
		_text("Ancora niente da raccontare. Qui finisce quello che ti succede, giorno per giorno.", 20)
	for d: Dictionary in days:
		_text((_content["dates"] as Callable).call(d["date"]), 22, A11y.TEXT_ACCENT)
		for l: String in d["lines"]:
			_text(l, 20)


func _fill_people() -> void:
	var all: Array = _content["people"]
	var here := all.filter(func(x: Dictionary) -> bool: return not x["gone"])
	var known := here.filter(func(x: Dictionary) -> bool: return x["state"] == "known").size()
	_text("Persone che conosci: %d su %d" % [known, here.size()], 22, A11y.TEXT_ACCENT)
	var t := _button("Mostra tutti" if _only_met else "Mostra solo chi hai incontrato", Callable())
	t.name = "filter"
	t.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	t.pressed.connect(func() -> void:
		_only_met = not _only_met
		_fill()
		_focus_on("filter"))
	_body.add_child(t)
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_body.add_child(grid)
	for x: Dictionary in all:
		if not _only_met or x["state"] != "":
			grid.add_child(_person(x))


func _person(x: Dictionary) -> Button:
	var met: bool = x["state"] != ""
	var b := Button.new()
	b.custom_minimum_size = Vector2(182.0 * A11y.text_scale(), 0)
	A11y.style_button(b, 16)
	b.disabled = not met
	b.focus_mode = Control.FOCUS_ALL if met else Control.FOCUS_NONE
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	b.add_child(col)
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(0, 88)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(pic)
	if met:
		var v: Node2D = NpcView.new()
		v.setup((_content["person"] as Callable).call(x["id"]), _content["looks"])
		v.process_mode = Node.PROCESS_MODE_DISABLED
		v.scale = Vector2(3, 3)
		pic.add_child(v)
		pic.resized.connect(func() -> void: v.position = Vector2(pic.size.x / 2.0, 66.0))
	var lines: Array = ["N. %d" % x["n"], (_content["name"] as Callable).call(x["id"]) if met else "???"]
	if x["state"] == "known":
		lines.append("Non è più in paese" if x["gone"] else "Notizie: %d su %d" % [x["facts"], Diary.FACTS.size()])
	elif met:
		lines.append("Chiedi chi è")
	for i in lines.size():
		var l := _label(lines[i], 18 if i == 1 else 16, A11y.TEXT_ACCENT if i == 1 and met else A11y.TEXT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(l)
	# A button does not grow with its children: follow the column.
	var fit := func() -> void: b.custom_minimum_size.y = col.get_combined_minimum_size().y + 16.0
	col.minimum_size_changed.connect(fit)
	b.pressed.connect(func() -> void:
		_back_to = b
		person_pressed.emit(x["id"]))
	return b


func _fill_plans() -> void:
	var d: Dictionary = _content["diary"]
	if d["plans"].is_empty():
		_text("Scrivi qui i tuoi piani: dai un titolo, aggiungi i passi e spuntali quando li hai fatti.", 20)
	if _content["hint"] != "":
		_text(_content["hint"], 18)
	for i in d["plans"].size():
		var plan: Dictionary = d["plans"][i]
		var steps: Array = plan["steps"]
		_text(plan["title"] + ("" if steps.is_empty() else " (%d su %d)" % [Diary.plan_done(plan), steps.size()]), 22, A11y.TEXT_ACCENT)
		var pr: Dictionary = (_content["project"] as Callable).call(plan)
		if pr["state"] != "":
			_text(pr["state"], 18)
		if pr["text"] != "":
			_text(pr["text"], 20)
		if pr["action"] != "" and _fixing != i:
			var go := _button(pr["action"], Callable())
			go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			go.name = "go_%d" % i
			go.pressed.connect(func() -> void:
				(_content["project_go"] as Callable).call(plan)
				_changed("")
				# Not a text field: on a phone it would open the keyboard.
				(_tabs["plans"] as Button).grab_focus())
			_body.add_child(go)
		if pr["fix"] != "":
			if _fixing == i:
				_fill_fix(plan, i, pr["loses"])
			else:
				_small("fix_%d" % i, pr["fix"], func() -> void: _open("_fixing", i, "keep_%d" % i))
		if _renaming == i:
			_entry("title_%d" % i, "Titolo del piano", "Salva titolo", func(t: String) -> bool: return Diary.rename(plan, t), plan["title"], "rename_%d" % i)
			_small("rename_%d" % i, "Lascia il titolo com'è", func() -> void: _open("", i, "rename_%d" % i))
		else:
			_small("rename_%d" % i, "Cambia titolo", func() -> void: _open("_renaming", i, "title_%d" % i))
		for k in steps.size():
			var s: Dictionary = steps[k]
			var b := _button("%s: %s" % ["Fatto" if s["done"] else "Da fare", s["text"]], Callable())
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.name = "step_%d_%d" % [i, k]
			b.pressed.connect(func() -> void:
				s["done"] = not s["done"]
				_changed("step_%d_%d" % [i, k]))
			_body.add_child(b)
		if steps.size() < Diary.MAX_STEPS:
			_entry("new_%d" % i, "Nuovo passo", "Aggiungi passo", func(t: String) -> bool: return Diary.add_step(d, i, t))
		# Two presses to delete, so a slip costs nothing.
		if _deleting == i:
			if pr["loses"] != "":
				_text("Attenzione. " + pr["loses"], 20, A11y.TEXT_ACCENT)
			_small("nodel_%d" % i, "Non cancellare", func() -> void: _open("", i, "del_%d" % i))
		var del := _button("Conferma: cancella \"%s\"" % plan["title"] if _deleting == i else "Cancella piano", Callable())
		if _deleting == i:
			del.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		else:
			del.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		del.name = "del_%d" % i
		del.pressed.connect(func() -> void:
			if _deleting == i:
				d["plans"].remove_at(i)
				_changed("new_plan")
			else:
				_open("_deleting", i, "nodel_%d" % i if pr["loses"] != "" else "del_%d" % i))
		_body.add_child(del)
		_body.add_child(HSeparator.new())
	if d["plans"].size() < Diary.MAX_PLANS:
		_entry("new_plan", "Titolo del nuovo piano", "Aggiungi piano", func(t: String) -> bool: return Diary.add_plan(d, t))
	else:
		_text("Hai già %d piani: cancellane uno per farne un altro." % Diary.MAX_PLANS, 20)


## The events a plan can be about, or just a note. The title stays.
func _fill_fix(plan: Dictionary, i: int, loses: String) -> void:
	_text("Cosa vuoi fare davvero? Il testo che hai scritto resta.", 20)
	if loses != "":
		_text("Attenzione: se cambi evento, ricominci. " + loses, 20, A11y.TEXT_ACCENT)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 12)
	_body.add_child(flow)
	var options: Array = [["", "Lascia com'è"], ["note", "È solo un appunto"]]
	for k: Dictionary in _content["kinds"]:
		options.append([k["id"], k["label"]])
	for o: Array in options:
		var b := _button(o[1], func() -> void:
			if o[0] == "":
				_open("", i, "fix_%d" % i)
			elif (_content["project_choose"] as Callable).call(plan, o[0]):
				_changed("fix_%d" % i))
		b.name = "keep_%d" % i if o[0] == "" else "kind_%d_%s" % [i, o[0]]
		flow.add_child(b)


## Opens one of the questions under plan `i` ("" closes them all).
func _open(which: String, i: int, focus: String) -> void:
	_idle()
	if which != "":
		set(which, i)
	_fill()
	_focus_on(focus)


func _small(id: String, label: String, on_press: Callable) -> void:
	var b := _button(label, on_press)
	b.name = id
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_body.add_child(b)


## A labelled text field with its button. `add` gets the text.
func _entry(id: String, label: String, verb: String, add: Callable, now := "", after := "") -> void:
	_text(label, 18)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_body.add_child(row)
	var f := LineEdit.new()
	f.name = id
	f.text = now
	f.max_length = Diary.MAX_TEXT
	f.custom_minimum_size = Vector2(0, 56)
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	A11y.set_font(f, 20)
	f.add_theme_color_override("font_color", A11y.TEXT)
	var s := StyleBoxFlat.new()
	s.bg_color = A11y.BUTTON_BG
	s.border_color = A11y.BUTTON_BORDER
	s.set_border_width_all(2)
	s.set_corner_radius_all(8)
	s.set_content_margin_all(10)
	f.add_theme_stylebox_override("normal", s)
	var ring: StyleBoxFlat = s.duplicate()
	ring.border_color = A11y.FOCUS_RING
	ring.set_border_width_all(4)
	f.add_theme_stylebox_override("focus", ring)
	var go := func(_t: String = "") -> void:
		if add.call(f.text):
			_changed(id if after == "" else after)
		else:
			f.grab_focus()
	f.text_submitted.connect(go)
	row.add_child(f)
	row.add_child(_button(verb, go))


func _changed(focus: String) -> void:
	plans_changed.emit()
	_idle()
	_fill()
	_focus_on(focus)


func _focus_on(id: String) -> void:
	var c := (_body.find_child(id, true, false) if id != "" else null) as Control
	if c != null:
		c.grab_focus.call_deferred()


## The log scrolls with the arrows, every page with Page Up and Down.
func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.is_pressed():
		return
	var owner_now := get_viewport().gui_get_focus_owner()
	if owner_now == null or not is_ancestor_of(owner_now):
		return
	var step := 0
	if event.keycode == KEY_PAGEDOWN:
		step = int(_scroll.size.y)
	elif event.keycode == KEY_PAGEUP:
		step = -int(_scroll.size.y)
	elif page == "log" and event.keycode == KEY_DOWN:
		step = SCROLL_STEP
	elif page == "log" and event.keycode == KEY_UP:
		step = -SCROLL_STEP
	if step != 0:
		_scroll.scroll_vertical += step
		get_viewport().set_input_as_handled()


func _text(text: String, size: int, color: Color = A11y.TEXT) -> void:
	_body.add_child(_label(text, size, color))


static func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	A11y.set_font(l, size)
	l.add_theme_color_override("font_color", color)
	return l


static func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 56)
	A11y.style_button(b, 20)
	MapPanelScript.press_feedback(b)
	if action.is_valid():
		b.pressed.connect(action)
	return b
