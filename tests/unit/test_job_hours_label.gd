extends "res://tests/framework/test_case.gd"
## D3: the job board shows the real hours, minutes included, so that whoever
## follows the written hours works the whole shift.

const PlayerWork := preload("res://scripts/economy/player_work.gd")

var w: PlayerWork


func before_each() -> void:
	w = PlayerWork.new()
	assert_true(w.load_default(), "dati del lavoro")


func test_shop_shows_the_half_hour() -> void:
	assert_eq(PlayerWork.hours_label(w.offers["shop_clerk"]), "8:00–13:00 e 16:00–19:30")


func test_whole_hours_keep_their_zeros() -> void:
	assert_eq(PlayerWork.hours_label({"hours": [[540, 780], [840, 1080]]}), "9:00–13:00 e 14:00–18:00")


func test_any_minute_is_shown() -> void:
	assert_eq(PlayerWork.hours_label({"hours": [[425, 1205]]}), "7:05–20:05")


## Reading the label back gives the shift the pay is counted on, for every offer.
func test_label_matches_the_paid_shift() -> void:
	for id: String in w.offers:
		var o: Dictionary = w.offers[id]
		var total := 0
		for part: String in PlayerWork.hours_label(o).split(" e "):
			var ends := part.split("–")
			total += _minutes(ends[1]) - _minutes(ends[0])
		assert_eq(total, w.shift_minutes(o, false), "turno di %s" % id)


func _minutes(hm: String) -> int:
	return int(hm.get_slice(":", 0)) * 60 + int(hm.get_slice(":", 1))
