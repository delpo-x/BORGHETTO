extends RefCounted
## Blackmail with a secret affair (D-100). Pure: the world moves money and
## applies the outcome.

const PATH := "res://data/definitions/social/blackmail.json"

var data: Dictionary = {}


func load_default() -> bool:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	data = d if typeof(d) == TYPE_DICTIONARY else {}
	return not data.is_empty()


## How much the player asks of a household holding `cents`.
func demand(cents: int) -> int:
	return clampi(int(float(cents) * float(data["share"])), int(data["min_cents"]), int(data["max_cents"]))


## Percent chance that `npc` pays; attachment: their warmth toward their partner.
func chance(npc: Dictionary, attachment: int) -> int:
	var assertive := int((npc.get("traits", {}) as Dictionary).get("assertiveness", 50))
	return clampi(int(data["base"]) + (50 - assertive) / 2 + attachment / 4, int(data["min"]), int(data["max"]))


## {paid, confess, warmth, text}; roll 0..99.
func resolve(npc: Dictionary, attachment: int, can_pay: bool, roll: int, crime: bool = false) -> Dictionary:
	var paid := can_pay and roll < chance(npc, attachment)
	var confess := not paid and int((npc.get("traits", {}) as Dictionary).get("honesty", 50)) >= int(data["confess_honesty"])
	var key := "paid" if paid else ("confess" if confess else "refused")
	var lines: Array = data["crime" if crime else "lines"][key]
	return {"paid": paid, "confess": confess, "warmth": int(data["paid_warmth"] if paid else data["refused_warmth"]),
		"text": str(lines[roll % lines.size()])}


## D-101: does the victim report it this week? roll 0..99.
func reports(npc: Dictionary, roll: int) -> bool:
	var r: Dictionary = data["revenge"]
	return roll < int((npc.get("traits", {}) as Dictionary).get("assertiveness", 50)) / int(r["divisor"])


## Fine for `cents` taken.
func fine(cents: int) -> int:
	return int(float(cents) * float(data["revenge"]["fine_share"]))


static func _trait(npc: Dictionary, id: String) -> int:
	return int((npc.get("traits", {}) as Dictionary).get(id, 50))


## D-142: does the victim blackmail the player back? asks: how many times
## already. roll 0..99.
func counters(npc: Dictionary, asks: int, roll: int) -> bool:
	var c: Dictionary = data["counter"]
	var honesty := _trait(npc, "honesty")
	if honesty >= int(c["honesty_below"]) or asks >= int(c["max_asks"]) or (asks > 0 and honesty >= int(c["greedy_below"])):
		return false
	return roll < maxi(int(c["honesty_below"]) - honesty, int(c["min_pct"]))


## Does the player's payment leave the door open to another demand?
func asks_again(npc: Dictionary, asks: int) -> bool:
	return _trait(npc, "honesty") < int(data["counter"]["greedy_below"]) and asks < int(data["counter"]["max_asks"])


## "If you talk, I talk": do they give in?
func gives_in(npc: Dictionary, roll: int) -> bool:
	return roll < int(data["counter"]["standoff_base"]) + (50 - _trait(npc, "assertiveness")) / 2


func counter_text(key: String, p: Dictionary, money: String = "") -> String:
	return str(data["counter"][key]).format({"name": p.get("first_name", ""), "money": money, "o": "a" if p.get("gender", "") == "F" else "o"})
