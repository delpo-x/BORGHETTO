extends Control
## Villager card (GDD §3.2, §4.3), opened from the dialogue. Shows only
## what the player has learned by talking (name, occupation, family, home);
## the age is a guess by sight. With game.debug_mode it shows everything,
## plus the internal values (personality, physical and social abilities)
## under a heading that says so: they are hidden in a normal game. Esc or "Chiudi" closes it; usable by keyboard and touch.

signal closed

const A11y := preload("res://scripts/ui/a11y.gd")
const Routine := preload("res://scripts/npc/routine.gd")
const Kinship := preload("res://scripts/simulation/kinship.gd")

const STATUS := {
	"child": ["Bambino", "Bambina"], "student": ["Studente", "Studentessa"],
	"retired": ["Pensionato", "Pensionata"], "homemaker": ["Casalingo", "Casalinga"],
	"unemployed": ["In cerca di lavoro", "In cerca di lavoro"],
	"commuter": ["Lavora fuori paese", "Lavora fuori paese"],
}

var _title: Label
var _body: VBoxContainer
var _close: Button
var _scroll: ScrollContainer
const SCROLL_STEP := 48
var shown_id := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(center)

	var panel := PanelContainer.new()
	var style := A11y.panel_style()
	style.bg_color = Color(A11y.PANEL_BG, 1.0)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	_title = _text(28, A11y.TEXT_ACCENT)
	box.add_child(_title)
	# Large text can make the card taller than the screen: it scrolls.
	var scroll := ScrollContainer.new()
	_scroll = scroll
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 360)
	box.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 6)
	scroll.add_child(_body)
	_close = Button.new()
	_close.text = "Chiudi"
	_close.focus_mode = Control.FOCUS_ALL
	_close.custom_minimum_size = Vector2(96, 56)
	A11y.style_button(_close, 24)
	_close.pressed.connect(hide_card)
	box.add_child(_close)


