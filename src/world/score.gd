class_name Score
extends Node
## Music and what the land sounds like. Whoever tells the story says what is wanted; it comes and goes softly.
## There is one song for every fight, and none while he walks: at most one tune is ever heard. Its beat is the
## clock the blows keep to, and it goes on when nothing plays. design/audio/make_music.py writes song and cues.

const LOUD := { "title": -9.0, "battle": -10.0, "insects": -19.0, "wind": -18.0, "rain": -13.0, "falls": -8.0, "river": -13.0, "fire": -9.0 }
const TUNES: Array[String] = ["title", "battle"]   ## `title` is the title page's, `battle` is every fight's
const BEAT := .6          ## seconds of one beat of the battle song: 100 a minute
const STEP := .62         ## seconds of one beat of her song
## The warnings before a blow: [beats before it lands, half tones]. Plucks for one he can turn aside, a great drum for one he has to get away from
const PLUCKS := [[1.0, 0.0], [.5, 7.0], [0.0, 12.0]]
const DRUMS := [[1.0, 0.0], [.5, -2.0], [.25, -2.0], [0.0, -5.0]]
const CUE_DB := { true: -2.0, false: 0.0 }   ## the last stroke; those before it are a little softer
const STINGS := { "kill": ["bowed", -2.0], "stealth": ["breath", -4.0] }
const DUCK := { "cue": -6.0, "sting": -26.0 }   ## dB the song goes down by meanwhile
const FILES := { "title": "title.mp3", "battle": "battle.wav" }   ## the others are .ogg
const SILENT := -60.0

var _on := {}
var _level := {}          # name -> dB it has before it makes way for anything
var _plays := {}          # names of what sounds now
var _tune := ""           # the one tune that may be heard
var _duck := 0.0
var _notes: Array[Dictionary] = []
var _strings: Array[AudioStreamPlayer] = []
var _pluck: AudioStream
var _k := 0
var _cues: Array[Dictionary] = []   # what is still to come: t, parry, n, db
var _warners: Array[AudioStreamPlayer] = []
var _warns := {}
var _w := 0
var _sting := AudioStreamPlayer.new()
var _stings := {}
var _stung := 0.0         # seconds the song still stays down
var _clock := 0.0         # seconds since the first beat
var _ahead := 0.0         # of these, what tick() counted and _process() has not yet
var _lag := 0.0           # seconds until one hears what is played now
var _real := true         # somebody listens: a sound card, no dummy


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index("Music") < 0: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("Music"), Settings.values.music / 100.0)
	_real = AudioServer.get_driver_name() != "Dummy"; _lag = clampf(AudioServer.get_output_latency(), 0.0, .1) if _real else 0.0
	for n: String in LOUD:
		var v := AudioStreamPlayer.new(); v.stream = _circle(n); v.volume_db = -80.0; v.bus = "Music" if n in TUNES else "Master"; add_child(v); _on[n] = v; _level[n] = -80.0
	_pluck = load("res://assets/audio/koto_0.ogg")
	for k in 8:
		var v := AudioStreamPlayer.new(); v.stream = _pluck; add_child(v); _strings.append(v)
	_warns = { true: load("res://assets/audio/shamisen.wav"), false: load("res://assets/audio/taikobeat.wav") }
	for k in 6:
		var v := AudioStreamPlayer.new(); add_child(v); _warners.append(v)
	for n: String in STINGS: _stings[n] = load("res://assets/audio/%s.wav" % STINGS[n][0])
	_sting.bus = "Music"; add_child(_sting)


static func _circle(n: String) -> AudioStream:
	var s: AudioStream = load("res://assets/audio/" + FILES.get(n, n + ".ogg"))
	if s is AudioStreamWAV: s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = roundi(s.get_length() * s.mix_rate)
	else: s.loop = true
	return s


## `want`: name -> how loud, 0 to 1. What is not named fades out. Of the tunes only the most wanted one is played, and only once the last one is gone
func tick(want: Dictionary, dt: float) -> void:
	var real := dt / maxf(Engine.time_scale, .001); _go_on(real); _ahead = minf(_ahead + real, .1)
	var best := ""
	for n in TUNES: if want.get(n, 0.0) > 0.0 and (best == "" or want[n] > want[best]): best = n
	if best and best != _tune and (_tune == "" or not _plays.has(_tune)): _tune = best
	for n: String in _on:
		var v: AudioStreamPlayer = _on[n]; var tune := n in TUNES
		var goal := lerpf(SILENT, LOUD[n], pow(clampf(want.get(n, 0.0), 0.0, 1.0), .35)) if not tune or n == _tune and n == best else SILENT
		if goal > SILENT + 2.0 and not _plays.has(n):
			# the song begins with its first stroke, and that falls on the beat
			if n == "battle" and until_beat(0.0) - _lag > real: continue
			_level[n] = goal if tune else -45.0
			_loud(n); _plays[n] = true; _start(v)
		_level[n] = move_toward(_level[n], goal, dt * (30.0 if goal > _level[n] else 34.0 if tune else 14.0)); _loud(n)
		if _plays.has(n) and _level[n] <= SILENT + 1.0: _plays.erase(n); v.stop()


