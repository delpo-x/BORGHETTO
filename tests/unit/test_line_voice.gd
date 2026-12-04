extends "res://tests/framework/test_case.gd"
## AI dialogue voice: only the form changes, the content is checked.

const LineVoice := preload("res://scripts/ai/line_voice.gd")

const SERVICES := [{"name": "fake", "base_url": "https://example.invalid/v1", "model": "", "key_env": "BORGHETTO_TEST_NO_SUCH_KEY"}]


func test_names_and_numbers_are_anchors() -> void:
	var a := LineVoice.anchors("Mia figlia Giulia lavora alla Farmacia Centrale da 3 anni. Ciao.")
	assert_eq(a, PackedStringArray(["Giulia", "Farmacia", "Centrale", "3"]))


func test_a_rewrite_must_keep_the_content() -> void:
	var t := "Mi chiamo Anna Rossi, faccio la fornaia."
	assert_eq(LineVoice.validate(t, "Sono Anna Rossi, e faccio il pane qui."), "")
	assert_true(LineVoice.validate(t, "Sono Anna, faccio il pane.").contains("Rossi"))
	assert_eq(LineVoice.validate(t, "  "), "vuota")
	assert_eq(LineVoice.validate(t, "Sono Anna Rossi.\nFaccio il pane."), "più righe")
	assert_eq(LineVoice.validate(t, "Anna Rossi " + "bla ".repeat(100)), "troppo lunga")


func test_off_or_unavailable_voice_is_not_ready() -> void:
	var v := LineVoice.new()
	assert_eq(v.setup("none", "", 8.0, SERVICES), "voce dei dialoghi spenta")
	assert_false(v.ready())
	assert_true(v.setup("altro", "m", 8.0, SERVICES).contains("non presente"))
	assert_true(v.setup("fake", "", 8.0, SERVICES).contains("modello"))
	assert_true(v.setup("fake", "m", 8.0, SERVICES).contains("BORGHETTO_TEST_NO_SUCH_KEY"))
	assert_false(v.ready())


func test_without_voice_the_template_comes_back() -> void:
	var r: Dictionary = LineVoice.new().rephrase({}, "Buongiorno.")
	assert_eq(r["text"], "Buongiorno.")
	assert_false(r["ai"])


func test_prompt_carries_sheet_and_line() -> void:
	var p := LineVoice.user_prompt({"name": "Anna Rossi", "age": 44, "job": "Fornaia", "tone": "warm",
		"traits": {"extraversion": 70}, "social": {"eloquence": 20}, "last": ["Tu: ciao"]}, "Salve.")
	for s in ["Anna Rossi, 44 anni, Fornaia", "estroversione 70", "Eloquenza 20", "caldo", "Tu: ciao", "Battuta da riscrivere: Salve."]:
		assert_true(p.contains(s), s)


func test_numbers_as_words_and_lowercase_jobs_are_kept() -> void:
	assert_eq(LineVoice.validate("Ho 3 figli: Anna e Luca.", "Ho tre figli, Anna e Luca."), "")
	assert_eq(LineVoice.validate("Faccio Idraulico.", "Faccio l'idraulico."), "")
	assert_true(LineVoice.validate("Ho 3 figli: Anna e Luca.", "Ho due figli, Anna e Luca.").contains("3"))
