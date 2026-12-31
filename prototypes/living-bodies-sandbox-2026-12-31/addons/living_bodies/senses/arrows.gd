class_name ArrowSense
extends LivingSense
## Arrows: he sees one coming if he can, and ducks; or it hits him, and he feels where, pulls away, looks at it,
## puts a hand round the shaft, looks where it came from and goes on with the wound it made.
##
##     var arrows := ArrowSense.new(); man.senses.append(arrows)
##     arrows.shoot(from, velocity)            # or shoot(from, velocity, "leaf")
##     arrows.things                           # to draw: from tip() to nock()
##
## What was learned is in arrows.json (training/arrows_train.gd). Lengths there are for a leg of LivingMover.LEG.

signal hit(what: Wound)                 ## something went in, or knocked him hard
signal knew(what: Wound)                ## and now he knows what it was

enum { FLIES, STUCK, LOOSE, LIES }      ## what a thing does. LOOSE: it falls

const B := preload("res://addons/living_bodies/living_body.gd")
const LEARNED := "res://addons/living_bodies/senses/arrows.json"
## An arrow of 65 g at 50 m/s carries 3.2 Ns: a man of 83 kg gets 4 cm/s from it, no more
const KINDS := {
	arrow = { mass = .065, long = .85, sharp = true, drag = .0018 },
	twig = { mass = .02, long = .30, sharp = false, drag = .12 },
	rock = { mass = .45, long = .09, sharp = false, drag = .003 },
	leaf = { mass = .002, long = .08, sharp = false, drag = 3.5 },
}
const THIN := .0045                     ## half the thickness of a shaft
const STUB := .10                       ## what is left outside of a shaft that was snapped
const PALM := Vector3(.05, -.04, 0)     ## the middle of the hand from the wrist, and half its size
const TUGS := 1.6                       ## seconds until he knows without seeing or touching it that something sticks in him
const EDGE := .05                       ## he would rather have the shaft in his palm than against the edge of his hand
const FLAT := Vector3(.08, .0175, .04)
const GROUPS := { head = "head", neck = "head", shoulder = "arm", arm = "arm", forearm = "arm", hand = "arm", chest = "trunk", belly = "trunk", back = "back", thigh = "leg", shin = "leg", foot = "leg" }
## How bad an arrow at full force is there
const BAD := { head = 1.0, neck = .9, shoulder = .8, arm = .85, forearm = .8, hand = .7, chest = 1.0, belly = 1.0, back = .9, thigh = 1.0, shin = .85, foot = .75 }
## Before anything is learned
const START := {
	arm = { onset = .10, rise = .16, fade = .60, size = .7, curl = .10, dip = .02, step = .10, look = .30, turn = .10, reach = .45, quick = .55, grip = .08, slow = .6, pause = 1.6 },
	leg = { onset = .13, rise = .16, fade = .60, size = .7, curl = .10, dip = .04, step = .10, look = .30, turn = .10, reach = .45, quick = .55, grip = .08, slow = .8, pause = 2.0 },
	trunk = { onset = .12, rise = .16, fade = .80, size = .7, curl = .25, dip = .04, step = .15, look = .30, turn = .10, reach = .35, quick = .50, grip = .08, slow = .8, pause = 2.0 },
	back = { onset = .12, rise = .16, fade = .70, size = .7, curl = .20, dip = .04, step = .15, look = .35, turn = .12, reach = .45, quick = .65, grip = .08, slow = .8, pause = 2.2 },
	head = { onset = .10, rise = .14, fade = .70, size = .7, curl = .10, dip = .05, step = .20, look = .40, turn = .12, reach = .35, quick = .50, grip = .08, slow = .9, pause = 2.2 },
	before = { notice = .20, quick = .30, duck = .20, bow = .40, lean = .20, twist = .30, arm = .5, step = .4 },
}


## Something that flies, sticks or lies
class Thing:
	var kind := "arrow"
	var tip := Vector3.ZERO
	var dir := Vector3.FORWARD          ## the way it points
	var v := Vector3.ZERO
	var state := FLIES
	var mass := .065
	var long := .85
	var sharp := true
	var drag := 0.0
	var part := -1                      ## of LivingBody.Part, that it sticks in
	var local := Transform3D()          ## seen from there: origin where it went in, -Z the way it points
	var deep := 0.0
	var snapped := false
	var age := 0.0                      ## seconds since it was let go
	var seen := 0.0                     ## seconds he has seen it for
	var judged := false                 ## he made up his mind about it
	var near := INF                     ## how near it came
	var passed := false
	var hinders := 0.0                  ## seconds it was in his way
	func nock() -> Vector3: return tip - dir * long


## One hit and what he does about it
class Wound:
	var thing: Thing
	var place := ""                     ## thigh_l, chest ...
	var kind := ""                      ## thigh, chest ... : without the side
	var side := -1                      ## 0 left, 1 right, -1 neither
	var group := ""                     ## of GROUPS
	var wound := 0                      ## of LivingMover.WOUNDS
	var bad := 0.0                      ## how bad, 0 to 1
	var from := Vector3.FORWARD         ## towards where it came from
	var where := Vector3.ZERO           ## and where it hit, at that moment
	var t := 0.0                        ## seconds since
	var stuck := false                  ## the thing is still in there
	var glanced := false
	var known := ""                     ## what he takes it for, once he saw or felt it
	var known_at := -1.0
	var watched := 0.0
	var held_at := -1.0                 ## when a hand was there first
	var will := ""                      ## leave, snap or pull
	var acts := -1.0                    ## seconds into snapping or pulling
	var done := false                   ## he has turned to other things
	var was := 0.0                      ## the wound he had there before
	var hand := -1                      ## which hand goes there
	var grip := {}                      ## how
	var second := {}
	var carry := {}                     ## how he holds the arm that was hit
	var stand := 0.0                    ## leg: how far he takes it off the ground
	var asks := 0.0                     ## 1: he has thought about it; 2: he wants to kneel, 3: to sit
	var more := 0.0                     ## seconds this takes longer, because he goes down for it


var things: Array[Thing] = []
var wounds: Array[Wound] = []           ## the latest last
var helmet := false                     ## nothing goes into his head
var learned: Dictionary
var threat := {}                        ## the arrow he sees coming: { thing, at, side, t }
var startle := { t = 9.0, size = 0.0, side = 0.0 } ## something went past
var log_ := { hits = 0, ducks = 0, starts = 0, snaps = 0, pulls = 0, broke = 0, touched = 0 }

var _asked := Vector3.ZERO              # where he wanted to go before this
var _turn := Vector2.ZERO               # his head: to the left and down, against looking ahead
var _turn_v := Vector2.ZERO
var _turned := false
var _back := {}                         # his hands on their way: { hand: [weight, position] }
var _stoop := 0.0
var _reaching := 0.0                    # how far he turns to his other arm
var _kneels := 0.0
var _source_way := Vector3.ZERO
var _calm := Vector3.ZERO                # where he would look, without the jumps between two postures


## `numbers`: from a file; empty: LEARNED, or what he starts with
func _init(numbers := {}) -> void:
	learned = START.duplicate(true)
	if not numbers and FileAccess.file_exists(LEARNED): var o: Variant = JSON.parse_string(FileAccess.get_file_as_string(LEARNED)); if o is Dictionary: numbers = o
	for g: String in numbers: if learned.has(g): learned[g].merge(numbers[g], true)


## Lets something fly: an arrow, a twig, a leaf
func shoot(from: Vector3, velocity: Vector3, kind := "arrow") -> Thing:
	var o := Thing.new(); o.kind = kind; o.tip = from; o.v = velocity; o.dir = velocity.normalized() if velocity.length() > .01 else Vector3.DOWN
	for n: String in KINDS[kind]: o.set(n, KINDS[kind][n])
	things.append(o); return o


## Everything he does about it is over, but for the wounds
func calm() -> bool:
	for w in wounds: if not w.done: return false
	return threat.is_empty() and startle.t > 1.5


# ---------------------------------------------------------------- noticing

func think(man: LivingMover, dt: float) -> void:
	_asked = man.want
	for o in things: _fly(man, o, dt)
	_carry_things(man)
	if man.dead: return
	_watch(man, dt)
	for w in wounds: _go_on(man, w, dt)
	_decide(man, dt)


