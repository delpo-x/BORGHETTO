extends RefCounted
## Money, v1 (D-055). Accounts in euro cents and a ledger of every move.
## Rules: money only moves between accounts (the one exception is the
## starting endowment, written in the ledger as "dotazione"); a purchase
## needs enough money; a fine may leave the payer in debt. Pure: functions
## return new states, the caller stores them.
##   state = {accounts: {id: cents}, ledger: [{day, minute, from, to, cents, reason}]}

const PATH := "res://data/definitions/economy/economy.json"
const PLAYER := "player"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var d: Variant = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or int(d.get("schema_version", -1)) != 1:
		errors.append("economia: JSON non valido o schema_version non supportata")
		return false
	for k in ["player_start", "fines", "ledger_keep"]:
		if not d.has(k):
			errors.append("economia: manca '%s'" % k)
	if not errors.is_empty():
		return false
	data = d
	return true


## A new economy: the player's starting money, written in the ledger.
func start(day: int) -> Dictionary:
	var cents := int(data["player_start"])
	return {"accounts": {PLAYER: cents}, "ledger": [{"day": day, "minute": 0, "from": "", "to": PLAYER, "cents": cents, "reason": "dotazione"}]}


## Starting money of an account that does not exist yet (an employer, D-056),
## written in the ledger as an endowment like the player's.
static func endow(state: Dictionary, id: String, cents: int, day: int) -> Dictionary:
	if state["accounts"].has(id):
		return state
	var out := state.duplicate(true)
	out["accounts"][id] = cents
	(out["ledger"] as Array).append({"day": day, "minute": 0, "from": "", "to": id, "cents": cents, "reason": "dotazione"})
	return out


static func balance(state: Dictionary, id: String) -> int:
	return int(state["accounts"].get(id, 0))


## Moves `cents` from one account to another. Returns {ok, state, reason}:
## state unchanged when refused. `debt` lets the payer go below zero (fines).
func pay(state: Dictionary, from: String, to: String, cents: int, reason: String, day: int, minute: int, debt: bool = false) -> Dictionary:
	if cents <= 0 or from == to:
		return {"ok": false, "state": state, "reason": "importo non valido"}
	if not debt and balance(state, from) < cents:
		return {"ok": false, "state": state, "reason": "soldi insufficienti"}
	var out := state.duplicate(true)
	out["accounts"][from] = balance(out, from) - cents
	out["accounts"][to] = balance(out, to) + cents
	var ledger: Array = out["ledger"]
	ledger.append({"day": day, "minute": minute, "from": from, "to": to, "cents": cents, "reason": reason})
	while ledger.size() > int(data["ledger_keep"]):
		ledger.pop_front()
	return {"ok": true, "state": out, "reason": ""}


## D-112: many small payments to one account, `parts` {account: cents}, as a
## single ledger line. Who lacks the money skips it. Returns {state, total}.
static func collect(state: Dictionary, to: String, parts: Dictionary, reason: String, day: int) -> Dictionary:
	var out := state.duplicate(true)
	var total := 0
	for id: String in parts:
		var cents := int(parts[id])
		if id == to or cents <= 0 or balance(out, id) < cents:
			continue
		out["accounts"][id] = balance(out, id) - cents
		total += cents
	if total == 0:
		return {"state": state, "total": 0}
	out["accounts"][to] = balance(out, to) + total
	(out["ledger"] as Array).append({"day": day, "minute": 0, "from": "", "to": to, "cents": total, "reason": reason})
	return {"state": out, "total": total}


## Current price of `item`: the caller keeps it up to date from the market
## (D-075, quotes: {item: cents}); 0 when unknown.
var quotes: Dictionary = {}


func price(item: String) -> int:
	return int(quotes.get(item, 0))


func fine(kind: String) -> int:
	return int(data["fines"].get(kind, 0))


## "€ 12,50", "-€ 3,00".
static func money(cents: int) -> String:
	var a := absi(cents)
	return "%s€ %d,%02d" % ["-" if cents < 0 else "", a / 100, a % 100]


## Sum of all accounts minus the endowments in the ledger window: zero
## when no rule created or destroyed money (used by tests).
static func total(state: Dictionary) -> int:
	var t := 0
	for id: String in state["accounts"]:
		t += int(state["accounts"][id])
	return t


static func from_saved(d: Variant) -> Dictionary:
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("accounts")) != TYPE_DICTIONARY:
		return {}
	var out := {"accounts": {}, "ledger": []}
	for id: String in d["accounts"]:
		out["accounts"][id] = int(d["accounts"][id])
	if typeof(d.get("ledger")) == TYPE_ARRAY:
		for e: Variant in d["ledger"]:
			if typeof(e) == TYPE_DICTIONARY and e.has("cents"):
				out["ledger"].append({"day": int(e.get("day", 0)), "minute": int(e.get("minute", 0)), "from": str(e.get("from", "")),
					"to": str(e.get("to", "")), "cents": int(e["cents"]), "reason": str(e.get("reason", ""))})
	return out
