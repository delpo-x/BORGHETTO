extends RefCounted
## People who leave town and people who come (D-090). Pure decisions; the
## world moves people, homes and money.

const PATH := "res://data/definitions/procgen/migration.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	errors.clear()
	if typeof(v) != TYPE_DICTIONARY or int(v.get("schema_version", -1)) != 1:
		errors.append("migrazioni: JSON non valido")
		return false
	data = v
	return true


## Is this a hard week for a household? members: its living people.
func hard_week(members: Array, balance: int, guest: bool) -> bool:
	var working := false
	var retired := false
	for p: Dictionary in members:
		if p.get("status", "") == "worker":
			working = true
		elif p.get("status", "") == "retired":
			retired = true
	if working:
		return false
	return guest or (not retired and balance < int(data["poor_cents"]))


func leaves(hard_weeks: int) -> bool:
	return hard_weeks >= int(data["leave_weeks"])


## Does an actor's household leave this week?
func actor_leaves(members: Array, seed: int, hh: String, week: int) -> bool:
	for p: Dictionary in members:
		if str(p.get("job", "")) in ["actor", "actress"]:
			return absi(hash([seed, hh, week, "attori"])) % 1000 < int(data["actor_leave_per_mille"])
	return false


## Does a newcomer come for one vacant job? wage: market weekly wage; rent:
## weekly rent now.
func arrives(wage: int, rent: float, seed: int, job: String, week: int, slot: int) -> bool:
	var pull := clampf(float(wage) / maxf(rent * float(data["wage_rent_ref"]), 1.0), 0.0, float(data["pull_max"]))
	return absi(hash([seed, job, week, slot, "arrivo"])) % 10000 < int(float(data["arrive_pct"]) * 100.0 * pull)


## The newcomer household: [{age, gender, job, role}], fixed by seed.
func family(seed: int, job: String, week: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed, job, week, "famiglia"])
	var age := r.randi_range(int(data["age_min"]), int(data["age_max"]))
	var out := [{"age": age, "gender": "", "job": job, "role": "head"}]
	if r.randi_range(0, 99) < int(data["couple_pct"]):
		out.append({"age": clampi(age + r.randi_range(-5, 5), 20, 70), "gender": "", "job": "", "role": "partner"})
		for i in r.randi_range(0, int(data["max_children"])):
			out.append({"age": r.randi_range(0, maxi(0, mini(17, age - 20))), "gender": "", "job": "", "role": "child"})
	return out
