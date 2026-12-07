extends "res://tests/framework/test_case.gd"
## D-122: the player's diary.

const Diary := preload("res://scripts/social/diary.gd")


func test_old_or_broken_saves() -> void:
	assert_eq(Diary.from_saved(null), Diary.empty())
	assert_eq(Diary.from_saved({"log": 3, "plans": [1, {"title": " "}], "last": []}), Diary.empty())


func test_round_trip_through_json() -> void:
	var d := Diary.empty()
	Diary.note(d, 7, "Ciao")
	Diary.add_plan(d, "Casa")
	Diary.add_step(d, 0, "Risparmiare")
	d["plans"][0]["steps"][0]["done"] = true
	Diary.since_last(d, 100, 2)
	assert_eq(Diary.from_saved(JSON.parse_string(JSON.stringify(d))), d)


func test_log_groups_and_cap() -> void:
	var d := Diary.empty()
	for i in 500:
		Diary.note(d, i / 2, "r%d" % i)
	Diary.note(d, 900, "  ")
	assert_eq(d["log"].size(), Diary.MAX_LOG)
	assert_eq(Diary.days(d)[0], {"date": 249, "lines": ["r498", "r499"]})


func test_keeps_news_not_refusals() -> void:
	assert_true(Diary.keeps("Banca", "Prestito estinto."))
	assert_true(Diary.keeps("Promessa", "Non avevi i soldi promessi a Ada: promessa mancata."))
	assert_true(not Diary.keeps("Banca", "Non hai abbastanza soldi: servono 3."))
	assert_true(not Diary.keeps("Sono le 23", "È ora di andare a letto"))


func test_since_last() -> void:
	var d := Diary.empty()
	assert_eq(Diary.since_last(d, 100, 2), {"money": 0, "known": 0})
	assert_eq(Diary.since_last(d, 60, 5), {"money": -40, "known": 3})


func test_plan_limits() -> void:
	var d := Diary.empty()
	assert_true(not Diary.add_plan(d, "  "))
	assert_true(not Diary.add_step(d, 0, "x"))
	for i in 20:
		Diary.add_plan(d, "p" + "x".repeat(200))
		Diary.add_step(d, 0, "s")
	assert_eq(d["plans"].size(), Diary.MAX_PLANS)
	assert_eq(d["plans"][0]["steps"].size(), Diary.MAX_STEPS)
	assert_eq(d["plans"][0]["title"].length(), Diary.MAX_TEXT)
	assert_eq(Diary.plan_done(d["plans"][0]), 0)


func test_people() -> void:
	var all := [{"id": "a"}, {"id": "t", "tourist": true}, {"id": "b", "deceased": true}, {"id": "c", "deceased": true}, {"id": "d"}, {"id": "e"}]
	var l := Diary.people(all, {"a": ["name", "job", "phone"], "c": ["name"], "t": ["name"]}, {"d": {"familiarity": 3}})
	assert_eq(l.map(func(x: Dictionary) -> Array: return [x["n"], x["id"], x["state"], x["facts"]]),
		[[1, "a", "known", 2], [3, "c", "known", 1], [4, "d", "seen", 0], [5, "e", "", 0]])
