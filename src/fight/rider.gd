class_name Rider
extends Ronin
## A man on a horse: gallops in, passes on one side and cuts once on the way. Turned aside or hit, he
## comes out of the saddle and goes on fighting on foot. Numbers: `ride` in assets/data/fight.json.

signal threw(horse: Horse)

static var _seat := {}

var horse := Horse.new()

var _go := "charge"
var _since := 0.0          # seconds since he began that
var _ridden := 0.0
var _hold := 0.0           # seconds he comes on slowly at first
var _pass := 1.0           # on which side of him he goes past
var _lean := 0.0
var _swung := false
var _stuck := 0.0         # seconds the horse has hardly moved
var _free := 0.0          # seconds it still steps out from what held it
var _out := Vector3.ZERO  # and where to


func _init() -> void:
	super("rider"); mounted = true
	if _seat.is_empty(): _seat = MadeMoves.with(_info, _gaits[_who].moves, [["e_ride", "e_idle"], ["e_ride_cut", "e_side"]])
	_info = _seat.info; mat.set_shader_parameter("moves", _seat.moves); add_child(horse)


## Sets him off towards the hero; `late`: seconds he comes on slowly first; `side`: 1 or -1
func charge(late: float, side: float) -> void:
	state = "ride"; _go = "charge"; _since = 0.0; _hold = late; _pass = side; horse.speed = rules.data.ride.slow; heard = 1.0; play("e_ride", 0.0)


## Whether he is on his way to the hero
func coming() -> bool:
	return mounted and alive() and _go == "charge" and state in ["ride", "attack"] and not _struck


func struck(by: Hero, move: String) -> void:
	if not mounted: super(by, move); return
	guard = false; super(by, move)
	_unseat(rules.data.ride.dazed)


func tick(dt: float) -> void:
	if not mounted: super(dt); return
	t += dt; _since += dt; _ridden += dt
	var R: Dictionary = rules.data.ride; var to := hero.position - position; to.y = 0; var l := to.length(); var face := atan2(to.x, to.z); var off := wrapf(face - yaw, -PI, PI)
	if _ridden > R.patience and l < 8.0 and _go != "charge": _unseat(.4); return
	var want := yaw; var v: float = R.away; var rate := 1.9
	match _go:
		"charge":
			var ahead := to.dot(forward()); var due: float = (ahead - .35) / maxf(4.0, horse.speed); _hold -= dt
			v = R.slow if _hold > 0.0 else R.charge; rate = 1.5
			if l > 2.6: var g: Vector3 = to + Vector3(forward().z, 0, -forward().x) * _pass * R.beside; want = atan2(g.x, g.z)
			_strike(due, l, off)
			if not mounted: return
			if ahead < -1.5: _turn("away")
		"away":
			if l > R.far or _since > 4.0: _turn("turn")
		"turn":
			want = face; rate = 2.3; v = R.slow
			if absf(off) < .3 and l > (3.6 if _since > 1.6 else 8.0) and world.clear(position, hero.position): _turn("charge")
			elif _since > 6.0: _turn("away")
	if state == "attack" and _struck and t > rules.foe_length(cut): state = "ride"; play("e_ride", .3)
	var was := yaw
	# close to the hero he keeps his line; everywhere else he does not ride into things
	if _go == "charge" and l < 5.0: yaw += clampf(wrapf(want - yaw, -PI, PI), -rate * dt, rate * dt)
	elif _free > 0.0:
		_free -= dt; var way := _out - position; way.y = 0.0
		if way.length() < .15: _free = 0.0
		else: yaw += clampf(wrapf(atan2(way.x, way.z) - yaw, -PI, PI), -3.0 * dt, 3.0 * dt)
	else: yaw = Horse.turned(yaw, want, rate * dt, world, position)
	_lean = lerpf(_lean, clampf((yaw - was) / dt * -.16, -.3, .3), 1.0 - exp(-dt * 6.0))
	var pace := lerpf(horse.speed, v, 1.0 - exp(-dt * 2.0)); var from := position
	if _free > 0.0: pace = minf(pace, R.step); position += (_out - position).limit_length(pace * dt); position.y = world.height(position.x, position.z)
	else: position = world.slide(position, forward() * pace * dt, .5)
	# a horse that is held by something steps out of there; if that is no help he gets off
	_stuck = _stuck + dt if from.distance_to(position) < pace * dt * .3 else maxf(0.0, _stuck - dt * .5)
	if _free <= 0.0 and _stuck > R.held: _free = R.freeing; _out = world.inside(position, 1.3)
	if _stuck > R.patience * .15 and state == "ride": _unseat(.4); return
	for k in horse.gallop(dt, pace, _lean): if l < 30.0: fx.sound("thud", lerpf(-9.0, -26.0, l / 30.0), 1.3); fx.sound("step", lerpf(-7.0, -24.0, l / 30.0), .8)
	_lift(horse.bob); mat.set_shader_parameter("soak", _soak * Effects.bloody()); advance(dt)


func _turn(to: String) -> void:
	_go = to; _since = 0.0
	if to == "charge": _struck = false; _pass = [1.0, -1.0].pick_random()


## The one cut on the way past. `due`: seconds until he is beside him.
func _strike(due: float, l: float, off: float) -> void:
	var at := rules.foe_contact("ride"); var hit: float = rules.foe_contact("side")
	if state == "ride" and not _struck and due < 1.5 and absf(l * sin(off)) < 2.0 and l > 2.0:
		if hero.state != "dead" and _may(): state = "attack"; cut = "ride"; _swung = false; fx.sound("kiai", -7.0)
		elif due < .5: _turn("away")
	if state != "attack" or _struck: return
	t = maxf(0.0, at - due)
	if due < rules.data.beat.ride and not _warned: _warned = true; warns.emit(rules.data.foe[cut].parry, due)
	if due < hit and not _swung: _swung = true; play("e_ride_cut", .15, 1.0, hit - due, true)
	if due > .02: return
	_struck = true; _warned = false; t = at; fx.sound("swing2", -6.0)
	if absf(hero.position.y - position.y) < 1.8:
		match hero.struck(self, cut):
			FightRules.Answer.PARRIED, FightRules.Answer.PERFECT: health = maxf(1.0, health - 1.0); fx.sound("hurt", -9.0); _unseat(rules.data.open_time)
	if pack: pack.done(self)


## Out of the saddle, dead or alive. The horse goes on without him.
func _unseat(seconds: float) -> void:
	if not mounted: return
	mounted = false; _lift(0.0); var at := horse.global_transform; remove_child(horse); horse.transform = at; threw.emit(horse)
	if alive(): _opened(seconds, Vector3.ZERO); fx.sound("thud", -3.0)
	_push = forward() * horse.speed * .55 + Vector3(forward().z, 0, -forward().x) * -_pass * 2.0
	_fresh = 0.0; _blend = .3
	# he comes off with the pace of the horse
	if not alive(): body.fling(_push, .15)
	elif not body: _jar(position + Vector3(0, 1.4, 0), _push.normalized())


func _lift(y: float) -> void:
	for m in get_children(): if m is MeshInstance3D: m.position.y = y
