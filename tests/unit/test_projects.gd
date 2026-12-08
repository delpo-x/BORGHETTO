extends "res://tests/framework/test_case.gd"
## D-127: diary plans that become real events.

const Projects := preload("res://scripts/social/projects.gd")
const TownEvents := preload("res://scripts/simulation/town_events.gd")
const Diary := preload("res://scripts/social/diary.gd")

var pj: RefCounted


func before_each() -> void:
	pj = Projects.new()
	pj.load_default()


func test_every_project_has_its_event() -> void:
	var t := TownEvents.new()
	assert_true(t.load_default())
	assert_eq(pj.data["projects"].size(), 8)
	for k: Dictionary in pj.data["projects"]:
		assert_true(not t.event(k["event"]).is_empty(), k["id"])
	for date in range(0, 7 * 520, 7):
		assert_true(not t.pick(date, 7, {"poor": true, "crimes": true, "holiday": true}, {}, 3) in ["festa_tua", "torneo", "sfiducia", "sagra", "matrimonio", "nozze_tue"])


func test_titles() -> void:
	assert_eq(pj.from_title("Una festa in piazza").get("id"), "festa")
	assert_eq(pj.from_title("Festa di nozze").get("id"), "nozze")
	assert_eq(pj.from_title("La sagra").get("id"), "sagra")
	assert_eq(pj.from_title("Pulire il paese").get("id"), "pulizie")
	assert_eq(pj.from_title("Comprare casa"), {})
	assert_eq(pj.from_title("Fare una manifestazione"), {})


func test_who_helps() -> void:
	var plan := {"title": "Festa", "steps": []}
	Projects.start(plan, "festa")
	var pr: Dictionary = plan["project"]
	var friend := {"familiarity": 60, "warmth": 40}
	assert_eq(pj.ask(pr, {"id": "k", "age": 17}, friend, 1, 0), "kid")
	assert_eq(pj.ask(pr, {"id": "a", "age": 40}, friend, 1, 80), "yes")
	assert_eq(pj.ask(pr, {"id": "a", "age": 40}, friend, 1, 80), "already")
	assert_eq(pj.ask(pr, {"id": "b", "age": 40}, {}, 1, 80), "no")
	assert_eq(pj.ask(pr, {"id": "b", "age": 40}, {}, 1, 0), "again")
	assert_eq(pj.ask(pr, {"id": "b", "age": 40}, {"warmth": -50}, 2, 80), "cold")
	assert_eq(pr["helpers"], ["a"])


func test_saved_with_the_diary() -> void:
	var d := Diary.empty()
	Diary.add_plan(d, "Nota")
	Diary.add_plan(d, "Festa")
	Projects.start(d["plans"][1], "festa")
	pj.ask(d["plans"][1]["project"], {"id": "a", "age": 40}, {}, 3, 0)
	assert_eq(Diary.from_saved(JSON.parse_string(JSON.stringify(d))), d)
	assert_eq(Projects.current(d["plans"])["title"], "Festa")
	d["plans"][1]["project"]["stage"] = "done"
	assert_eq(Projects.current(d["plans"]), {})
	d["plans"][1]["project"] = {"stage": "x"}
	assert_true(not Diary.from_saved(d)["plans"][1].has("project"))


func test_helpers_come_first() -> void:
	var t := TownEvents.new()
	t.load_default()
	var free: Array = []
	for i in 60:
		free.append({"id": "p%d" % i, "age": 40, "household": "h%d" % i, "traits": {"extraversion": 95}})
	free[7]["traits"]["extraversion"] = 5
	assert_true(t.crowd("torneo", free, 1, 1, ["p7"]).has("p7"))


func test_strangers_do_not_sign_against_the_mayor() -> void:
	var pr := {"id": "sfiducia", "helpers": [], "asked": {}}
	assert_eq(pj.ask(pr, {"id": "a", "age": 40}, {}, 1, 0), "stranger")
	assert_eq(pj.ask(pr, {"id": "a", "age": 40}, {"familiarity": 30}, 2, 0), "yes")
