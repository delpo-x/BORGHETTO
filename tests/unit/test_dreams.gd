extends "res://tests/framework/test_case.gd"
## D-119: the player's dream.

const Dreams := preload("res://scripts/social/dreams.gd")
const Diary := preload("res://scripts/social/diary.gd")

var d: RefCounted


func before_each() -> void:
	d = Dreams.new()
	d.load_default()


func test_data_loads() -> void:
	assert_true(d.errors.is_empty(), ", ".join(d.errors))
	assert_eq(d.options({"id": "", "done": []}).size(), 4)


func test_progress_counts_steps() -> void:
	var p: Dictionary = d.progress("casa", {"income": 1, "home_down": 40})
	assert_eq(p["met"], 1)
	assert_eq(p["next"]["fact"], "home_down")
	assert_true(not p["true"])
	assert_true(d.describe("casa", {"income": 1, "home_down": 40}).contains("40 su 100%"))
	assert_true(d.morning("casa", {}).contains("0 passi su 4"))


func test_last_step_is_the_dream() -> void:
	# Living in an inherited flat without a job is still a home of one's own.
	var p: Dictionary = d.progress("casa", {"residence": 1})
	assert_true(p["true"])
	assert_eq(p["met"], 4)
	assert_eq(d.morning("casa", {"residence": 1}), "")
	assert_true(not d.progress("", {})["true"])


func test_saved_state_is_cleaned() -> void:
	assert_eq(d.from_saved(null), {"id": "", "done": []})
	assert_eq(d.from_saved({"id": "volare", "done": ["casa", "casa", "x"]}), {"id": "", "done": ["casa"]})
	assert_eq(d.from_saved({"id": "stima"})["id"], "stima")
	assert_eq(d.options({"id": "stima", "done": ["casa"]}).size(), 2)


func _firm_dream(days: int) -> bool:
	return d.progress("attivita", {"biz_weeks": Dreams.firm_weeks([{"missed": 0, "days": days}])})["true"]


func test_twelve_weeks_are_exactly_84_days() -> void:
	assert_eq(Dreams.firm_weeks([{"missed": 0, "days": 83}]), 11)
	assert_eq(Dreams.firm_weeks([{"missed": 0, "days": 84}]), 12)
	assert_true(not _firm_dream(83), "83 giorni non bastano")
	assert_true(_firm_dream(84), "84 giorni bastano")


## Wake-ups needed for the dream when every played day lasts `span` town days.
func test_the_length_of_a_played_day_does_not_matter() -> void:
	for c: Array in [[1, 84], [7, 12], [14, 6], [30, 3], [60, 2]]:
		var days := 0
		var nights := 0
		while not _firm_dream(days):
			days += int(c[0])
			nights += 1
		assert_eq(nights, c[1], "giornata da %d giorni" % c[0])
	assert_true(not _firm_dream(6 * 7 + 41), "durata cambiata a meta': 83 giorni")
	assert_true(_firm_dream(6 * 7 + 42), "durata cambiata a meta': 84 giorni")


func test_firms_with_unpaid_weeks_do_not_count() -> void:
	assert_eq(Dreams.firm_weeks([]), 0)
	assert_eq(Dreams.firm_weeks([{"missed": 1, "days": 200}, {"missed": 0, "days": 21}]), 3)


func _epilogue(id: String, done: Array, changes := {}) -> Dictionary:
	var facts := {"date": "12 marzo, anno 2", "homes": 1, "spouse": "Anna Rossi", "firm": "caffetteria", "weeks": 12, "known": 72}
	facts.merge(changes, true)
	return d.epilogue(id, {"id": "", "done": done}, facts)


func test_epilogue_tells_each_dream() -> void:
	var told := {"casa": "Possiedi un appartamento a Borghetto.", "famiglia": "Tu e Anna Rossi siete sposati.",
		"attivita": "La tua attività, caffetteria, è aperta da 12 settimane.", "stima": "Oggi in paese 72 persone hanno"}
	for id: String in told:
		var e := _epilogue(id, [id])
		assert_eq(e["title"], d.dream(id)["label"])
		assert_true(e["text"].begins_with("12 marzo, anno 2"), "data di %s" % id)
		for other: String in told:
			assert_eq(e["text"].contains(told[other]), other == id, "%s in %s" % [other, id])
		assert_false(e["text"].contains("{"), "segnaposto in %s" % id)
		assert_eq(e["options"].size(), 1)
	assert_true(_epilogue("casa", ["casa"], {"homes": 3})["text"].contains("Possiedi 3 appartamenti"))


## The flat may be inherited without a job: no step is told as done.
func test_epilogue_never_tells_the_steps() -> void:
	for dream: Dictionary in d.data["dreams"]:
		var text: String = _epilogue(dream["id"], [dream["id"]])["text"]
		for s: Dictionary in dream["steps"]:
			assert_false(text.contains(s["label"]), s["label"])
		assert_false(text.contains("fatto"))
		assert_false(text.contains("arretrati"))


func test_epilogue_gives_weeks_only_when_certain() -> void:
	for c: Array in [[84, 12], [699, 99], [700, 0], [99999, 0]]:
		assert_eq(Dreams.told_firm([{"type": "cafe", "state": "open", "missed": 0, "days": c[0]}]), {"type": "cafe", "weeks": c[1]})
	var text: String = _epilogue("attivita", ["attivita"], {"weeks": 0})["text"]
	assert_true(text.contains("caffetteria, è aperta."))
	assert_false(text.contains("settimane"))


func test_epilogue_tells_the_firm_that_made_the_dream() -> void:
	assert_eq(Dreams.told_firm([{"type": "cafe", "state": "open", "missed": 1, "days": 300}, {"type": "workshop", "state": "open", "missed": 0, "days": 90},
		{"type": "old", "state": "suspended", "missed": 0, "days": 700}]), {"type": "workshop", "weeks": 12})
	assert_eq(Dreams.told_firm([{"type": "old", "state": "suspended", "missed": 0, "days": 700}]), {})
	assert_false(_epilogue("attivita", ["attivita"], {"firm": "", "weeks": 0})["text"].contains("attività"), "attività sospesa: nessuna riga")


func test_last_dream_offers_no_other() -> void:
	var three := _epilogue("stima", ["casa", "famiglia", "stima"])
	assert_eq(three["options"][0]["id"], "another")
	assert_false(three["text"].contains("tutti i tuoi sogni"))
	var four := _epilogue("attivita", ["casa", "famiglia", "stima", "attivita"])
	assert_eq(four["options"], [])
	assert_true(four["text"].contains("Hai realizzato tutti i tuoi sogni."))


func test_dreams_come_true_stay_after_a_save() -> void:
	var state := {"id": "", "done": ["stima", "casa"]}
	assert_eq(d.from_saved(JSON.parse_string(JSON.stringify(state))), state)
	assert_false(d.text("come_true").contains("altro"), "il diario non invita a sceglierne un altro")


## Most wake-ups bring no dream: the line is empty and leaves no trace.
func test_no_empty_line_in_the_diary() -> void:
	var diary := Diary.empty()
	for text: String in ["", " ", d.text("come_true").format({"dream": "una casa tutta mia"})]:
		Diary.note(diary, 10, text)
	assert_eq(diary["log"], [{"date": 10, "text": "Il tuo sogno è diventato realtà: una casa tutta mia."}])
