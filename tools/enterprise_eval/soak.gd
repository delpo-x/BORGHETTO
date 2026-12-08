extends SceneTree
## Lives WEEKS played days with an idle player and checks the town after each.
## Runs on any version of the game, so two versions can be compared.
## Env: WEEKS; OPEN=1 the player opens one business of each kind first;
## KEEP: played day after which the save is copied next to itself as sample.json.
## Never on the real saves: the user folder must contain "fakeapp".
var w: Node
var seen := {}
var bad := 0


func _initialize() -> void:
	if not "fakeapp" in OS.get_user_data_dir():
		print("R NO: serve un APPDATA finto")
		quit(1)
		return
	await boot()
	var start := total()
	report("inizio")
	if OS.get_environment("OPEN") != "":
		w.economy = w._purse.pay(w.economy, "fuori", "player", 20000000, "prova", w.clock.day(), 0)["state"]
		for x: Array in [["cafe", "loc_portici_nord"], ["workshop", "loc_via_roma_1"], ["home_sweets", "loc_casa_player"]]:
			w._open_business(x[0], x[1])
		report("aperte")
	var worst := 0
	for d in int(OS.get_environment("WEEKS")):
		var t := Time.get_ticks_msec()
		w.clock.total_minutes = floorf(w.clock.total_minutes / 1440) * 1440 + 1290
		w._sleep_until_morning(false)
		await settle()
		worst = maxi(worst, Time.get_ticks_msec() - t)
		if total() != start:
			fail("denaro %d invece di %d" % [total(), start])
			start = total()
		orphans()
		if str(d + 1) == OS.get_environment("KEEP"):
			w.save_world()
			DirAccess.copy_absolute(w._save_path(), w._save_path().get_base_dir() + "/sample.json")
		if d % 13 == 12:
			report("g%d" % (d + 1))
			w.save_world()
			var a := snap()
			w.free()
			await boot()
			var b := snap()
			for k: String in a:
				if a[k] != b[k]:
					fail("dopo il caricamento cambia %s: %s" % [k, differ(a[k], b[k])])
	print("R fine problemi ", bad, " risveglio peggiore ms ", worst, " salvataggio KB ", FileAccess.get_file_as_bytes(w._save_path()).size() / 1024, " impronta ", str(snap()).sha256_text().left(12))
	quit()


func fail(t: String) -> void:
	bad += 1
	if not seen.has(t.left(40)):
		seen[t.left(40)] = true
		print("R PROBLEMA ", w.clock.label(), " ", t.left(400))


func boot() -> void:
	w = load("res://scenes/world/world.tscn").instantiate()
	root.add_child(w)
	for i in 4:
		await process_frame
	if w._hud.player_creation.visible:
		w._hud.player_creation.visible = false
		w._on_player_created(w.PlayerProfile.default_choice())
	await settle()


func settle() -> void:
	for i in 3000:
		await process_frame
		if w._hud.choice_panel.visible:
			w._hud.choice_panel.visible = false
			w._on_choice("")
		elif not w._transitioning:
			return
	fail("transizione bloccata")


func total() -> int:
	var s := 0
	for a: String in w.economy["accounts"]:
		s += int(w.economy["accounts"][a])
	return s


## Everything a load must give back, floats rounded: JSON keeps fewer digits.
func snap() -> Dictionary:
	var out := {"reputation": w.reputation, "relations": w.relations, "businesses": w.businesses, "accounts": w.economy["accounts"], "vacancies": w.vacancies, "wages": w.wages, "day": w.clock.day()}
	for k: String in ["enterprise", "work_state"]:
		if w.get(k) != null:
			out[k] = w.get(k)
	var jobs := {}
	for p: Dictionary in w.living():
		jobs[p["id"]] = [p.get("job", ""), p.get("status", ""), p.get("household", "")]
	out["jobs"] = jobs
	for k: String in out:
		out[k] = plain(out[k])
	return out


func plain(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT, TYPE_INT:
			return snappedf(float(v), 0.001)
		TYPE_DICTIONARY:
			var d := {}
			var ks: Array = v.keys()
			ks.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
			for k: Variant in ks:
				d[str(k)] = plain(v[k])
			return d
		TYPE_ARRAY:
			return v.map(plain)
	return v


func differ(a: Variant, b: Variant) -> String:
	if a is Dictionary and b is Dictionary:
		for k: Variant in a.keys() + b.keys():
			if a.get(k) != b.get(k):
				return "%s: %s -> %s" % [k, str(a.get(k)).left(120), str(b.get(k)).left(120)]
	return str(a).left(150) + " -> " + str(b).left(150)


func orphans() -> void:
	var jobs := {}
	for j: Dictionary in w._gen.jobs_cat["jobs"]:
		jobs[j["id"]] = true
	for p: Dictionary in w.living():
		if str(p.get("job", "")) != "" and not jobs.has(p["job"]):
			fail("lavoro inesistente %s di %s" % [p["job"], p["id"]])
	var ids := {}
	for r: Dictionary in w.businesses:
		if ids.has(r["id"]):
			fail("attività doppia " + r["id"])
		ids[r["id"]] = true


func report(when: String) -> void:
	var idle := 0
	var work := 0
	for p: Dictionary in w.living():
		idle += int(p.get("status", "") == "unemployed")
		work += int(p.get("status", "") == "worker")
	var biz := []
	for r: Dictionary in w.businesses:
		var acc := str(r.get("account", r["id"]))
		var staff: int = w.living().filter(func(p: Dictionary) -> bool: return p.get("job", "") == (r["roles"][0]["job"] if r.has("roles") else r["id"] + "_staff")).size()
		biz.append("%s(%s,%d,%d€)" % [r["type"], ("g" if r.get("owner", "") == "player" else "a") + ("*" if r.get("hours", {}) else ""), staff, int(w.economy["accounts"].get(acc, 0)) / 100])
	var homes := 0
	for h: Dictionary in w.population["households"]:
		homes += int(w.economy["accounts"].get(h["id"], 0)) / 100
	print("R ", when, " vivi ", w.living().size(), " lavorano ", work, " disoccupati ", idle, " vacanti ", w.vacancies.values().reduce(func(a: int, b: int) -> int: return a + b, 0), " famiglie € ", homes, " attività ", ", ".join(biz))