func _fly(man: LivingMover, o: Thing, dt: float) -> void:
	o.age += dt
	if o.state == LIES or o.state == STUCK: return
	o.v += (Vector3.DOWN * LivingMover.G - o.v * minf(o.v.length() * o.drag, .5 / dt)) * dt
	var to := o.tip + o.v * dt
	if o.state == LOOSE:
		# it turns flat as it falls, and neither end goes into the ground
		var flat := Vector3(o.dir.x, 0, o.dir.z); if flat.length() > .05: o.dir = o.dir.slerp(flat.normalized(), minf(1.0, dt * 6.0)).normalized()
		var end := to - o.dir * o.long; to.y += maxf(0.0, man._ground.call(end.x, end.z) + THIN - end.y)
	if o.v.length() > 6.0: o.dir = o.dir.slerp(o.v.normalized(), minf(1.0, dt * 20.0)).normalized() if o.dir.dot(o.v) > -.9 * o.v.length() else o.v.normalized()
	if o.state == FLIES and not man.dead:
		var s := strike(man, o.tip, to)
		if s: _struck(man, o, s, dt); return
	if to.y < man._ground.call(to.x, to.z): 
		to.y = man._ground.call(to.x, to.z)
		if not (o.sharp and o.state == FLIES and o.v.length() > 12.0): o.dir.y = .02; o.dir = o.dir.normalized()
		o.state = LIES; o.v = Vector3.ZERO
	o.tip = to


## What of him is on the way from `a` to `b`: { place, side, part, at (on his skin), out (away from him), along (0 to 1 of that limb) }
static func strike(man: LivingMover, a: Vector3, b: Vector3) -> Dictionary:
	var way := b - a; var long := way.length(); var mid := man.at + Vector3.UP * .8 * man._size
	if long < 1e-6 or Geometry3D.get_closest_point_to_segment(mid, a, b).distance_to(mid) > 1.5 * man._size: return {}
	way /= long; var on := 0.0; var all := shapes(man)
	for n in 80:
		var p := a + way * on; var least := INF; var which: Array = []
		for s in all: var d := far(s, p); if d < least: least = d; which = s
		if least < .002:
			var e := .004; var out := Vector3(far(which, p + Vector3.RIGHT * e), far(which, p + Vector3.UP * e), far(which, p + Vector3.BACK * e)) - Vector3.ONE * far(which, p)
			return _place(man, which, p, out.normalized())
		on += maxf(least, .002)
		if on > long: return {}
	return {}


## What he is made of: [what, side, from, to, how thick, part, first point, second point]; the trunk has a frame in place of a line
static func shapes(man: LivingMover) -> Array[Array]:
	var p := man.body.points; var z := man._size; var o: Array[Array] = []; var top := (p[B.SHO_L] + p[B.SHO_R]) * .5; var hips := (p[B.HIP_L] + p[B.HIP_R]) * .5
	var f := B._torso(p, false)
	o.append(["trunk", -1, Transform3D(f, hips), (top - hips).length(), Vector2(man._sho * .90, .105 * z), B.Part.CHEST, B.SHO_L, B.HIP_L])
	var c := man.parts[B.Part.HEAD] * (Vector3(0, .05, .02) * z)
	o.append(["head", -1, c - man.parts[B.Part.HEAD].basis.y * .02, c + man.parts[B.Part.HEAD].basis.y * .025, .092 * z, B.Part.HEAD, B.HEAD, B.HEAD])
	o.append(["neck", -1, top, p[B.HEAD], .055 * z, B.Part.CHEST, B.HEAD, B.HEAD])
	for e in 2:
		o.append(["arm", e, p[B.SHO_L + e], p[B.ELB_L + e], .05 * z, B.Part.ARM_L + e, B.SHO_L + e, B.ELB_L + e])
		o.append(["forearm", e, p[B.ELB_L + e], p[B.HAN_L + e], .042 * z, B.Part.FOREARM_L + e, B.ELB_L + e, B.HAN_L + e])
		var h := man.parts[B.Part.HAND_L + e]; var q := Vector3(1.0 - 2.0 * e, 1, 1); o.append(["hand", e, h * (Vector3(.0, -.02, 0) * q * z), h * (Vector3(.10, -.04, 0) * q * z), .034 * z, B.Part.HAND_L + e, B.HAN_L + e, B.HAN_L + e])
		o.append(["thigh", e, p[B.HIP_L + e], p[B.KNE_L + e], .075 * z, B.Part.THIGH_L + e, B.HIP_L + e, B.KNE_L + e])
		o.append(["shin", e, p[B.KNE_L + e], p[B.ANK_L + e], .052 * z, B.Part.SHIN_L + e, B.KNE_L + e, B.ANK_L + e])
		var t := man.parts[B.Part.FOOT_L + e]; o.append(["foot", e, t * (Vector3(0, -.055, -.02) * z), t * (Vector3(0, -.06, .15) * z), .042 * z, B.Part.FOOT_L + e, B.ANK_L + e, B.TOE_L + e])
	return o


## Metres from `p` to the skin of that part; below zero inside
static func far(s: Array, p: Vector3) -> float:
	if s[0] == "trunk":
		var l: Vector3 = (s[2] as Transform3D).inverse() * p; var r: Vector2 = s[4]; var x := (Vector2(l.x / r.x, l.z / r.y).length() - 1.0) * r.y
		var y := maxf(-.10 - l.y, l.y - s[3] - .02); return maxf(x, y) if x < 0.0 or y < 0.0 else Vector2(x, y).length()
	return p.distance_to(Geometry3D.get_closest_point_to_segment(p, s[2], s[3])) - s[4]


static func _place(man: LivingMover, s: Array, p: Vector3, out: Vector3) -> Dictionary:
	var o := { place = s[0], side = s[1], part = s[5], at = p, out = out, a = s[6], b = s[7], along = 0.0 }
	if s[0] == "trunk":
		var l: Vector3 = (s[2] as Transform3D).inverse() * p; var high: float = l.y / s[3]; var r: Vector2 = s[4]; o.along = 1.0 - clampf(high, 0.0, 1.0)
		o.place = "back" if l.z / r.y < -.3 else "chest" if high > .48 else "belly"; var e := 0 if l.x > 0.0 else 1
		if high > .82 and absf(l.x) > r.x * .62: o.place = "shoulder"; o.side = e
		o.a = B.SHO_L + e; o.b = B.HIP_L + e; o.part = B.Part.PELVIS if high < .2 else B.Part.CHEST
	elif s[2] != s[3]: var d: Vector3 = s[3] - s[2]; o.along = clampf((p - s[2]).dot(d) / d.length_squared(), 0.0, 1.0)
	if s[0] == "arm" and o.along < .16: o.place = "shoulder"
	return o


## It touches him. Only something sharp and fast hurts; a leaf he may look at, no more
func _struck(man: LivingMover, o: Thing, s: Dictionary, _dt: float) -> void:
	var speed := o.v.length(); var way := o.v / maxf(speed, .01); var push := o.v * o.mass; var flat := -way.dot(s.out); var energy := .5 * o.mass * speed * speed
	o.passed = true; o.near = 0.0
	var blunt := not o.sharp and energy > 8.0 ## a stone: it does not go in, but it hurts
	if (not o.sharp and not blunt) or energy < 3.0:
		o.state = LOOSE; o.tip = s.at + s.out * .01; o.v = o.v.bounce(s.out) * .15; log_.touched += 1; return
	var skull: bool = s.place == "head"; var slides: bool = blunt or flat < (.62 if skull else .30) or skull and helmet
	_shove(man, s, push * (.5 if slides else 1.0))
	var w := Wound.new(); w.thing = o; w.side = s.side; w.kind = s.place; w.place = s.place + (["_l", "_r"][s.side] if s.side >= 0 else ""); w.group = GROUPS[s.place]; w.from = -way; w.where = s.at; w.glanced = slides
	w.wound = 2 if s.place in ["head"] else 3 if s.place in ["neck", "chest", "belly", "back"] else (0 if w.group == "arm" else 4) + s.side
	w.bad = BAD[s.place] * lerpf(.30, 1.0, clampf(energy / 80.0, 0.0, 1.0)) * (.30 if slides else 1.0)
	if skull and helmet: w.bad = .25 * clampf(energy / 80.0, .3, 1.0)
	w.was = man.wounds[w.wound]; wounds.append(w); log_.hits += 1
	if threat: threat.over = maxf(threat.over, .2)
	if slides: o.state = LOOSE; o.tip = s.at + s.out * .02; o.v = (o.v.bounce(s.out) * .3).lerp(o.v * .3, .5)
	else:
		o.deep = clampf(.02 + energy * .0011, .02, .13) * man._size; o.state = STUCK; o.part = s.part; o.v = Vector3.ZERO; o.dir = way; w.stuck = true; man.rolls = true
		var z := -way; var x := (Vector3.UP if absf(z.y) < .9 else Vector3.RIGHT).cross(z).normalized(); var there := frame(man, man.body.points, s.part); o.local = there.affine_inverse() * Transform3D(Basis(x, z.cross(x), z), s.at + way * o.deep)
	hit.emit(w)


