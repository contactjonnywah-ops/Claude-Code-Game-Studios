class_name Score
extends Node
## Music and what the land sounds like. Whoever tells the story says what is wanted; it comes and goes softly.

const LOUD := { "grief": -12.0, "road": -15.0, "kite": -11.0, "stalk": -13.0, "fight": -11.0, "blaze": -10.0, "raizo": -9.0, "fury": -9.0, "home": -12.0, "insects": -19.0, "wind": -18.0, "rain": -13.0, "falls": -8.0, "river": -13.0, "fire": -9.0 }
const TUNES: Array[String] = ["grief", "road", "kite", "stalk", "fight", "blaze", "raizo", "fury", "home"]
const LEAD := { "fight": "stalk", "blaze": "stalk", "fury": "raizo" }   ## these go round together with another, on the same beat
const STEP := .62          ## seconds of one beat of her song

var _on := {}
var _notes: Array[Dictionary] = []
var _strings: Array[AudioStreamPlayer] = []
var _pluck: AudioStream
var _k := 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index("Music") < 0: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("Music"), Settings.values.music / 100.0)
	for n: String in LOUD:
		var s: AudioStreamOggVorbis = load("res://assets/audio/%s.ogg" % n); s.loop = true
		var v := AudioStreamPlayer.new(); v.stream = s; v.volume_db = -80.0; v.bus = "Music" if n in TUNES else "Master"; add_child(v); _on[n] = v
	_pluck = load("res://assets/audio/koto_0.ogg")
	for k in 8:
		var v := AudioStreamPlayer.new(); v.stream = _pluck; add_child(v); _strings.append(v)


## `want`: name -> how loud, 0 to 1. What is not named fades out.
func tick(want: Dictionary, dt: float) -> void:
	for n: String in _on:
		var v: AudioStreamPlayer = _on[n]; var goal := lerpf(-60.0, LOUD[n], pow(clampf(want.get(n, 0.0), 0.0, 1.0), .35))
		if goal > -58.0 and not v.playing: v.volume_db = -45.0; v.play(fmod(_on[LEAD[n]].get_playback_position(), v.stream.get_length()) if LEAD.has(n) and _on[LEAD[n]].playing else 0.0)
		v.volume_db = move_toward(v.volume_db, goal, dt * (30.0 if goal > v.volume_db else 14.0))
		if v.playing and v.volume_db <= -59.0: v.stop()


## One string: `n` half tones above the first
func note(n: float, db := -8.0) -> void:
	_k = (_k + 1) % _strings.size(); var v := _strings[_k]
	v.pitch_scale = pow(2.0, n / 12.0); v.volume_db = db; v.play()


## A line of her song, and how long it takes
func line(notes: Array, after := 0.0, db := -7.0) -> float:
	var t := after
	for q: Array in notes:
		_notes.append({ t = t, n = q[0], db = db })
		if q[1] > 1.0: _notes.append({ t = t, n = q[0] - 12.0, db = db - 7.0 })
		t += q[1] * STEP
	return t


func hush() -> void:
	_notes.clear()


func _process(dt: float) -> void:
	var real := dt / maxf(Engine.time_scale, .001); var left: Array[Dictionary] = []
	for q in _notes:
		q.t -= real
		if q.t <= 0.0: note(q.n, q.db)
		else: left.append(q)
	_notes = left
