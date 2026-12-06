extends RefCounted
## Wages by Marshall's scissors (D-076). State: {segment: wage (float,
## cents a week)}. Segments are physical classes and the closed professions
## of villager_money wage_by_job; their anchors are the figures there.
## Pure: the caller stores what the functions return.

const Market := preload("res://scripts/economy/market.gd")
const PATH := "res://data/definitions/economy/labour.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var v: Variant = JSON.parse_string(text)
	if typeof(v) != TYPE_DICTIONARY or int(v.get("schema_version", -1)) != 1:
		errors.append("lavoro: JSON non valido")
		return false
	for k in ["adjust", "floor", "ceiling", "ed", "es", "cost_of_living", "shock", "retire_age"]:
		if not v.has(k):
			errors.append("lavoro: manca '%s'" % k)
	if errors.is_empty():
		data = v
	return errors.is_empty()


## Segment of a job: its id when it is a closed profession, else its class.
static func segment(job: Dictionary, anchors_job: Dictionary) -> String:
	return str(job["id"]) if anchors_job.has(job["id"]) else str(job.get("physical_class", ""))


## {segment: anchor} from villager_money's wage tables.
static func anchors(by_class: Dictionary, by_job: Dictionary) -> Dictionary:
	var out := {}
	for c: String in by_class:
		out[c] = float(by_class[c])
	for j: String in by_job:
		out[j] = float(by_job[j])
	return out


## Demand and supply per segment, {segment: {demand, supply}}.
## extra_demand / player_in: {segment: units} for the player's offers and job.
func curves(people: Array, jobs: Dictionary, by_job: Dictionary, food_index: float,
		extra_demand: Dictionary = {}, player_in: Dictionary = {}) -> Dictionary:
	var out := {}
	var open_slots := 0
	for id: String in jobs:
		var seg := segment(jobs[id], by_job)
		if seg == "":
			continue
		var e: Dictionary = out.get_or_add(seg, {"demand": 0.0, "supply": 0.0})
		e["demand"] += float(jobs[id].get("slots", 1))
		if not by_job.has(id):
			open_slots += int(jobs[id].get("slots", 1))
	var idle := 0
	for p: Dictionary in people:
		if p.get("deceased", false):
			continue
		var j := str(p.get("job", ""))
		if jobs.has(j):
			var seg := segment(jobs[j], by_job)
			if out.has(seg):
				out[seg]["supply"] += 1.0
		elif str(p.get("status", "")) == "unemployed" and int(p.get("age", 0)) >= 18 and int(p.get("age", 0)) < int(data["retire_age"]):
			idle += 1
	for id: String in jobs:
		if not by_job.has(id) and out.has(segment(jobs[id], by_job)) and open_slots > 0:
			out[segment(jobs[id], by_job)]["supply"] += float(idle) * float(jobs[id].get("slots", 1)) / float(open_slots)
	var col := pow(maxf(food_index, 0.01), float(data["cost_of_living"]))
	for seg: String in out:
		out[seg]["demand"] += float(extra_demand.get(seg, 0))
		out[seg]["supply"] = (out[seg]["supply"] + float(player_in.get(seg, 0))) / col
	return out


## The weekly step of every wage. state: {segment: wage}; missing segments
## start at their anchor.
func week(state: Dictionary, anchors_by_seg: Dictionary, curves_by_seg: Dictionary, seed: int, week_no: int) -> Dictionary:
	var out := {}
	for seg: String in anchors_by_seg:
		var a := float(anchors_by_seg[seg])
		var w := float(state.get(seg, a))
		var c: Dictionary = curves_by_seg.get(seg, {"demand": 1.0, "supply": 1.0})
		var target := Market.equilibrium(a, float(c["demand"]), float(c["supply"]), float(data["ed"]), float(data["es"]))
		target *= 1.0 + Market.shock(seed, "lavoro_" + seg, week_no, float(data["shock"]))
		w += (target - w) * float(data["adjust"])
		out[seg] = clampf(w, a * float(data["floor"]), a * float(data["ceiling"]))
	return out


## Weekly net of a job now, in cents.
static func wage_of(state: Dictionary, job: Dictionary, by_class: Dictionary, by_job: Dictionary) -> int:
	var seg := segment(job, by_job)
	var a := float(by_job.get(job["id"], by_class.get(job.get("physical_class", ""), 0)))
	return int(round(float(state.get(seg, a))))


## The player's offer pays its weekly_net scaled like its class.
static func offer_pay(state: Dictionary, offer: Dictionary, by_class: Dictionary) -> int:
	var c := str(offer.get("class", ""))
	var a := float(by_class.get(c, 0))
	if a <= 0.0:
		return int(offer["weekly_net"])
	return int(round(float(offer["weekly_net"]) * float(state.get(c, a)) / a))


static func from_saved(d: Variant) -> Dictionary:
	var out := {}
	if typeof(d) == TYPE_DICTIONARY:
		for k: String in d:
			out[k] = float(d[k])
	return out