## The arrow's own push goes into the part it hits, and what is left of it into all of him
func _shove(man: LivingMover, s: Dictionary, push: Vector3) -> void:
	var b := man.body; b.resting = false
	for q: Array in [[s.a, 1.0 - s.along], [s.b, s.along]]: b._v[q[0]] += push * q[1] / (B.HEFT[q[0]] + 1.6); b._numb[q[0]] = maxf(b._numb[q[0]], .25)
	man.go += Vector3(push.x, 0, push.z) / 83.0; var high := clampf((s.at.y - man.at.y - man._low) / man._back, -1.0, 1.4)
	man._pitch_v += push.dot(man._facing()) * high * .06; man._roll_v += -push.dot(man._left()) * high * .06


## Where a part is when his points are at `p`: like LivingMover._dress, for a pose that is not there yet
static func frame(man: LivingMover, p: PackedVector3Array, part: int) -> Transform3D:
	var b := man.body
	match part:
		B.Part.CHEST, B.Part.PELVIS:
			var seat := B._torso(p, true) * b._seat; var mid := (p[B.HIP_L] + p[B.HIP_R]) * .5 + seat * b._hang
			return Transform3D((seat if part == B.Part.PELVIS else B._torso(p, false) * b._ribs).orthonormalized(), mid)
		B.Part.HEAD:
			var up := (p[B.HEAD] - (p[B.SHO_L] + p[B.SHO_R]) * .5).normalized(); var look := ahead(man, p); if man.gaze != Vector3.ZERO: look = look.slerp(man.gaze.normalized(), minf(1.0, man.gaze.length()))
			var x := up.cross(look).normalized(); return Transform3D(Basis(x, look.cross(x), look), p[B.HEAD])
	var e := 0; var i := part - B.Part.ARM_L
	if part in [B.Part.ARM_R, B.Part.FOREARM_R, B.Part.HAND_R, B.Part.THIGH_R, B.Part.SHIN_R, B.Part.FOOT_R]: e = 1; i = part - B.Part.ARM_R
	var out := Vector3(1.0 - 2.0 * e, 1, 1); i = i
	if part - e in [B.Part.ARM_L, B.Part.FOREARM_L, B.Part.HAND_L]:
		var a := p[B.ELB_L + e] - p[B.SHO_L + e]; var h := p[B.HAN_L + e] - p[B.ELB_L + e]; var n := a.normalized(); var flex := ((h - n * h.dot(n)) * 6.0 + man._flex[2 + e] * .25 + B._torso(p, false).z * .06).normalized()
		if part - e == B.Part.ARM_L: return Transform3D(LivingMover._turned(LivingMover.ARM_ * out, a, flex), p[B.SHO_L + e])
		if part - e == B.Part.HAND_L and man._flat[e] > .3: return Transform3D(man.parts[part].basis, p[B.HAN_L + e])
		return Transform3D(LivingMover._turned(LivingMover.ARM_ * out, h, man._front(a, h, flex)), p[(B.ELB_L if part - e == B.Part.FOREARM_L else B.HAN_L) + e])
	var f := B._torso(p, true); var d := p[B.KNE_L + e] - p[B.HIP_L + e]; var s := p[B.ANK_L + e] - p[B.KNE_L + e]; var m := d.normalized(); var knee := ((m * s.dot(m) - s) * 6.0 + man._flex[e] * .25 + f.z * .06 - f.y * .03 * signf(f.z.dot(d))).normalized()
	if part - e == B.Part.THIGH_L: return Transform3D(LivingMover._turned(LivingMover.DOWN_ * out, d, knee), p[B.HIP_L + e])
	if part - e == B.Part.SHIN_L: return Transform3D(LivingMover._turned(LivingMover.DOWN_ * out, s, man._front(d, s, knee)), p[B.KNE_L + e])
	return Transform3D(LivingMover._foot_at(p[B.TOE_L + e] - p[B.ANK_L + e], knee), p[B.ANK_L + e])


## Where he looks when nothing calls him
static func ahead(man: LivingMover, p: PackedVector3Array) -> Vector3:
	var up := (p[B.HEAD] - (p[B.SHO_L] + p[B.SHO_R]) * .5).normalized(); var look := B._torso(p, false).z.lerp(man._facing(), .5 if man.state == LivingMover.State.ON else 0.0); return (look - up * look.dot(up)).normalized()


## A thing that sticks goes with its part. What breaks it, breaks it: the ground, or another limb
func _carry_things(man: LivingMover) -> void:
	for w in wounds:
		if not w.stuck: continue
		var o := w.thing; var t := man.parts[o.part] * o.local; o.tip = t.origin; o.dir = -t.basis.z.normalized()
		if o.snapped: continue
		var root := o.tip - o.dir * (o.deep + .03); var end := o.nock(); var in_ := -1.0
		for s in shapes(man):
			if s[5] == o.part or s[0] == "trunk" and o.part in [B.Part.CHEST, B.Part.PELVIS] or s[0] == "neck" and w.kind in ["head", "neck"] or s[0] == "head" and w.kind == "neck": continue
			if s[1] == w.hand and w.hand >= 0 and s[0] in ["hand", "forearm"] or _joined(s[5], o.part): continue
			in_ = maxf(in_, _inside(s, root, end))
		var low: float = maxf(0.0, man._ground.call(end.x, end.z) - end.y)
		if in_ > -.01 or low > 0.0: o.hinders += 1.0 / 60
		if in_ > .02 or low > .015: _snap(man, w); log_.broke += 1


static func _joined(a: int, b: int) -> bool:
	for c: Array in B.CHAIN: if c[0] == a and c[1] == b or c[0] == b and c[1] == a: return true
	return a in [B.Part.HAND_L, B.Part.HAND_R] and b == a - 8 or b in [B.Part.HAND_L, B.Part.HAND_R] and a == b - 8


## How deep a shaft goes into that part; below zero: how far it stays away
static func _inside(s: Array, a: Vector3, b: Vector3) -> float:
	if s[0] == "trunk":
		var least := INF; for n in 7: least = minf(least, far(s, a.lerp(b, n / 6.0)))
		return -least
	var q := Geometry3D.get_closest_points_between_segments(a, b, s[2], s[3]); return s[4] - q[0].distance_to(q[1])


## The shaft breaks; the end falls down. The head stays where it is
func _snap(_man: LivingMover, w: Wound) -> void:
	var o := w.thing; var rest := Thing.new(); rest.kind = o.kind; rest.sharp = false; rest.passed = true; rest.long = o.long - o.deep - STUB; rest.dir = o.dir; rest.tip = o.tip - o.dir * (o.deep + STUB); rest.state = LOOSE; rest.v = Vector3(o.dir.x, 0, o.dir.z) * -.5
	o.long = o.deep + STUB; o.snapped = true; o.hinders = 0.0; things.append(rest); w.grip = {}; w.second = {}; w.carry = {}


# ---------------------------------------------------------------- seeing it come

