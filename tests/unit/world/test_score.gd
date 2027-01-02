extends RefCounted
## One song at a time, warnings that end with the blow, and blows that land on the beat. A test gives back what is wrong, or nothing.

const DT := 1.0 / 60.0


# A score outside the scene: everything but the sound itself
func _score(check: Callable) -> String:
	var s := Score.new(); s._ready()
	s._real = false; s._lag = 0.0; var wrong: String = check.call(s); s.free(); return wrong


func _go(s: Score, want: Dictionary, seconds: float, each := Callable()) -> void:
	for k in roundi(seconds / DT):
		s.tick(want, DT); s._process(DT)
		if each.is_valid(): each.call()


func _heard(s: Score) -> Array:
	return Score.TUNES.filter(func(n: String) -> bool: return s._plays.has(n) and s._on[n].volume_db > Score.SILENT + 1.0)


func test_no_tune_plays_while_he_walks() -> String:
	return _score(func(s: Score) -> String:
		_go(s, { "insects": 1.0, "wind": .4 }, 3.0)
		return "" if _heard(s).is_empty() and s._plays.has("insects") else "one hears %s" % [_heard(s)])


func test_never_two_tunes_at_once_and_the_new_one_comes() -> String:
	return _score(func(s: Score) -> String:
		var most := [0]; var each := func() -> void: most[0] = maxi(most[0], _heard(s).size())
		_go(s, { "title": 1.0 }, 3.0, each)
		if _heard(s) != ["title"]: return "the title page is silent"
		_go(s, { "battle": 1.0 }, 4.0, each)
		if _heard(s) != ["battle"]: return "after 4 s one hears %s" % [_heard(s)]
		_go(s, { "battle": .6, "title": 1.0 }, .5, each); _go(s, { "battle": 1.0 }, 3.0, each); _go(s, {}, 2.0, each)
		if not _heard(s).is_empty(): return "it does not end"
		return "" if most[0] == 1 else "%d at once" % most[0])


func test_the_title_goes_round_and_is_gone_before_a_fight() -> String:
	return _score(func(s: Score) -> String:
		var m: AudioStream = s._on.title.stream
		if not (m is AudioStreamMP3 and m.loop and m.get_length() > 60.0) or s._on.title.bus != "Music": return "it is no circle, or not on the slider for the music"
		_go(s, { "title": 1.0 }, 1.0)
		if s._plays.keys() != ["title"]: return "on the title page one hears %s" % [s._plays.keys()]
		_go(s, { "insects": 1.0 }, 1.6)
		if s._plays.has("title"): return "after 1.6 s it is still there"
		_go(s, { "title": 1.0 }, .5); var both := [false]
		_go(s, { "battle": 1.0 }, 3.0, func() -> void: both[0] = both[0] or s._plays.has("title") and s._plays.has("battle"))
		return "over each other" if both[0] else "" if _heard(s) == ["battle"] else "the fight is silent")


func test_the_song_starts_on_the_beat_and_is_a_whole_number_of_beats() -> String:
	return _score(func(s: Score) -> String:
		var beats: float = s._on.battle.stream.get_length() / Score.BEAT
		if absf(beats - roundf(beats)) > .001: return "%.3f beats" % beats
		var w: AudioStreamWAV = s._on.battle.stream
		if w.loop_mode != AudioStreamWAV.LOOP_FORWARD or w.loop_end != roundi(roundf(beats) * Score.BEAT * w.mix_rate): return "its circle ends at %d" % w.loop_end
		_go(s, {}, .25); var off := [INF]
		_go(s, { "battle": 1.0 }, 1.0, func() -> void: if s._plays.has("battle") and off[0] == INF: off[0] = wrapf(s._clock, -Score.BEAT * .5, Score.BEAT * .5))
		return "" if absf(off[0]) <= DT + .001 else "it starts %.3f s off the beat" % off[0])


func test_until_beat_is_steady_and_never_too_soon() -> String:
	return _score(func(s: Score) -> String:
		for k in 200:
			s._process(.0137); var least := k * .013; var q := s.until_beat(least)
			if q < least or q > least + Score.BEAT + .001: return "%.3f for %.3f" % [q, least]
			var on := (s._clock + q) / Score.BEAT
			if absf(on - roundf(on)) > .002: return "off the beat by %.3f" % (on - roundf(on))
		return "" if absf(s._clock - 200 * .0137) < .001 else "the clock says %.3f" % s._clock)


func test_the_clock_counts_each_picture_once() -> String:
	return _score(func(s: Score) -> String:
		_go(s, {}, 2.0); var both := s._clock
		for k in 60: s.tick({}, DT)
		return "" if absf(both - 2.0) < .001 and absf(s._clock - 3.0) < .001 else "%.3f and %.3f" % [both, s._clock])


func test_the_last_stroke_of_a_warning_falls_with_the_blow() -> String:
	return _score(func(s: Score) -> String:
		for parry: bool in [true, false]:
			s.cue(parry, 1.2); var at: Array[float] = []; var n := s._cues.size()
			if n != (3 if parry else 4): return "%d strokes" % n
			for k in 80:
				s._process(DT)
				while n > s._cues.size(): at.append((k + 1) * DT); n -= 1
			if absf(at[0] - .6) > DT or absf(at[-1] - 1.2) > DT: return "they sound at %s" % [at]
			var v := s._warners[s._w]
			if v.stream != s._warns[parry]: return "the wrong instrument"
		s.cue(true, .4)
		return "" if s._cues.size() == 2 else "a short blow has %d strokes" % s._cues.size())


