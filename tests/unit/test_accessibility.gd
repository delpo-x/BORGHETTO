extends "res://tests/framework/test_case.gd"
## WCAG 2.2 AA checks on the UI palette (scripts/ui/a11y.gd) against every
## tile the world can show behind it (data/definitions/tiles.json).

const A11y := preload("res://scripts/ui/a11y.gd")
const WorldData := preload("res://scripts/world/world_data.gd")
const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")
const ConfigStore := preload("res://scripts/core/config_store.gd")

var grounds: Array = []


func before_each() -> void:
	var world := WorldData.new()
	world.load_all()
	grounds.clear()
	for i in world.catalog.size():
		var t: Dictionary = world.catalog.get_tile(i)
		grounds.append(t["color"])
		if t["accent"] != null:
			grounds.append(t["accent"])
	grounds.append(Color.WHITE)   # worst case beyond today's tiles
	grounds.append(Color.BLACK)


func test_contrast_maths_matches_wcag_reference() -> void:
	assert_near(A11y.contrast(Color.BLACK, Color.WHITE), 21.0, 0.01)
	assert_near(A11y.contrast(Color("#777777"), Color.WHITE), 4.48, 0.02)


func test_panel_text_is_aa_over_any_ground() -> void:
	# 1.4.3: 4.5:1 for normal text, wherever the panel is drawn.
	for pair in [["testo", A11y.TEXT], ["titoli", A11y.TEXT_ACCENT], ["errori", A11y.TEXT_ERROR]]:
		var worst := A11y.worst_contrast(pair[1], A11y.PANEL_BG, grounds)
		assert_true(worst >= A11y.AA_TEXT, "%s sul pannello: %.2f:1" % [pair[0], worst])


func test_button_text_and_boundary() -> void:
	for bg in [A11y.BUTTON_BG, A11y.BUTTON_BG_PRESSED]:
		assert_true(A11y.contrast(A11y.TEXT, bg) >= A11y.AA_TEXT, "testo dei pulsanti")
	# 1.4.11: fill or border tells the button apart from any ground at 3:1.
	for g: Color in grounds:
		var best := maxf(A11y.contrast(A11y.BUTTON_BG, g), A11y.contrast(A11y.BUTTON_BORDER, g))
		assert_true(best >= A11y.AA_NON_TEXT, "bordo del pulsante su %s: %.2f:1" % [g.to_html(false), best])


func test_map_labels_and_markers() -> void:
	# Labels: white text with a black outline, readable on any map colour.
	assert_true(A11y.contrast(A11y.TEXT, A11y.OUTLINE) >= A11y.AA_TEXT)
	for marker in [A11y.MARKER_PLAYER, A11y.MARKER_PLACE]:
		assert_true(A11y.contrast(marker, A11y.OUTLINE) >= A11y.AA_NON_TEXT, "segnale sul suo bordo")
		for g: Color in grounds:
			var best := maxf(A11y.contrast(marker, g), A11y.contrast(A11y.OUTLINE, g))
			assert_true(best >= A11y.AA_NON_TEXT, "segnale su %s" % g.to_html(false))


func test_joystick_visible_on_any_ground() -> void:
	for g: Color in grounds:
		var ring := A11y.contrast(A11y.over(A11y.JOYSTICK_RING, g), g)
		var edge := A11y.contrast(A11y.over(A11y.JOYSTICK_EDGE, g), g)
		assert_true(maxf(ring, edge) >= A11y.AA_NON_TEXT, "joystick su %s: %.2f:1" % [g.to_html(false), maxf(ring, edge)])


func test_minimum_font_and_text_scale() -> void:
	assert_true(A11y.font(1) >= A11y.MIN_FONT, "nessun testo sotto %d px" % A11y.MIN_FONT)
	assert_true(A11y.text_scale() >= 1.0 and A11y.text_scale() <= 2.0)


func test_messages_have_no_time_limit() -> void:
	# 2.2.1: the HUD must not hide messages on a timer.
	var src := FileAccess.get_file_as_string("res://scripts/ui/hud.gd")
	assert_false("MESSAGE_SECONDS" in src or "_msg_left" in src, "nessun timer sui messaggi")


func test_settings_text_scale_steps_stay_in_range() -> void:
	assert_near(SettingsPanel.step_scale(1.0, 1), 1.25, 0.001)
	assert_near(SettingsPanel.step_scale(1.0, -1), 1.0, 0.001)
	assert_near(SettingsPanel.step_scale(2.0, 1), 2.0, 0.001)
	assert_near(SettingsPanel.step_scale(1.6, -1), 1.25, 0.001)


func test_settings_saved_without_losing_other_overrides() -> void:
	var old := '{"schema_version": 1, "ui": {"camera_zoom": 4}, "time": {"x": 2}}'
	var out: Dictionary = JSON.parse_string(ConfigStore.merge_user_text(old, "ui.text_scale", 1.5))
	assert_eq(out["ui"]["text_scale"], 1.5)
	assert_eq(out["ui"]["camera_zoom"], 4.0)
	assert_eq(out["time"]["x"], 2.0)
	var fresh: Dictionary = JSON.parse_string(ConfigStore.merge_user_text("not json", "ui.reduce_motion", true))
	assert_eq(fresh["ui"]["reduce_motion"], true)
	assert_eq(fresh["schema_version"], 1.0)


func test_settings_panel_controls_are_keyboard_reachable() -> void:
	var panel: Control = SettingsPanel.new()
	panel._ready()
	var buttons := 0
	var stack: Array = [panel]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is Button:
			buttons += 1
			assert_eq((n as Button).focus_mode, Control.FOCUS_ALL, "pulsante raggiungibile da tastiera")
			assert_true(n.has_meta("a11y_font"), "il pulsante segue la dimensione del testo")
	assert_eq(buttons, 8, "testo, animazioni, musica, durata della giornata, nuova partita, chiudi")
	panel.free()


func test_focus_ring_stands_out() -> void:
	# 2.4.7: the white ring hugs the dark button, so it always shows at 3:1
	# or more against the button itself, whatever ground lies outside it.
	for bg in [A11y.BUTTON_BG, A11y.BUTTON_BG_PRESSED]:
		assert_true(A11y.contrast(A11y.FOCUS_RING, bg) >= A11y.AA_NON_TEXT, "anello di fuoco sul pulsante")
