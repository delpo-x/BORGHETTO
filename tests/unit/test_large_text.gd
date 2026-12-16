extends "res://tests/framework/test_case.gd"
## WCAG 1.4.4: at every text size from 100% to 200% the HUD keeps buttons and
## messages on screen and whole, and the map labels every place.

const Hud := preload("res://scripts/ui/hud.gd")
const MapPanel := preload("res://scripts/ui/map_panel.gd")
const WorldData := preload("res://scripts/world/world_data.gd")

const SCALES: Array[float] = [1.0, 1.25, 1.5, 1.75, 2.0]
const SCREEN := Vector2(1280, 720)
const LONG := "Da oggi abiti in un appartamento tuo: Casa n. 1, interno 3, nella parte nord-ovest del paese. Il titolare ti richiama: ieri hai lavorato troppo poco. È passata una settimana: oggi è un giorno festivo. Partita salvata.\nOggi in piazza, dalle 19:30 alle 21:30: Festa della vendemmia. Si assaggia il vino nuovo con pane e salame.\nOggi in piazza, dalle 18:30, suona Lorenzo Belgnoli: musica popolare.\nNon avevi i soldi per la rata del mutuo."
const MESSAGES: Array[String] = ["Fatto.", "Dal prossimo risveglio abiti qui. Fino ad allora la tua casa resta quella di adesso, e puoi cambiare idea.", LONG]
const WHO := "Maria Antonietta Branmeri"

var world: RefCounted
var h: CanvasLayer


func before_each() -> void:
	world = WorldData.new()
	world.load_all()


## Runs `check` once per text size, then puts the player's size back.
func _each_scale(check: Callable) -> void:
	var was: float = Config.get_float("ui.text_scale", 1.0)
	for s in SCALES:
		Config.store.set_value("ui.text_scale", s, "user")
		check.call("%d%%" % roundi(s * 100.0))
	Config.store.set_value("ui.text_scale", was, "user")


func _open_hud() -> void:
	h = Hud.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(h)
	if h._root == null:
		h._ready()
	h._root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	h._root.size = SCREEN
	h.set_place("Borghetto")
	h.set_clock("16 settembre, anno 2, festivo\n07:05")
	h.set_money("€ 13253,78")
	h.set_touch_enabled(true)


## Tests run before the scene tree starts: there nothing reads the theme again,
## nothing is sorted and anchors count as zero. This does that work by hand,
## then lets the HUD place its own controls.
func _settle() -> void:
	for c: Control in h._root.find_children("*", "Control", true, false):
		c.notification(Control.NOTIFICATION_THEME_CHANGED)
	h._corner.set_anchors_preset(Control.PRESET_TOP_LEFT)
	h._corner.size = _need(h._corner)
	h._corner.position = Vector2(SCREEN.x - 24.0 - h._corner.size.x, 16)
	h._place_panel.size = _need(h._place_panel)
	if h.has_method("_place_actions"):
		h._place_actions()
	var held: Array = []
	for c: Control in [h._button, h._attack, h._joystick]:
		held.append([c, c.anchor_left, c.anchor_top, c.anchor_right, c.anchor_bottom, c.offset_left, c.offset_top, c.offset_right, c.offset_bottom])
		var r := _rect(c)
		c.set_anchors_preset(Control.PRESET_TOP_LEFT)
		c.position = r.position
		c.size = r.size
	h._place_message()
	for was: Array in held:
		var c: Control = was[0]
		for side in [SIDE_RIGHT, SIDE_BOTTOM, SIDE_LEFT, SIDE_TOP]:  # left cannot pass right
			c.set_anchor(side, was[1 + side], true, false)
		for side in 4:
			c.set_offset(side, was[5 + side])
	h._msg_text.size.x = h._msg_panel.offset_right - h._msg_panel.offset_left - 24.0


## Smallest size, read from the children: out of the tree Godot keeps an old one.
func _need(c: Control) -> Vector2:
	var need := c.get_minimum_size()
	if c is VBoxContainer or c is PanelContainer:
		need = Vector2.ZERO
		var gap := 0.0
		for child: Control in c.get_children().filter(func(n: Node) -> bool: return n is Control and n.visible):
			var one := _need(child)
			need.x = maxf(need.x, one.x)
			need.y += one.y + gap
			gap = c.get_theme_constant("separation") if c is VBoxContainer else 0.0
		if c is PanelContainer:
			need += c.get_theme_stylebox("panel").get_minimum_size()
	return need.max(c.custom_minimum_size)


func _rect(c: Control) -> Rect2:
	var from := Vector2(c.anchor_left, c.anchor_top) * SCREEN + Vector2(c.offset_left, c.offset_top)
	var to := Vector2(c.anchor_right, c.anchor_bottom) * SCREEN + Vector2(c.offset_right, c.offset_bottom)
	var need := _need(c).max(to - from)
	if c.grow_horizontal == Control.GROW_DIRECTION_BEGIN:
		from.x = to.x - need.x
	if c.grow_vertical == Control.GROW_DIRECTION_BEGIN:
		from.y = to.y - need.y
	return Rect2(from, need)


## Nothing is cut: the button is at least as large as its whole text.
func _whole(b: Button) -> bool:
	var font_size := b.get_theme_font_size("font_size")
	var box := _rect(b).size
	var wrap := box.x - 20.0 if b.autowrap_mode != TextServer.AUTOWRAP_OFF else -1.0
	var need := b.get_theme_font("font").get_multiline_string_size(b.text, HORIZONTAL_ALIGNMENT_CENTER, wrap, font_size)
	return need.x <= box.x - 19.0 and need.y <= box.y - 19.0


