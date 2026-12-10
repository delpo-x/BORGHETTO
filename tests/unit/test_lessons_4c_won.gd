extends "res://tests/framework/test_case.gd"
## P2 step 4C, variant A corrected (external copy only): the six cases of
## FASE_2_P2_PASSO4C_VARIANTE_A_PIANO.md, section 2. demand_for gives the
## potential demand (clients) and the contestable one (won); with the
## register the founding score is won, with no second cut for the rivals.

const Caps := preload("res://scripts/enterprise/capabilities.gd")
const FakeTown := preload("res://tests/support/fake_town.gd")
const Drive := preload("res://tests/support/services_drive.gd")
const Services := preload("res://scripts/enterprise/services.gd")
const Lessons := preload("res://scripts/enterprise/lessons.gd")
const Founder := preload("res://scripts/enterprise/founder.gd")
const Hours := preload("res://scripts/enterprise/hours.gd")

const SKILL := "wood"
const LV := 80.0
const J := "j"
const LEARNERS := ["w0", "w1", "w2", "w3"]

var caps: RefCounted
var town: RefCounted
var d: RefCounted


func before_each() -> void:
	Hours.off = false
	caps = Caps.new()
	caps.load_default()
	town = FakeTown.new(12, 5)
	town.now = 0
	d = Drive.new(town, caps)
	town.money["hh_j"] = 400000
	town.people[J] = {"account": "hh_j", "age": 50, "skills": {SKILL: LV}, "busy": 30.0, "fame": 50.0}
	for w: String in LEARNERS:
		town.money["hh_" + w] = 400000
		town.people[w] = {"account": "hh_" + w, "age": 30, "skills": {SKILL: 20.0}, "busy": 0.0, "fame": 50.0}


## A firm teaching the skill, its tutor at `lv` with `hours` a week in it.
func _rival(id: String, lv: float, hours: float = 8.0) -> String:
	town.money["hh_" + id] = 400000
	town.people[id] = {"account": "hh_" + id, "age": 45, "skills": {SKILL: lv}, "busy": 30.0, "fame": 50.0}
	return d.found([{"title": "Corso", "need": "learn", "steps": [{"do": "teach", "skill": SKILL}]}], [[id, 10000, hours]], 0)["id"]


## One turn, then the four learners look for lessons (the wish).
func _turn() -> void:
	town.now += roundi(float(town.weeks()) * 7.0)
	Services.week(d.reg, d.s, caps, town)
	for w: String in LEARNERS:
		Lessons.wish_note(d.s, town, w, SKILL, "test")


func _dm(with_reg: bool = true) -> Dictionary:
	return Lessons.demand_for(d.s, caps, town, J, SKILL, LV, d.reg if with_reg else {})


func _score() -> float:
	var sk: Dictionary = town.people[J]["skills"]
	return float(Founder.learn_scores(d.reg, d.s, caps, town, J, sk, Founder.ideas(sk, caps, town)).get(SKILL, -1.0))


## The worth the new firm of j would have for `p`, as demand_for counts it.
func _mine(p: String) -> float:
	var dm := _dm()
	var money := Lessons.budget(d.s, caps, town, str(town.person(p)["account"]))
	return float(Lessons._worth(Lessons._d(caps), {"way": "firm", "tutor": J, "firm": "", "source": "mentor", "by": LV, "price": int(dm["price"])},
		town.skill(p, SKILL), money, Lessons.trust(d.s, town, p, J), Lessons.results(d.s, town, p, J))["worth"])


func test_a_weaker_rival_is_won() -> void:
	_rival("r40", 40.0)
	_turn()
	var dm := _dm()
	assert_eq(int(dm["clients"]), 4, "domanda potenziale: 4")
	assert_eq(int(dm["won"]), 4, "tutti e 4 sceglierebbero la nuova impresa")
	assert_eq(_score(), 4.0, "punteggio = won, non diviso per 2")


func test_a_tie_follows_choose() -> void:
	var fid := _rival("r80", LV, 20.0)  # 20 hours: the price rounds to the same worth as the founder's
	_turn()
	var ways: Array = Lessons.ways(d.reg, d.s, caps, town, "w0", SKILL)
	var rival: Dictionary = ways.filter(func(o: Dictionary) -> bool: return o["firm"] == fid)[0]
	assert_eq(float(rival["worth"]), _mine("w0"), "condizione iniziale: pareggio esatto fra rivale e nuova impresa")
	assert_eq(str(Lessons.choose(d.reg, d.s, caps, town, "w0", SKILL).get("firm", "")), fid, "choose a parità sceglie l'impresa esistente")
	assert_eq(int(_dm()["won"]), 0, "a parità la nuova impresa non conquista nessuno")
	assert_eq(int(_dm()["clients"]), 4, "la domanda potenziale resta 4")
	assert_eq(_score(), 0.0, "punteggio 0")


func test_a_better_rival_keeps_them() -> void:
	_rival("r95", 95.0)
	_turn()
	var dm := _dm()
	assert_eq(int(dm["clients"]), 4, "domanda potenziale: 4")
	assert_eq(int(dm["won"]), 0, "il rivale migliore li tiene")
	assert_eq(_score(), 0.0, "punteggio 0")


func test_a_two_rivals_no_double_cut() -> void:
	_rival("r40", 40.0)
	_rival("r50", 50.0)
	_turn()
	assert_eq(Lessons.serving(d.reg, d.s, caps, town, SKILL), 2, "condizione iniziale: due imprese servono")
	assert_eq(int(_dm()["won"]), 4, "tutti e 4 sceglierebbero la nuova impresa")
	assert_eq(_score(), 4.0, "punteggio 4, non 4/3")


func test_a_full_rival_frees_them() -> void:
	var fid := _rival("r95", 95.0, 1.0)  # one hour a week: less than a cycle needs
	_turn()
	var ways: Array = Lessons.ways(d.reg, d.s, caps, town, "w0", SKILL)
	assert_true(ways.all(func(o: Dictionary) -> bool: return o["firm"] != fid), "senza ore il rivale non è un'alternativa")
	assert_eq(int(_dm()["won"]), 4, "senza capacità il rivale non toglie clienti")


func test_a_rival_with_hours_keeps_them() -> void:
	_rival("r95", 95.0, 8.0)  # the same rival with hours: the counterpart of the test above
	_turn()
	assert_eq(int(_dm()["won"]), 0, "con le ore il rivale migliore li tiene")


## Without the register there is no rival to compare with: won is clients.
## A technical case only: the game always passes the register.
func test_no_reg_won_equals_clients() -> void:
	_rival("r80", LV)
	_turn()
	var dm := _dm(false)
	assert_eq(int(dm["clients"]), 4, "senza registro: domanda potenziale 4")
	assert_eq(int(dm["won"]), int(dm["clients"]), "senza registro won = clients")
