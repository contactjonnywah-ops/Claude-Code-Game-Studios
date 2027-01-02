class_name QuietKill
extends RefCounted
## He takes a man who knows of nothing from behind: a hand over his mouth, the blade, and down with him so that nobody hears him fall.
## It is one made movement for two: both bodies stand in it picture by picture, on one clock and seen from one place, and it is only
## played. It is made once for each kind of man, out of what assets/data/acts.json tells, for a man who stands or sits. Before it he goes
## the last steps up to him; after it the man's own weight has him. Only the ground under their feet is added while it runs.

const P := LivingBody.Part
const RATE := 60.0           ## made pictures a second

static var _made := {}        # kind, size, sits: the movement

var man: Ronin
var tells: Dictionary
var sits := false             ## he sits, and the hero bends down to him
var t := -1.0                 ## seconds since his hand went out; below zero he still comes up

var _hero: Hero
var _clip: Dictionary
var _home: Transform3D        # the one place both are seen from: where the man stands or sits, and the way he looks
var _from: Vector2            # how the hero comes round him: angle as seen from the man, and metres
var _to: Vector2
var _come := 0.0              # 0 to 1: the last steps
var _takes: float             # seconds they take
var _turn: float              # how far the man is turned meanwhile, when there is no room behind him
var _was: float
var _starts: Array = [[], []] # both as they were when the movement took them
var _sink: Array[PackedFloat32Array] = [] # for him and for the hero: metres lower (or higher) at each moment, as the ground under them wants it. The same as long as a hand is on him


func _init(hero: Hero, man_: Ronin) -> void:
	_hero = hero; man = man_; var d := hero.position - man.position; var R: Dictionary = hero.rules.data.steal
	_clip = of(man); tells = _clip.tells; sits = _clip.sits; _was = man.yaw
	var a := atan2(d.x, d.z); var to: float = man.yaw + PI; var k := 0
	# right behind him; where a wall is, as near to that as there is room
	while not _free(to, tells.apart) and k < 24: k += 1; to = man.yaw + PI + .13 * ((k + 1) / 2) * (1.0 if k % 2 else -1.0)
	_from = Vector2(a, Vector2(d.x, d.z).length()); _to = Vector2(a + wrapf(to - a, -PI, PI), tells.apart + tells.before); _turn = wrapf(_to.x + PI - man.yaw, -PI, PI)
	_takes = clampf(Vector2(absf(_from.y - _to.y), absf(_to.x - _from.x) * (_from.y + _to.y) * .5).length() / R.speed, .12, R.longest)


func _free(a: float, l: float) -> bool: return _hero.world.wall(man.position.x + sin(a) * l, man.position.z + cos(a) * l) > .15


func _spot(a: float, l: float) -> Vector3:
	var p := man.position + Vector3(sin(a), 0, cos(a)) * l; p.y = _hero.world.height(p.x, p.z); return p


# ---------------------------------------------------------------- the movement as it is made

## Makes some more pictures of the movement for a man like this one. To be called each moment while he waits: all of it at once takes some
## hundredths of a second, which must not fall into the moment of the kill
static func soon(f: Ronin, pictures := 4) -> Dictionary:
	var at := Transform3D(Basis.from_scale(Vector3.ONE * f._size), Vector3.ZERO); var start: Array[Transform3D] = []; var keep := [f.time, f._fresh, f.clip]
	if f.state == "wait" and f._placed.is_empty() and f.clip: f.time = 0.0; f._fresh = 1.0; for m in f._seen(): start.append(at * m)
	f.time = keep[0]; f._fresh = keep[1]
	var low := start.size() > 0 and start[P.PELVIS].origin.y < .7 * f._size; var key := "%s %.2f %s %s" % [f._who, f._size, low, f.clip]
	# a hilt that is not in his fist as it is when he fights is still in his belt
	var g: Dictionary = Ronin._gaits[f._who]; var hilt: int = Figure.GRIP.get(f._who, -1); var belt := false
	if start and f._who in ["ronin", "duelist"]: var a: Transform3D = start[P.HAND_R].orthonormalized().affine_inverse() * start[hilt].orthonormalized(); var b: Transform3D = g.rest[P.HAND_R].orthonormalized().affine_inverse() * g.rest[hilt].orthonormalized(); belt = a.origin.distance_to(b.origin) > .08 or a.basis.y.angle_to(b.basis.y) > .5
	if not _made.has(key): _made[key] = begin(Acted.book()["sit" if low else "stand"], g, f._size, start, Hero._made, Acted.book().faces.get(f._who, 0.0), belt, Acted.book().wide.get(f._who, 0.0)); _made[key].sits = low
	_more(_made[key], pictures); return _made[key]