func _titles() -> Dictionary:
	var out := {"Casa n. 17 (tua)": "Bussa", "Campanelli (c'è il tuo)": "Suona", "Il tuo letto": "Dormi"}
	for z in world.zones.values():
		for it: Dictionary in z.interactables:
			out[str(it["title"])] = str(it.get("verb", "Usa"))
	return out


func test_buttons_whole_and_apart() -> void:
	var titles := _titles()
	assert_true(titles.has("Bacheca degli annunci di lavoro"), "il titolo più lungo è nella prova")
	_each_scale(func(at: String) -> void:
		_open_hud()
		for attack in [false, true]:
			h.set_attack(attack, WHO)
			for title: String in titles:
				h.set_prompt({"verb": titles[title], "title": title})
				_settle()
				var all: Array = [h._button, h._attack] if attack else [h._button]
				for b: Button in all:
					var what := "%s «%s»" % [at, b.text.replace("\n", " ")]
					assert_true(Rect2(Vector2.ZERO, SCREEN).encloses(_rect(b)), "%s fuori schermo %s" % [what, _rect(b)])
					assert_true(_whole(b), what + " tagliato")
					assert_false(_rect(b).intersects(_rect(h._corner)), what + " sopra la colonna")
					assert_false(_rect(b).intersects(_rect(h._joystick)), what + " sopra la leva")
				if attack:
					assert_false(_rect(h._button).intersects(_rect(h._attack)), at + " pulsanti sovrapposti: " + title)
		h.free())


func test_message_fits_or_scrolls_and_covers_no_button() -> void:
	var titles := _titles()
	_each_scale(func(at: String) -> void:
		_open_hud()
		for attack in [false, true]:
			h.set_attack(attack, WHO)
			for title: String in ["Il tuo letto", "Sportello della banca", "Bacheca degli annunci di lavoro"]:
				h.set_prompt({"verb": titles[title], "title": title})
				for text in MESSAGES:
					h.show_message("Buongiorno", text)
					_settle()
					var what := "%s, %s%s, %d lettere" % [at, title, " e Attacca" if attack else "", text.length()]
					var m := _rect(h._msg_panel)
					assert_true(Rect2(Vector2.ZERO, SCREEN).encloses(m), "%s: messaggio fuori schermo %s" % [what, m])
					for c: Control in [h._button, h._corner, h._joystick] + ([h._attack] if attack else []):
						assert_false(m.intersects(_rect(c)), "%s: messaggio sopra un comando %s" % [what, _rect(c)])
					assert_eq(h._msg_text.text, text, "testo intero")
					if not "_msg_scroll" in h:
						continue
					var seen: float = h._msg_scroll.custom_minimum_size.y
					assert_true(seen >= minf(h._msg_text.get_minimum_size().y, h._msg_text.get_line_height() * 2.0), what + ": almeno due righe in vista")
		h.free())


func test_text_size_is_never_reduced() -> void:
	_each_scale(func(at: String) -> void:
		_open_hud()
		h.set_attack(true, WHO)
		h.set_prompt({"verb": "Cerca lavoro", "title": "Bacheca degli annunci di lavoro"})
		h.show_message("Buongiorno", LONG)
		_settle()
		var scale: float = Config.get_float("ui.text_scale")
		for pair: Array in [[h._button, 24], [h._attack, 22], [h._msg_text, 22]]:
			assert_eq(pair[0].get_theme_font_size("font_size"), roundi(pair[1] * scale), at)
		assert_eq(h._button.text, "Cerca lavoro\nBacheca degli annunci di lavoro")
		assert_eq(h._attack.text, "Attacca\n" + WHO)
		h.free())


## The player's home on every door of the town, with the player at that door,
## in the square and far away: every place keeps its label.
func test_map_labels_every_place() -> void:
	var town: RefCounted = world.zones["ext_borghetto"]
	var base: Array = MapPanel.collect_places(town, world.buildings)
	var homes: Array = town.interactables.filter(func(it: Dictionary) -> bool: return str(it["id"]).begins_with("house_"))
	assert_true(homes.size() >= 10, "condomini nella prova")
	_each_scale(func(at: String) -> void:
		for home: Dictionary in homes:
			var places: Array = [{"cell": home["cell"], "name": "Casa tua: Casa n. 17, interno 3"}] + base
			for cell: Vector2i in [home["cell"] + Vector2i.DOWN, Vector2i(33, 22), Vector2i(18, 60)]:
				var lay: Dictionary = MapPanel.compute_layout(SCREEN, Vector2i(town.width, town.height), places, cell)
				for i in places.size():
					var r: Rect2 = lay["rects"][i]
					assert_true(r.has_area(), "%s %s: manca «%s»" % [at, home["id"], places[i]["name"]])
					assert_true(not r.has_area() or lay["bounds"].encloses(r), "%s: «%s» fuori" % [at, places[i]["name"]])
					for j in range(i + 1, places.size()):
						if r.has_area() and lay["rects"][j].has_area():
							assert_false(r.intersects(lay["rects"][j]), "%s: «%s» e «%s» sovrapposte" % [at, places[i]["name"], places[j]["name"]]))
