extends RefCounted
## Daily routine v1 (GDD §4, Phase 2). Fixed timetable by occupation; the
## free daytime it gives back as "home" is filled by needs.gd (D-041). Returns where a villager is at a minute of the
## day: the id of a place whose door they stand by, or "" when they are out
## of sight (asleep indoors, at work out of town, in a building with no door
## on the map). Villagers jump between places: there is no walking yet.

const NIGHT_START := 22 * 60
const NIGHT_END := 7 * 60
const SCHOOL := "bld_scuola"


## `workplaces` maps job id -> workplace id (from jobs.json).
## On a holiday (D-050) nobody goes to school and only `holiday_jobs` work.
static func where(p: Dictionary, minute: int, workplaces: Dictionary, holiday: bool = false,
		holiday_jobs: Array = []) -> String:
	var home: String = p["home"]
	if minute >= NIGHT_START or minute < NIGHT_END:
		return ""
	if holiday and not holiday_jobs.has(p["job"]):
		return home
	var age := int(p["age"])
	if p["job"] != "":
		if _between(minute, 8 * 60, 13 * 60) or _between(minute, 15 * 60, 19 * 60):
			return str(workplaces.get(p["job"], ""))
		return home
	match str(p["status"]):
		"student":
			if age < 19 and _between(minute, 8 * 60, 13 * 60):
				return SCHOOL
		"child":
			if age >= 3 and _between(minute, 8 * 60, 13 * 60):
				return SCHOOL
		"commuter":
			if _between(minute, 7 * 60 + 30, 18 * 60 + 30):
				return ""
	return home


## The school of that age (D-162): all four are in the town's school building.
static func grade(age: int) -> String:
	for g: Array in [[3, ""], [6, "asilo"], [11, "elementari"], [14, "medie"], [19, "superiori"]]:
		if age < int(g[0]):
			return g[1]
	return ""


static func workplaces_from(jobs_cat: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for j: Dictionary in jobs_cat["jobs"]:
		out[j["id"]] = str(j.get("workplace", ""))
	return out


static func _between(m: int, a: int, b: int) -> bool:
	return m >= a and m < b