## The movement for a man like this one, all of it
static func of(f: Ronin) -> Dictionary: return soon(f, 100000)


## Begins it: `his`, `hers` (the hero's), a picture each sixtieth of a second, seen from where the man is, who looks along z.
## `m`: the hero's own build, `face`: metres his mask stands out more than a face does,
## `belt`: his sword is still in it, `wide`: metres more between them, for a stout one
static func begin(tells_: Dictionary, g: Dictionary, size: float, start: Array[Transform3D], m: Dictionary, face := 0.0, belt := false, wide := 0.0) -> Dictionary:
	var flat := func(_x: float, _z: float) -> float: return 0.0
	var far: float = tells_.apart * lerpf(1.0, size, .6) + wide; var c := { tells = tells_.duplicate(), his = [], hers = [], back = [], neck = [], hat = [] }; c.tells.apart = far
	var line: Dictionary = tells_.his.duplicate(); var rest: Array[Transform3D] = g.rest.duplicate(); var on: Dictionary = g.on.duplicate(); var blade: Vector3 = g.blade
	if start:
		# a sword he has not drawn stays in his belt
		for q in range(P.CLOTH + 1, rest.size()) if belt else []:
			if on[q] == P.HAND_R: on[q] = P.PELVIS; rest[q] = rest[P.PELVIS] * start[P.PELVIS].affine_inverse() * start[q]; blade = Vector3.ZERO
		# he is taken as he stands: his feet stay where they are until he is pulled off them
		var own := []; for e in 2: own.append_array([start[P.FOOT_L + e].origin.x / size, start[P.FOOT_L + e].origin.z / size])
		line.feet = []
		for r: Array in tells_.his.feet: line.feet.append([r[0]] + own + r.slice(5) if r[0] <= tells_.stays else r)
	var he := Acted.new(line, rest, on, blade, g.size * size, flat, start, tells_.ease); var me := Acted.new(tells_.hero, m.held, m.holds, m.blade, 1.0, flat, [] as Array[Transform3D])
	c.made = { he = he, me = me, face = face, size = size, far = far }; return c


static func _more(c: Dictionary, pictures: int) -> void:
	if not c.has("made"): return
	var he: Acted = c.made.he; var me: Acted = c.made.me; var size: float = c.made.size; var tells_: Dictionary = c.tells; var from: int = c.hers.size(); var all := int(ceilf(tells_.end * RATE)) + 1
	for k in range(from, mini(all, from + pictures)):
		var t_ := k / RATE
		if t_ <= tells_.kill + .5 / RATE:
			he.t = t_; var p := he.parts(Vector3.ZERO, 0.0); var head := p[P.HEAD]; var ribs := p[P.CHEST].basis.orthonormalized(); c.his.append(p)
			me.anchors = { "mouth": head.origin + head.basis.orthonormalized() * Vector3(0, -.07, .12 + c.made.face) * size, "neck": head.origin + ribs * Vector3(0, -.19, .02) * size, "back": p[P.CHEST].origin + ribs * Vector3(0, .30, -.14) * size }
		me.t = t_; c.back.append(me.anchors.back); c.neck.append(me.anchors.neck); c.hers.append(me.parts(Vector3(0, 0, -c.made.far), 0.0))
		var head_: Transform3D = c.his[mini(k, c.his.size() - 1)][P.HEAD]; head_.basis = head_.basis.orthonormalized().scaled(Vector3.ONE * size); var since: float = t_ - tells_.hat[0]
		c.hat.append(head_ if since <= 0.0 else _flies(c.hat[int(tells_.hat[0] * RATE)], tells_.hat, since, size))
	if c.hers.size() >= all: c.erase("made")


