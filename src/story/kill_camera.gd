class_name KillCamera
extends RefCounted
## The last blow of a fight, seen from outside: one to three moving pictures while time runs slowly.
## Never lower than a man's eyes, so it does not look under a hat. Numbers: `film` in assets/data/fight.json.

var on := false

var _film: Dictionary
var _world: Valley
var _hero: Hero
var _foe: Ronin
var _room: Callable        # how free it is at a place, below .1: something stands there
var _others: Array[Ronin]
var _plan: Array
var _k := 0
var _t := 0.0
var _until := 0.0
var _side := 1.0
var _wide := 1.8
var _eye := Vector3.ZERO
var _at := Vector3.ZERO
var _way := []             # the picture that is shown just now
var _turn := 0.0
var _nth := 0
var _theft: QuietKill      # when it is no fight that ends, but somebody who is taken from behind


## Where the camera stands for one picture of `a` killing `b`: the place, and what it looks at.
## `shot`: degrees round from the line between them, height, height it looks at, tilt, air around them, speed round and nearer, 1 for the dying man alone
static func place(shot: Array, a: Vector3, b: Vector3, side: float, aspect: float, fov := 52.0) -> PackedVector3Array:
	var d := b - a; d.y = 0; var l := maxf(.6, d.length()); var alone: bool = shot[7] > 0 or l > 3.6; var way := shot[0] / 57.3 * side as float
	var ty := tan(deg_to_rad(fov) * .5); var tx := ty * minf(aspect, 1.8)
	var w := (.2 if alone else l * .5) * absf(sin(way)) + .95; var r := clampf((maxf(w / tx, 1.25 / ty) + (0.0 if alone else l * .5 * absf(cos(way)))) * shot[4], 2.1, 10.0)
	var m := Vector3(b.x, a.y, b.z) if alone else Vector3((a.x + b.x) * .5, a.y, (a.z + b.z) * .5); var to := atan2(d.x, d.z) + way
	return [Vector3(m.x + sin(to) * r, maxf(a.y, b.y) + shot[1], m.z + cos(to) * r), m + Vector3(0, shot[2], 0)] # over the higher of the two


## Begins when there is a free place to stand; without one there is no cut. `named`: somebody the story knows
func begin(film: Dictionary, world: Valley, hero: Hero, foe: Ronin, others: Array[Ronin], named: bool, yaw: float, aspect: float, room: Callable) -> bool:
	_theft = null; _film = film; _world = world; _hero = hero; _foe = foe; _others = others; _room = room; _wide = aspect; var to := foe.position - hero.position
	_side = -1.0 if sin(atan2(to.x, to.z) - yaw) > 0.0 else 1.0
	var plans: Array = film.plans.named if named else film.plans.last; _plan = plans[_nth % plans.size()]; _nth += 1; _k = 0; _t = 0.0; _until = _plan[0][1] * film.seconds
	on = _set_up(); return on


## The same for somebody he takes from behind: the pictures go with what the two do, and end with it
func steal(film: Dictionary, world: Valley, hero: Hero, others: Array[Ronin], aspect: float, room: Callable) -> bool:
	_film = film; _world = world; _hero = hero; _theft = hero.theft; _foe = _theft.man; _others = others; _room = room; _wide = aspect
	_side = 1.0 # his left: there one sees the hand over the mouth, and it stays on that side
	var plans: Array = film.plans.quiet; _plan = plans[_nth % plans.size()]; _nth += 1; _k = 0; _t = 0.0; _until = _plan[0][1] * film.seconds
	on = _set_up(); return on


## Whether the picture is a print just now, red and black: a last blow all the way through, a quiet end only while the blade goes in
func red() -> bool:
	return on and (_theft == null or _theft.red())


func stop() -> void:
	on = false


## `real`: seconds that went by for the player, however slowly the fight runs
func tick(real: float, camera: Camera3D) -> void:
	_t = _theft.part() * _film.seconds if _theft else _t + real
	if _theft and _hero.theft != _theft or _t > _film.seconds or _hero.state in ["hurt", "dead", "gone"] or not is_instance_valid(_foe): on = false; return
	if _t > _until and _k < _plan.size() - 1:
		_k += 1; _until += _plan[_k][1] * _film.seconds; _side = 1.0 if _theft else -_side
		if not _set_up(): _k = _plan.size()
	# round them and nearer; and down with him as he falls
	var v := _eye - _at; var turned: Vector3 = v.rotated(Vector3.UP, _turn * real) * (1.0 - _way[6] * real / maxf(1.0, v.length())); turned.y = v.y
	if _clear(_at + turned, _at): _eye = _at + turned
	else: _turn *= -.5
	camera.position = _eye; camera.look_at(_at - Vector3(0, .45 * smoothstep(.35, 1.0, _t / _film.seconds), 0)); camera.rotate_object_local(Vector3.BACK, _way[3] * _side)


## The picture that was planned, from either side, or else one of the others
func _set_up() -> bool:
	for n: String in [_plan[_k][0]] + _film.shots.keys():
		for e: float in [_side, -_side]:
			var p := place(_film.shots[n], _theft.stands() if _theft else _hero.position, _foe.position, e, _wide)
			if _theft and _theft.sits: p[1].y -= .25
			if not _clear(p[0], p[1]): continue
			_eye = p[0]; _at = p[1]; _side = e; _way = _film.shots[n]; _turn = _way[5] * e; return true
	return false


## Nothing in between: no house, no hill, nobody who still stands
func _clear(eye: Vector3, at: Vector3) -> bool:
	for k in 13:
		var p := eye.lerp(at, k / 12.0 * .8)
		if _room.call(p) < .1 or _world.height(p.x, p.z) > p.y - .3: return false
	for f in _others:
		if f == _foe or not is_instance_valid(f) or not f.alive() or f.hidden: continue
		var a := Vector2(eye.x, eye.z); var b := Vector2(at.x, at.z); var q := Vector2(f.position.x, f.position.z)
		if Geometry2D.get_closest_point_to_segment(q, a, a.lerp(b, .7)).distance_to(q) < .7: return false
	return true