func _loud(n: String) -> void:
	_on[n].volume_db = _level[n] + (_duck if n in TUNES else 0.0)


static func _start(v: AudioStreamPlayer) -> void:
	if v.is_inside_tree(): v.play()


## Warns of a blow that lands in `left` seconds: plucks of the shamisen when he can turn it aside, a great drum when he has to
## get away. The last stroke falls together with the blow. Counted in the time of the fight, so it also waits when the fight stands still
func cue(parry: bool, left: float) -> void:
	_cues.clear() # one threat at a time
	for q: Array in PLUCKS if parry else DRUMS:
		var t: float = left - q[0] * BEAT
		if t > -.02: _cues.append({ t = t, parry = parry, n = q[1], db = CUE_DB[parry] - (0.0 if q[0] == 0.0 else 3.0) })


## The blow that was announced does not come
func spare() -> void:
	_cues.clear()


## "kill": everybody sees him die, a bowed string. "stealth": nobody hears it, a breath of the flute. The song makes way for it
func sting(what: String) -> void:
	if not _stings.has(what): return
	_cues.clear(); _sting.stream = _stings[what]; _sting.volume_db = STINGS[what][1]; _stung = _sting.stream.get_length() * .8
	_start(_sting)


## Seconds from now until the first beat of the battle song that is not sooner than `least`. The beat goes on while nothing plays
func until_beat(least: float) -> float:
	return maxf(least, ceilf((_clock + least) / BEAT - .0005) * BEAT - _clock)


## One string: `n` half tones above the first
func note(n: float, db := -8.0) -> void:
	_k = (_k + 1) % _strings.size(); var v := _strings[_k]
	v.pitch_scale = pow(2.0, n / 12.0); v.volume_db = db; _start(v)


## A line of her song, and how long it takes
func line(notes: Array, after := 0.0, db := -7.0) -> float:
	var t := after
	for q: Array in notes:
		_notes.append({ t = t, n = q[0], db = db })
		if q[1] > 1.0: _notes.append({ t = t, n = q[0] - 12.0, db = db - 7.0 })
		t += q[1] * STEP
	return t


## Nothing that was still to come is played: neither her song nor a warning
func hush() -> void:
	_notes.clear(); _cues.clear()


func _process(dt: float) -> void:
	var real := dt / maxf(Engine.time_scale, .001); var left: Array[Dictionary] = []
	for q in _notes:
		q.t -= real
		if q.t <= 0.0: note(q.n, q.db)
		else: left.append(q)
	_notes = left
	var counted := minf(_ahead, real); _ahead -= counted; _go_on(real - counted); _follow(real)
	if not (is_inside_tree() and get_tree().paused): _warn(dt)
	_stung = maxf(0.0, _stung - real); var goal: float = DUCK.sting if _stung > 0.0 else DUCK.cue if _cues else 0.0
	_duck = move_toward(_duck, goal, real * (90.0 if goal < _duck else 14.0))
	for n in TUNES: if _on.has(n): _loud(n)


func _go_on(real: float) -> void:
	_clock += real


# What is due is sounded, as much sooner as the sound card takes to be heard
func _warn(dt: float) -> void:
	var left: Array[Dictionary] = []
	for q in _cues:
		q.t -= dt
		if q.t > _lag + dt * .5: left.append(q); continue
		_w = (_w + 1) % maxi(1, _warners.size())
		if _warners: var v := _warners[_w]; v.stream = _warns[q.parry]; v.pitch_scale = pow(2.0, q.n / 12.0); v.volume_db = q.db; _start(v)
	_cues = left


# While the song is heard the clock follows it: a little each picture, so that no blow in flight jumps
func _follow(real: float) -> void:
	if not _real or not _on.has("battle") or not _on.battle.playing: return
	var heard: float = _on.battle.get_playback_position() + AudioServer.get_time_since_last_mix() - _lag
	_clock += clampf(wrapf(heard - _clock, -BEAT * .5, BEAT * .5) * .15, -real * .1, real * .1)