# His hat `l` seconds after the arm round his head has pushed it off: [when, how fast to his left, up, ahead, how far it tips], until it lies on the ground
static func _flies(from: Transform3D, fly: Array, l: float, size: float) -> Transform3D:
	var low := .11 * size; var v := Vector3(fly[1], fly[2], fly[3]); var all := (v.y + sqrt(v.y * v.y + 19.6 * (from.origin.y - low))) / 9.8; var u := minf(l / all, 1.0)
	var turn := Basis(Vector3.RIGHT, sin(PI * u) * fly[4]) * Basis(Vector3.UP, 1.1 * u) * Basis(from.basis.get_rotation_quaternion().slerp(Quaternion.IDENTITY, u))
	return Transform3D(turn.scaled(Vector3.ONE * size), from.origin + v * all * u + Vector3.DOWN * 4.9 * all * all * u * u)


# Both of them at a moment, seen from the one place
func _at(list: Array, when: float) -> Array[Transform3D]:
	var f := clampf(when * RATE, 0.0, list.size() - 1); var a: Array[Transform3D] = list[int(f)]; var b: Array[Transform3D] = list[mini(int(f) + 1, list.size() - 1)]; var o: Array[Transform3D] = []
	for q in a.size(): o.append(Figure._mixed(a[q], b[q], f - int(f)))
	return o


# ---------------------------------------------------------------- how it is played

## Where the hero stands while he does it
func stands() -> Vector3: return _spot(_to.x, tells.apart)


## How much of it is over, 0 to 1
func part() -> float: return clampf(t / tells.end, 0.0, 1.0)


## The moment the blade goes in, which is shown as a print
func red() -> bool: return t > tells.red[0] and t < tells.red[1]


## One picture of both. Gives back whether there is more to come
func tick(dt: float) -> bool:
	var H := _hero
	if t < 0.0:
		_come = minf(1.0, _come + dt / _takes); var k := smoothstep(0.0, 1.0, _come) * .5 + _come * .5; var was := H.position; H.position = _spot(lerpf(_from.x, _to.x, k), lerpf(_from.y, _to.y, k))
		var d := man.position - H.position; H.yaw += clampf(wrapf(atan2(d.x, d.z) - H.yaw, -PI, PI), -14.0 * dt, 14.0 * dt); man.yaw = _was + _turn * k
		H.play("sneak_f", .15, clampf(was.distance_to(H.position) / maxf(dt, .001) / 2.0, .6, 1.7)); H.advance(dt)
		if _come >= 1.0: _grips()
		return true
	var was_t := t; t += dt; var past := func(q: float) -> bool: return was_t < q and t >= q
	var fx := H.fx; var along := H.forward(); var low := _low(0)
	if man.alive():
		var back: Vector3 = _home * (_clip.back[mini(int(t * RATE), _clip.back.size() - 1)] as Vector3) + low; var neck: Vector3 = _home * (_clip.neck[mini(int(t * RATE), _clip.neck.size() - 1)] as Vector3) + low
		man.held_in(_plays(_clip.his, 0, t, low), _plays(_clip.his, 0, maxf(0.0, t - 1.0 / Figure.FPS), low))
		if t > tells.hat[0]: man.hat_flies(_hat(t, low), _hat(maxf(0.0, t - 1.0 / RATE), low), RATE)
		if past.call(float(tells.grab)): fx.sound("dodge", -12.0, .8); fx.sound("ouch", -19.0, .8)
		if past.call(float(tells.stab)):
			fx.sound("stab", -3.0); fx.blood(back + along * .28 if tells.pull < 9 else neck, along + Vector3.UP * .2, .9); fx.hold(tells.slow[0], tells.slow[1], tells.slow[2]); Settings.rumble(.6, .4, .18); man.bleeds(.3); H.gore = minf(.6, H.gore + .1)
			if tells.pull >= 9: man._gush(neck, along + Vector3.UP * .35, H.rules.data.blood.quiet)
		if past.call(float(tells.pull)): fx.sound("cut", -13.0, .8); man._gush(back + along * .30, along + Vector3.UP * .15, H.rules.data.blood.quiet)
		if t >= tells.kill: lets_go()
	H.position = _spot(_to.x, tells.apart + tells.get("back", 0.0) * smoothstep(tells.pull, tells.end, t)); H.place(_plays(_clip.hers, 1, t, _low(1)))
	return t < tells.end


