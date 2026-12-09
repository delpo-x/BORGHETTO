extends "res://tests/framework/test_case.gd"
## Stay or open (FASE_2_SERVIZI.md §2.2).

const Career := preload("res://scripts/enterprise/career.gd")


func test_a_well_paid_doctor_stays() -> void:
	var r := Career.decide({"now": 190000, "expected": 55000, "doubt": 0.3, "fit": 0.3, "costs": 400000, "stability": 0.8, "wish": 0.6, "prudence": 0.5, "need": 40000, "savings": 3000000})
	assert_eq(r["go"], "stay")
	assert_eq(r["why"]["main"], "earns_more_now")


func test_nothing_is_forbidden_a_dream_can_win() -> void:
	var r := Career.decide({"now": 60000, "expected": 50000, "doubt": 0.2, "fit": 0.8, "costs": 100000, "stability": 0.4, "wish": 1.0, "prudence": 0.1, "need": 30000, "savings": 2000000})
	assert_eq(r["go"], "leave", str(r))
	assert_eq(r["why"]["main"], "dream")


func test_a_badly_paid_agent_opens() -> void:
	var r := Career.decide({"now": 33000, "expected": 69000, "doubt": 0.3, "fit": 0.6, "costs": 200000, "stability": 0.6, "wish": 0.5, "prudence": 0.4, "need": 30000, "savings": 800000})
	assert_eq(r["go"], "leave")
	assert_eq(r["why"]["main"], "earns_more")


func test_the_family_must_live_on_it() -> void:
	var r := Career.decide({"now": 30000, "expected": 20000, "doubt": 0.2, "fit": 0.9, "costs": 10000, "stability": 0.2, "wish": 1.0, "prudence": 0.0, "need": 45000, "savings": 100000})
	assert_ne(r["go"], "leave")
	assert_eq(r["why"]["main"], "lean")


func test_unsure_and_prudent_starts_in_spare_time() -> void:
	var r := Career.decide({"now": 50000, "expected": 60000, "doubt": 0.9, "fit": 0.6, "costs": 50000, "stability": 0.5, "wish": 0.4, "prudence": 0.9, "need": 30000, "savings": 900000, "can_spare": true})
	assert_eq(r["go"], "spare", str(r))
	assert_true(Career.text(r["why"]) != "")
