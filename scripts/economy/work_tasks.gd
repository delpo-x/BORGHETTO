extends RefCounted
## Tasks during the player's shift, v1 (D-058). Every every_minutes of
## time worked a task comes up; the answer moves what the employer thinks
## of the player (rating). A bad day of tasks brings a warning at the
## wake-up, like too few hours. Pure: functions return new work states
## (see player_work.gd for the state).

const PATH := "res://data/definitions/economy/work_tasks.json"
const ANSWERS := ["good", "sloppy", "bad"]
const CALM := "calm"  # a challenge skipped without harm (D-158)

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var d: Variant = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or int(d.get("schema_version", -1)) != 1:
		errors.append("compiti: JSON non valido o schema_version non supportata")
		return false
	for k in ["every_minutes", "rating_start", "warn_rating", "rating_moves", "tasks"]:
		if not d.has(k):
			errors.append("compiti: manca '%s'" % k)
	if not errors.is_empty():
		return false
	for job: String in d["tasks"]:
		for t: Dictionary in d["tasks"][job]:
			for k in ["id", "text"] + ANSWERS:
				if not t.has(k):
					errors.append("compiti: %s/%s senza '%s'" % [job, t.get("id", "?"), k])
	if not errors.is_empty():
		return false
	data = d
	return true


## True when enough time has been worked today for the next task.
func due(state: Dictionary) -> bool:
	if str(state.get("job", "")) == "":
		return false
	return float(state.get("worked", 0.0)) >= float(int(state.get("asked", 0)) + 1) * float(data["every_minutes"])


## The task to ask now: fixed for the same day, job and count.
func pick(state: Dictionary, day: int) -> Dictionary:
	var list: Array = data["tasks"].get(state.get("job", ""), data["tasks"].get("generic", []))
	if list.is_empty():
		return {}
	var h := hash("%s|%d|%d" % [state["job"], day, int(state.get("asked", 0))])
	return list[absi(h) % list.size()]


## D-158: every second activity is a small challenge {mode, icon, text}, {}
## when it is a dialogue task's turn.
func challenge(state: Dictionary, physical_class: String, day: int) -> Dictionary:
	var c: Dictionary = data.get("challenges", {}).get(physical_class, {})
	if c.is_empty() or int(state.get("asked", 0)) % 2 == 0:
		return {}
	var texts: Array = c["texts"]
	return {"mode": c["mode"], "icon": c["icon"], "text": texts[absi(hash([day, state["asked"], state["job"]])) % texts.size()]}


## Answer options for the choice panel, in a fixed shuffled order so the
## good one is not always first.
func options(task: Dictionary, day: int) -> Array:
	var order := ANSWERS.duplicate()
	var h := absi(hash("%s|%d" % [task["id"], day]))
	for i in range(order.size() - 1, 0, -1):
		var j := h % (i + 1)
		h = h / (i + 1) + 7
		var t: String = order[i]
		order[i] = order[j]
		order[j] = t
	var out: Array = []
	for a: String in order:
		out.append({"id": a, "label": task[a]})
	return out


## Records an answer ("good", "sloppy", "bad", or "" for missed).
func answer(state: Dictionary, kind: String) -> Dictionary:
	var k := kind if kind in ANSWERS or kind == CALM else "missed"
	var s := state.duplicate(true)
	s["asked"] = int(s.get("asked", 0)) + 1
	s["rating"] = clampi(int(s.get("rating", data["rating_start"])) + int(data["rating_moves"][k]), 0, 100)
	var tally: Dictionary = s.get("tally", {})
	tally[k] = int(tally.get(k, 0)) + 1
	s["tally"] = tally
	return s


## True when today's tasks went badly enough for a warning.
func poor_day(state: Dictionary) -> bool:
	return int(state.get("asked", 0)) > 0 and int(state.get("rating", data["rating_start"])) < int(data["warn_rating"])


## What the employer thinks, in words, for the job board.
static func rating_label(rating: int) -> String:
	if rating >= 80:
		return "il titolare è molto contento di te"
	if rating >= 55:
		return "il titolare è contento di te"
	if rating >= 30:
		return "il titolare ha qualche dubbio su di te"
	return "il titolare è scontento di te"