func _low(who: int) -> Vector3: return Vector3(0, -_sink[who][clampi(int(t * RATE), 0, _sink[who].size() - 1)], 0)


# His hat in the world. The ground where it comes down is not as high as under him
func _hat(when: float, low: Vector3) -> Transform3D:
	var k := clampi(int(when * RATE), 0, _clip.hat.size() - 1); var a: Transform3D = _clip.hat[k]; var b: Transform3D = _clip.hat[mini(k + 1, _clip.hat.size() - 1)]; var o := _home * a.interpolate_with(b, clampf(when * RATE - k, 0.0, 1.0))
	var from: float = (_clip.hat[int(tells.hat[0] * RATE)] as Transform3D).origin.y; var u := clampf(1.0 - a.origin.y / from, 0.0, 1.0); o.origin.y += (_hero.world.height(o.origin.x, o.origin.z) - _home.origin.y) * u; o.origin += low * (1.0 - u); return o


# One of them in the world: as made, out of what he was doing in the first moments, with the ground under his feet
func _plays(list: Array, who: int, when: float, low: Vector3) -> Array[Transform3D]:
	var o := _at(list, when); var ease: float = tells.takes[who]; var k := smoothstep(0.0, ease, when); var start: Array = _starts[who]; var size: float = man._size * Ronin._gaits[man._who].size if who == 0 else 1.0; var bone := Gait.BONE * size
	for q in o.size():
		o[q] = _home * o[q]; o[q].origin += low
	var feet: Array[Vector3] = []
	for e in 2:
		var p := o[P.FOOT_L + e].origin - low; p.y += _hero.world.height(p.x, p.z) - _home.origin.y
		if k < 1.0:
			# a short step to where the foot belongs, one after the other
			var was: Vector3 = start[P.FOOT_L + e].origin; var far := Vector2(p.x - was.x, p.z - was.z).length(); var first := int(who == 1) * (e if _near_first() else 1 - e); var u := clampf((when / ease - .45 * first) / .55, 0.0, 1.0) if who == 1 else k
			p = was.lerp(p, smoothstep(0.0, 1.0, u)); p.y += sin(PI * u) * minf(.10, far * .35)
		feet.append(p)
	if k < 1.0: for q in o.size(): o[q] = Figure._between(start[q], o[q], k) if q < P.CLOTH else Figure._mixed(start[q], o[q], k)
	for e in 2:
		# the sole lies as the ground does
		var x := feet[e].x; var z := feet[e].z; var W := _hero.world; const D := .12; var way := Vector3(W.height(x - D, z) - W.height(x + D, z), 2.0 * D, W.height(x, z - D) - W.height(x, z + D)).normalized()
		if way.y < .9999: o[P.FOOT_L + e].basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, way), k)) * o[P.FOOT_L + e].basis
		if feet[e].distance_squared_to(o[P.FOOT_L + e].origin) < .000001: continue
		# the leg goes with the foot; the knee looks where it did
		var hip := o[P.THIGH_L + e].origin; var old_k := o[P.SHIN_L + e].origin; var old_a := o[P.FOOT_L + e].origin; var a := hip + (feet[e] - hip).limit_length(bone * 1.995); var n := (old_a - hip).normalized(); var out := old_k - hip; out -= n * out.dot(n)
		var knee := Gait._bend(hip, a, bone, out if out.length() > .01 else o[P.PELVIS].basis.z); o[P.THIGH_L + e].basis = Basis(Quaternion((old_k - hip).normalized(), (knee - hip).normalized())) * o[P.THIGH_L + e].basis
		o[P.SHIN_L + e] = Transform3D(Basis(Quaternion((old_a - old_k).normalized(), (a - knee).normalized())) * o[P.SHIN_L + e].basis, knee); o[P.FOOT_L + e].origin = a
	return o


