extends "res://tests/framework/test_case.gd"
## D-061: funerals and inheritance.

const Funerals := preload("res://scripts/simulation/funerals.gd")
const Lifecycle := preload("res://scripts/simulation/lifecycle.gd")

var f: RefCounted
var by_id: Dictionary
var households: Array


func before_each() -> void:
	f = Funerals.new()
	f.load_default()
	# Old Rosa lives alone; her son Marco and daughter Anna each have a home.
	by_id = {
		"rosa": {"id": "rosa", "age": 88, "gender": "F", "household": "hh_1", "parents": [], "partner": "", "job": "", "last_job": "baker"},
		"marco": {"id": "marco", "age": 60, "gender": "M", "household": "hh_2", "parents": ["rosa"], "partner": "", "job": "baker"},
		"anna": {"id": "anna", "age": 55, "gender": "F", "household": "hh_3", "parents": ["rosa"], "partner": "", "job": ""},
		"zeno": {"id": "zeno", "age": 40, "gender": "M", "household": "hh_4", "parents": [], "partner": "", "job": "baker"},
		"ugo": {"id": "ugo", "age": 40, "gender": "M", "household": "hh_5", "parents": [], "partner": "", "job": "clerk"}}
	households = [{"id": "hh_1", "members": []}, {"id": "hh_2", "members": ["marco"]}, {"id": "hh_3", "members": ["anna"]},
		{"id": "hh_4", "members": ["zeno"]}, {"id": "hh_5", "members": ["ugo"]}]
	by_id["rosa"]["deceased"] = true


func test_data_loads() -> void:
	assert_true(f.errors.is_empty(), ", ".join(f.errors))


func test_mourners_are_family_and_coworkers() -> void:
	var rite: Dictionary = f.plan("rosa", by_id, 5, {"baker": "bld_portici_nord", "clerk": "bld_municipio"})
	assert_eq(rite["mourners"], ["anna", "marco", "zeno"])
	assert_eq(Funerals.attending([rite], "zeno", 5, 620)["who"], "rosa")
	assert_eq(Funerals.attending([rite], "zeno", 5, 800), {}, "dopo il funerale no")
	assert_eq(Funerals.attending([rite], "ugo", 5, 620), {}, "chi non la conosceva no")


func test_family_pays_then_children_inherit() -> void:
	var eco := {"accounts": {"hh_1": 1000000, "hh_2": 0, "hh_3": 0, "fuori": 0, "parrocchia": 0}, "ledger": []}
	var res: Dictionary = f.settle(eco, "rosa", by_id, households, 5)
	var acc: Dictionary = res["state"]["accounts"]
	assert_eq(int(res["paid"]), 320000)
	assert_eq(int(acc["hh_1"]), 0)
	assert_eq(int(acc["hh_2"]), 340000)
	assert_eq(int(acc["hh_3"]), 340000)
	var total := 0
	for a: String in acc:
		total += int(acc[a])
	assert_eq(total, 1000000, "il denaro non si crea né si perde")


func test_money_stays_with_whoever_is_left_or_goes_to_the_state() -> void:
	households[0]["members"] = ["badante"]
	assert_eq(Funerals.heirs("rosa", by_id, households), [], "resta a chi vive in casa")
	households[0]["members"] = []
	by_id.erase("marco")
	by_id.erase("anna")
	assert_eq(Funerals.heirs("rosa", by_id, households), ["fuori"], "senza eredi: allo Stato")
	assert_eq(Funerals.heirs("rosa", by_id, households, "player"), ["player"], "il coniuge giocatore eredita")


func test_player_inherits_as_parent_and_spouse() -> void:
	households[0]["members"] = []
	var kid := {"id": "kid", "household": "hh_1", "parents": ["player", "anna"], "alive": true}
	var solo := {"kid": kid}
	assert_eq(Funerals.heirs("kid", solo, households), ["player"], "figlio del giocatore senza altri: al giocatore")
	assert_true(Funerals.heirs("rosa", by_id, households, "player").has("player"), "il coniuge divide con i figli")
