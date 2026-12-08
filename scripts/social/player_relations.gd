extends RefCounted
## Relation of each villager towards the player, v1 (GDD §4, §8.3). It is
## directional: it says how the villager sees the player, not the reverse.
## Two values per villager, saved with the world:
##   familiarity 0..100: how well they know the player; grows with every
##     conversation, a little less as it grows, at most DAILY_FAMILIARITY a day;
##   warmth -100..100: how they feel about the player. A greeting on the first
##     talk of the day and a goodbye after a greeting raise it; nonsense lines
##     and pestering (more than PESTER_LINES lines in a day) lower it.
##     Empathy scales the change.
## Pure functions over plain dictionaries: deterministic, saved as JSON.

const DAILY_FAMILIARITY := 6
const PESTER_LINES := 8


static func empty() -> Dictionary:
	return {"familiarity": 0, "warmth": 0, "day": -1, "lines_today": 0, "gained_today": 0, "greeted_today": false}


## Applies one player line on `topic` to relation `r` on game day `day`.
## Returns the updated relation (a new dictionary).
static func after_line(r: Dictionary, npc: Dictionary, topic: String, day: int) -> Dictionary:
	var out := empty()
	out.merge(r, true)
	if int(out["day"]) != day:
		out["day"] = day
		out["lines_today"] = 0
		out["gained_today"] = 0
		out["greeted_today"] = false
	out["lines_today"] = int(out["lines_today"]) + 1
	var fam := int(out["familiarity"])
	var gained := int(out["gained_today"])
	if gained < DAILY_FAMILIARITY and fam < 100:
		var step := mini(maxi(1, 3 - fam / 40), DAILY_FAMILIARITY - gained)
		out["familiarity"] = mini(100, fam + step)
		out["gained_today"] = gained + step
	var dw := 0
	match topic:
		"greet":
			if not out["greeted_today"]:
				dw = 2
				out["greeted_today"] = true
		"bye":
			dw = 1 if out["greeted_today"] else 0
		"unknown":
			dw = -1
	if int(out["lines_today"]) > PESTER_LINES:
		dw -= 1
	if dw != 0:
		var a := int(npc["traits"].get("empathy", 50))
		# Empathic people warm up faster and cool down slower. (Until
		# 2026-12-04 this read "agreeableness", a trait that does not exist.)
		var k: float = 1.0 + (a - 50) / 100.0 if dw > 0 else 1.0 - (a - 50) / 100.0
		out["warmth"] = clampi(int(out["warmth"]) + signi(dw) * maxi(1, roundi(absi(dw) * k)), -100, 100)
	return out


## Tone shifted by the relation: a villager who likes the player is warmer.
static func shifted_tone(base: String, r: Dictionary) -> String:
	var order := ["cold", "plain", "warm"]
	var i := order.find(base)
	var w := int(r.get("warmth", 0))
	if w >= 20:
		i += 1
	elif w <= -20:
		i -= 1
	return order[clampi(i, 0, 2)]


## How the relation reads on the villager card, in plain words.
static func describe(r: Dictionary) -> String:
	var fam := int(r.get("familiarity", 0))
	var w := int(r.get("warmth", 0))
	if fam == 0:
		return "Non vi siete mai parlati."
	var know := "Vi siete appena conosciuti." if fam < 15 else ("Vi conoscete." if fam < 50 else "Vi conoscete bene.")
	var feel := "Ti vede di buon occhio." if w >= 20 else (
		"Non sembri andargli a genio." if w <= -20 else "Non ha ancora un'opinione su di te.")
	return know + " " + feel


## Rebuilds the relations from a save: integers back from JSON floats,
## anything malformed dropped.
static func from_saved(d: Variant) -> Dictionary:
	var out := {}
	if typeof(d) != TYPE_DICTIONARY:
		return out
	for id: String in d:
		var r: Variant = d[id]
		if typeof(r) != TYPE_DICTIONARY:
			continue
		var clean := empty()
		clean.merge(r, true)
		for k in ["familiarity", "warmth", "day", "lines_today", "gained_today"]:
			clean[k] = int(clean[k])
		if clean.has("trust"):
			clean["trust"] = int(clean["trust"])
		clean["greeted_today"] = bool(clean["greeted_today"])
		out[id] = clean
	return out
