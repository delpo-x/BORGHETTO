extends "res://tests/framework/test_case.gd"
## Clubs, clans and protection money (D-135).

const Groups := preload("res://scripts/social/groups.gd")

var m: RefCounted


func before_each() -> void:
	m = Groups.new()
	m.load_default()


func _p(id: String, honesty: int, age: int = 40) -> Dictionary:
	return {"id": id, "age": age, "traits": {"honesty": honesty}}


func test_invitations() -> void:
	var club := Groups.found("club")
	assert_eq(m.invite(club, _p("k", 50, 17), {}, 1, 0), "no")
	assert_eq(m.invite(club, _p("a", 90), {}, 1, 0), "yes")
	assert_eq(m.invite(club, _p("a", 90), {}, 2, 0), "already")
	assert_eq(m.invite(club, _p("b", 50), {}, 1, 99), "no")
	assert_eq(m.invite(club, _p("b", 50), {}, 1, 0), "again")


func test_clan_wants_dishonest_friends() -> void:
	var clan := Groups.found("clan")
	var friend := {"familiarity": 40}
	assert_eq(m.invite(clan, _p("k", 10, 17), friend, 1, 0), "no")
	assert_eq(m.invite(clan, _p("a", 20), {}, 1, 0), "no")
	assert_eq(m.invite(clan, _p("b", 20), friend, 1, 0), "yes")
	assert_eq(clan["caught"], "")
	assert_eq(m.invite(clan, _p("c", 80), friend, 1, 0), "shocked")
	assert_eq(clan["caught"], "invite")


func test_racket() -> void:
	var clan := Groups.found("clan")
	var bar := "bld_bar_campanile"
	assert_false(m.can_squeeze(clan, _p("x", 50), bar))
	clan["members"] = ["a", "b"]
	assert_true(m.can_squeeze(clan, _p("x", 50), bar))
	assert_false(m.can_squeeze(clan, _p("x", 50, 17), bar))
	assert_false(m.can_squeeze(clan, _p("x", 50), "bld_scuola"))
	assert_eq(m.squeeze(clan, _p("x", 50), bar, false, 1, 40, 99), "no")
	assert_eq(m.squeeze(clan, _p("x", 50), bar, true, 1, 0, 99), "again")
	assert_eq(m.squeeze(clan, _p("x", 50), bar, true, 2, 40, 99), "yes")
	assert_eq(m.talks(clan, {"a": _p("a", 40), "b": _p("b", 10)}, {"a": 50, "b": 0, bar: 50}), "")
	assert_eq(m.talks(clan, {"a": _p("a", 40), "b": _p("b", 10)}, {"a": 0, "b": 0, bar: 50}), "member")
	assert_eq(m.squeeze(clan, _p("y", 90), "bld_officina", false, 2, 99, 0), "report")


func test_saved() -> void:
	var s := {"mine": Groups.found("clan"), "town": {"leader": "z", "members": ["q"], "joined": true}}
	s["mine"]["asked"] = {"a": 3}
	assert_eq(Groups.from_saved(JSON.parse_string(JSON.stringify(s))), s)
	assert_eq(Groups.from_saved(null), Groups.empty())


func test_racket_follows_the_cash_and_the_deputy_recruits() -> void:
	assert_eq(m.racket(1000), 0)
	assert_true(m.racket(2000000) > m.racket(200000))
	var clan := Groups.found("clan")
	clan["members"] = ["v"]
	assert_eq(m.recruit(clan, [_p("a", 10)], 0), "")
	clan["vice"] = "v"
	assert_eq(m.recruit(clan, [_p("k", 10, 17), _p("b", 90)], 0), "")
	assert_eq(m.recruit(clan, [_p("a", 10)], 99), "")
	assert_eq(m.recruit(clan, [_p("a", 10)], 0), "a")