## He sees something fast and thin that comes at him. Behind him he sees nothing
func _watch(man: LivingMover, dt: float) -> void:
	startle.t += dt; var k: Dictionary = learned.before
	for o in things:
		if o.passed or o.state > FLIES and o.near == INF: continue
		var rel := o.v - man.go; var speed := rel.length(); var mid := man.at + Vector3.UP * man._low
		if o.state == FLIES:
			if sees(man, o.tip, 32.0, 1.05): o.seen += dt
			o.near = minf(o.near, _near(man, o.tip, o.tip + o.v * dt))
			if o.seen > k.notice and not o.judged and o.sharp and speed > 12.0 and rel.dot(mid - o.tip) > 0.0:
				# where it will be when it reaches him, as far as he can tell
				o.judged = true; var t := (mid - o.tip).dot(rel) / (speed * speed); var there := o.tip + rel * t + Vector3.DOWN * .5 * LivingMover.G * t * t; var off := (there - mid).dot(man._left()); var high := there.y - mid.y
				if (there - mid - Vector3.UP * high).length() < .5 * man._size and high < (man._back + man._neck + .25) * 1.0 and high > -man._low and man.state == LivingMover.State.ON:
					threat = { thing = o, high = high / (man._back + man._neck), side = signf(off) if absf(off) > .03 else (1.0 if man._stand == 0 else -1.0), t = 0.0, over = -1.0 }; log_.ducks += 1; _source_way = -o.dir
					man.go -= man._left() * threat.side * k.step * .35 * float(man.posture == LivingMover.Posture.UPRIGHT)
		# it went by, near enough to hear it or to see it
		if (mid - o.tip).dot(o.v) < 0.0 and o.near < INF or o.state != FLIES:
			o.passed = true
			if o.sharp and o.near < .45 * man._size and startle.t > .6: startle = { t = 0.0, size = 1.0 - .6 * o.near / (.45 * man._size), side = signf((o.tip - mid).dot(man._left())) }; _source_way = -o.dir if o.v.length() > 1.0 else _source_way; log_.starts += 1
	if threat:
		threat.t += dt
		if threat.over < 0.0 and threat.thing.passed: threat.over = 0.0
		elif threat.over >= 0.0: threat.over += dt; if threat.over > 1.0: threat = {}


## How near to his trunk or his head
static func _near(man: LivingMover, a: Vector3, b: Vector3) -> float:
	var p := man.body.points; var q := Geometry3D.get_closest_points_between_segments(a, b, (p[B.HIP_L] + p[B.HIP_R]) * .5, p[B.HEAD]); return maxf(0.0, q[0].distance_to(q[1]) - .12)


# ---------------------------------------------------------------- what he does about a hit

func _go_on(man: LivingMover, w: Wound, dt: float) -> void:
	w.t += dt; var k: Dictionary = learned[w.group]
	if w.done: return
	# it hurts more and more within the first second
	man.wounds[w.wound] = maxf(man.wounds[w.wound], minf(1.0, maxf(w.was, w.bad) + .3 * minf(w.was, w.bad)) * smoothstep(k.onset, k.onset + .7, w.t))
	if not w.known:
		var point := _handle(w)
		if w.t > k.look and w.stuck and visible(man, point): w.watched += dt
		# with his hand, or, where neither his eyes nor his hands get to, by how it tugs in there
		var felt := w.held_at >= 0.0 and w.t > w.held_at + .15 or w.stuck and w.t > TUGS
		if w.watched > .18 or felt: w.known = "arrow" if w.stuck else "blow"; w.known_at = w.t; _source_way = w.from; _choose(man, w); knew.emit(w)
	if w.acts >= 0.0: w.acts += dt; _act(man, w, dt)
	elif w.known and not w.will in ["leave", ""] and w.held_at >= 0.0 and w.t > w.held_at + .35 and man.state in [LivingMover.State.ON, LivingMover.State.RISE]: w.acts = 0.0
	elif w.known and w.will == "leave" and w.stuck and w.thing.hinders > .4 and not w.thing.snapped and w.hand >= 0: w.will = "snap"
	var long: float = k.pause + w.more
	if w.t > long and w.acts < 0.0 and (w.known or w.t > long + 1.5) and (w.will in ["leave", ""] or w.t > long + 2.5): w.done = true


## The part of the shaft he would look at and take hold of
func _handle(w: Wound) -> Vector3: return w.thing.tip - w.thing.dir * minf(w.thing.deep + .15, w.thing.long) if w.stuck else w.where


## Before his eyes, as he holds his head now
static func visible(man: LivingMover, point: Vector3) -> bool:
	var h := man.parts[B.Part.HEAD]; return sees(man, point, 6.0, .95) and h.basis.z.angle_to(point - h * Vector3(0, .05, .08)) < .95


## Leave it in, as anybody should; snap it off where it is in his way; pull out only what hangs in the skin
func _choose(man: LivingMover, w: Wound) -> void:
	if not w.stuck: return
	w.will = "leave"; var o := w.thing
	if o.deep < .035 * man._size and w.kind != "back": w.will = "pull"
	elif w.group == "leg" and _asked.length() > .1 and _sticks_out(man, w): w.will = "snap"
	elif man.posture == LivingMover.Posture.CRAWLING and o.nock().y < man._y(o.nock()) + .06: w.will = "snap"


## Does the shaft reach into where his other leg goes, or down to the ground
func _sticks_out(man: LivingMover, w: Wound) -> bool:
	var side := 1.0 - 2.0 * w.side; return w.thing.dir.dot(man._left()) * side > .25 or w.thing.dir.y > .5


func _act(man: LivingMover, w: Wound, dt: float) -> void:
	var o := w.thing
	if not w.stuck or o.snapped and w.will == "snap": w.acts = -1.0; w.will = "leave"; return
	if w.will == "snap":
		if w.acts > .75: _snap(man, w); log_.snaps += 1; man.body._numb[B.HAN_L + w.hand] = .2; w.acts = -1.0; w.will = "leave"; w.t = maxf(w.t, learned[w.group].pause + w.more - .8)
	elif w.acts > .15:
		# it slides out the way it came
		o.deep -= dt * .35; o.local.origin += o.local.basis.z * dt * .35
		if o.deep < -.18: w.stuck = false; o.state = LOOSE; o.passed = true; o.sharp = false; o.v = Vector3.ZERO; log_.pulls += 1; w.acts = -1.0; w.will = ""; w.t = maxf(w.t, learned[w.group].pause + w.more - .8)


## Stops, kneels, sits or falls, by where it hurts and how much
func _decide(man: LivingMover, dt: float) -> void:
	var slow := 0.0; var trunk := 0.0; var legs := [0.0, 0.0]
	for w in wounds:
		var k: Dictionary = learned[w.group]
		if w.group in ["trunk", "back"]: trunk += w.bad
		if w.group == "leg": legs[w.side] = maxf(legs[w.side], w.bad)
		if not w.done: slow = maxf(slow, minf(1.0, k.slow * lerpf(.4, 1.0, w.bad)) * smoothstep(k.onset, k.onset + .2, w.t) * (1.0 - smoothstep(k.pause - .3, k.pause, w.t - w.more) * float(w.acts < 0.0)))
		if w.asks > 0.0: continue
		if w.t < k.onset: continue
		w.asks = 1.0; var way := Vector3(w.from.x, 0, w.from.z).normalized()
		if man.state == LivingMover.State.ON and man.posture == LivingMover.Posture.UPRIGHT: man.go -= way * k.step * w.bad; man._shaken = maxf(man._shaken, .6)
		if man.state != LivingMover.State.ON: continue
		if w.kind == "head" and not w.glanced and w.bad > .7: man._fall("an arrow in his head")
		elif w.group == "leg" and w.bad > .55 and man.posture == LivingMover.Posture.UPRIGHT and man.go.length() > 2.2 * man._beat: man._fall("an arrow in his leg while he ran")
		elif minf(legs[0], legs[1]) > .5 and man.posture == LivingMover.Posture.UPRIGHT: man._fall("arrows in both legs"); man.posture = LivingMover.Posture.CRAWLING
		elif man.posture == LivingMover.Posture.UPRIGHT and trunk > 1.5: w.asks = 3.0
		elif man.posture == LivingMover.Posture.UPRIGHT and (trunk > .85 and w.group in ["trunk", "back"] or w.kind == "thigh" and w.bad > .85): w.asks = 2.0
		elif man.posture == LivingMover.Posture.UPRIGHT and w.kind == "shin" and w.bad > .65 and _asked.length() < .1: w.asks = 3.0
	for w in wounds:
		if w.asks < 2.0 or man.state != LivingMover.State.ON or w.t > 2.5: continue
		slow = 1.0
		if man.go.length() > .30 or man._danger > .5 or w.t < .45: continue
		if w.asks > 2.5: man.take(LivingMover.Posture.SITTING); w.more = 2.8
		else:
			man._way = [["kneel", .75], ["kneel", 1.6], ["upright", 1.0]]; man._begin(); w.more = 1.4
		w.asks = 1.0
	_kneels = move_toward(_kneels, float(man.state == LivingMover.State.RISE and man._way and man._way[0][0] == "kneel"), dt * 4.0)
	man.want = _asked * (1.0 - slow)


# ---------------------------------------------------------------- how it looks

static func _swell(t: float, onset: float, rise: float, fade: float) -> float:
	return smoothstep(0.0, 1.0, (t - onset) / rise) * (1.0 - smoothstep(0.0, 1.0, (t - onset - rise - .06) / fade))


