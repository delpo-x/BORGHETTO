extends Node
## Music in the world (D-176): one short sample per instrument
## (tools/audio/make_notes.py), played at different pitches. Every musician has
## a tune of their own, from id and genre; less skill means wrong, late and
## missing notes. At most MAX_SOURCES musicians and MAX_VOICES notes at once.

const MAX_SOURCES := 2
const MAX_VOICES := 8
const BASE := {"guitar": 55, "violin": 69, "trumpet": 69, "accordion": 64, "flute": 76, "keyboard": 64, "drum": 60}  # midi note of the sample
const LOW := {"guitar": 57, "violin": 67, "trumpet": 62, "accordion": 60, "flute": 72, "keyboard": 60, "drum": 60}   # first note of the scale
const SCALES := {"popolare": [0, 2, 4, 5, 7, 9, 11, 12], "leggera": [0, 2, 4, 7, 9, 12, 14, 16], "classica": [0, 2, 3, 5, 7, 8, 11, 12],
	"rock": [0, 3, 5, 7, 10, 12, 15, 17], "jazz": [0, 3, 5, 6, 7, 10, 12, 15]}
const STEP := {"popolare": 0.2, "leggera": 0.26, "classica": 0.24, "rock": 0.18, "jazz": 0.23}  # seconds of half a beat
const CHORDS := ["guitar", "accordion", "keyboard"]

var sources: Array = []
var _state := {}   # id -> {tune, i, wait}
var _voices: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	for i in MAX_VOICES:
		var v := AudioStreamPlayer.new()
		add_child(v)
		_voices.append(v)


## The loudest ones are heard.
func set_sources(list: Array) -> void:
	var l := list.duplicate()
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["db"] > b["db"])
	sources = l.slice(0, MAX_SOURCES)
	var ids := sources.map(func(s: Dictionary) -> String: return s["id"])
	for id: String in _state.keys():
		if not id in ids:
			_state.erase(id)


## 32 half beats, form A A B A: degrees of the scale, -1 for a rest.
static func tune(id: String, genre: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([id, genre, "melodia"])
	var phrase := func() -> Array:
		var out: Array = []
		var d := rng.randi_range(0, 4)
		for i in 8:
			out.append(-1 if i % 2 == 1 and rng.randf() < 0.45 else d)
			d = clampi(d + rng.randi_range(-2, 2), 0, 7)
		out[0] = maxi(0, out[0])
		return out
	var a: Array = phrase.call()
	var b: Array = phrase.call()
	var close := a.duplicate()
	close[6] = 0
	close[7] = -1
	return a + a + b + close


## What is played for one written note: {on, semitone, late}. Skill 0..100.
static func played(quality: float, rng: RandomNumberGenerator) -> Dictionary:
	var bad := pow(1.0 - clampf(quality, 0.0, 100.0) / 100.0, 1.5)
	return {"on": rng.randf() >= bad * 0.25, "semitone": (1 if rng.randf() < 0.5 else -1) if rng.randf() < bad * 0.35 else 0, "late": rng.randf() * bad * 0.14}


func _process(delta: float) -> void:
	if sources.is_empty() or not Config.get_bool("ui.sound", true):
		return
	for s: Dictionary in sources:
		if not _state.has(s["id"]) or _state[s["id"]]["genre"] != s["genre"]:
			var r := RandomNumberGenerator.new()
			r.randomize()
			_state[s["id"]] = {"tune": tune(s["id"], s["genre"]), "genre": s["genre"], "i": 0, "wait": 0.0, "rng": r}
		var st: Dictionary = _state[s["id"]]
		st["wait"] -= minf(delta, 0.1)
		if st["wait"] > 0.0:
			continue
		var i: int = st["i"]
		var step := float(STEP[s["genre"]])
		if s["genre"] == "jazz":
			step *= 1.3 if i % 2 == 0 else 0.7
		var how := played(float(s["quality"]), st["rng"])
		st["wait"] = maxf(0.05, st["wait"] + step + float(how["late"]))
		st["i"] = (i + 1) % 32
		var d: int = st["tune"][i]
		if d < 0 or not how["on"]:
			continue
		var scale: Array = SCALES[s["genre"]]
		if s["instrument"] == "drum":
			_note("drum", 60 + (0 if i % 4 == 0 else 5 + d % 3), float(s["db"]) - (0.0 if i % 4 == 0 else 5.0))
			continue
		_note(s["instrument"], int(LOW[s["instrument"]]) + int(scale[d]) + int(how["semitone"]), float(s["db"]))
		if i % 8 == 0 and s["instrument"] in CHORDS:
			_note(s["instrument"], int(LOW[s["instrument"]]) - 12 + int(scale[0 if i != 16 else 3]), float(s["db"]) - 4.0)


func _note(instrument: String, midi: int, db: float) -> void:
	var path := "res://assets/audio/%s.wav" % instrument
	if not ResourceLoader.exists(path):
		return
	var v := _voices[_next]
	_next = (_next + 1) % MAX_VOICES
	v.stream = load(path)
	v.pitch_scale = pow(2.0, (midi - int(BASE[instrument])) / 12.0)
	v.volume_db = db
	v.play()
