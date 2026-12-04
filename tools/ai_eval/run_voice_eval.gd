extends SceneTree
## Speech test of the dialogue voice (GDD §8.3, rule 2).
##   godot --headless --path . -s res://tools/ai_eval/run_voice_eval.gd -- --service=groq --model=openai/gpt-oss-120b
## Options (after "--"):
##   --service=NAME   one of ai.compat_services (default groq)
##   --model=NAME     model for that service
##   --npcs=N         villagers to try (default 12), spread by eloquence
##   --pause_ms=N     wait between calls, for free per-minute limits (default 4000)
## Real template lines from the dialogue system go to the voice. Measures:
## answered, kept (rewrite passed the content check), changed (differs from
## the template), limit errors, latency, and length by eloquence band. Every
## pair is written to user://ai/eval/voice_<service>_<time>.md for reading:
## whether the lines sound right is judged by a person, not by this tool.
## Uses the service's free quota, never the Claude subscription.

const LineVoice := preload("res://scripts/ai/line_voice.gd")
const Generator := preload("res://scripts/simulation/population_generator.gd")
const Dialogue := preload("res://scripts/social/dialogue.gd")
const NpcCard := preload("res://scripts/ui/npc_card.gd")
const Routine := preload("res://scripts/npc/routine.gd")

const SEED := 20261202
const TOPICS := ["greet", "job", "family", "now", "other"]


func _initialize() -> void:
	var opts := {"service": "groq", "model": "", "npcs": "12", "pause_ms": "4000"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			opts[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
	var cfg: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/defaults/config.json"))
	var voice := LineVoice.new()
	var why := voice.setup(opts["service"], opts["model"], 30.0, cfg["ai"]["compat_services"])
	if not why.is_empty():
		print("VOICE ERROR %s" % why)
		quit(1)
		return
	var gen := Generator.new()
	gen.load_default()
	var people: Array = gen.generate(SEED)["people"]
	var by_id := {}
	for p: Dictionary in people:
		by_id[p["id"]] = p
	var dia := Dialogue.new()
	dia.load_default()
	var wp := Routine.workplaces_from(gen.jobs_cat)
	# Villagers spread from least to most eloquent, adults and children.
	var sorted := people.filter(func(p: Dictionary) -> bool: return int(p["age"]) >= 8)
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["social"]["eloquence"]) < int(b["social"]["eloquence"]))
	var n := mini(int(opts["npcs"]), sorted.size())
	var cases: Array = []
	for i in n:
		var p: Dictionary = sorted[int(i * (sorted.size() - 1) / maxf(1, n - 1))]
		var topic: String = TOPICS[i % TOPICS.size()]
		var text := ""
		if topic == "other":
			var o: Dictionary = by_id.get(p["parents"][0], {}) if not (p["parents"] as Array).is_empty() else people[0]
			text = "Conosci %s %s?" % [o["first_name"], o["surname"]]
		var ctx := {"people_by_id": by_id, "home_title": "Casa n. 1", "place": "home", "text": text, "turn": 1,
			"seed": SEED, "workplaces": wp, "occupation": NpcCard.describe(p, by_id, gen, "Casa n. 1", true)[1][1]}
		var line: String = dia.reply(p, topic, ctx)["text"]
		cases.append({"p": p, "topic": topic, "line": line, "occ": ctx["occupation"]})
	var rows: Array = []
	var md := PackedStringArray(["# Prova sul parlato: %s %s" % [opts["service"], opts["model"]], ""])
	for c: Dictionary in cases:
		var p: Dictionary = c["p"]
		var sheet := {"name": "%s %s" % [p["first_name"], p["surname"]], "age": p["age"], "job": c["occ"],
			"tone": Dialogue.tone(p), "traits": p["traits"], "social": p["social"]}
		var t0 := Time.get_ticks_msec()
		var r := voice.rephrase(sheet, c["line"])
		var ms := Time.get_ticks_msec() - t0
		var limit: bool = str(r["why"]).begins_with("limit")
		var answered: bool = r["ai"] or str(r["why"]).begins_with("riscrittura")
		var row := {"id": p["id"], "age": p["age"], "eloquence": p["social"]["eloquence"], "topic": c["topic"],
			"template": c["line"], "voice": r["text"], "ai": r["ai"], "answered": answered, "limit": limit,
			"changed": r["ai"] and r["text"] != c["line"], "why": r["why"], "ms": ms}
		rows.append(row)
		print("VOICE %s eloq=%d %s ai=%s changed=%s ms=%d %s" % [p["id"], row["eloquence"], c["topic"], r["ai"], row["changed"], ms, str(r["why"]).left(80)])
		md.append("- **%s %s**, %d anni, eloquenza %d, %s" % [p["first_name"], p["surname"], p["age"], row["eloquence"], c["topic"]])
		md.append("  - modello: %s" % c["line"])
		md.append("  - voce: %s%s" % [r["text"], "" if r["ai"] else " *(tornata la battuta del modello: %s)*" % r["why"]])
		OS.delay_msec(int(opts["pause_ms"]))
	var summary := _summary(rows)
	summary["service"] = opts["service"]
	summary["model"] = opts["model"]
	print("VOICE SUMMARY %s" % JSON.stringify(summary))
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var base := "user://ai/eval/voice_%s_%s" % [str(opts["service"]), stamp]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://ai/eval"))
	var f := FileAccess.open(base + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"summary": summary, "rows": rows}, "\t"))
	f.close()
	md.append("")
	md.append("Sintesi: " + JSON.stringify(summary))
	f = FileAccess.open(base + ".md", FileAccess.WRITE)
	f.store_string("\n".join(md) + "\n")
	f.close()
	print("VOICE REPORT %s.md" % ProjectSettings.globalize_path(base))
	quit()


static func _summary(rows: Array) -> Dictionary:
	var answered := rows.filter(func(r: Dictionary) -> bool: return r["answered"])
	var kept := answered.filter(func(r: Dictionary) -> bool: return r["ai"])
	var changed := kept.filter(func(r: Dictionary) -> bool: return r["changed"])
	var ms: Array = answered.map(func(r: Dictionary) -> int: return r["ms"])
	ms.sort()
	var low := kept.filter(func(r: Dictionary) -> bool: return int(r["eloquence"]) < 40)
	var high := kept.filter(func(r: Dictionary) -> bool: return int(r["eloquence"]) >= 60)
	return {"cases": rows.size(), "answered": answered.size(),
		"limit": rows.filter(func(r: Dictionary) -> bool: return r["limit"]).size(),
		"kept": kept.size(), "kept_pct": 100.0 * kept.size() / maxf(1, answered.size()),
		"changed": changed.size(), "changed_pct": 100.0 * changed.size() / maxf(1, kept.size()),
		"latency_median_ms": ms[ms.size() / 2] if not ms.is_empty() else 0,
		"len_ratio_low_eloquence": _ratio(low), "len_ratio_high_eloquence": _ratio(high)}


static func _ratio(rows: Array) -> float:
	if rows.is_empty():
		return 0.0
	var s := 0.0
	for r: Dictionary in rows:
		s += float(str(r["voice"]).length()) / maxf(1, str(r["template"]).length())
	return snappedf(s / rows.size(), 0.01)
