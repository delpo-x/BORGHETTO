extends Control
## Full-screen map of the current zone (opened with M or the "Mappa" button).
## One pixel per tile, scaled up without filtering; named places get a label
## placed so that labels never overlap; the player gets a dot with a pulsing
## halo. Read-only: it never changes the world state.
## Motion (emil-design-eng rules): opened from the keyboard it appears
## instantly; opened by pointer or touch it fades in from scale 0.97 in 180 ms
## with a strong ease-out, and closes faster (120 ms).
## Touch-friendly: a large close button, and a tap anywhere also closes it.

signal closed

const A11y := preload("res://scripts/ui/a11y.gd")

const MARGIN := 24.0
const HEADER := 64.0
const LABEL_KINDS: PackedStringArray = ["door_closed", "lot"]
const OPEN_SECONDS := 0.18
const CLOSE_SECONDS := 0.12
const LABEL_GAP := 3.0
const PULSE_SECONDS := 1.4

var _content: Control
var _texture_rect: TextureRect
var _labels: Control
var _overlay: Control
var _title: Label
var _zone_size := Vector2i.ONE
var _player_cell := Vector2i.ZERO
var _places: Array[Dictionary] = []   # {cell: Vector2i, name: String}
var _anchors: Array[Vector2] = []
var _label_rects: Array[Rect2] = []
var _player_pos := Vector2.ZERO
var _px := 1.0
var _time := 0.0
var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.05, 0.07, 0.95)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# Everything that scales on open lives in _content (modal: scales from the centre).
	_content = Control.new()
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_content)
	_texture_rect = TextureRect.new()
	_texture_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_texture_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(_texture_rect)
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	_content.add_child(_overlay)
	_labels = Control.new()
	_labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(_labels)
	_title = Label.new()
	A11y.set_font(_title, 28)
	_title.add_theme_color_override("font_color", A11y.TEXT)
	_title.position = Vector2(MARGIN, MARGIN * 0.5)
	_content.add_child(_title)
	var close := Button.new()
	close.text = "Chiudi"
	close.focus_mode = Control.FOCUS_NONE
	A11y.style_button(close, 24)
	close.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	close.offset_left = -180
	close.offset_top = 16
	close.offset_right = -24
	close.offset_bottom = 76
	close.pressed.connect(hide_map.bind(true))
	press_feedback(close)
	add_child(close)
	resized.connect(_layout)


## Buttons must feel heard: scale to 0.97 on press (100 ms), back on release.
static func press_feedback(b: Button) -> void:
	b.resized.connect(func() -> void: b.pivot_offset = b.size / 2.0)
	b.button_down.connect(func() -> void:
		if A11y.reduce_motion():
			return
		b.create_tween().tween_property(b, "scale", Vector2.ONE * 0.97, 0.1) \
			.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT))
	b.button_up.connect(func() -> void:
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.16) \
			.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT))


## Pure, testable: one pixel per cell, coloured as the tile (accent for
## round objects such as trees and signs, so they stand out).
static func build_image(zone: RefCounted, catalog: RefCounted) -> Image:
	var img := Image.create(zone.width, zone.height, false, Image.FORMAT_RGBA8)
	for y in zone.height:
		for x in zone.width:
			var t: Dictionary = catalog.get_tile(zone.tile_index_at(Vector2i(x, y)))
			var c: Color = t["color"]
			if t["pattern"] == "circle" and t["accent"] != null:
				c = t["accent"]
			img.set_pixel(x, y, c)
	return img


