class_name Severed
extends Node3D
## What a blade takes off a man: a head, an arm, a leg, or everything below the belt. The cut is a plane through his body, and the
## shader draws him only on this side of it (src/shaders/figure.gdshader). The same body is drawn once more on the other side, flies off
## and falls by its own weight; what hung on that part, a sword in the hand too, goes with it. He himself falls without it.
## How often, and which part for which blow: `sever` in assets/data/fight.json.

const P := LivingBody.Part
const L := preload("res://addons/living_bodies/living_body.gd")
## For each: the number the shader knows it by, the part that stays and the one that goes, where the cut is and which way the lost part
## lies from there, both as the body is built, how wide the flesh is there, and which parts go with it
const CUTS := {
	"head": { n = 1, stays = P.CHEST, goes = P.HEAD, at = Vector3(0, .595, .0), way = Vector3(0, 1, -.16), wide = .075, with = [P.HEAD] },
	"arm_l": { n = 2, stays = P.ARM_L, goes = P.ARM_L, at = Vector3(.318, .364, 0), way = Vector3(.80, -.60, 0), wide = .066, with = [P.ARM_L, P.FOREARM_L, P.SLEEVE_L, P.HAND_L] },
	"arm_r": { n = 3, stays = P.ARM_R, goes = P.ARM_R, at = Vector3(-.318, .364, 0), way = Vector3(-.80, -.60, 0), wide = .066, with = [P.ARM_R, P.FOREARM_R, P.SLEEVE_R, P.HAND_R] },
	"leg_l": { n = 4, stays = P.THIGH_L, goes = P.THIGH_L, at = Vector3(.118, -.31, .007), way = Vector3(.07, -1, .03), wide = .095, with = [P.THIGH_L, P.SHIN_L, P.FOOT_L] },
	"leg_r": { n = 5, stays = P.THIGH_R, goes = P.THIGH_R, at = Vector3(-.118, -.31, .007), way = Vector3(-.07, -1, .03), wide = .095, with = [P.THIGH_R, P.SHIN_R, P.FOOT_R] },
	"waist": { n = 6, stays = P.CHEST, goes = P.PELVIS, at = Vector3(0, .15, 0), way = Vector3(0, -1, 0), wide = .15, with = [P.PELVIS, P.THIGH_L, P.THIGH_R, P.SHIN_L, P.SHIN_R, P.FOOT_L, P.FOOT_R] },
}
## Where a part turns, as the body is built: the same as J in the shader
const JOINT := { P.CHEST: Vector3.ZERO, P.PELVIS: Vector3.ZERO, P.HEAD: Vector3(0, .71, .02), P.ARM_L: Vector3(.19, .46, 0), P.ARM_R: Vector3(-.19, .46, 0), P.THIGH_L: Vector3(.10, -.03, 0), P.THIGH_R: Vector3(-.10, -.03, 0) }

static var _dice := RandomNumberGenerator.new()
static var _turn := 0

var what: String
var lump: Lump                 ## a head or a limb: stiff, and only its place changes
var legs: LivingBody           ## or his lower half, which gives way at the knees like him
var _fx: Effects
var _mat: ShaderMaterial
var _hangs: Array = []         # what his belt carries: number, part, place seen from it
var _down := false


## Which part this blow takes off, or "" for none. `move`: of the hero's; `late`: cut down in the middle of his own blow; `last`: nobody is left after him
static func choose(how: Dictionary, move: String, heavy: bool, late: bool, last: bool) -> String:
	if Effects.bloody() <= 0.0: return ""
	var from: Array = how.by.get(move, how.by.other)
	if from.is_empty(): return ""
	var chance: float = how.last if last else how.heavy if heavy else how.late if late else how.light
	if _dice.randf() >= chance: return ""
	_turn += 1; return from[_turn % from.size()] # by turns: never the same twice while there is another


## Where the cut is now, in the world, and which way the lost part lies from it, by one of the two sides
static func place(of: String, parts: Array[Transform3D], lost := false) -> Array[Vector3]:
	var c: Dictionary = CUTS[of]; var m: Transform3D = parts[c.goes if lost else c.stays]; var at: Vector3 = c.at; var way: Vector3 = c.way
	return [m * (at - JOINT[c.goes if lost else c.stays]), (m.basis * way).normalized()]