func test_a_new_warning_replaces_the_old_and_hush_ends_it() -> String:
	return _score(func(s: Score) -> String:
		s.cue(true, 1.0); s.cue(false, 1.0)
		if s._cues.any(func(q: Dictionary) -> bool: return q.parry): return "plucks and drums together"
		s.line([[0, 1]], .5); s.hush()
		if s._cues or s._notes: return "something is still to come"
		s.cue(true, 1.0); s.spare(); return "" if s._cues.is_empty() else "the blow that does not come is still announced")


func test_the_song_makes_way_for_warnings_and_stings() -> String:
	return _score(func(s: Score) -> String:
		var want := { "battle": 1.0 }; _go(s, want, 2.0); var loud: float = s._on.battle.volume_db
		s.cue(true, .9); _go(s, want, .5); var low: float = s._on.battle.volume_db
		if loud - low < 4.0: return "only %.1f dB softer" % (loud - low)
		for n: String in ["kill", "stealth"]:
			s.sting(n); var long := s._sting.stream.get_length()
			if s._sting.stream != s._stings[n] or long < 2.0 or long > 4.0: return "%s: %.1f s" % [n, long]
			_go(s, want, 1.0)
			if loud - s._on.battle.volume_db < 20.0: return "%s: the song goes on over it" % n
			_go(s, want, 5.0)
			if absf(s._on.battle.volume_db - loud) > .1: return "%s: the song does not come back" % n
		return "")


# ---- the blows

# One man in front of a hero who is out of reach, for as many blows as `check` wants
func _man(check: Callable) -> String:
	var hero := Hero.new(); var pack := Pack.new(); var f := Ronin.new(); f.rules = FightRules.new(); f.hero = hero; f.pack = pack; f.fx = Effects.new(null)
	f.position = Vector3(0, 0, 9); hero.position.y = 9.0; pack.men = [f] as Array[Ronin]
	var wrong: String = check.call(f); pack.men = [] as Array[Ronin]; f.fx.free(); f.free(); hero.free(); return wrong


# One blow of his: how long it took, and what was announced. `clock`: seconds since the last beat; below zero there is none
func _blow(f: Ronin, c: String, clock: float, wound := 0.0) -> Dictionary:
	var said := []; var hear := func(p: bool, l: float) -> void: said.append([p, l])
	var kept := clock >= 0.0; f.wounds[0] = wound; f.warns.connect(hear); f.pack.beat = (func(least: float) -> float: return ceilf((clock + least) / .6 - .0005) * .6 - clock) if kept else Callable()
	f._begin(c); var q := { said = said, t = 0.0, jump = 0.0, ring = 0.0, alone = f.rules.foe_contact(c) / f._arm() }; var was := f.cutting()
	while not f._struck and q.t < 5.0:
		var slow := f._arm() * f._lingers()
		if kept: q.ring = maxf(q.ring, absf(f.rules.foe_contact(c) - f.cutting() - (said[0][1] - q.t)))
		f.t += DT * slow; q.t += DT; f._attack(DT * slow, 9.0, func(_r: float) -> void: pass)
		if not f._struck: q.jump = maxf(q.jump, absf(f.cutting() - was - DT)); was = f.cutting()
	f.warns.disconnect(hear); return q


func test_every_blow_lands_on_the_beat_and_is_never_shorter() -> String:
	return _man(func(f: Ronin) -> String:
		var rules := f.rules
		for c: String in rules.data.foe:
			if c in ["arrow", "ride"]: continue
			for k in 7:
				for wound: float in [0.0, .8]:
					var clock := k * .1; var q := _blow(f, c, clock, wound); var on: float = (clock + q.t) / .6
					if absf(on - roundf(on)) * .6 > DT * 2.1: return "%s lands %.3f s beside the beat" % [c, (on - roundf(on)) * .6]
					if q.t < q.alone - .001 or q.t > q.alone + rules.data.beat.hold + DT * 2.1: return "%s takes %.2f instead of %.2f s" % [c, q.t, q.alone]
					if q.said.size() != 1 or q.said[0][0] != rules.data.foe[c].parry or absf(q.said[0][1] - q.t) > DT * 2.1: return "%s was announced as %s and took %.2f" % [c, q.said, q.t]
					if q.ring > .02 or q.jump > .02: return "%s: the ring is %.3f s off and jumps by %.3f" % [c, q.ring, q.jump]
		return "")


func test_without_a_beat_nothing_changes() -> String:
	return _man(func(f: Ronin) -> String:
		for c: String in ["over", "back", "smash"]:
			var q := _blow(f, c, -1.0); var at := f.rules.foe_contact(c)
			if absf(q.t - at) > DT * 1.1 or absf(q.said[0][1] - at) > .001: return "%s takes %.3f instead of %.3f" % [c, q.t, at]
		return "")