## Sections of the card as [heading, text] pairs. Pure, for tests.
## `gen` is a loaded population generator (catalogs); `people_by_id` maps
## ids to people; `home_title` names the home; `internal` adds hidden values.
## `known` lists what the player learned ("name", "job", "family", "home").
static func describe(p: Dictionary, people_by_id: Dictionary, gen: RefCounted, home_title: String,
		internal: bool, known: PackedStringArray = PackedStringArray(["name", "job", "family", "home"])) -> Array:
	var f := 1 if p["gender"] == "F" else 0
	var out: Array = []
	var age := int(p["age"])
	var all := internal
	var gone: bool = p.get("deceased", false)  # D-186: dead, or away
	if gone:
		var years := "meno di un anno" if age == 0 else ("1 anno" if age == 1 else "%d anni" % age)
		out.append(["Stato", "Non vive più in paese." if p.get("moved_away", false) else ("È morta a %s." if f == 1 else "È morto a %s.") % years])
	elif all:
		out.append(["Età", "meno di un anno" if age == 0 else ("1 anno" if age == 1 else "%d anni" % age)])
	elif age < 3:
		out.append(["Età", "Un bambino piccolo." if f == 0 else "Una bambina piccola."])
	else:
		out.append(["Età", "A vederlo, circa %d anni." % (roundi(age / 5.0) * 5) if f == 0
			else "A vederla, circa %d anni." % (roundi(age / 5.0) * 5)])
	# What anyone sees (D-033), right after the age.
	if gen.appearance != null and p.has("appearance"):
		var look: PackedStringArray = gen.appearance.describe(p)
		if not look.is_empty():
			out.append(["Aspetto", "
".join(look)])
	var unknown := "Non lo sai ancora: chiediglielo." if f == 0 else "Non lo sai ancora: chiediglielo."
	var occupation := ""
	if p["job"] != "":
		for j: Dictionary in gen.jobs_cat["jobs"]:
			if j["id"] == p["job"]:
				occupation = str(j["name"])
		if str(p.get("athlete_discipline", "")) != "":
			occupation += " (%s)" % p["athlete_discipline"]
	else:
		occupation = STATUS.get(p["status"], ["", ""])[f]
		if p.has("study"):
			occupation += " (università telematica)"
		elif str(p["status"]) in ["child", "student"] and Routine.grade(age) != "":
			occupation += " (%s)" % Routine.grade(age)
	if not gone:
		out.append(["Occupazione", occupation if all or "job" in known else unknown])
	var family := PackedStringArray()
	if p["partner"] != "":
		family.append("Partner: " + full_name(people_by_id.get(p["partner"], {})))
	# D-103: a secret father (D-097) stays hidden unless it is the player.
	for pid: String in Kinship.official_parents(p):
		if pid == "player":
			family.append("Genitore: tu" + (" (in segreto)" if str(p.get("secret_father", "")) == "player" else ""))
		else:
			family.append("Genitore: " + full_name(people_by_id.get(pid, {})))
	var natural := Kinship.natural_father(p)  # D-184: known, but not the official one
	if people_by_id.has(natural):
		family.append("Padre naturale: " + full_name(people_by_id.get(natural, {})))
	for other: Dictionary in people_by_id.values():
		if p["id"] in Kinship.official_parents(other):
			family.append(("Figlia: " if other["gender"] == "F" else "Figlio: ") + full_name(other))
		elif p["id"] == Kinship.natural_father(other):
			family.append(("Figlia naturale: " if other["gender"] == "F" else "Figlio naturale: ") + full_name(other))
	if str(p.get("late_partner", "")) != "":
		family.append("Vedov%s di %s" % ["a" if p["gender"] == "F" else "o", full_name(people_by_id.get(p["late_partner"], {}))])
	if p.has("mourning_until"):
		family.append("In lutto per un familiare.")
	var fam_text := "Nessun familiare in paese." if family.is_empty() else "\n".join(family)
	out.append(["Famiglia", fam_text if all or "family" in known else ("Non lo sai." if gone else unknown)])
	if not gone:
		out.append(["Abita", home_title if all or "home" in known else unknown])
	elif all or "home" in known:
		out.append(["Abitava", home_title])
	if internal and gen.appearance != null and p.has("appearance"):
		var a: Dictionary = p["appearance"]
		out.append(["Aspetto, misure (dato interno, debug)", "%.0f cm, %.0f kg, tono muscolare %d" % [
			gen.appearance.height_cm(a, float(age)), gen.appearance.weight_kg(a, float(age)),
			gen.appearance.muscle_tone(p)]])
	if internal and gen.attraction != null and p.has("attraction") and age >= int(gen.attraction.cat["min_age"]):
		out.append(["Attrazione (dato interno, debug)", gen.attraction.describe(p)])
	if internal and str(p.get("exceptional", "")) != "":
		var kinds := {"talent": "talento fisico fuori dal comune", "beauty": "bellezza che colpisce quasi tutti",
			"wildcard": "carattere imprevedibile"}
		out.append(["Eccezione (dato interno, debug)", str(kinds.get(p["exceptional"], p["exceptional"]))])
	if internal:
		var traits := PackedStringArray()
		for t: Dictionary in gen.traits_cat["traits"]:
			traits.append("%s %d" % [t["name"], int(p["traits"][t["id"]])])
		out.append(["Carattere (dato interno, debug)", ", ".join(traits)])
		var body := PackedStringArray()
		for a in gen.physical.ids:
			body.append("%s %d/%d" % [gen.physical.abilities[a]["name"], int(p["physical"][a]), roundi(float(p["potential"][a]))])
		out.append(["Fisico, attuale/potenziale (dato interno, debug)", ", ".join(body)])
		var social := PackedStringArray()
		for ab: Dictionary in gen.social_cat["abilities"]:
			social.append("%s %d" % [ab["name"], int(p["social"][ab["id"]])])
		out.append(["Abilità sociali (dato interno, debug)", ", ".join(social)])
	return out


## Text of the section with this heading, "" when missing.
static func section(sections: Array, heading: String) -> String:
	for s: Array in sections:
		if s[0] == heading:
			return str(s[1])
	return ""


static func title_of(p: Dictionary, knows_name: bool) -> String:
	if knows_name:
		return "%s %s" % [p["first_name"], p["surname"]]
	if int(p["age"]) < 14:
		return "Una bambina" if p["gender"] == "F" else "Un bambino"
	return "Una persona del paese"


func show_card(p: Dictionary, sections: Array, knows_name: bool = true) -> void:
	shown_id = p["id"]
	_title.text = full_name(p) if knows_name else title_of(p, false)
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	for s: Array in sections:
		var h := _text(20, A11y.TEXT_ACCENT)
		h.text = s[0]
		_body.add_child(h)
		var t := _text(20, A11y.TEXT)
		t.text = s[1]
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_body.add_child(t)
	visible = true
	_close.grab_focus()


## Keyboard users scroll a long card with the arrows or Page Up/Down,
## while the focus stays on "Chiudi".
func _input(event: InputEvent) -> void:
	if not visible or not event.is_pressed():
		return
	var step := 0
	if event.is_action("ui_down"):
		step = SCROLL_STEP
	elif event.is_action("ui_up"):
		step = -SCROLL_STEP
	elif event is InputEventKey and event.keycode == KEY_PAGEDOWN:
		step = int(_scroll.size.y)
	elif event is InputEventKey and event.keycode == KEY_PAGEUP:
		step = -int(_scroll.size.y)
	if step != 0:
		_scroll.scroll_vertical += step
		get_viewport().set_input_as_handled()


func hide_card() -> void:
	if not visible:
		return
	visible = false
	shown_id = ""
	closed.emit()


## Name and surname, with "(defunta)" or "(trasferita)" for who is gone.
static func full_name(p: Dictionary) -> String:
	if p.is_empty():
		return "?"
	return "%s %s%s" % [p["first_name"], p["surname"], ((" (ripartit%s)" if p.get("tourist", false) else " (trasferit%s)") if p.get("moved_away", false) else " (defunt%s)") % ("a" if p.get("gender", "") == "F" else "o") if p.get("deceased", false) else ""]


static func _text(base: int, color: Color) -> Label:
	var l := Label.new()
	A11y.set_font(l, base)
	l.add_theme_color_override("font_color", color)
	return l