## Cuts it off `man`, who is dead and has a body. `way`: where the blade went; `off`: away from whoever struck
static func take(man: Figure, of: String, way: Vector3, off: Vector3, how: Dictionary) -> Severed:
	var s := Severed.new(); s.what = of; s._fx = man.fx; var c: Dictionary = CUTS[of]; var q := man.body.parts.duplicate(); var size: float = q[c.goes].basis.x.length()
	# what he carried on it is his no longer
	var mine := Vector4i.ZERO; var its := Vector4i(-1, -1, -1, -1); var all := man.body.parts.duplicate()
	for k in man._gear.size():
		all.append(all[man._on[k]] * man._gear[k])
		if man._on[k] in c.with: mine[(18 + k) / 32] |= 1 << ((18 + k) % 32); its[(18 + k) / 32] &= ~(1 << ((18 + k) % 32)); s._hangs.append([18 + k, man._on[k], man._gear[k]])
	all[P.CLOTH] = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	s._mat = man.mat.duplicate(); var flesh: Vector3 = c.at; var normal := (c.way as Vector3).normalized()
	for m: ShaderMaterial in [man.mat, s._mat]:
		var keeps := m == man.mat
		m.set_shader_parameter("limb", c.n); m.set_shader_parameter("keeps", keeps); m.set_shader_parameter("cut_at", Vector4(flesh.x, flesh.y, flesh.z, c.wide * size)); m.set_shader_parameter("cut_way", normal)
		m.set_shader_parameter("cut_on", c.stays if keeps else c.goes); m.set_shader_parameter("ragged", float(how.get("ragged", 0.0))); m.set_shader_parameter("flown", mine if keeps else its)
	s._mat.set_shader_parameter("loose", true); s._mat.set_shader_parameter("lost", true); s._mat.set_shader_parameter("hat", PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]))
	s.top_level = true; man.add_child(s); s.global_transform = Transform3D.IDENTITY
	for shadow in [false, true]:
		var v := MeshInstance3D.new(); v.mesh = man._simple if shadow else man._fine; v.material_override = s._mat; v.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
		v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; s.add_child(v)
	var cut := place(of, q, true); var t: Dictionary = how.throw; var swing := way.normalized()
	if of == "waist": s._halve(man, swing, off, t.waist)
	else:
		var v: Array = t.head if of == "head" else t.arm if of.begins_with("arm") else t.leg
		var speed: Vector3 = swing * v[0] + off * v[1] + Vector3.UP * v[2] + man.body.going() * .5; var spin: Vector3 = Vector3.UP.cross(swing + off * .5).normalized() * v[3] + cut[1] * _dice.randf_range(-3.0, 3.0)
		s.lump = Lump.new(_shape(of, q, cut, man), .045 * size if of == "head" else .04, speed, spin, man.world.height, man._beside)
		s.global_transform = s.lump.at; s._send(all, s.lump.at.affine_inverse())
	_without(man, of, how); return s


# The points that stand for a part that goes: first two side by side, then two along it, so that its turning can be told from them
static func _shape(of: String, q: Array[Transform3D], cut: Array[Vector3], man: Figure) -> PackedVector3Array:
	var n := cut[1]; var x := n.cross(Vector3(.31, .2, .9)).normalized(); var z := x.cross(n)
	if of == "head": var m := cut[0] + n * .17; var r := .075; return [m - x * r, m + x * r, m - n * r, m + n * r, m - z * r, m + z * r]
	var e := 0 if of.ends_with("_l") else 1; var arm := of.begins_with("arm"); var joint: Vector3 = q[(P.FOREARM_L if arm else P.SHIN_L) + e].origin; var end: Vector3 = q[(P.HAND_L if arm else P.FOOT_L) + e].origin
	var o: PackedVector3Array = [cut[0] - x * .04, cut[0] + x * .04, cut[0] - z * .04, joint, cut[0] + z * .04, end + x * .03, end - x * .03]
	if arm and e == 1 and man._point != Vector3.ZERO: o.append(q[P.HAND_R] * man._point)
	elif not arm: o.append(q[P.FOOT_L + e] * L.TOE)
	return o