func shape(man: LivingMover, dt: float, firm: PackedFloat32Array) -> void:
	man.want = _asked
	if wounds.is_empty() and threat.is_empty() and startle.t > 3.0 and not _turned: return
	if not man.state in [LivingMover.State.ON, LivingMover.State.RISE]: _back = {}; _face_to(man, _aside(man), dt, .12); return
	var bend := Vector3.ZERO; var dip := 0.0; var beside := 0.0; var lift := [0.0, 0.0]; var f := man._facing(); var l := man._left(); var up := man.posture == LivingMover.Posture.UPRIGHT
	# with a hand on something that sticks in him he goes carefully
	for w in wounds: if not w.done: man.spry = 0.0
	for w in wounds:
		var k: Dictionary = learned[w.group]; var s: float = _swell(w.t, k.onset, k.rise, k.fade) * lerpf(.35, 1.0, w.bad)
		if s <= 0.0: continue
		var ahead_ := w.from.dot(f); var left := w.from.dot(l); dip += k.dip * s
		match w.group:
			# he folds round what hurts, and arches away from what comes from behind
			"trunk": bend += Vector3(1.0 if ahead_ > -.3 else -.4, left * .5, left * -.4) * k.curl * s
			"back": bend += Vector3(-.7, left * .4, left * .5) * k.curl * s
			"head": bend += Vector3(-ahead_ * .8, -left * .8, -left * .4) * k.curl * s
			"arm": bend += Vector3(.35, (1.0 - 2.0 * w.side) * .5, -(1.0 - 2.0 * w.side) * -.8 * ahead_) * k.curl * s
			"leg": bend += Vector3(.8, -(1.0 - 2.0 * w.side) * .4, 0) * k.curl * s; lift[w.side] = maxf(lift[w.side], k.size * s)
	var starts: float = startle.size * _swell(startle.t, .10, .12, .45)
	if starts > 0.0: bend += Vector3(.18, -startle.side * .14, 0) * starts; dip += .05 * starts
	var ducks := 0.0
	if threat:
		var k: Dictionary = learned.before; ducks = smoothstep(0.0, 1.0, threat.t / k.quick) * (1.0 - smoothstep(.25, .9, threat.over)); var high := smoothstep(.45, .85, threat.high)
		bend += Vector3(k.bow * (.25 + .75 * high), -threat.side * k.lean, -threat.side * k.twist) * ducks; dip += k.duck * lerpf(.35, 1.0, high) * ducks; beside -= threat.side * k.lean * .25 * ducks
	# to reach his other arm he turns to it, to reach a leg he bends down to it
	var turn := 0.0
	for w in wounds: if w.group == "arm" and w.hand >= 0 and not w.done and w.t > learned.arm.look: turn = clampf(w.grip.get("short", 0.0) * 4.0, .0, .5) * (1.0 - 2.0 * w.side)
	_reaching = lerpf(_reaching, maxf(absf(turn), absf(_reaching) * .98) * signf(turn) if turn != 0.0 else 0.0, 1.0 - exp(-dt * 5.0)); bend.z += _reaching
	var wish := 0.0
	for w in wounds: if w.group == "leg" and not w.done and w.hand >= 0 and w.t > learned.leg.look: wish = maxf(wish, minf(w.grip.get("short", 0.0), .12 if w.kind == "foot" else 1.0))
	_stoop = lerpf(_stoop, clampf(_stoop + wish * 1.6, 0.0, minf(.85, wish * 4.0) if man.state == LivingMover.State.ON else .40) if wish > 0.0 else 0.0, 1.0 - exp(-dt * (5.0 if wish > 0.0 else 3.0))) if up else 0.0
	_bow(man, bend + Vector3(_stoop, 0, 0), dip + _stoop * .12, beside, lift)
	var gives := man.state == LivingMover.State.RISE and _kneels > 0.0
	if gives: for q in B.COUNT: firm[q] = maxf(firm[q], .75 * _kneels)
	_hands(man, dt, ducks, starts, firm)
	_eyes(man, dt)
	if starts > 0.0 or wounds and wounds[-1].t < 1.0:
		# shoulders up, chin down
		var s := starts; for w in wounds: s = maxf(s, .8 * _swell(w.t, learned[w.group].onset, learned[w.group].rise, learned[w.group].fade) * learned[w.group].size)
		for e in 2: man._p[B.SHO_L + e] += B._torso(man._p, false).y * .025 * s * man._size
		man._p[B.HEAD] -= B._torso(man._p, false).y * .02 * s * man._size
	man._tip()


## Bends his trunk over his hips and lets his knees give, feet and hands that bear him staying where they are
func _bow(man: LivingMover, bend: Vector3, dip: float, beside: float, lift: Array) -> void:
	var p := man._p; var up := man.posture == LivingMover.Posture.UPRIGHT; var z := man._size; var rest := man.posture == LivingMover.Posture.UPRIGHT and man.state == LivingMover.State.ON
	var f := man._facing(); var l := man._left(); var hips := (p[B.HIP_L] + p[B.HIP_R]) * .5; var moves := Vector3.DOWN * dip * z + l * beside
	if not up: moves *= .35; bend *= Vector3(.5, .8, .8)
	# his seat goes back as his shoulders go forward, or he would fall on his face
	if rest: moves -= (f * sin(bend.x) * .22 + l * sin(bend.y) * .16) * z
	for e in 2: if rest and lift[e] > 0.0: moves -= l * (1.0 - 2.0 * e) * .05 * lift[e] * z * float(not man._stepping)
	var turn := Basis(Vector3.UP, bend.z) * Basis(f, -bend.y) * Basis(l, bend.x)
	for e in 2:
		var ank := p[B.ANK_L + e]; var toe := p[B.TOE_L + e] - ank; var pole := p[B.KNE_L + e] - (p[B.HIP_L + e] + ank) * .5; var hand := p[B.HAN_L + e]; var pin := man._flat[e] > .5 or man.posture != LivingMover.Posture.UPRIGHT and man._on[2 + e] and man.state == LivingMover.State.ON
		p[B.HIP_L + e] = hips + Basis(Vector3.UP, bend.z * .25) * (p[B.HIP_L + e] - hips) + moves; var elb := p[B.ELB_L + e]
		for q: int in [B.SHO_L + e, B.ELB_L + e, B.HAN_L + e]: p[q] = hips + moves + turn * (p[q] - hips)
		man._p = p
		if pin: man._reach_(e, hand, elb - (p[B.SHO_L + e] + hand) * .5)
		if up:
			if lift[e] > 0.0 and rest and (not man._stepping or man._air[e] > .02):
				# the leg that was hit is pulled up, unless he stands on it
				ank += (Vector3.UP * .13 - f * .06) * lift[e] * z
			elif lift[e] > 0.0 and rest: man._p[B.HIP_L + e] += Vector3.DOWN * .035 * lift[e] * z
			if man.state == LivingMover.State.ON: man._shin(e, ank, pole.normalized() + f * .4); man._p[B.TOE_L + e] = man._p[B.ANK_L + e] + toe
		p = man._p
	p[B.HEAD] = hips + moves + turn * (p[B.HEAD] - hips); man._p = p


## Where a shaft will be when he is in the pose he is after: [root on the skin, end, which way it points]
func _shaft(man: LivingMover, w: Wound) -> Array:
	var o := w.thing; var t := frame(man, man._p, o.part) * o.local; var out := t.basis.z.normalized(); return [t.origin + out * o.deep, t.origin + out * o.long, -out]


