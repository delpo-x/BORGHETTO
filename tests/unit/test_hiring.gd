extends "res://tests/framework/test_case.gd"
## Vacancies, hiring and layoffs (D-077).

const Hiring := preload("res://scripts/economy/hiring.gd")
const VillagerMoney := preload("res://scripts/economy/villager_money.gd")

var h: RefCounted
var vm: RefCounted
var jobs := {
	"clerk": {"id": "clerk", "slots": 2, "physical_class": "office", "workplace": "bld_x", "age_min": 20, "age_max": 60},
	"doctor": {"id": "doctor", "slots": 1, "physical_class": "office", "workplace": "bld_x", "age_min": 30, "age_max": 70},
}


func before_each() -> void:
	h = Hiring.new()
	h.load_default()
	vm = VillagerMoney.new()
	vm.load_default()


func _eco(cents: int) -> Dictionary:
	return {"accounts": {"bld_x": cents}, "ledger": []}


func _people() -> Array:
	return [{"id": "a", "job": "clerk", "status": "worker", "age": 40},
		{"id": "u1", "job": "", "status": "unemployed", "age": 30},
		{"id": "u2", "job": "", "status": "unemployed", "age": 64},
		{"id": "kid", "job": "", "status": "student", "age": 15}]


func test_data_loads() -> void:
	assert_true(h.errors.is_empty(), ", ".join(h.errors))


func test_a_rich_employer_hires_an_eligible_unemployed() -> void:
	var r: Dictionary = h.week(_people(), jobs, _eco(100000000), vm, 18, 1, 5)
	assert_eq(r["hired"], [["u1", "clerk"]], "solo chi ha l'età giusta")
	assert_eq(int(r["vacant"]["doctor"]), 1, "le professioni chiuse restano vacanti")
	assert_eq(int(r["vacant"]["clerk"]), 0)


func test_a_poor_employer_does_not_hire_and_lets_go() -> void:
	var r: Dictionary = h.week(_people(), jobs, _eco(1000), vm, 18, 1, 5)
	assert_eq(r["hired"], [])
	assert_eq(r["let_go"], ["a"])
	var mid: int = vm.wage(jobs["clerk"]) * 3
	r = h.week(_people(), jobs, _eco(mid), vm, 18, 1, 5)
	assert_eq(r["let_go"], [], "paga questa settimana")
	assert_eq(r["hired"], [], "ma non ha la riserva per assumere")


func test_the_player_holds_a_slot_and_can_be_let_go() -> void:
	var people := _people()
	people.append({"id": "player", "job": "clerk", "status": "worker", "age": 30, "hired_day": 9})
	var r: Dictionary = h.week(people, jobs, _eco(100000000), vm, 18, 1, 10)
	assert_eq(r["hired"], [], "il giocatore occupa il secondo posto")
	r = h.week(people, jobs, _eco(1000), vm, 18, 1, 10)
	assert_eq(r["let_go"], ["player"], "l'ultimo assunto è il primo a uscire")