# He goes on without it: what is not there weighs nothing, touches nothing, and trails behind the stump
static func _without(man: Figure, of: String, how: Dictionary) -> void:
	var b := man.body; var e := 0 if of.ends_with("_l") else 1; b.heft = b.heft.duplicate(); b.resting = false
	var ghost := func(k: int, after: int, before: int) -> void: b.heft[k] = .004; b._heft[k] = .004; b._thick[k] = -1.0; b.gone.append(Vector3i(k, after, before))
	match of:
		"head":
			# the point of it stays where the neck ends, and light
			b.heft[L.HEAD] = .8; b._heft[L.HEAD] = .8; b._thick[L.HEAD] = .03
			if man.hat and man.hat.worn: man.hat.worn = false; man.hat._last = man.hat.points.duplicate(); var t: Array = how.throw.hat; man.hat._v.fill(Vector3(_dice.randf_range(-t[0], t[0]), t[1], _dice.randf_range(-t[0], t[0])))
		"arm_l", "arm_r":
			ghost.call(L.HAN_L + e, L.ELB_L + e, L.SHO_L + e); b._thick[L.ELB_L + e] = .0; b.sore = 0.0
			if e == 1: ghost.call(L.TIP, L.HAN_R, L.SHO_R); man._point = Vector3.ZERO
		"leg_l", "leg_r":
			ghost.call(L.ANK_L + e, L.KNE_L + e, L.HIP_L + e); ghost.call(L.TOE_L + e, L.ANK_L + e, L.HIP_L + e); b._thick[L.KNE_L + e] = .0; b._going = minf(b._going, how.totters)
		"waist":
			for k in 2: ghost.call(L.KNE_L + k, L.HIP_L + k, L.SHO_L + k); ghost.call(L.ANK_L + k, L.KNE_L + k, L.SHO_L + k); ghost.call(L.TOE_L + k, L.ANK_L + k, L.SHO_L + k); b._thick[L.HIP_L + k] = .10; b.heft[L.HIP_L + k] = 4.0; b._heft[L.HIP_L + k] = 4.0
			b._going = 0.0; b.sore = 0.0


# His legs are a body of their own: the same bones, with next to nothing above the belt
func _halve(man: Figure, swing: Vector3, off: Vector3, t: Array) -> void:
	var q := man.body.parts.slice(0, 18); var m: Transform3D = q[P.PELVIS]; var low: Array[Transform3D] = []; low.assign(q); var old := man.body
	for k: Array in [[P.ARM_L, .12, .16], [P.ARM_R, -.12, .16], [P.HEAD, 0.0, .20], [P.FOREARM_L, .13, .15], [P.FOREARM_R, -.13, .15], [P.HAND_L, .14, .14], [P.HAND_R, -.14, .14]]: low[k[0]] = Transform3D(q[k[0]].basis, m * Vector3(k[1], k[2], 0))
	legs = LivingBody.new(low, low, low[P.HAND_R] * Vector3(0, 0, .02), { hold = old._tune.hold, grip = old._tune.grip, wake = old._tune.wake, dying = t[3] }, man.world.height, man._beside)
	legs.heft = legs.heft.duplicate()
	for k: Array in [[L.HEAD, .3], [L.ELB_L, .1], [L.ELB_R, .1], [L.HAN_L, .1], [L.HAN_R, .1], [L.TIP, .02], [L.SHO_L, 3.0], [L.SHO_R, 3.0]]: legs.heft[k[0]] = k[1]; legs._heft[k[0]] = k[1]; legs._thick[k[0]] = .03
	for k in L.COUNT: legs._v[k] = old._v[k]
	legs.die(false); legs.hit(m.origin, off * t[1] * .5 - swing * t[0] * .5)
	# and the rest of him slides off it, the way the blade went
	for k: int in [L.SHO_L, L.SHO_R, L.HEAD, L.ELB_L, L.ELB_R, L.HAN_L, L.HAN_R, L.HIP_L, L.HIP_R]: old._v[k] += swing * t[0] + off * t[1] + Vector3.UP * t[2]
	_draw()