## The arm that was hit is held so that neither it nor the shaft is in the way, and a hand goes to the shaft
func _hands(man: LivingMover, dt: float, ducks: float, starts: float, firm: PackedFloat32Array) -> void:
	var g := B._torso(man._p, false); var z := man._size; var want := {}
	for w in wounds:
		if w.group != "arm" or w.side < 0: continue
		var k: Dictionary = learned.arm; var e := w.side
		if not w.carry: w.carry = _plan_carry(man, w)
		var in_ := smoothstep(0.0, 1.0, (w.t - k.onset) / (k.rise * 1.6)); var tug: float = _swell(w.t, k.onset, k.rise, k.fade) * k.size; var much := in_ * clampf(w.bad * 1.6, 0.0, 1.0)
		if man._flat[e] > .5 and man.wounds[e] < .3: much *= smoothstep(0.0, .25, man.wounds[e])
		var c: Vector3 = w.carry.to; var to := man._p[B.SHO_L + e] + g * (c + Vector3(0, .05, -.05) * tug) * z; want[e] = [to, g * (w.carry.pole as Vector3), much]; _put(man, e, want[e], dt, firm)
	var w := _minds(man)
	if w:
		var k: Dictionary = learned[w.group]
		if w.t > k.reach - .12 and (w.hand < 0 or not w.grip or w.t > w.grip.at + .35 and w.grip.short > .04 and w.t < k.pause + w.more + 1.0): _plan_grip(man, w)
		if w.hand >= 0 and w.grip:
			var h := w.hand; var stay := 1.0
			if w.done: stay = 0.0 if not w.stuck else 1.0 if w.group != "leg" and w.group != "back" or w.group == "leg" and man.k.hold > .4 and w.grip.short < .03 else 0.0
			if w.group == "back" and w.grip.short > .06 and w.t > k.reach + k.quick + .7: stay = 0.0
			if w.group != "back" and w.grip.short > .10 and w.t > k.reach + .45 or man.posture == LivingMover.Posture.CRAWLING and w.done: stay = 0.0
			w.stand = move_toward(w.stand, stay, dt * (1.6 if stay < w.stand else 9.0)); var on: float = smoothstep(0.0, 1.0, (w.t - k.reach) / k.quick) * smoothstep(0.0, 1.0, w.stand)
			var at := _grip_now(man, w, w.grip, h); want[h] = [at[0], at[1], on, true]
			if w.stuck and w.will == "snap" and w.acts >= 0.0 and w.group != "arm" and man.wounds[1 - h] < .3 and not (man._flat[1 - h] > .5 and man.posture == LivingMover.Posture.CRAWLING):
				if not w.second: w.second = _plan_hand(man, w, 1 - h, w.grip.along + .13 * z, false)
				var too := _grip_now(man, w, w.second, 1 - h); want[1 - h] = [too[0], too[1], smoothstep(0.0, .45, w.acts), true]
	if ducks > 0.0 and threat.high > .35:
		var e := 0 if threat.side > 0.0 else 1; var much: float = learned.before.arm * ducks * (1.0 - man.wounds[e])
		if not want.has(e) and man.posture == LivingMover.Posture.UPRIGHT: want[e] = [man._p[B.HEAD] + g.z * .20 * z + g.x * (1.0 - 2.0 * e) * .12 * z + Vector3.UP * .02, g.x * (1.0 - 2.0 * e) - g.y * .6, much, false]
	elif starts > 0.0: for e in 2: if not want.has(e) and man._flat[e] < .1: want[e] = [man._p[B.SHO_L + e] + (g.z * .26 - g.y * .20 + g.x * (1.0 - 2.0 * e) * .02) * z, g.x * (1.0 - 2.0 * e) - g.y, .35 * starts, false]
	for e in 2: if not (want.has(e) and want[e].size() == 3): _put(man, e, want.get(e, [Vector3.INF, Vector3.DOWN, 0.0, false]), dt, firm)
	_clear(man)
	if w and w.hand >= 0 and w.held_at < 0.0 and w.t > .1 and _palm(man, w.hand).distance_to(_nearest(w, man)) < .075 * z: w.held_at = w.t


## Brings a hand to `q`: [place, where the elbow points, how much]. It never jumps from one thing to the other
func _put(man: LivingMover, e: int, q: Array, dt: float, firm: PackedFloat32Array) -> void:
	var g := B._torso(man._p, false); var had: Array = _back.get(e, [0.0, Vector3.ZERO, Vector3.DOWN]); var goal: float = q[2]; var much := move_toward(had[0], goal, dt * 7.0)
	if much <= .001: _back.erase(e); return
	var a := man._p[B.SHO_L + e]; var there: Vector3 = g.inverse() * ((q[0] as Vector3) - a) if q[0] != Vector3.INF else had[1]; var pole: Vector3 = g.inverse() * (q[1] as Vector3) if q[0] != Vector3.INF else had[2]
	if had[0] > .02: there = (had[1] as Vector3).lerp(there, 1.0 - exp(-dt * 18.0)); pole = (had[2] as Vector3).lerp(pole, 1.0 - exp(-dt * 9.0))
	_back[e] = [much, there, pole]; _arm_goes(man, e, a + g * there, g * pole, much); man._flat[e] *= 1.0 - much; firm[B.HAN_L + e] = maxf(firm[B.HAN_L + e], much * .9)


## Like LivingMover._arm_to, but round his trunk and not through it
func _arm_goes(man: LivingMover, e: int, to: Vector3, pole: Vector3, much: float) -> void:
	var p := man._p; var here := p[B.HAN_L + e]; var h := here.lerp(to, much); var t := _trunk_of(man); var out := far(t, h)
	if out < .035: h = _out_of(t, h, .035)
	var was := p[B.ELB_L + e] - (p[B.SHO_L + e] + here) * .5; man._reach_(e, h, was.normalized().lerp(pole.normalized(), much))


func _trunk_of(man: LivingMover) -> Array:
	var p := man._p; var hips := (p[B.HIP_L] + p[B.HIP_R]) * .5; return ["trunk", -1, Transform3D(B._torso(p, false), hips), ((p[B.SHO_L] + p[B.SHO_R]) * .5 - hips).length(), Vector2(man._sho * .90, .105 * man._size)]


static func _out_of(t: Array, p: Vector3, room: float) -> Vector3:
	var f: Transform3D = t[2]; var l := f.inverse() * p; var r: Vector2 = t[4]; var q := Vector2(l.x / r.x, l.z / r.y); if q.length() < .01: q = Vector2(0, .01)
	q *= (1.0 + room / r.y) / q.length(); return f * Vector3(q.x * r.x, l.y, q.y * r.y)


## The hit that has his hand now: the latest that has not been dealt with, else the worst
## On all fours with one arm hurt he needs the other one to hold himself up
func _minds(man: LivingMover) -> Wound:
	var o: Wound = null
	for w in wounds:
		if w.kind == "head" and w.bad < .12 or w.group == "arm" and (man.wounds[1 - w.side] > .5 or man.posture == LivingMover.Posture.CRAWLING): continue
		if not o or not w.done or o.done and w.bad >= o.bad: o = w
	return o


func _palm(man: LivingMover, e: int) -> Vector3: return frame(man, man._p, B.Part.HAND_L + e) * (PALM * Vector3(1.0 - 2.0 * e, 1, 1) * man._size)
func _nearest(w: Wound, man: LivingMover) -> Vector3:
	if not w.stuck: return _spot(man, w)
	var s := _shaft(man, w); return Geometry3D.get_closest_point_to_segment(_palm(man, w.hand), s[0], s[1])


## Where it hurts when nothing sticks there
func _spot(man: LivingMover, w: Wound) -> Vector3:
	var out := w.from
	if w.kind == "head": var h := frame(man, man._p, B.Part.HEAD); return h * (Vector3(0, .06, .02) * man._size) + (Vector3(out.x, 0, out.z).normalized() * .12 + Vector3.UP * .02) * man._size
	if w.carry.has("spot"): return man._p[w.carry.spot[0]].lerp(man._p[w.carry.spot[1]], w.carry.spot[2])
	return w.where


# ---------------------------------------------------------------- planning a grip

## Which hand, and how: every way he could take hold of it is tried in his mind, and the easiest one taken
func _plan_grip(man: LivingMover, w: Wound) -> void:
	var k: Dictionary = learned[w.group]; var best := {}; var keep := man._p
	# for the arm as he is going to hold it, not as it is on its way there
	if w.group == "arm" and w.carry: var g := B._torso(keep, false); man._p = keep.duplicate(); man._reach_(w.side, keep[B.SHO_L + w.side] + g * (w.carry.to as Vector3) * man._size, g * (w.carry.pole as Vector3))
	for h in 2:
		if w.group == "arm" and h == w.side or man.wounds[h] > .5 or man.wounds[h] >= .3 and man.wounds[1 - h] < .3: continue
		if w.hand >= 0 and h != w.hand: continue
		var o := _plan_hand(man, w, h, minf(k.grip * man._size, maxf(w.thing.long - w.thing.deep - .02, .03)), true)
		if man.posture != LivingMover.Posture.UPRIGHT and man._flat[h] > .5 and man._flat[1 - h] < .5: o.cost += .3
		if not best or o.cost < best.cost: best = o; best.h = h
	man._p = keep
	if best and w.grip and best.cost > w.grip.cost - .10 and not w.grip.short > .10: w.grip.at = w.t
	elif best: w.hand = best.h; w.grip = best; best.at = w.t
	else: w.hand = -1


