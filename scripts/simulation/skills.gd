extends RefCounted
## Skills, learning and experience (D-169): the same rules for villagers and
## player. Works on the person dictionary:
##   gift: {skill: 0..100}                       predisposition from the parents
##   skills: {id: [knowledge, competence, experience]}
##   idle: {field: weeks without using it}
## Learning: what is left to learn, u = 1 - value / cap, shrinks as u' = -k u^3,
## so progress is fast at first and slow near the top. Pure: no randomness
## except hashes of the world seed.

const PATH := "res://data/definitions/simulation/skills.json"

var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	data = v if typeof(v) == TYPE_DICTIONARY and int(v.get("schema_version", -1)) == 1 else {}
	return not data.is_empty()


func def(id: String) -> Dictionary:
	return data["skills"].get(id, data["fields"].get(id, data["arts"].get(id, {})))


func field(job: String) -> String:
	return str(data["jobs"].get(trade(job), [""])[0])


## The trade a job trains: the player's helper jobs and the staff of new
## shops count as one of the town's.
func trade(job: String) -> String:
	return "supermarket_manager" if job.ends_with("_staff") else str(data["helpers"].get(job, job))


## Gives `p` a past: gifts from the parents in `by_id` (or drawn), then the
## years lived so far at home, at school and at their job. Once per person.
func ensure(p: Dictionary, seed: int, by_id: Dictionary = {}) -> void:
	if p.has("skills") and p.get("gift", {}).has("painting"):
		return
	var folks: Array = (p.get("parents", []) as Array).filter(func(i: String) -> bool: return by_id.get(i, {}).has("gift"))
	p.get_or_add("gift", {})
	for id: String in data["skills"].keys() + data["fields"].keys() + data["arts"].keys():
		if p["gift"].has(id):
			continue  # older saves only miss the talent for the arts (D-175)
		var a := absi(hash([seed, p["id"], id, "dote"]))
		var draw := (a % 101 + (a / 101) % 101) / 2.0  # most people are average
		var base := 50.0
		for f: String in folks:
			base += (float(by_id[f]["gift"].get(id, 50.0)) - 50.0) / folks.size()
		p["gift"][id] = roundi(clampf(draw if folks.is_empty() else base + (draw - 50.0) * 0.6, 0.0, 100.0))
	if p.has("skills"):
		return
	p["skills"] = {}
	p["idle"] = {}
	var age := float(p.get("age", 30))
	_hours(p, data["school"], "school", clampf(age - 6.0, 0.0, 13.0) * 36.0, 0.6)
	_hours(p, data["life"], "life", maxf(0.0, age - 14.0) * 52.0)
	for id: String in data["skills"]:
		var s := str(data["skills"][id].get("social", ""))
		if s != "" and p.get("social", {}).has(s):
			var v := float(p["social"][s])
			p["skills"][id] = [v, v, v]
	var job := str(p.get("job", ""))
	if job != "":
		degree(p, job, 100.0 if field(job) != "" else 0.0)
		work(p, job, (maxf(0.0, age - 20.0) * 0.5 + 0.5) * 52.0)
	sync(p)


## How easily `p` learns `id`, 0..100: gift, body potential and character.
func predisposition(p: Dictionary, id: String) -> float:
	var d := def(id)
	var sum := 0.0
	var n := 0
	for b: String in d.get("body", []):
		sum += float(p.get("potential", {}).get(b, 60.0)) - 10.0
		n += 1
	for t: String in d.get("traits", []):
		sum += float(p.get("traits", {}).get(t, 50.0))
		n += 1
	var gift := float(p.get("gift", {}).get(id, 50.0))
	return clampf(gift if n == 0 else 0.6 * gift + 0.4 * sum / n, 0.0, 100.0)


## Knowledge, competence, experience.
func values(p: Dictionary, id: String) -> Array:
	return p.get("skills", {}).get(id, [0.0, 0.0, 0.0])


func level(p: Dictionary, id: String) -> float:
	var v := values(p, id)
	var w: Array = data["level"]
	return float(v[0]) * float(w[0]) + float(v[1]) * float(w[1]) + float(v[2]) * float(w[2])


## `hours` on `id`. `focus` 0..: attention, rest and how well it went; `by`:
## level of who teaches, nobody can take you beyond it.
func learn(p: Dictionary, id: String, source: String, hours: float, focus: float = 1.0, by: float = 100.0) -> void:
	if hours <= 0.0:
		return
	var s: Dictionary = data["sources"][source]
	var v: Array = values(p, id).duplicate()
	for i in 3:
		var cap := minf(float(s["cap"][i]), by)
		if float(v[i]) >= cap:
			continue
		var u := 1.0 - float(v[i]) / cap
		var k := float(data["rate"]) / 100.0 * hours * float(s["gain"][i]) * focus * (0.5 + predisposition(p, id) / 100.0)
		v[i] = snappedf(cap * (1.0 - u / sqrt(1.0 + 2.0 * k * u * u)), 0.001)
	p["skills"][id] = v
	if p.get("idle", {}).has(id):
		p["idle"][id] = 0.0


func _hours(p: Dictionary, table: Dictionary, source: String, weeks: float, focus: float = 1.0) -> void:
	for id: String in table:
		learn(p, id, source, float(table[id]) * weeks, focus)


