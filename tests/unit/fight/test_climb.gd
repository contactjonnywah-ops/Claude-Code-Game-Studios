extends RefCounted
## Whoever climbs over an edge stands on the ground there, and not in it

const DT := 1.0 / 60
const OFF := .005         ## metres
const EVERY := 5          ## of the places on the rock beside an edge, every so many-th is tried
const NEAR := .6          ## metres to that edge, the way he goes
const MOST := 90          ## pictures a climb may take here


## The first valley, only what one stands on
func _ground() -> Valley:
	var w := Valley.new(0); var at := "res://assets/valley0/"; var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(at + "valley.json")); w._n = int(info.grid[0]); w._step = info.grid[1]
	w._height = (load(at + "height.res") as Texture2D).get_image().get_data().to_float32_array(); w._wall = (load(at + "wall.res") as Texture2D).get_image().get_data().to_float32_array(); w._kind = (load(at + "kind.res") as Texture2D).get_image().get_data()
	return w


func test_he_comes_out_of_a_climb_on_the_ground() -> String:
	var world := _ground(); var fx := Effects.new(world); var hero := Hero.new(); var out := 0; var worst := 0.0; var where := Vector3.ZERO; var q := 0
	hero.ready_at(FightRules.new(), world, fx, world.inside(Vector3(48, 0, 9)), 0.0)
	for x in range(-80, 81):
		for z in range(-80, 81):
			if world.kind(x, z) != Valley.Kind.ROCK: continue
			var up := world.slope(x, z).normalized(); var way := Vector3(up.x, 0, up.y) * (1.0 if (x + z) % 2 else -1.0)
			if world.kind(x + way.x * NEAR, z + way.z * NEAR) != Valley.Kind.FREE: continue
			q += 1
			if q % EVERY: continue
			hero._grab(Vector3(x, 0, z)); hero.stamina = 100.0; hero.stick = way
			for k in MOST:
				hero._climb(DT)
				if hero.state != "climb": break
			if hero.state != "ground": continue
			out += 1; var off := absf(hero.position.y - world.height(hero.position.x, hero.position.z))
			if off > worst: worst = off; where = hero.position
	hero.free(); fx.free(); world.grove.free(); world.free()
	if out < 20: return "only %d climbs came to an edge" % out
	return "" if worst < OFF else "%.3f m off the ground at %s, of %d climbs" % [worst, where, out]