func _plan_hand(man: LivingMover, w: Wound, h: int, along: float, near: bool) -> Dictionary:
	var g := B._torso(man._p, false); var side := g.x * (1.0 - 2.0 * h); var best := {}
	if not w.stuck: return { cost = 0.0, along = 0.0, u = Vector3.ZERO, face = -1, pole = Vector3(1.0 - 2.0 * h, -.3, 0), short = 0.0, h = h }
	var s := _shaft(man, w); var out: Vector3 = -s[2]; var x := out.cross(Vector3.UP if absf(out.y) < .9 else Vector3.RIGHT).normalized(); var y := out.cross(x); var body := frame(man, man._p, w.thing.part).basis; var keep := man._p.duplicate(); var t := _trunk_of(man); var trunk := w.group in ["trunk", "back", "head"]
	for a: float in ([along, along + .05] if near else [along]):
		for n in 8:
			var u := (x * cos(n * TAU / 8) + y * sin(n * TAU / 8)); var from: Vector3 = (s[0] + out * a - man._p[B.SHO_L + h]).normalized()
			if u.dot(from) > .55: continue
			for pole: Vector3 in ([side * .7 - g.z, side * .3 - g.z - g.y * .4, side + g.y - g.z * .2] if w.group == "back" else [side - g.y * .5, side * .3 - g.y, side * .8 - g.z * .8, side + g.y * .3]):
				for face in 4:
					var o := { along = a, u = body.inverse() * u, face = face, pole = g.inverse() * pole, h = h }; var at := _grip_now(man, w, o, h); var long := man._arm[0] + man._arm[1]; o.short = maxf(0.0, (at[0] as Vector3).distance_to(man._p[B.SHO_L + h]) - long * .985)
					man._p = keep.duplicate(); man._reach_(h, at[0], pole); var elb := man._p[B.ELB_L + h]; var hand := man._p[B.HAN_L + h]; var arm := (hand - elb).normalized(); var q := Geometry3D.get_closest_points_between_segments(s[0], s[1], elb, hand)
					o.cost = o.short * 6.0 + (1.0 + arm.dot(u)) * .10 + maxf(0.0, .05 - q[0].distance_to(q[1])) * 12.0 + _palm(man, h).distance_to(s[0] + out * a) * 2.0 + maxf(0.0, .05 - far(t, elb)) * 10.0 + (maxf(0.0, .04 - far(t, elb.lerp(hand, .33))) + maxf(0.0, .04 - far(t, elb.lerp(hand, .67)))) * 10.0 + maxf(0.0, elb.y - man._p[B.SHO_L + h].y) * .5 + absf((elb - man._p[B.SHO_L + h]).normalized().dot(g.z) - .2) * .05 + (a - along) * .3 + (EDGE if face > 1 else 0.0)
					# and it may not go through his palm
					var palm := frame(man, man._p, B.Part.HAND_L + h).affine_inverse(); var mid := PALM * Vector3(1.0 - 2.0 * h, 1, 1); o.cost += _out_of_hand(palm * (s[0] as Vector3) / man._size - mid, palm * (s[1] as Vector3) / man._size - mid).length() * 8.0
					if not trunk: o.cost += maxf(0.0, .05 - _off_limb(man, w, elb, hand)) * 6.0
					# on the way there he must not go through the shaft
					for m: float in [.35, .7]: var e2 := keep[B.ELB_L + h].lerp(elb, m); var h2 := keep[B.HAN_L + h].lerp(hand, m); var q2 := Geometry3D.get_closest_points_between_segments(s[0], s[1], e2, h2); o.cost += maxf(0.0, .05 - q2[0].distance_to(q2[1])) * 4.0
					if not best or o.cost < best.cost: best = o
	man._p = keep; return best


## Between a forearm and the limb the shaft is in
func _off_limb(man: LivingMover, w: Wound, a: Vector3, b: Vector3) -> float:
	var i: Array = { "shoulder": [B.SHO_L, B.ELB_L], "arm": [B.SHO_L, B.ELB_L], "forearm": [B.ELB_L, B.HAN_L], "hand": [B.ELB_L, B.HAN_L], "thigh": [B.HIP_L, B.KNE_L], "shin": [B.KNE_L, B.ANK_L], "foot": [B.KNE_L, B.ANK_L] }[w.kind]
	var q := Geometry3D.get_closest_points_between_segments(a, b, man._p[i[0] + w.side], man._p[i[1] + w.side]); return q[0].distance_to(q[1]) - .05


## Where his wrist has to be now for that grip, and where the elbow points: the shaft lies against the palm, never in it
func _grip_now(man: LivingMover, w: Wound, how: Dictionary, h: int) -> Array:
	var g := B._torso(man._p, false); var pole: Vector3 = g * how.pole; var z := man._size
	if how.face < 0:
		var spot := _spot(man, w); var from := (man._p[B.ELB_L + h] - spot).normalized(); var to := spot + from * .07 * z; how.short = maxf(0.0, to.distance_to(man._p[B.SHO_L + h]) - (man._arm[0] + man._arm[1])); return [to, pole]
	var s := _shaft(man, w); var out: Vector3 = -s[2]; var on: Vector3 = s[0] + out * how.along; var u := (frame(man, man._p, w.thing.part).basis * (how.u as Vector3)).normalized(); var to := on + u * .075 * z
	if w.will == "snap" and w.acts > .4 and how.get("along", 0.0) > w.grip.get("along", 0.0): to += -g.y * .05 * smoothstep(.4, .75, w.acts)
	var a := man._p[B.SHO_L + h]; var out_ := Vector3(1.0 - 2.0 * h, 1, 1); var mid := PALM * out_ * z; var flat := FLAT * z; var axis := 1 if how.face < 2 else 2; var sign_ := 1.0 if how.face % 2 else -1.0
	for n in 2:
		var elb := LivingMover._bend(a, a + (to - a).limit_length((man._arm[0] + man._arm[1]) * .995), man._arm[0], man._arm[1], pole); var d := (to - elb).normalized(); var arm := (elb - a).normalized(); var low := to - elb
		var b := LivingMover._turned(LivingMover.ARM_ * out_, d, man._front(arm, d, ((low - arm * low.dot(arm)) * 6.0 + man._flex[2 + h] * .25 + g.z * .06).normalized()))
		# the middle of the palm is put beside the shaft, by its thin side or by its edge
		var off := Vector3.ZERO; off[axis] = (flat[axis] + THIN * 1.6) * sign_; var there := on - b * off - b * mid; to = to.lerp(there, .9)
	how.short = maxf(0.0, to.distance_to(a) - (man._arm[0] + man._arm[1]) * .985); return [to, pole]


## How he carries the arm: bent, hanging little, the shaft clear of him and not swung about, where his free hand can reach it
func _plan_carry(man: LivingMover, w: Wound) -> Dictionary:
	var e := w.side; var side := 1.0 - 2.0 * e; var g := B._torso(man._p, false); var z := man._size; var keep := man._p.duplicate(); var t := _trunk_of(man); var all: Array[Array] = []; var now: Vector3 = _shaft(man, w)[2] if w.stuck else Vector3.ZERO; var free := keep[B.SHO_R - e]
	for x: float in [-.16, -.06, .04, .14, .24]:
		for y: float in [-.18, -.28, -.38, -.48]:
			for f: float in [.06, .16, .26, .36]:
				for pole: Vector3 in [Vector3(side * .5, -1, -.3), Vector3(side, -.5, -.2)]:
					var to := Vector3(x * side, y, f); man._p = keep.duplicate(); man._reach_(e, keep[B.SHO_L + e] + g * to * z, g * pole); var a := man._p[B.SHO_L + e]; var elb := man._p[B.ELB_L + e]; var hand := man._p[B.HAN_L + e]
					var bad := absf((a - elb).angle_to(hand - elb) - 1.6) * .25 + maxf((a - hand).normalized().dot(g.y), 0.0) * .35 + maxf(0.0, .05 - far(t, hand)) * 12.0 + maxf(0.0, .04 - far(t, elb)) * 8.0 + absf(x + .02) * .5 + maxf(0.0, y + .27) * 1.5 + maxf(0.0, f - .26) * .8
					if w.stuck: var s := _shaft(man, w); bad += _in_his_way(man, w, s) + now.angle_to(s[2]) * .45 + maxf(0.0, ((s[0] as Vector3).lerp(s[1], .12) - free).length() - .54 * z) * 9.0
					all.append([bad, to, pole, man._p[B.HAN_L + e]])
	all.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	# the best of them once more: can he get there without the shaft catching on him
	var least := INF; var best := {}
	for n in mini(14, all.size()):
		var bad: float = all[n][0]
		if w.stuck: for m: float in [.3, .65]: man._p = keep.duplicate(); man._reach_(e, keep[B.HAN_L + e].lerp(all[n][3], m), g * (all[n][2] as Vector3)); var s := _shaft(man, w); bad += _in_his_way(man, w, s) + now.angle_to(s[2]) * .35
		if bad < least: least = bad; best = { to = all[n][1], pole = all[n][2], cost = bad }
	man._p = keep
	if not w.stuck: best.spot = [B.SHO_L + e, B.ELB_L + e, .6] if w.kind in ["arm", "shoulder"] else [B.ELB_L + e, B.HAN_L + e, .5]
	return best


