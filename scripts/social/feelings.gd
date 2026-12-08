extends RefCounted
## D-172: trust between people and how each one shows dislike. Trust is
## 0..100, one value per direction. It follows how well one knows and likes
## the other, slowly up and faster down; a betrayal cuts it at once. Being
## rich, successful or famous at work changes none of this. Pure functions.

const DISLIKE := -40    # from here on dislike shows
const UP := 3.0         # points a week
const DOWN := 6.0
const BETRAYAL := 60
const COUPLE := 40      # trust both ways to become a couple
const PACT := 45
const SECRET := 22      # to tell a dream
## What a memory of the player does to the trust of who has it.
const MEMORIES := {"promise_kept": 10, "promise_broken": -40, "lie_caught": -30, "blackmailed": -60, "threatened": -40, "bribe_refused": -15}


## The trust that familiarity and warmth lead to: 20 for a stranger.
static func goal(familiarity: int, warmth: int) -> int:
	return clampi(roundi(20.0 + 0.4 * familiarity + 0.4 * warmth), 0, 100)


## Trust of `id` in the other person of link `l`.
static func of_link(l: Dictionary, id: String) -> int:
	return int((l.get("trust", {}) as Dictionary).get(id, goal(int(l.get("familiarity", 0)), int((l.get("warmth", {}) as Dictionary).get(id, 0)))))


## Trust of a villager in the player.
static func of_player(r: Dictionary) -> int:
	return int(r.get("trust", goal(int(r.get("familiarity", 0)), int(r.get("warmth", 0)))))


static func step(trust: int, target: int, weeks: float) -> int:
	return clampi(target, trust - maxi(1, roundi(DOWN * weeks)), trust + maxi(1, roundi(UP * weeks)))


static func week_link(l: Dictionary, weeks: float) -> void:
	var t: Dictionary = l.get_or_add("trust", {})
	for id: String in l.get("warmth", {}):
		t[id] = step(of_link(l, id), goal(int(l.get("familiarity", 0)), int(l["warmth"][id])), weeks)


static func hit_link(l: Dictionary, id: String, by: int) -> void:
	var now := of_link(l, id)
	l.get_or_add("trust", {})[id] = clampi(now + by, 0, 100)


## Same dislike, different people: "open" provokes and may come to blows,
## "sly" smiles and speaks ill behind one's back, "avoid" keeps away, "cold"
## answers badly.
static func style(p: Dictionary) -> String:
	var t: Dictionary = p.get("traits", {})
	var fire := 0.4 * float(t.get("impulsiveness", 50)) + 0.3 * float(t.get("assertiveness", 50)) + 0.3 * float(t.get("competitiveness", 50))
	var brake := 0.5 * float(t.get("prudence", 50)) + 0.5 * float(t.get("empathy", 50))
	if fire - brake >= 12.0:
		return "open"
	if int(t.get("honesty", 50)) < 40:
		return "sly"
	return "avoid" if fire - brake <= -12.0 else "cold"


## Who understands others is hurt less by a quarrel.
static func hurt(amount: int, p: Dictionary) -> int:
	return amount if amount >= 0 else mini(-1, roundi(amount * (1.25 - float(p.get("traits", {}).get("empathy", 50)) / 200.0)))
