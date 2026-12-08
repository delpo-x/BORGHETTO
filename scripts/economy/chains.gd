extends RefCounted
## The chains of the town's economy (D-165): who sells what to families, who
## supplies whom, how skill and good name change customers and rates, and the
## events that make a trade richer or poorer. Pure: the caller moves money.

const PATH := "res://data/definitions/economy/chains.json"

var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	data = v if typeof(v) == TYPE_DICTIONARY and int(v.get("schema_version", -1)) == 1 else {}
	return not data.is_empty()


## {seller job: {at, weight, luxury}}: the town's shops and the new ones
## (`opened` {account: weight}, `types` {account: business type}). A new shop
## also takes customers from the trade it competes with.
func sellers(opened: Dictionary, types: Dictionary = {}) -> Dictionary:
	var out: Dictionary = (data["sellers"] as Dictionary).duplicate(true)
	for acc: String in opened:
		if not acc.begins_with("loc_"):
			continue
		out[acc + "_staff"] = {"at": acc, "weight": float(opened[acc]), "luxury": true}
		for rival: String in data["rivals"].get(types.get(acc, ""), []):
			out[rival]["weight"] = maxf(float(out[rival]["weight"]) - float(opened[acc]) * float(data["rival_share"]), float(data["sellers"][rival]["weight"]) * 0.5)
	return out


## What a household spends on food, by seller. ctx: see pull().
func food(cents: int, hh: String, ctx: Dictionary) -> Dictionary:
	var out := {}
	for g: Dictionary in data["food"]:
		var w := {}
		for job: String in g["sellers"]:
			w[job] = float(g["sellers"][job]) * pull(job, str(data["sellers"].get(job, {"at": ""}).get("at", "")), hh, ctx)
			if job != data["cheap"]:  # who looks for quality goes to the specialist
				w[job] *= 1.0 + float(ctx.get("taste", {}).get(hh, 0.0))
		var sum: float = w.values().reduce(func(a: float, b: float) -> float: return a + b, 0.0)
		for job: String in w:
			if sum > 0.0:
				out[job] = int(out.get(job, 0)) + int(cents * float(g["share"]) * w[job] / sum)
			elif job == w.keys()[0]:
				out[""] = int(out.get("", 0)) + int(cents * float(g["share"]))  # nobody in town sells it
	return out


## How much `job` attracts this household. ctx (all optional): held {job:
## true} jobs with someone at work, appeal {job: rate}, near {hh: {account:
## factor}}.
func pull(job: String, at: String, hh: String, ctx: Dictionary) -> float:
	if ctx.has("held") and not ctx["held"].has(job):
		return 0.0
	return float(ctx.get("appeal", {}).get(job, 1.0)) * float(ctx.get("near", {}).get(hh, {}).get(at, 1.0))


## Level of skill 0..1: talent, then years at work.
func skill(p: Dictionary, seed: int) -> float:
	var s: Dictionary = data["skill"]
	var years := maxf(0.0, (int(p.get("age", 30)) - int(s["from_age"])) * 0.5) + float(p.get("craft", {}).get(str(p.get("job", "")), 0.0)) / 52.0
	return clampf(float(s["base"]) + float(s["talent"]) * float(absi(hash([seed, p["id"], "talento"])) % 100) / 100.0
		+ float(s["experience"]) * minf(years / float(s["full_years"]), 1.0), 0.0, 1.0)


func level(sk: float) -> String:
	for l: Array in data["levels"]:
		if sk >= float(l[0]):
			return l[1]
	return data["levels"][-1][1]


## What a worker's hour is worth against the usual one, and how much shops
## attract: half skill, half good name (0..100).
func rate(sk: float, fame: float) -> float:
	return clampf(0.5 + 0.25 * sk / float(data["usual_skill"]) + 0.25 * fame / float(data["usual_fame"]), 0.65, 1.4)


## The good name drifts towards the quality of the work; late work spoils it.
func fame(now: float, sk: float, served: float, weeks: float) -> float:
	var goal := clampf(30.0 + 45.0 * sk - 40.0 * (1.0 - served), 0.0, 100.0)
	return lerpf(now, goal, 1.0 - pow(1.0 - 1.0 / float(data["fame_weeks"]), weeks))


## How well someone runs a shop: what its goods cost against the usual.
static func thrift(p: Dictionary) -> float:
	var t: Dictionary = p.get("traits", {})
	return 1.1 - 0.2 * (int(t.get("prudence", 50)) + int(p.get("social", {}).get("negotiation", 50))) / 200.0


## Share of `job`'s sales spent at other trades of the town.
func buys(job: String, ctx: Dictionary) -> Dictionary:
	var out := {}
	var from: Dictionary = data["buys"].get(job, {})
	for s: String in from:
		if not ctx.has("held") or ctx["held"].has(s):
			out[s] = float(from[s])
	return out


## People from outside at a feast (D-166). month 0..11; quality 0.65..1.4, as
## rate(); name 0.8..1.2; fresh 0..1, years since the last one; luck 0..1.
func visitors(base: int, month: int, wet: bool, quality: float, name: float, fresh: float, luck: float) -> int:
	var v: Dictionary = data["visitors"]
	return roundi(base * float(v["month"][month]) * (float(v["rain"]) if wet else 1.0) * quality * name
		* lerpf(float(v["stale"]), 1.0, clampf(fresh, 0.0, 1.0)) * (1.0 + float(v["luck"]) * (2.0 * luck - 1.0)))


## The dearest wedding a couple with `cents` can pay, 0 if none.
func wedding_cost(cents: int, cpi: float) -> int:
	for c: float in data["wedding"]["costs"]:
		if int(c * cpi) <= (cents - int(float(data["wedding"]["keep"]) * cpi)) / 2:
			return int(c * cpi)
	return 0


## The event under way: {id, left} or {}. At most one at a time.
func next_shock(now: Dictionary, weeks: float, seed: int, day: int) -> Dictionary:
	if not now.is_empty():
		var left := float(now["left"]) - weeks
		return {"id": now["id"], "left": left} if left > 0.0 else {}
	if absi(hash([seed, day, "economia"])) % 1000 >= int(10.0 * float(data["shock_pct"]) * minf(weeks, 4.0)):
		return {}
	var all: Array = data["shocks"]
	var s: Dictionary = all[absi(hash([seed, day, "quale"])) % all.size()]
	return {"id": s["id"], "left": float(s["weeks"])}


func shock(now: Dictionary) -> Dictionary:
	for s: Dictionary in data["shocks"]:
		if s["id"] == now.get("id", ""):
			return s
	return {}