## Places worth a label: buildings behind doors (named by the registry) and
## closed doors or lots that carry their own title, open-air places (D-042,
## named after the `place` of an interactable); plain houses are skipped.
## Order is priority: when space runs out, later places lose their label first.
## `own`: the player's flats, first of all; `names`: other names by building (D-182).
static func collect_places(zone: RefCounted, buildings: RefCounted, own: Array = [], names: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append_array(own)
	for d in zone.doors:
		var b: Dictionary = buildings.get_building(str(d.get("building", "")))
		if not b.is_empty():
			out.append({"cell": d["cell"], "name": str(names.get(d["building"], b.get("name", "")))})
	for it in zone.interactables:
		if str(it["kind"]) in LABEL_KINDS and not str(it["id"]).begins_with("house_"):
			out.append({"cell": it["cell"], "name": str(it["title"])})
		elif str(it.get("place", "")) != "":
			out.append({"cell": it["cell"], "name": str(it["place"]).capitalize()})
	return out


## Pure, testable label placement. items: [{anchor: Vector2, size: Vector2}]
## in priority order. Tries positions around each anchor (above, below,
## right, left, the diagonals, then the same a row or two further away) and keeps the first one inside `bounds`
## that overlaps neither a placed label, nor another item's anchor (a square
## of `anchor_radius`), nor any `keep_clear` rect.
## Returns one Rect2 per item; an empty Rect2 (size zero) means "no room".
static func place_labels(items: Array, bounds: Rect2, keep_clear: Array = [], anchor_radius := 0.0) -> Array[Rect2]:
	var placed: Array[Rect2] = []
	var out: Array[Rect2] = []
	var anchor_rects: Array[Rect2] = []
	for it in items:
		anchor_rects.append(Rect2(it["anchor"] - Vector2.ONE * anchor_radius, Vector2.ONE * anchor_radius * 2.0))
	for i in items.size():
		var it: Dictionary = items[i]
		var a: Vector2 = it["anchor"]
		var s: Vector2 = it["size"]
		var g := LABEL_GAP + 3.0
		var candidates: Array[Vector2] = [
			Vector2(a.x - s.x / 2.0, a.y - g - s.y), Vector2(a.x - s.x / 2.0, a.y + g),
			Vector2(a.x + g, a.y - s.y / 2.0), Vector2(a.x - g - s.x, a.y - s.y / 2.0),
			Vector2(a.x + g, a.y - g - s.y), Vector2(a.x - g - s.x, a.y - g - s.y),
			Vector2(a.x + g, a.y + g), Vector2(a.x - g - s.x, a.y + g),
		]
		# Second ring: slid sideways and one label height further away; the
		# anchor dot still marks the exact place.
		for k: float in [1.0, 2.0]:
			var dy: float = (s.y + LABEL_GAP) * k
			candidates.append_array([
				Vector2(a.x - s.x / 2.0, a.y - g - s.y - dy), Vector2(a.x - s.x / 2.0, a.y + g + dy),
				Vector2(a.x + g, a.y - g - s.y - dy), Vector2(a.x - g - s.x, a.y - g - s.y - dy),
				Vector2(a.x + g, a.y + g + dy), Vector2(a.x - g - s.x, a.y + g + dy),
			])
		var chosen := Rect2()
		for pos in candidates:
			var r := Rect2(pos, s)
			if not bounds.encloses(r):
				continue
			var free := true
			for other in placed + keep_clear:
				if r.grow(LABEL_GAP / 2.0).intersects(other.grow(LABEL_GAP / 2.0)):
					free = false
					break
			if free and anchor_radius > 0.0:
				for j in anchor_rects.size():
					if j != i and r.intersects(anchor_rects[j]):
						free = false
						break
			if free:
				chosen = r
				break
		if chosen.has_area():
			placed.append(chosen)
		out.append(chosen)
	# Large text (WCAG 1.4.4): who found no room near its place takes the
	# nearest free spot; the leader line ties it to its dot.
	for i in items.size():
		if not out[i].has_area():
			out[i] = _nearest_free(items[i], i, bounds, placed + keep_clear, anchor_rects if anchor_radius > 0.0 else ([] as Array[Rect2]))
			if out[i].has_area():
				placed.append(out[i])
	return out


## The free rect of the item's size nearest to its anchor, searched on a grid
## of half a label height; an empty Rect2 when `bounds` is really full.
static func _nearest_free(item: Dictionary, index: int, bounds: Rect2, taken: Array, anchors: Array[Rect2]) -> Rect2:
	var a: Vector2 = item["anchor"]
	var s: Vector2 = item["size"]
	var best := Rect2()
	var best_d := INF
	var step := maxf(s.y / 2.0, 4.0)
	var y := bounds.position.y
	while y + s.y <= bounds.end.y:
		var x := bounds.position.x
		while x + s.x <= bounds.end.x:
			var r := Rect2(Vector2(x, y), s)
			var d := a.distance_squared_to(a.clamp(r.position, r.end))
			if d < best_d \
					and not taken.any(func(o: Rect2) -> bool: return o.has_area() and r.grow(LABEL_GAP / 2.0).intersects(o.grow(LABEL_GAP / 2.0))) \
					and not range(anchors.size()).any(func(j: int) -> bool: return j != index and r.intersects(anchors[j])):
				best = r
				best_d = d
			x += step
		y += step
	return best


## from_pointer: true when opened by mouse or touch (animated), false from the keyboard.
func show_map(zone: RefCounted, catalog: RefCounted, buildings: RefCounted, player_cell: Vector2i, from_pointer := false, own: Array = [], names: Dictionary = {}) -> void:
	_zone_size = Vector2i(zone.width, zone.height)
	_player_cell = player_cell
	_texture_rect.texture = ImageTexture.create_from_image(build_image(zone, catalog))
	_places = collect_places(zone, buildings, own, names)
	_title.text = "Mappa di %s" % zone.display_name
	_time = 0.0
	visible = true
	_layout.call_deferred()
	_kill_tween()
	if from_pointer and not A11y.reduce_motion():
		_content.pivot_offset = size / 2.0
		modulate.a = 0.0
		_content.scale = Vector2.ONE * 0.97
		_tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "modulate:a", 1.0, OPEN_SECONDS)
		_tween.tween_property(_content, "scale", Vector2.ONE, OPEN_SECONDS)
	else:
		modulate.a = 1.0
		_content.scale = Vector2.ONE


