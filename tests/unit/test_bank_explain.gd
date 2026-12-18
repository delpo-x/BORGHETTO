extends "res://tests/framework/test_case.gd"
## P6: the bank manager explains a high or low market rate and rent, with the
## causes the game computes, and says nothing near normal.

const Housing := preload("res://scripts/economy/housing.gd")
const Credit := preload("res://scripts/economy/credit.gd")
const Market := preload("res://scripts/economy/market.gd")

var ho: RefCounted
var cr: RefCounted


func before_each() -> void:
	ho = Housing.new()
	ho.load_default()
	cr = Credit.new()
	cr.load_default()


func _cx(k: String) -> String:
	return str(cr.data["explain"][k])


func _hx(k: String) -> String:
	return str(ho.data["explain"][k])


func test_thresholds_are_the_approved_ones() -> void:
	assert_near(float(cr.data["explain"]["loans"]["high"]), 0.09)
	assert_near(float(cr.data["explain"]["loans"]["low"]), 0.07)
	assert_near(float(cr.data["explain"]["mortgage"]["high"]), 0.055)
	assert_near(float(cr.data["explain"]["mortgage"]["low"]), 0.035)
	assert_eq(int(ho.data["explain"]["high"]), 13800)
	assert_eq(int(ho.data["explain"]["low"]), 10200)


func test_rate_near_normal_says_nothing() -> void:
	assert_near(cr.rate(0, 40000000), 0.06, 0.0001)
	assert_near(cr.personal_rate(cr.rate(0, 40000000)), 0.08, 0.0001)
	assert_near(cr.mortgage_rate(cr.rate(0, 40000000)), 0.045, 0.0001)
	assert_eq(cr.explain(0, 40000000, "loans"), "", "prestiti all'8%%: niente")
	assert_eq(cr.explain(0, 40000000, "mortgage"), "", "mutuo al 4,5%%: niente")


func test_rate_high_names_the_larger_cause() -> void:
	assert_true(cr.rate(300000, 40000000) >= 0.07)
	assert_eq(cr.explain(300000, 40000000, "loans"), _cx("high_debt"), "solo debiti")
	assert_true(cr.rate(0, 30000000) >= 0.07)
	assert_eq(cr.explain(0, 30000000, "loans"), _cx("high_savings"), "solo pochi risparmi")
	assert_true(cr.rate(200000, 36000000) >= 0.07)
	assert_eq(cr.explain(200000, 36000000, "loans"), _cx("high_debt"), "pesano di più i debiti")
	assert_true(cr.rate(50000, 32000000) >= 0.07)
	assert_eq(cr.explain(50000, 32000000, "loans"), _cx("high_savings"), "pesano di più i pochi risparmi")


func test_rate_low_is_savings() -> void:
	assert_true(cr.rate(0, 56000000) <= 0.05)
	assert_eq(cr.explain(0, 56000000, "loans"), _cx("low_savings"))
	assert_eq(cr.explain(100000, 80000000, "loans"), _cx("low_savings"), "anche con qualche debito")


func test_rate_line_matches_thresholds_everywhere() -> void:
	for lent in [0, 50000, 150000, 300000, 600000, 2000000]:
		for dep in [1, 5000000, 20000000, 30000000, 36000000, 40000000, 48000000, 56000000, 90000000]:
			var r: float = cr.rate(lent, dep)
			var line: String = cr.explain(lent, dep, "loans")
			assert_eq(cr.explain(lent, dep, "mortgage"), line, "stesso giudizio nei due pannelli: lent %d dep %d" % [lent, dep])
			var shown := float("%.1f" % (cr.personal_rate(r) * 100.0))
			assert_eq(line != "", shown >= 9.0 or shown <= 7.0, "lent %d dep %d rate %.4f" % [lent, dep, r])
			if shown >= 9.0:
				assert_true(line == _cx("high_debt") or line == _cx("high_savings"))
			elif shown <= 7.0:
				assert_eq(line, _cx("low_savings"))


func test_rent_near_normal_says_nothing() -> void:
	for r in [10201.0, 12000.0, 13799.0]:
		assert_eq(ho.explain(r, 64, 64, 1, 5), "", "affitto %d" % int(r))


func test_rent_from_households_and_homes() -> void:
	assert_eq(ho.explain(15000.0, 80, 64, 1, 5), _hx("high_homes"))
	assert_eq(ho.explain(9000.0, 40, 64, 1, 5), _hx("low_homes"))
	assert_eq(ho.explain(13800.0, 80, 64, 1, 5), _hx("high_homes"), "soglia alta inclusa")
	assert_eq(ho.explain(10200.0, 40, 64, 1, 5), _hx("low_homes"), "soglia bassa inclusa")


func test_rent_going_back_is_not_blamed_on_homes() -> void:
	for w in range(1, 30):
		assert_eq(ho.explain(14000.0, 64, 64, 1, w), _hx("high_back"))
		assert_eq(ho.explain(10000.0, 64, 64, 1, w), _hx("low_back"))


func _week(lo: float, hi: float) -> int:
	for w in range(1, 5000):
		var s := Market.shock(1, "case", w, float(ho.data["shock"]))
		if s >= lo and s <= hi:
			return w
	return -1