func school(p: Dictionary, weeks: float, quality: float) -> void:
	_hours(p, data["school"], "school", weeks * 0.7, quality)


## Weeks at a job: its field and the skills it favours.
func work(p: Dictionary, job: String, weeks: float, focus: float = 1.0) -> void:
	var f := field(job)
	if f == "":
		return
	var fav: Array = data["jobs"][trade(job)][1]
	learn(p, f, "work", float(data["work_hours"][0]) * weeks, focus)
	for id: String in fav:
		learn(p, id, "work", float(data["work_hours"][1]) / fav.size() * weeks, focus)
	p["idle"][f] = 0.0


## Weeks of study or training for a job.
func degree(p: Dictionary, job: String, weeks: float) -> void:
	if field(job) != "":
		learn(p, field(job), "degree", 25.0 * weeks)
		p["idle"][field(job)] = 0.0


## How good `p` is at `job`, 0..1.
func able(p: Dictionary, job: String) -> float:
	var f := field(job)
	if f == "":
		return 0.5
	var fav: Array = data["jobs"][trade(job)][1]
	var w: Array = data["work"]
	var sum := 0.0
	for id: String in fav:
		sum += level(p, id)
	return clampf((float(w[0]) * level(p, f) + float(w[1]) * sum / fav.size() + float(w[2]) * predisposition(p, f)) / 100.0, 0.0, 1.0)


## A stretch of ordinary life: everyday practice, fields left unused.
func live(p: Dictionary, weeks: float) -> void:
	if int(p.get("age", 30)) >= 14:
		_hours(p, data["life"], "life", weeks)
	var d: Dictionary = data["decay"]
	for f: String in p["idle"]:
		p["idle"][f] = float(p["idle"][f]) + weeks
		var late := minf(weeks, float(p["idle"][f]) - float(d["weeks"]))
		var v: Array = p["skills"].get(f, [0.0, 0.0, 0.0])
		if late > 0.0 and float(v[1]) > float(d["floor"]):
			v[1] = maxf(float(d["floor"]), float(v[1]) * pow(1.0 - float(d["year"]), late / 52.0))


## The social abilities used in conversations follow the skills.
func sync(p: Dictionary) -> void:
	for id: String in data["skills"]:
		var s := str(data["skills"][id].get("social", ""))
		if s != "" and p.has("social"):
			p["social"][s] = roundi(level(p, id))


## What a villager chooses to get better at this year: {id, way, by} or {}.
## `home`: the people they live with.
func choice(p: Dictionary, home: Array, seed: int, year: int) -> Dictionary:
	var t: Dictionary = p.get("traits", {})
	if int(p.get("age", 0)) < 14 or int(t.get("ambition", 50)) + int(t.get("curiosity", 50)) < int(data["improve"]["keen"]):
		return {}
	var h := absi(hash([seed, p["id"], year, "migliorarsi"]))
	var ids: Array = []
	var job := str(p.get("job", ""))
	if field(job) != "" and int(t.get("ambition", 50)) >= int(t.get("curiosity", 50)):
		ids = [field(job)] + (data["jobs"][trade(job)][1] as Array)
		ids.sort_custom(func(a: String, b: String) -> bool: return level(p, a) < level(p, b))
	else:  # a hobby: one of the five things they are most cut out for
		ids = (data["skills"] as Dictionary).keys()
		ids.sort_custom(func(a: String, b: String) -> bool: return predisposition(p, a) > predisposition(p, b))
		ids = [ids[h % 5]]
	var id: String = ids[0]
	for o: Dictionary in home:
		if o["id"] != p["id"] and o.has("skills") and level(o, id) >= level(p, id) + float(data["improve"]["mentor"]):
			return {"id": id, "way": "mentor", "by": level(o, id)}
	return {"id": id, "way": "read" if float(values(p, id)[0]) < float(values(p, id)[1]) else "practice", "by": 100.0}


## The three general skills or fields someone is best at.
func best(p: Dictionary, n: int = 3) -> Array:
	var ids: Array = p.get("skills", {}).keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return level(p, a) > level(p, b))
	return ids.slice(0, n)


func describe(p: Dictionary, id: String) -> String:
	var v := values(p, id)
	return "%s %d (predisposizione %d, conoscenza %d, pratica %d, esperienza %d)" % [def(id)["name"], roundi(level(p, id)),
		roundi(predisposition(p, id)), roundi(v[0]), roundi(v[1]), roundi(v[2])]


## Quality 0..100 of something written by `p`.
func writing(p: Dictionary) -> float:
	var b: Dictionary = data["book"]
	return level(p, "literature") * float(b["literature"]) + level(p, "creativity") * float(b["creativity"]) + level(p, "culture") * float(b["culture"])


## {copies, cents, review} of a book; luck 0..1.
func publish(quality: float, luck: float) -> Dictionary:
	var b: Dictionary = data["book"]
	var copies := int(float(b["copies"]) * pow(quality / 100.0, 4.0) * (0.5 + luck))
	return {"copies": copies, "cents": copies * int(b["cents"]), "review": "un grande libro" if quality >= 75.0 else "un libro che resta in mente" if quality >= 60.0
		else "si legge volentieri" if quality >= 45.0 else "storia debole, stile acerbo" if quality >= 30.0 else "pieno di errori"}
