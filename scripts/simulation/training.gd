extends RefCounted
## Training, detraining, fatigue and injuries (GDD §3.6 "Allenamento", D-025).
## Works on a plain state dictionary saved with the person:
##   development: {ability: 0.6..1.0}   how much of the potential is expressed
##   fatigue: 0..100
##   last_trained: {ability: day}       game day of the last useful session
##   blocked_until: {ability: day}      injured abilities cannot train
##   potential_loss: {ability: points}  permanent loss from severe injuries
## Randomness only from the RNG passed in (derived from the world seed).


static func new_state(cat: RefCounted, start_development: float, day: int) -> Dictionary:
	var dev: Dictionary = {}
	var last: Dictionary = {}
	for ability_id in cat.ids:
		dev[ability_id] = clampf(start_development, cat.development["min"], cat.development["max"])
		last[ability_id] = day
	return {"development": dev, "fatigue": 0.0, "last_trained": last, "blocked_until": {}, "potential_loss": {}}


## Development gained by one session on one ability (before fatigue halving).
static func session_gain(cat: RefCounted, weight: float, intensity: String, quality: float,
		age: float, health: float, development: float) -> float:
	var r: Dictionary = cat.rules
	var q := clampf(quality, r["quality_min"], r["quality_max"])
	var room := maxf(float(cat.development["max"]) - development, 0.0) / float(r["diminishing_span"])
	return float(r["base_gain"]) * weight * float(r["intensity"][intensity]) * q \
		* cat.training_age_factor(age) * clampf(health, 0.0, 1.0) * room


## Injury probability for one session.
static func injury_chance(cat: RefCounted, fatigue: float, intensity: String, age: float) -> float:
	var r: Dictionary = cat.rules
	var p: float = float(r["injury_base"]) * (1.0 + fatigue / float(r["injury_fatigue_divisor"])) \
		* float(r["intensity"][intensity])
	if age > float(r["injury_age"]):
		p *= float(r["injury_age_multiplier"])
	return clampf(p, 0.0, 1.0)


## One training session. Returns {gains: {ability: delta}, injury: {} or
## {ability, severe, until, potential_loss}}. Mutates `state`.
static func train(cat: RefCounted, state: Dictionary, activity_id: String, intensity: String,
		quality: float, age: float, health: float, day: int, rng: RandomNumberGenerator) -> Dictionary:
	var r: Dictionary = cat.rules
	var act: Dictionary = cat.activities[activity_id]
	var weights: Dictionary = act["weights"]
	var halve: bool = float(state["fatigue"]) > float(r["fatigue_halving_threshold"])
	var gains: Dictionary = {}
	var max_weight := 0.0
	for ability_id: String in weights:
		var w: float = weights[ability_id]
		max_weight = maxf(max_weight, w)
		if int(state["blocked_until"].get(ability_id, -1)) > day:
			continue
		var dev: float = state["development"][ability_id]
		var g := session_gain(cat, w, intensity, quality, age, health, dev)
		if halve:
			g *= 0.5
		state["development"][ability_id] = minf(dev + g, cat.development["max"])
		state["last_trained"][ability_id] = day
		gains[ability_id] = g
	var injury: Dictionary = {}
	if rng.randf() < injury_chance(cat, state["fatigue"], intensity, age):
		injury = _injure(cat, state, weights, day, rng)
	state["fatigue"] = minf(100.0, float(state["fatigue"]) + float(r["fatigue_per_session"]) * float(r["intensity"][intensity]) * max_weight)
	return {"gains": gains, "injury": injury}


## Night of sleep: quality 0..1 scales the recovery.
static func rest_night(cat: RefCounted, state: Dictionary, sleep_quality: float = 1.0) -> void:
	state["fatigue"] = maxf(0.0, float(state["fatigue"]) - float(cat.rules["fatigue_recovery_per_night"]) * clampf(sleep_quality, 0.0, 1.0))


## Once per game day: abilities not trained for a while slide toward sedentary.
static func daily_detraining(cat: RefCounted, state: Dictionary, day: int) -> void:
	var r: Dictionary = cat.rules
	var floor_dev: float = cat.development["sedentary"]
	for ability_id in cat.ids:
		if day - int(state["last_trained"].get(ability_id, day)) <= int(r["detraining_after_days"]):
			continue
		var dev: float = state["development"][ability_id]
		if dev > floor_dev:
			state["development"][ability_id] = maxf(floor_dev, dev - float(r["detraining_per_day"]))


static func _injure(cat: RefCounted, state: Dictionary, weights: Dictionary, day: int,
		rng: RandomNumberGenerator) -> Dictionary:
	var r: Dictionary = cat.rules
	# Pick the injured ability, weighted by how much the activity loads it.
	var total := 0.0
	for w: float in weights.values():
		total += w
	var pick := rng.randf() * total
	var ability := ""
	for ability_id: String in weights:
		ability = ability_id
		pick -= weights[ability_id]
		if pick <= 0.0:
			break
	var severe := rng.randf() < float(r["injury_severe_share"])
	var days: Array = r["injury_severe_days"] if severe else r["injury_light_days"]
	var until := day + rng.randi_range(int(days[0]), int(days[1]))
	state["blocked_until"][ability] = until
	var loss := 0.0
	if severe:
		loss = rng.randf_range(0.0, float(r["injury_severe_potential_loss_max"]))
		state["potential_loss"][ability] = float(state["potential_loss"].get(ability, 0.0)) + loss
	else:
		var dev: float = state["development"][ability]
		state["development"][ability] = maxf(cat.development["min"], dev - float(r["injury_light_development_loss"]))
	return {"ability": ability, "severe": severe, "until": until, "potential_loss": loss}
