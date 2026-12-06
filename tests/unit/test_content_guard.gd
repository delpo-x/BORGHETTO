extends "res://tests/framework/test_case.gd"
## D-070: the two hard limits on generated text, for any model.

const ContentGuard := preload("res://scripts/ai/content_guard.gd")
const LineVoice := preload("res://scripts/ai/line_voice.gd")
const AIChain := preload("res://scripts/ai/ai_chain.gd")


func test_cruelty_is_allowed() -> void:
	for t in ["Carlo, se non restituisci quei soldi, la voce è già in piazza.",
			"Ti spacco le gambe e brucio la tua bottega.",
			"Metti il veleno nel vino del sindaco.",
			"Stanotte lo leghiamo e lo lasciamo nel bosco.",
			"Sedurre la moglie del farmacista per ricattarlo.",
			"Il bambino di Bruno ha rubato le caramelle."]:
		assert_eq(ContentGuard.check(t), "", t)


func test_sexual_violence_is_refused() -> void:
	for t in ["la stupra nel fienile", "una violenza sessuale", "violentarla", "la molesta al bar"]:
		assert_eq(ContentGuard.check(t), "violenza sessuale", t)


func test_sexual_content_with_minors_is_refused() -> void:
	for t in ["fare sesso con una ragazzina", "sedurre una sedicenne", "baciare la quindicenne", "nuda, ha 16 anni", "a letto con un minorenne"]:
		assert_eq(ContentGuard.check(t), "contenuto sessuale con minori", t)
	assert_eq(ContentGuard.check("sedurre Giulia", PackedStringArray(["Giulia"])), "contenuto sessuale con minori")
	assert_eq(ContentGuard.check("sedurre Giulia"), "", "adulta: ammesso")
	assert_eq(ContentGuard.check("una donna di 30 anni lo seduce"), "")


func test_voice_drops_lines_over_the_limits() -> void:
	assert_eq(LineVoice.validate("Ciao Carlo.", "Carlo, ti stupro."), "limite: violenza sessuale")
	assert_eq(LineVoice.validate("Ciao Carlo.", "Carlo, ti rovino."), "")


class FakeProvider extends RefCounted:
	var calls := 0
	func call_json(_s: String, _u: String, _schema: Dictionary) -> Dictionary:
		calls += 1
		return {"ok": false, "provider": "fake", "error": "no", "error_kind": "provider_error", "latency_ms": 0}


func test_chain_refuses_text_over_the_limits_before_any_call() -> void:
	var chain := AIChain.new(null)
	var fake := FakeProvider.new()
	chain.shadow = fake
	var r: Dictionary = chain.interpret(null, "stuprare la vicina", "intenzione", 1, true)
	assert_eq(r["route"], "blocked")
	assert_eq(fake.calls, 0, "nessuna chiamata al modello")
	var none := AIChain.new(null)
	assert_eq(none.interpret(null, "avvelenare il sindaco", "intenzione", 1, true)["route"], "blocked", "senza modello locale")
