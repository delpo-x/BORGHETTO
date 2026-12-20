extends "res://tests/framework/test_case.gd"
## WCAG 1.4.4 and 2.1.1: at 200% a long text must not push the choices off
## screen. Title, text and choices sit in one scroll, so every choice can be
## reached by pointer, touch and keyboard. (Unit tests run before the scene
## tree starts, so the layout on screen is checked in the running game.)

const ChoicePanel := preload("res://scripts/ui/choice_panel.gd")

var panel: Node


func after_each() -> void:
	if is_instance_valid(panel):
		panel.free()


func test_title_text_and_every_choice_scroll_together() -> void:
	panel = ChoicePanel.new()
	panel._ready()
	for i in 6:
		var b := Button.new()
		b.text = "Scelta %d" % i
		panel._list.add_child(b)
	var scroll: ScrollContainer = panel._scroll
	assert_true(scroll.is_ancestor_of(panel._title), "il titolo scorre")
	assert_true(scroll.is_ancestor_of(panel._text), "il testo scorre")
	for b: Button in panel._list.get_children():
		assert_true(scroll.is_ancestor_of(b), "«%s» si raggiunge scorrendo" % b.text)
	assert_true(scroll.follow_focus, "il fuoco da tastiera porta la scelta in vista")
	assert_true(panel._panel.is_ancestor_of(scroll), "lo scorrimento sta dentro il riquadro")