func _draw() -> void:
	var all := legs.parts.duplicate(); all[P.CLOTH] = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO); all.resize(96)
	for h: Array in _hangs: all[h[0]] = all[h[1]] * h[2]
	position = all[P.PELVIS].origin; _send(all, Transform3D(Basis(), -position))


func _send(parts: Array[Transform3D], to: Transform3D) -> void:
	var a := PackedVector4Array(); a.resize(288)
	for q in parts.size():
		var m := to * parts[q]
		for k in 3: a[q * 3 + k] = Vector4(m.basis.x[k], m.basis.y[k], m.basis.z[k], m.origin[k])
	_mat.set_shader_parameter("live", a)


## Whether it lies still
func lies() -> bool: return legs.resting if legs else lump.resting


## Where the blood leaves it, and which way: for Effects.gush
func wound() -> Array:
	if legs: return [legs.parts[P.PELVIS] * Vector3(0, .15, 0), legs.parts[P.PELVIS].basis.y]
	return [lump.at * lump.cut, lump.at.basis * lump.out]


func tick(dt: float) -> void:
	if lies(): return
	if legs: legs.tick(dt); _draw(); return
	lump.tick(dt); global_transform = lump.at
	if lump.landed and not _down: _down = true; _fx.sound("thud", -9.0, 1.3 if what == "head" else 1.1); _fx.blot(lump.at.origin.x, lump.at.origin.z, .22)


## Something stiff that was thrown: points that keep their places among each other
class Lump extends LoosePoints:
	var at: Transform3D        ## where it is; at first only its middle, not turned
	var landed := false
	var cut: Vector3           ## where the wound is, as it sees it itself, and which way that looks
	var out: Vector3
	var _own: Basis
	var _mid: Vector3
	var _age := 0.0

	func _init(p: PackedVector3Array, thick: float, speed: Vector3, spin: Vector3, ground: Callable, wall: Callable) -> void:
		points = p; grip = .9; var mid := Vector3.ZERO
		for v in p: mid += v / p.size()
		for k in p.size(): _heft.append(1.0); _thick.append(thick)
		for a in p.size(): for b in range(a + 1, p.size()): _link(a, b)
		_set_out(ground, wall); at = Transform3D(Basis(), mid); _own = _frame(p); _mid = _own.inverse() * (mid - (p[2] + p[3]) * .5)
		for k in p.size(): _v[k] = speed + spin.cross(p[k] - mid)
		out = (p[2] - p[3]).normalized(); cut = (p[2] if p.size() == 6 else (p[0] + p[1]) * .5) - mid

	static func _frame(p: PackedVector3Array) -> Basis:
		var y := (p[3] - p[2]).normalized(); var x := p[1] - p[0]; x = (x - y * x.dot(y)).normalized(); return Basis(x, y, x.cross(y))

	func tick(dt: float) -> void:
		if resting or dt <= 0.0: return
		_left = minf(_left + dt, .1); _feel()
		while _left >= STEP: _left -= STEP; _step()
		var p := points.duplicate(); var on := _left / STEP
		for k in p.size(): p[k] = _last[k].lerp(points[k], on)
		var f := _frame(p); at = Transform3D(f * _own.inverse(), (p[2] + p[3]) * .5 + f * _mid)

	func _step() -> void:
		var p := points; _last = p.duplicate(); var was := p.duplicate(); _age += STEP
		for k in p.size(): var u := _v[k] * (1.0 - .5 * STEP); u.y -= 9.81 * STEP; p[k] += u * STEP
		_hold(p)
		if _touch(p, was) < p.size(): landed = true
		var fast := 0.0; var drag := exp(-STEP * 2.6) if landed else 1.0
		for k in p.size(): _v[k] = (p[k] - was[k]) / STEP * drag; fast = maxf(fast, _v[k].length_squared())
		_still = _still + STEP if fast < .012 and landed else 0.0
		if _still > .25 or _age > 9.0: resting = true
