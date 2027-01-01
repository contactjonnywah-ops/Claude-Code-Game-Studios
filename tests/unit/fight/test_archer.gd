extends RefCounted
## An archer with a wall at his back does not stand there and wait for his end: he gets away or he shoots

const DT := 1.0 / 30
const LONG := 14.0        ## seconds he has to loose one arrow
const MEN := 60
const FAR := [3.0, 4.0, 5.5, 8.0]


## A valley, only what one stands on
func _ground(n: int) -> Valley:
	var w := Valley.new(n); var at := "res://assets/valley%d/" % n; var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(at + "valley.json")); w._n = int(info.grid[0]); w._step = info.grid[1]
	w._height = (load(at + "height.res") as Texture2D).get_image().get_data().to_float32_array(); w._wall = (load(at + "wall.res") as Texture2D).get_image().get_data().to_float32_array(); w._kind = (load(at + "kind.res") as Texture2D).get_image().get_data()
	return w


## Seconds until he looses, or -1
func _waits(w: Valley, fx: Effects, rules: FightRules, hero: Hero, at: Vector3) -> float:
	var f := Ronin.new("archer"); var pack := Pack.new(); pack.men = [f] as Array[Ronin]; f.pack = pack; f.ready_at(rules, w, fx, hero, at, 0); f.state = "stalk"
	var shot := [false]; f.looses.connect(func(_f: Ronin) -> void: shot[0] = true); var t := 0.0
	while t < LONG and not shot[0]: t += DT; pack.tick(DT); f.tick(DT)
	f.free(); return t if shot[0] else -1.0


func test_a_cornered_archer_shoots() -> String:
	var all := 0; var idle: Array[String] = []
	for n in 2:
		seed(3); var w := _ground(n); var fx := Effects.new(w); var hero := Hero.new(); var rules := FightRules.new(); hero.ready_at(rules, w, fx, w.inside(Vector3(0, 0, 0)), 0.0)
		# the first of the second valley is the one who was found standing there in the story
		var spots: Array = [[Vector3(3.72, 0, 27.75), Vector3(3.75, 0, 23.76)]] if n == 1 else []; var tries := 0
		while spots.size() < MEN / 2 and tries < 20000:
			tries += 1; var at := Vector3(randf_range(-75, 75), 0, randf_range(-75, 75)); var room := w.wall(at.x, at.z)
			if room < .3 or room > .7: continue
			# the hero stands on the open side, and nothing is between them but what the archer leans on
			var out := Vector3(w.wall(at.x + .3, at.z) - w.wall(at.x - .3, at.z), 0, w.wall(at.x, at.z + .3) - w.wall(at.x, at.z - .3)).normalized().rotated(Vector3.UP, randf_range(-.9, .9)); var to: Vector3 = at + out * FAR.pick_random()
			if out and w.wall(to.x, to.z) > .5 and w.clear(at + out * 1.2, to) and absf(w.height(to.x, to.z) - w.height(at.x, at.z)) < 2.0: spots.append([at, to])
		for s: Array in spots:
			for p: int in 2: s[p].y = w.height(s[p].x, s[p].z)
			hero.position = s[1]; all += 1
			if _waits(w, fx, rules, hero, s[0]) < 0.0: idle.append("%d (%.1f, %.1f)" % [n, s[0].x, s[0].z])
		hero.free(); fx.free(); w.grove.free(); w.free()
	if all < MEN: return "only %d places found" % all
	return "" if idle.is_empty() else "%d of %d never shoot: %s" % [idle.size(), all, ", ".join(idle.slice(0, 8))]