func hide_map(from_pointer := false) -> void:
	if not visible:
		return
	_kill_tween()
	if from_pointer and not A11y.reduce_motion():
		_tween = create_tween().set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "modulate:a", 0.0, CLOSE_SECONDS)
		_tween.tween_callback(_finish_hide)
	else:
		_finish_hide()
	closed.emit()


func _finish_hide() -> void:
	visible = false
	modulate.a = 1.0


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()


func _gui_input(event: InputEvent) -> void:
	var tap: bool = (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if tap:
		hide_map(true)
		accept_event()


func _process(delta: float) -> void:
	if visible:
		_time += delta
		_overlay.queue_redraw()


func _draw_overlay() -> void:
	# Anchor dots: the label's place stays visible even when its label has no room.
	var dot := maxf(_px * 0.5, 3.0)
	# Leader lines: a label moved away from its place stays tied to its dot.
	for i in mini(_label_rects.size(), _anchors.size()):
		var r: Rect2 = _label_rects[i]
		if not r.has_area() or r.grow(dot + 8.0).has_point(_anchors[i]):
			continue
		var target := Vector2(clampf(_anchors[i].x, r.position.x, r.end.x), clampf(_anchors[i].y, r.position.y, r.end.y))
		_overlay.draw_line(_anchors[i], target, A11y.OUTLINE, 4.0)
		_overlay.draw_line(_anchors[i], target, A11y.TEXT, 2.0)
	for a in _anchors:
		_overlay.draw_circle(a, dot + 1.5, A11y.OUTLINE)
		_overlay.draw_circle(a, dot, A11y.MARKER_PLACE)
	# Player: solid dot (always visible) plus a halo that grows and fades, linear (constant motion).
	var r := maxf(_px * 0.9, 6.0)
	if A11y.reduce_motion():
		_overlay.draw_arc(_player_pos, r * 2.0, 0.0, TAU, 32, A11y.TEXT, 2.0)
	else:
		var t := fmod(_time, PULSE_SECONDS) / PULSE_SECONDS
		_overlay.draw_circle(_player_pos, r * (1.0 + 1.6 * t), Color(1, 1, 1, 0.55 * (1.0 - t)))
	_overlay.draw_circle(_player_pos, r + 2.0, A11y.OUTLINE)
	_overlay.draw_circle(_player_pos, r, A11y.MARKER_PLAYER)


## Pure, testable layout for a screen of `screen` size: map scale and origin,
## label anchors and label rects (an empty Rect2 = no room for that label).
static func compute_layout(screen: Vector2, zone_size: Vector2i, places: Array, player_cell: Vector2i) -> Dictionary:
	var avail := screen - Vector2(MARGIN * 2, MARGIN * 2 + HEADER)
	var px := maxf(floorf(minf(avail.x / zone_size.x, avail.y / zone_size.y)), 1.0)
	var map_size := Vector2(zone_size) * px
	var origin := Vector2((screen.x - map_size.x) / 2.0, HEADER + MARGIN + (avail.y - map_size.y) / 2.0)
	var player_pos := origin + (Vector2(player_cell) + Vector2.ONE * 0.5) * px
	var font_size := A11y.font(int(clampf(px * 1.4, 0, 18)))
	var font := ThemeDB.fallback_font
	var items: Array = []
	var anchors: Array[Vector2] = []
	for p in places:
		var anchor := origin + (Vector2(p["cell"]) + Vector2.ONE * 0.5) * px
		anchors.append(anchor)
		var text_size := font.get_string_size(p["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		items.append({"anchor": anchor, "size": text_size + Vector2(8, 2)})
	# Labels may spill outside the map image, but never off screen or over the player.
	var bounds := Rect2(Vector2(4, HEADER), screen - Vector2(8, HEADER + 4))
	var player_rect := Rect2(player_pos - Vector2.ONE * px * 1.5, Vector2.ONE * px * 3.0)
	var rects := place_labels(items, bounds, [player_rect], maxf(px * 0.5, 3.0) + 1.5)
	return {"px": px, "origin": origin, "map_size": map_size, "player_pos": player_pos,
		"font_size": font_size, "anchors": anchors, "rects": rects, "bounds": bounds}


func _layout() -> void:
	if not visible:
		return
	var lay := compute_layout(size, _zone_size, _places, _player_cell)
	_px = lay["px"]
	_texture_rect.position = lay["origin"]
	_texture_rect.size = lay["map_size"]
	_player_pos = lay["player_pos"]
	_anchors = lay["anchors"]
	for c in _labels.get_children():
		c.queue_free()
	var rects: Array[Rect2] = lay["rects"]
	_label_rects = rects
	for i in rects.size():
		if not rects[i].has_area():
			continue
		var l := Label.new()
		l.text = _places[i]["name"]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", lay["font_size"])
		l.add_theme_color_override("font_color", A11y.TEXT)
		l.add_theme_color_override("font_outline_color", A11y.OUTLINE)
		l.add_theme_constant_override("outline_size", 5)
		l.position = rects[i].position
		l.size = rects[i].size
		_labels.add_child(l)
	_overlay.queue_redraw()
