extends "res://tests/framework/test_case.gd"
## Register of enterprises and the conversion of older saves (D-179).

const Registry := preload("res://scripts/enterprise/registry.gd")
const Business := preload("res://scripts/economy/business.gd")
const Hiring := preload("res://scripts/economy/hiring.gd")
const VillagerMoney := preload("res://scripts/economy/villager_money.gd")
const PlayerWork := preload("res://scripts/economy/player_work.gd")
const WorldSave := preload("res://scripts/persistence/world_save.gd")

const DEF := {"id": "bees", "label": "Apicoltura", "staff": "Apicoltore", "class": "office", "slots": 2, "weight": 3, "equipment": 100}


func test_ids_places_and_definitions() -> void:
	var st := Registry.empty()
	var a := Registry.open(st, DEF, "loc_a", "bld_a", "p1", 1)
	assert_true(Registry.open(st, DEF, "loc_a", "bld_a", "p2", 1).is_empty(), "posto occupato")
	var b := Registry.open(st, DEF, "", "", "p2", 2)
	var c := Registry.open(st, DEF, "", "", "p3", 2)
	assert_eq(st["firms"].size(), 3, "senza locale non ci si intralcia")
	assert_eq(a["services"], b["services"], "stessa definizione, una volta sola")
	Registry.close(st, a["id"], 3)
	Registry.close(st, b["id"], 3)
	assert_eq(st["services"].size(), 1)
	var d := Registry.open(st, DEF, "loc_a", "bld_a", "p1", 4)
	assert_false(d["id"] in [a["id"], b["id"], c["id"]], "un identificativo non torna mai")
	assert_eq(Registry.from_saved(JSON.parse_string(JSON.stringify(st))), st)


func test_shares_always_add_up() -> void:
	var st := Registry.empty()
	assert_true(Registry.open(st, DEF, "", "", "a", 1, [{"who": "a", "share": 5000}]).is_empty())
	var f := Registry.open(st, DEF, "", "", "a", 1, [{"who": "a", "share": 3334}, {"who": "b", "share": 3333}, {"who": "c", "share": 3333}])
	var sum := 0
	for x: Array in Registry.split(f, 100):
		sum += int(x[1])
	assert_eq(sum, 100)
	assert_false(Registry.pass_share(f, "b", "c", 4000, 2))
	assert_true(Registry.pass_share(f, "a", "c", 3334, 2))
	assert_eq(f["owner"], "c")
	assert_true(Registry.fair(f["owners"]) and not Registry.owns(f, "a"))


func test_bad_firms_are_kept_aside() -> void:
	var st := Registry.empty()
	Registry.open(st, DEF, "", "", "a", 1)
	st["firms"].append({"id": "ent_9"})
	var back := Registry.from_saved(JSON.parse_string(JSON.stringify(st)))
	assert_eq([back["firms"].size(), back["lost"].size()], [1, 1])


func test_old_saves_keep_tills_and_jobs() -> void:
	var biz := Business.new()
	biz.load_default()
	var old := [{"id": "loc_portici_nord", "type": "cafe", "building": "x", "opened": 3.0, "missed": 1.0, "owner": "p1"},
		{"id": "loc_casa_p2", "type": "gone", "building": "y", "opened": 4.0, "missed": 0.0, "owner": "p2"},
		{"id": "loc_portici_nord", "type": "cafe"}, "boh"]
	var st := Registry.migrate(old, biz.type_of)
	var f: Dictionary = st["firms"][0]
	assert_eq([f["account"], Registry.job(f), f["missed"], f["opened"], f["owner"]], ["loc_portici_nord", "loc_portici_nord_staff", 1, 3, "p1"])
	assert_eq([st["firms"][1]["state"], st["lost"].size()], ["suspended", 2])
	Registry.revive(st, func(id: String) -> Dictionary: return DEF if id == "gone" else {}, 9)
	assert_eq([st["firms"][1]["state"], Registry.kind(st, st["firms"][1])["label"]], ["open", "Apicoltura"])
	assert_eq(Registry.migrate(null, biz.type_of), Registry.empty())


func test_owner_stays_and_young_firms_hire() -> void:
	var h := Hiring.new()
	h.load_default()
	var vm := VillagerMoney.new()
	vm.load_default()
	var st := Registry.empty()
	var f := Registry.open(st, DEF, "", "", "o", 1)
	var job := Business.job_of(f, {"name": "x", "class": "office"})
	var jobs := {job["id"]: job}
	var boss := {"id": "o", "job": job["id"], "status": "worker", "age": 40}
	var r: Dictionary = h.week([boss], jobs, {"accounts": {"ent_1": 0}}, vm, 18, 1, 5, {}, Callable(), {"o": ["ent_1"]})
	assert_eq(r["let_go"], [])
	var eco := {"accounts": {"ent_1": vm.wage(job) * 4}}
	var free := {"id": "u", "job": "", "status": "unemployed", "age": 30}
	assert_eq(h.week([free], jobs, eco, vm, 18, 1, 5)["hired"], [])
	assert_eq(h.week([free], jobs, eco, vm, 18, 1, 5, {}, Callable(), {}, {"ent_1": true})["hired"].size(), 1)
	f["hours"]["o"] = 10
	assert_eq(Business.job_of(f, {"name": "x", "class": "office"})["slots"], 1, "il posto del titolare resta suo")


func test_notice_is_saved_and_newer_saves_are_refused() -> void:
	var s := PlayerWork.from_saved({"job": "j", "notice": 7.0, "next": "k"})
	assert_eq([s["notice"], s["next"]], [7, "k"])
	assert_false(PlayerWork.from_saved({"job": "j"}).has("notice"))
	var path := "user://test_registry.json"
	var w := WorldSave.new()
	assert_true(w.save(path, {"world_seed": 1, "generator_version": 1, "people": [], "households": [], "enterprise": {"v": 99}}))
	assert_true(w.load_for(path, 1, 1).is_empty())
	assert_true(WorldSave.keep_copy(path, path + ".copy"))
	DirAccess.remove_absolute(path)
	assert_true(WorldSave.keep_copy(path, path + ".copy"), "la copia già fatta basta")
	DirAccess.remove_absolute(path + ".copy")
	DirAccess.remove_absolute(path + ".bak")