## How much the shaft in his arm would touch the rest of him
func _in_his_way(man: LivingMover, w: Wound, s: Array) -> float:
	var p := man._p; var root := (s[0] as Vector3).lerp(s[1], .08); var end: Vector3 = s[1]; var bad := 0.0; var t := _trunk_of(man); var near := 0.0
	for n in 6: near = maxf(near, .05 - far(t, root.lerp(end, n / 5.0)))
	bad += near * 12.0
	for q: Array in [[p[B.HEAD], (p[B.SHO_L] + p[B.SHO_R]) * .5, .24], [p[B.HIP_L], p[B.KNE_L], .13], [p[B.HIP_R], p[B.KNE_R], .13], [p[B.SHO_R - w.side], p[B.ELB_R - w.side], .10]]:
		var c := Geometry3D.get_closest_points_between_segments(root, end, q[0], q[1]); bad += maxf(0.0, q[2] - c[0].distance_to(c[1])) * 6.0
	return bad


## Arms and hands do not go through a shaft: they are put beside it, on the side they are on
func _clear(man: LivingMover) -> void:
	var z := man._size
	for w in wounds:
		if not w.stuck: continue
		var s := _shaft(man, w); var root: Vector3 = s[0]; var end: Vector3 = s[1]
		for e in 2:
			if w.group == "arm" and e == w.side: continue
			for n in 2:
				var p := man._p; var q := Geometry3D.get_closest_points_between_segments(root, end, p[B.ELB_L + e], p[B.HAN_L + e]); var d := q[1] - q[0]; var room := (.044 if w.hand == e else .055) * z
				if d.length() < room and d.length() > 1e-4:
					var by := d.normalized() * (room - d.length()); man._reach_(e, p[B.HAN_L + e] + by, p[B.ELB_L + e] + by - (p[B.SHO_L + e] + p[B.HAN_L + e]) * .5)
				var t := frame(man, man._p, B.Part.HAND_L + e); var a := t.affine_inverse() * root / z - PALM * Vector3(1.0 - 2.0 * e, 1, 1); var b := t.affine_inverse() * end / z - PALM * Vector3(1.0 - 2.0 * e, 1, 1)
				var out := _out_of_hand(a, b)
				if out != Vector3.ZERO: man._reach_(e, man._p[B.HAN_L + e] - t.basis * out * z, man._p[B.ELB_L + e] - (man._p[B.SHO_L + e] + man._p[B.HAN_L + e]) * .5)


## The shortest way out of the flat box of a hand for a shaft from `a` to `b`, or nothing
static func _out_of_hand(a: Vector3, b: Vector3) -> Vector3:
	var room := FLAT + Vector3.ONE * THIN; var least := INF; var way := Vector3.ZERO; var from := 0.0; var to := 1.0; var d := b - a
	for i in 3:
		if absf(d[i]) < 1e-6:
			if absf(a[i]) > room[i]: return Vector3.ZERO
			continue
		var t1 := (-room[i] - a[i]) / d[i]; var t2 := (room[i] - a[i]) / d[i]; from = maxf(from, minf(t1, t2)); to = minf(to, maxf(t1, t2))
	if from >= to: return Vector3.ZERO
	var p := a + d * from; var q := a + d * to
	for i in [1, 2]:
		for s: float in [1.0, -1.0]:
			var need := room[i] - minf(p[i] * s, q[i] * s)
			if need < least: least = need; way = Vector3.ZERO; way[i] = need * s
	return way


# ---------------------------------------------------------------- where he looks

func _eyes(man: LivingMover, dt: float) -> void:
	var at := Vector3.INF; var fast := .12
	for w in wounds:
		var k: Dictionary = learned[w.group]
		if w.done: continue
		fast = k.turn
		if w.t < k.look:
			# away from the blow first
			if w.t > k.onset and w.group != "leg": at = man._p[B.HEAD] - w.from * 2.0 + man._facing() * 2.5
			continue
		var since := w.t - w.known_at if w.known else 0.0
		if w.known and since > .45 and since < 1.25 and w.acts < 0.0: at = man._p[B.HEAD] + Vector3(w.from.x, clampf(w.from.y, -.1, .3), w.from.z) * 6.0
		elif w.stuck: at = _handle(w)
		elif w.kind != "head": at = w.where
		else: at = Vector3.INF
	if threat and threat.over < 0.0 and threat.t < .12: at = threat.thing.tip
	elif startle.t > .35 and startle.t < 1.3 and calm_wounds(): at = man._p[B.HEAD] + _source_way * 6.0
	_face_to(man, at, dt, fast)


## Down, with something in his face or his neck, he turns his head so that it does not press on the ground
func _aside(man: LivingMover) -> Vector3:
	for w in wounds:
		if not w.stuck or w.group != "head" or w.thing.dir.y > -.05 and w.thing.nock().y > man._y(w.thing.nock()) + .25: continue
		var h := man.parts[B.Part.HEAD]; var out := -w.thing.dir; var up := (Vector3.UP - h.basis.y * h.basis.y.y); if up.length() < .2: continue
		# round his neck, the shorter way, until the shaft points up from the ground or along it
		var side := signf(h.basis.y.cross(out).dot(up)); return h.origin + (ahead(man, man.body.points) + h.basis.y.cross(ahead(man, man.body.points)) * 3.0 * (side if side != 0.0 else 1.0)) * 2.0
	return Vector3.INF


func calm_wounds() -> bool:
	for w in wounds: if not w.done: return false
	return true


## Turns his head to a point, as far as his neck goes, with the weight a head has
func _face_to(man: LivingMover, at: Vector3, dt: float, fast: float) -> void:
	var aim := Vector2.ZERO; var p := man._p
	if _calm == Vector3.ZERO: _calm = man.parts[B.Part.HEAD].basis.z
	_calm = _calm.slerp(ahead(man, p), 1.0 - exp(-dt * 9.0)).normalized(); var n := _calm; var yaw := atan2(n.x, n.z); var low := -asin(clampf(n.y, -1.0, 1.0))
	if at != Vector3.INF:
		var d := (at - p[B.HEAD]).normalized(); aim = Vector2(clampf(wrapf(atan2(d.x, d.z) - yaw, -PI, PI), -1.25, 1.25), clampf(-asin(clampf(d.y, -1.0, 1.0)) - low, -.7, .95))
		if absf(d.y) > .95: aim.x = 0.0
	var w := 1.0 / clampf(fast, .05, 1.0); _turn_v += ((aim - _turn) * w * w - _turn_v * 2.0 * w) * dt; _turn += _turn_v * dt
	_turned = _turn.length() > .004 or _turn_v.length() > .01 or at != Vector3.INF or _calm.angle_to(ahead(man, p)) > .01
	if not _turned: _calm = Vector3.ZERO; _turn = Vector2.ZERO; _turn_v = Vector2.ZERO; return
	var y := yaw + _turn.x; var a := low + _turn.y; man.gaze = Vector3(sin(y) * cos(a), -sin(a), cos(y) * cos(a))
	if man.state in [LivingMover.State.ON, LivingMover.State.RISE]:
		var top := (p[B.SHO_L] + p[B.SHO_R]) * .5; man._p[B.HEAD] = top + (p[B.HEAD] - top).rotated(Vector3(cos(yaw), 0, -sin(yaw)), clampf(_turn.y * .35, -.2, .33))
