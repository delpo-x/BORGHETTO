extends RefCounted
## The town's lawyer (D-112): what they earn on fines, new businesses and
## dismissals. Pure: returns amounts, the caller moves the money.

const PATH := "res://data/definitions/economy/legal.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	errors.clear()
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(v) != TYPE_DICTIONARY or int(v.get("schema_version", -1)) != 1:
		errors.append("avvocato: JSON non valido")
		return false
	for k in ["job", "fine_share", "opening_share", "dispute", "comune", "retainer", "villager_fines", "cell"]:
		if not v.has(k):
			errors.append("avvocato: manca '%s'" % k)
	if errors.is_empty():
		data = v
	return errors.is_empty()


## Is there a lawyer at work among `people`?
func at_work(people: Array) -> bool:
	return not data.is_empty() and people.any(func(p: Dictionary) -> bool:
		return str(p.get("job", "")) == str(data["job"]) and not p.get("deceased", false) and p.get("status", "") == "worker")


## Fee on a fine, never more than `money` left after it.
func fine_fee(fine: int, money: int) -> int:
	return clampi(int(float(fine) * float(data["fine_share"])), 0, maxi(money, 0))


func opening_fee(cost: int) -> int:
	return int(float(cost) * float(data["opening_share"]))


## Does a worker let go dispute it? `r` in 0..99.
func disputes(r: int) -> bool:
	return r < int(data["dispute"]["pct"])


## {settlement: cents from the employer, fee: the lawyer's part of it}.
func settlement(weekly_wage: int) -> Dictionary:
	var s := weekly_wage * int(data["dispute"]["weeks"])
	return {"settlement": s, "fee": int(float(s) * float(data["dispute"]["share"]))}


## This week's lawsuit of a villager against the Comune, {} if none:
## {who, kind: {id, label, cents}, won}. Adults only.
func comune_suit(people: Array, seed: int, week: int) -> Dictionary:
	var c: Dictionary = data["comune"]
	if absi(hash([seed, week, "causa al comune"])) % 100 >= int(c["pct"]):
		return {}
	var able := people.filter(func(p: Dictionary) -> bool:
		return int(p.get("age", 0)) >= 18 and not p.get("deceased", false) and not p.get("tourist", false) and str(p.get("job", "")) != str(data["job"]))
	if able.is_empty():
		return {}
	var kinds: Array = c["kinds"]
	return {"who": able[absi(hash([seed, week, "chi fa causa"])) % able.size()],
		"kind": kinds[absi(hash([seed, week, "quale causa"])) % kinds.size()],
		"won": absi(hash([seed, week, "esito causa"])) % 100 < int(c["win"])}


## The lawyer's price for a visit to the cell (D-144).
func cell_fee(weekly_wage: int) -> int:
	return int(float(weekly_wage) * float(data["cell"]["fee_share"]))


## Does the lawyer get the stay shortened? `r` in 0..99.
func cell_won(r: int) -> bool:
	return r < int(data["cell"]["win"])


## Bail for the real `hours` left, at least one.
func bail(hours: float, cpi: float) -> int:
	return int(float(data["cell"]["bail_hour"]) * maxf(ceilf(hours), 1.0) * cpi)


## Is the player's appeal won? `r` in 0..99.
func appeal_won(r: int) -> bool:
	return r < int(data["comune"]["appeal_win"])


## The lawyer's part of money won from the Comune.
func won_fee(cents: int) -> int:
	return int(float(cents) * float(data["comune"]["share"]))