func test_season_only_when_the_shift_crosses() -> void:
	# 70 households for 64 homes: just under the high threshold without the shift.
	var up := _week(0.029, 1.0)
	var down := _week(-1.0, 0.0)
	assert_true(up > 0 and down > 0)
	assert_eq(ho.explain(14000.0, 70, 64, 1, up), _hx("high_season"))
	assert_eq(ho.explain(14000.0, 70, 64, 1, down), _hx("high_back"))
	# 57 households: just over the low threshold without the shift.
	var low := _week(-1.0, -0.02)
	var calm := _week(0.0, 1.0)
	assert_eq(ho.explain(10000.0, 57, 64, 1, low), _hx("low_season"))
	assert_eq(ho.explain(10000.0, 57, 64, 1, calm), _hx("low_back"))


func test_no_explain_data_says_nothing() -> void:
	cr.data.erase("explain")
	ho.data.erase("explain")
	assert_eq(cr.explain(300000, 40000000, "loans"), "")
	assert_eq(ho.explain(15000.0, 80, 64, 1, 5), "")


func test_lines_are_plain_and_distinct() -> void:
	var all: Array = []
	for k in ["high_debt", "high_savings", "low_savings"]:
		all.append(_cx(k))
	for k in ["high_homes", "high_season", "high_back", "low_homes", "low_season", "low_back"]:
		all.append(_hx(k))
	for l: String in all:
		assert_true(l.begins_with("Il direttore: «") and l.ends_with("»"), l)
		assert_false(l.contains("{") or l.contains("%"), l)
		assert_false(l.contains("paga") or l.contains("stipend"), "niente paghe (D-163): " + l)
	for i in all.size():
		for j in range(i + 1, all.size()):
			assert_ne(all[i], all[j])


func test_panel_thresholds_on_the_rate_shown() -> void:
	# Market just past 7%: personal past 9%, mortgage past 5,5%.
	var r: float = cr.rate(300000, 40000000)
	assert_true(cr.personal_rate(r) >= 0.09 and cr.mortgage_rate(r) >= 0.055)
	assert_eq(cr.explain(300000, 40000000, "loans"), _cx("high_debt"))
	assert_eq(cr.explain(300000, 40000000, "mortgage"), _cx("high_debt"))
	# Market a little above normal (about 6,5%): shown 8,5% and 5%, nothing to say.
	assert_true(cr.rate(130000, 40000000) > 0.064 and cr.rate(130000, 40000000) < 0.07)
	assert_eq(cr.explain(130000, 40000000, "loans"), "")
	assert_eq(cr.explain(130000, 40000000, "mortgage"), "")
	assert_eq(cr.explain(300000, 40000000, "altro"), "", "pannello sconosciuto")


## The deposits that give market rate `want` with no debts.
func _deposits_for(want: float) -> int:
	var lo := 1
	var hi := 400000000
	for i in 60:
		var mid := (lo + hi) / 2
		if cr.rate(0, mid) > want:
			lo = mid
		else:
			hi = mid
	return hi


func test_judged_on_the_rate_as_printed() -> void:
	# Market 4,97%: personal 6,97%, printed "7.0", low (up to 7%).
	var d := _deposits_for(0.0497)
	assert_eq("%.1f" % (cr.personal_rate(cr.rate(0, d)) * 100.0), "7.0")
	assert_eq(cr.explain(0, d, "loans"), _cx("low_savings"), "6,97%% si legge 7,0%%: basso")
	# Market 5,04%: personal 7,04%, printed "7.0": also low, as the player reads it.
	d = _deposits_for(0.0504)
	assert_true(cr.personal_rate(cr.rate(0, d)) > 0.07)
	assert_eq("%.1f" % (cr.personal_rate(cr.rate(0, d)) * 100.0), "7.0")
	assert_eq(cr.explain(0, d, "loans"), _cx("low_savings"), "7,04%% si legge 7,0%%: basso")
	# Market 5,06%: printed "7.1": nothing to say.
	d = _deposits_for(0.0506)
	assert_eq("%.1f" % (cr.personal_rate(cr.rate(0, d)) * 100.0), "7.1")
	assert_eq(cr.explain(0, d, "loans"), "")
	# Mortgage 5,46%, printed "5.5": high. 5,44%, printed "5.4": nothing.
	var lent := _lent_for(0.0696)
	assert_eq("%.1f" % (cr.mortgage_rate(cr.rate(lent, 40000000)) * 100.0), "5.5")
	assert_eq(cr.explain(lent, 40000000, "mortgage"), _cx("high_debt"))
	lent = _lent_for(0.0694)
	assert_eq("%.1f" % (cr.mortgage_rate(cr.rate(lent, 40000000)) * 100.0), "5.4")
	assert_eq(cr.explain(lent, 40000000, "mortgage"), "")


## The debts that give market rate `want` with normal savings.
func _lent_for(want: float) -> int:
	var lo := 0
	var hi := 100000000
	for i in 60:
		var mid := (lo + hi) / 2
		if cr.rate(mid, 40000000) < want:
			lo = mid
		else:
			hi = mid
	return hi
