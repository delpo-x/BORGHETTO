extends RefCounted
## The town's school (D-164): how many teachers each level needs, who covers
## a level when its teacher is missing, how good the lessons are. Pure: the
## caller moves people and money.

const PATH := "res://data/definitions/simulation/school.json"

var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	data = v if typeof(v) == TYPE_DICTIONARY and int(v.get("schema_version", -1)) == 1 else {}
	return not data.is_empty()


## Level taught by `job`, "" if it does not teach.
func level_of(job: String) -> String:
	for l: String in data["levels"]:
		if data["levels"][l]["job"] == job:
			return l
	return ""


## {level: pupils} of the living.
func pupils(people: Array) -> Dictionary:
	var out := {}
	for l: String in data["levels"]:
		out[l] = people.filter(func(p: Dictionary) -> bool: return is_pupil(p, l)).size()
	return out


func is_pupil(p: Dictionary, level: String) -> bool:
	var ages: Array = data["levels"][level]["ages"]
	return not p.get("tourist", false) and str(p.get("job", "")) == "" and str(p.get("status", "")) in ["child", "student"] \
		and int(p["age"]) >= int(ages[0]) and int(p["age"]) <= int(ages[1])


## Teachers each level needs. A level with few pupils joins a compatible one.
func posts(count: Dictionary) -> Dictionary:
	var out := {}
	for l: String in count:
		var n := int(count[l])
		out[l] = ceili(n / float(data["class_max"])) if n >= int(data["few"]) or (n > 0 and (data["levels"][l]["with"] as Array).is_empty()) else 0
	for l: String in count:
		if int(count[l]) > 0 and out[l] == 0 and not (data["levels"][l]["with"] as Array).any(func(o: String) -> bool: return out[o] > 0):
			out[l] = 1
	return out


## Years of experience at `level`: those before the game by age, then the
## real ones; years at another level count half.
func years(p: Dictionary, level: String) -> float:
	var out := maxf(0.0, (int(p.get("age", 30)) - 26) / 2.0)
	for l: String in p.get("taught", {}):
		out += float(p["taught"][l]) / 52.0 * (1.0 if l == level else 0.5)
	return out


## How good a teacher is, 0..1.
func skill(p: Dictionary, level: String) -> float:
	var q: Dictionary = data["quality"]
	return clampf(float(q["base"]) + float(q["talent"]) * int(p.get("social", {}).get("teaching", 50)) / 100.0
		+ float(q["experience"]) * minf(years(p, level) / float(q["full_years"]), 1.0), 0.0, 1.0)


## Share of the wage on top of the base: years in the town's school, and a
## second level to look after.
func raise(p: Dictionary, covering: bool) -> float:
	var weeks := 0.0
	for l: String in p.get("taught", {}):
		weeks += float(p["taught"][l])
	var r: Dictionary = data["raise"]
	return minf(floorf(weeks / 52.0) * float(r["year"]), float(r["most"])) + (float(r["cover"]) if covering else 0.0)


## Who teaches each level this week. `here` {level: [skills of the teachers
## present]}, `can_pay`: the Comune can afford outside teachers.
## Returns {level: {how, by, quality, pupils, subs}}; how: own, joined, sub,
## none, or "" without pupils.
func cover(count: Dictionary, here: Dictionary, can_pay: bool) -> Dictionary:
	var need := posts(count)
	var q: Dictionary = data["quality"]
	var out := {}
	for l: String in count:
		var n := int(count[l])
		var r := {"how": "", "by": l, "quality": 0.0, "pupils": n, "subs": 0}
		out[l] = r
		if n == 0:
			continue
		var own: Array = here.get(l, [])
		if not own.is_empty():
			r["how"] = "own"
			r["subs"] = maxi(0, int(need[l]) - own.size()) if can_pay else 0
			r["quality"] = (_mean(own) * own.size() + float(q["sub"]) * int(r["subs"])) / (own.size() + int(r["subs"])) * _room(n, own.size() + int(r["subs"]))
			continue
		var best := ""
		for o: String in data["levels"][l]["with"]:
			if not (here.get(o, []) as Array).is_empty() and (best == "" or int(count[o]) < int(count[best])):
				best = o
		var room := 0.0 if best == "" else _room(n + int(count[best]), (here[best] as Array).size())
		if best != "" and (room >= 1.0 or int(need[l]) == 0 or not can_pay):
			r["how"] = "joined"
			r["by"] = best
			r["quality"] = _mean(here[best]) * float(q["joined"]) * room
		elif can_pay:
			r["how"] = "sub"
			r["subs"] = maxi(int(need[l]), 1)
			r["quality"] = float(q["sub"])
		else:
			r["how"] = "none"
			r["quality"] = float(q["none"])
	return out


func _room(n: int, teachers: int) -> float:
	return clampf(teachers * float(data["class_max"]) / maxf(n, 1.0), 0.5, 1.0)


static func _mean(a: Array) -> float:
	return a.reduce(func(x: float, y: float) -> float: return x + y, 0.0) / maxi(a.size(), 1)


## What a pupil has learned (0..100) drifts towards the quality of the lessons.
func learn(marks: float, quality: float, weeks: float) -> float:
	return lerpf(marks, quality * 100.0, 1.0 - pow(1.0 - 1.0 / float(data["learn_weeks"]), weeks))


## How the school stands, for the player. `state` is what cover() returned.
func text(state: Dictionary) -> String:
	var lines := PackedStringArray()
	for l: String in state:
		var r: Dictionary = state[l]
		if str(r["how"]) == "":
			continue
		var how := str(data["words"][r["how"]])
		if r["how"] == "joined":
			how = how % r["by"]
		elif r["how"] == "own" and int(r["subs"]) > 0:
			how += " e un supplente"
		lines.append("%s: %d alunni, %s. Lezioni %s." % [l.capitalize(), int(r["pupils"]), how,
			"buone" if float(r["quality"]) >= 0.65 else ("discrete" if float(r["quality"]) >= 0.5 else "scarse")])
	return "\n".join(lines)
