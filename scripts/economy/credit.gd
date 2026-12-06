extends RefCounted
## Bank loans (D-082). Loan: {principal, rate, instalment, left (weeks),
## missed (in a row), day}. Pure: the caller moves the money.

const Market := preload("res://scripts/economy/market.gd")
const PATH := "res://data/definitions/economy/credit.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	errors.clear()
	if typeof(v) != TYPE_DICTIONARY or int(v.get("schema_version", -1)) != 1:
		errors.append("credito: JSON non valido")
		return false
	data = v
	return true


## Yearly rate now. lent: money still owed in town; deposits: households' money.
func rate(lent: int, deposits: int) -> float:
	var d := 1.0 + float(lent) / float(data["loans_ref"])
	var s := maxf(float(deposits), 1.0) / float(data["deposits_ref"])
	var r := Market.equilibrium(float(data["anchor"]), d, s, float(data["ed"]), float(data["es"]))
	return clampf(r, float(data["floor"]), float(data["ceiling"]))


## Weekly instalment of `principal` over `weeks` at yearly `yearly` (French).
static func instalment(principal: int, yearly: float, weeks: int) -> int:
	var i := yearly / 52.0
	if i <= 0.0:
		return int(ceil(float(principal) / weeks))
	return int(ceil(float(principal) * i / (1.0 - pow(1.0 + i, -weeks))))


## Can the player borrow `amount`? weekly_income: wage now (0 = no job).
func allowed(amount: int, yearly: float, weekly_income: int, bad_reputation: bool, loan: Dictionary) -> String:
	if not loan.is_empty():
		return "hai già un prestito da finire"
	if bad_reputation:
		return "in paese si parla male di te"
	var inst := instalment(amount, yearly, int(data["weeks"]))
	if weekly_income <= 0:
		return "" if amount <= int(data["amounts"][0]) else "senza lavoro prestiamo solo la cifra più piccola"
	return "" if inst <= int(float(weekly_income) * float(data["max_share"])) else "la rata sarebbe troppo alta per il tuo stipendio"


func open(amount: int, yearly: float, day: int) -> Dictionary:
	return {"principal": amount, "rate": yearly, "instalment": instalment(amount, yearly, int(data["weeks"])),
		"left": int(data["weeks"]), "missed": 0, "day": day}


## After this week's instalment: paid or not. Returns the loan ({} when done).
static func after(loan: Dictionary, paid: bool) -> Dictionary:
	var l := loan.duplicate()
	if paid:
		l["left"] = int(l["left"]) - 1
		l["missed"] = 0
	else:
		l["missed"] = int(l["missed"]) + 1
	return {} if int(l["left"]) <= 0 else l


## Still owed: instalments left.
static func owed(loan: Dictionary) -> int:
	return 0 if loan.is_empty() else int(loan["instalment"]) * int(loan["left"])


func blocked(loan: Dictionary) -> bool:
	return not loan.is_empty() and int(loan["missed"]) >= int(data["max_missed"])


static func from_saved(d: Variant) -> Dictionary:
	if typeof(d) != TYPE_DICTIONARY or not d.has("instalment"):
		return {}
	return {"principal": int(d["principal"]), "rate": float(d.get("rate", 0.06)), "instalment": int(d["instalment"]),
		"left": int(d.get("left", 0)), "missed": int(d.get("missed", 0)), "day": int(d.get("day", 0))}


## D-083: does a household with `balance` and weekly `costs` need to borrow?
func npc_needs(balance: int, costs: int) -> bool:
	return balance < costs * int(data["npc"]["need_weeks"])


## The largest amount a household with weekly `income` may borrow, 0 if none.
func npc_amount(income: int, yearly: float) -> int:
	var best := 0
	for a in data["amounts"]:
		if income > 0 and instalment(int(a), yearly, int(data["weeks"])) <= int(float(income) * float(data["max_share"])):
			best = maxi(best, int(a))
	return best


## D-084: may the bank, holding `cash`, lend `amount`?
func bank_can(cash: int, amount: int) -> bool:
	return cash - amount >= int(data["bank"]["reserve"])