# Which of the hero's feet steps first: the one that has farther to go
func _near_first() -> bool:
	var far: Array[float] = []; var c: Array[Transform3D] = _clip.hers[0]
	for e in 2: far.append((_home * c[P.FOOT_L + e].origin).distance_to((_starts[1][P.FOOT_L + e] as Transform3D).origin))
	return far[0] >= far[1]


# His hand goes out: from here on the movement has both
func _grips() -> void:
	var H := _hero; t = 0.0; man.yaw = _was + _turn; H.yaw = _to.x + PI; _home = Transform3D(Basis(Vector3.UP, man.yaw), man.position); _home.origin.y = H.world.height(man.position.x, man.position.z); _starts = [man.pose(), H.pose()]; _sinks()
	H.advance(0.0); H.mat.set_shader_parameter("hidden", -1); H.mat.set_shader_parameter("fists", Vector2.ZERO); H.fx.sound("draw", -17.0, 1.2)


# How much lower both have to be at each moment so that every foot finds its ground, and how much higher where it rises under his knees and hands
func _sinks() -> void:
	var need: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]; var up: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]; var high := func(p: Vector3) -> float: return _hero.world.height(p.x, p.z) - _home.origin.y
	var apart := int(tells.parts * RATE)
	for k in _clip.hers.size():
		var most := 0.0; var o: Array[Transform3D] = _clip.his[mini(k, _clip.his.size() - 1)]
		for q: int in [P.PELVIS, P.SHIN_L, P.SHIN_R, P.FOREARM_L, P.FOREARM_R, P.HAND_L, P.HAND_R, P.HEAD]:
			# a knee goes up half as far as the hip over it
			var y := o[q].origin.y; most = maxf(most, (high.call(_home * o[q].origin) + minf(y, .08) - y) * (2.0 if q in [P.SHIN_L, P.SHIN_R] else 1.0))
		up[0].append(most); up[1].append(most if k <= apart else 0.0)
	for who in 2: up[who] = _smooth(up[who])
	for k in _clip.hers.size():
		var most: Array[float] = [0.0, 0.0]
		for who in 2:
			var list: Array = _clip.his if who == 0 else _clip.hers; var o: Array[Transform3D] = list[mini(k, list.size() - 1)]; var long: float = Gait.BONE * 1.985 * (man._size * Ronin._gaits[man._who].size if who == 0 else 1.0)
			for e in 2:
				var hip := _home * o[P.THIGH_L + e].origin; var a := _home * o[P.FOOT_L + e].origin; a.y += high.call(a); var flat := Vector2(a.x - hip.x, a.z - hip.z).length()
				most[who] = maxf(most[who], hip.y + up[who][k] - a.y - sqrt(maxf(0.0, long * long - flat * flat)))
		for who in 2: need[who].append(maxf(most[0], most[1]) if k <= apart else most[who])
	_sink.clear()
	for who in 2:
		var s := _smooth(need[who])
		for k in s.size(): s[k] -= up[who][k]
		_sink.append(s)


const _WIDE := 15
# Never less than was asked for, and not in jerks
static func _smooth(need: PackedFloat32Array) -> PackedFloat32Array:
	var o := PackedFloat32Array()
	for k in need.size():
		var s := 0.0; var all := 0.0
		for j in range(-_WIDE, _WIDE + 1):
			var top := 0.0
			for i in range(-_WIDE, _WIDE + 1, 5): top = maxf(top, need[clampi(k + j + i, 0, need.size() - 1)])
			var w := 1.0 - absf(j) / (_WIDE + 1.0); s += top * w; all += w
		o.append(s / all)
	return o


## The man he holds is dead and his own weight has him. Also when the hero is hurt in the middle of it
func lets_go() -> void:
	if is_instance_valid(man) and man.alive(): man.fall_quietly(_hero, tells.tone)
