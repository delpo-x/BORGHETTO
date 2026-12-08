extends RefCounted
## Who works for whom (D-159): hours asked of every job, hours given, queues
## and prices. Pure: the caller counts the town and moves the money.

const Market := preload("res://scripts/economy/market.gd")
const PATH := "res://data/definitions/economy/workload.json"

var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	data = v if typeof(v) == TYPE_DICTIONARY and int(v.get("schema_version", -1)) == 1 else {}
	return not data.is_empty()


## Hours a week asked of `job` by the counted town. `local_only`: just what
## the town itself cannot do without.
func asked(job: String, count: Dictionary, local_only := false) -> float:
	if local_only and job in data["free"]:
		return 0.0
	var h := 0.0
	for n: Array in data["needs"].get(job, []):
		if not local_only or n[1] in data["local"] or (n[1] == "one" and job in data["public"]):
			h += float(count.get(n[1], 0.0)) * float(n[2]) * float(n[3])
	return h


## Hours given by workers over `weeks`; `away` of them lose one week at most.
func given(workers: int, away: int, weeks: float) -> float:
	return float(data["hours_week"]) * (workers * weeks - away * minf(weeks, 1.0))


## One stretch of work. `hours` and `gave` are totals over `weeks`. Returns
## {load, queue, over, price, served}: `over` = hours nobody in town will do.
func step(queue: float, hours: float, gave: float, weeks: float) -> Dictionary:
	var left := maxf(0.0, queue + hours - gave)
	var keep := minf(left, gave / maxf(weeks, 0.01) * float(data["wait_weeks"]))
	var normal := maxf(hours / maxf(float(data["hours_week"]) * weeks * float(data["normal"]), 0.01), 0.1)
	var supply := maxf(gave / maxf(float(data["hours_week"]) * weeks, 0.01), 0.1)
	return {"load": hours / gave if gave > 0.0 else -1.0, "queue": keep, "over": left - keep,
		"price": clampf(Market.equilibrium(1.0, normal, supply, float(data["ed"]), float(data["es"])), float(data["floor"]), float(data["ceiling"])),
		"served": clampf(1.0 - (left - keep) / maxf(queue + hours, 0.01), 0.0, 1.0)}


## What `hours` done in town are worth: the usual load earns the wage.
func bill(hours: float, wage: int, price: float) -> int:
	return int(round(hours * wage * price / (float(data["hours_week"]) * float(data["normal"]))))


## What it costs to have `hours` done by someone out of town.
func outside_cost(hours: float, wage: int) -> int:
	return int(round(hours * wage / 40.0 * float(data["outside_price"])))
