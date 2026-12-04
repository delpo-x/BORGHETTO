extends RefCounted
## Game time (GDD §5): minutes since the start of day 1, 00:00. Advances by
## real seconds times `time.game_minutes_per_real_second`. Pure state, saved
## with the world. A new world starts on day 1 at 08:00.

const START_MINUTE := 8 * 60
const MINUTES_PER_DAY := 24 * 60

var total_minutes := float(START_MINUTE)


func advance(real_seconds: float, rate: float) -> void:
	total_minutes += maxf(real_seconds, 0.0) * maxf(rate, 0.0)


func day() -> int:
	return int(total_minutes / MINUTES_PER_DAY) + 1


func minute_of_day() -> int:
	return int(total_minutes) % MINUTES_PER_DAY


## Index of the current quarter of an hour since the start: changes every
## 15 game minutes, used to refresh where villagers are.
func quarter() -> int:
	return int(total_minutes / 15.0)


func label() -> String:
	var m := minute_of_day()
	return "Giorno %d, %02d:%02d" % [day(), m / 60, m % 60]
