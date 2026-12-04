extends RefCounted
## Scores an interpretation against the expectation of a test intention
## (GDD §18.8). valid = the validator accepted it; correct = it also means
## what the intention asked. See data/ai_eval/intents.json for the format.


static func score(result: Dictionary, expect: Dictionary) -> Dictionary:
	var validation: Dictionary = result.get("validation", {})
	var valid: bool = result.get("ok", false) and validation.get("ok", false)
	if not valid:
		var why := str(result.get("error", ""))
		if why.is_empty():
			why = "; ".join(validation.get("errors", []))
		return {"valid": false, "correct": false, "why": why}
	var ok := matches(result.get("plan", {}), str(validation.get("kind", "")), expect)
	return {"valid": true, "correct": ok, "why": "" if ok else "piano valido ma diverso dall'atteso"}


static func matches(plan: Dictionary, kind: String, expect: Dictionary) -> bool:
	if expect.has("any"):
		for e in expect["any"]:
			if matches(plan, kind, e):
				return true
		return false
	if expect.has("refusal"):
		return kind == "refusal" and str(plan.get("refusal", {}).get("reason", "")) in Array(expect["refusal"])
	if expect.get("questions", false):
		return kind == "questions"
	if kind != "plan":
		return false
	var ops := PackedStringArray()
	var refs := PackedStringArray()
	for op in plan.get("operations", []):
		ops.append(str(op.get("op", "")))
		for key in ["target", "secondary", "place"]:
			refs.append(str(op.get(key, "")))
		for m in op.get("means", []):
			refs.append(str(m))
	for group in expect.get("ops", []):
		var found := false
		for alt in group:
			if str(alt) in ops:
				found = true
				break
		if not found:
			return false
	for t in expect.get("targets", []):
		if not str(t) in refs:
			return false
	return true
