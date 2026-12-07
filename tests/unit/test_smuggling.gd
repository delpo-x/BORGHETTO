extends "res://tests/framework/test_case.gd"
## Smuggling of protected animals (D-126).

const Smuggling := preload("res://scripts/social/smuggling.gd")

var m: RefCounted
var s: Dictionary


func before_each() -> void:
	m = Smuggling.new()
	m.load_default()
	s = Smuggling.empty()


func test_only_a_specific_proposal_counts() -> void:
	assert_eq(m.proposal("Ti va di fare contrabbando di un lupo?"), "wolf")
	assert_eq(m.proposal("Vendiamo un'aquila al mercato nero"), "eagle")
	assert_eq(m.proposal("Facciamo contrabbando di animali"), "?")
	assert_eq(m.proposal("Ho visto un lupo nel bosco"), "")
	assert_eq(m.proposal("C'è traffico oggi"), "")


func test_who_passes_the_word_on() -> void:
	var p := {"id": "a", "age": 40, "traits": {"honesty": 20}}
	assert_eq(m.answer(s, p, 50, 0), "yes")
	assert_eq(m.answer(s, p, 0, 0), "no")
	Smuggling.offer(s, "wolf", 0)
	assert_eq(m.answer(s, p, 50, 1000), "busy")
	m.morning(s, 0)
	assert_eq([s["stage"], m.answer(s, p, 50, 10), m.answer(s, p, 50, 84)], ["", "busy", "yes"])
	p["traits"]["honesty"] = 90
	assert_eq(m.answer(s, p, 50, 1000), "shocked")
	p["age"] = 12
	assert_eq(m.answer(s, p, 50, 1000), "kid")


func test_nothing_starts_by_itself() -> void:
	for roll in 100:
		assert_eq(m.morning(s, roll), "")
		assert_eq(s["stage"], "")


func test_buyer_waits_two_nights() -> void:
	Smuggling.offer(s, "lynx", 0)
	m.accept(s)
	assert_true(m.can_deliver(s, 1300) and m.can_deliver(s, 60))
	assert_false(m.can_deliver(s, 720))
	assert_eq(m.morning(s, 99), "")
	assert_true(m.can_deliver(s, 1300))
	assert_eq(m.morning(s, 99), "late")
	assert_false(m.can_deliver(s, 1300))
	assert_eq(m.morning(s, 0), "found")


func test_minors_never_report_officers_always() -> void:
	var kid := {"id": "k", "age": 12, "traits": {"honesty": 100}}
	var cop := {"id": "c", "age": 40, "job": "police_officer", "traits": {"honesty": 0}}
	var liar := {"id": "l", "age": 40, "traits": {"honesty": 0}}
	var rolls := {"k": 0, "c": 99, "l": 0}
	assert_eq(m.reporter([kid, liar], rolls), "")
	assert_eq(m.reporter([kid, cop], rolls), "c")


func test_saved_state_survives() -> void:
	Smuggling.offer(s, "eagle", 5)
	m.accept(s)
	assert_eq(m.from_saved(JSON.parse_string(JSON.stringify(s))), s)
	assert_eq(m.from_saved(null), Smuggling.empty())
	Smuggling.close(s, true)
	assert_eq([s["rescued"], s["stage"]], ["eagle", ""])
