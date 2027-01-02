class_name Gait
extends RefCounted
## How he walks, trots and runs, worked out from how people do it: a foot that is down stays where it is while he goes over it,
## he sinks and rises with every step, hips and shoulders turn against each other, and the free arm swings against its leg.
## The sword is carried low with its point ahead of him. With the sword away his left hand lies on the scabbard.

const PICTURES := 32            ## for one left and one right step; the left heel comes down at the first, the right one in the middle
const ROLL := Vector3(0, -.11, .11)  ## from the ankle to the ball of the foot, over which it rolls
const HEEL := Vector3(0, -.11, -.05) ## and to the heel
const BONE := .43               ## metres from hip to knee, and from knee to ankle
const ARM := .29                ## from shoulder to elbow, and from elbow to hand
## pace: metres a second it is made for; time: seconds for both steps; down: share of that a foot is on the ground; ahead: metres the ankle is
## before the hip when it comes down; low: height of the hips; bob: how much they rise and sink; sway, turn, lean: of the trunk (metres, degrees);
## lift: height of the ankle on its way at four moments; heel: degrees the toes are up as it comes down; push: degrees the heel is up as it leaves;
## swing: degrees of the free arm; bend: of its elbow, behind and before him
const PACES := {
	"walk": { pace = 1.75, time = .98, down = .60, ahead = .36, low = .925, bob = .020, sway = .022, turn = 6.0, lean = 3.0, lift = [[.18, .27], [.55, .165], [.85, .15]], heel = 20.0, push = 52.0, swing = 23.0, bend = [14.0, 32.0] },
	"jog": { pace = 3.3, time = .74, down = .37, ahead = .27, low = .915, bob = .034, sway = .012, turn = 7.0, lean = 9.0, lift = [[.32, .46], [.68, .30], [.90, .17]], heel = 8.0, push = 58.0, swing = 30.0, bend = [62.0, 88.0] },
	"run": { pace = 5.5, time = .66, down = .28, ahead = .33, low = .905, bob = .036, sway = .008, turn = 9.0, lean = 15.0, lift = [[.34, .60], [.68, .42], [.90, .20]], heel = 4.0, push = 62.0, swing = 44.0, bend = [74.0, 104.0] },
}
const P := LivingBody.Part
## Parts of his limbs (the left one of each) and the point each starts at
const HANGS := [[P.THIGH_L, LivingBody.HIP_L], [P.SHIN_L, LivingBody.KNE_L], [P.FOOT_L, LivingBody.ANK_L], [P.ARM_L, LivingBody.SHO_L], [P.FOREARM_L, LivingBody.ELB_L], [P.SLEEVE_L, LivingBody.ELB_L], [P.HAND_L, LivingBody.HAN_L]]


## Adds `walk`, `jog` and `run` to what MadeMoves.with gives, once with the sword in his hand (from the movement `drawn`) and once
## with it away (`walk_calm` and so on, from `away`; that pose comes back as `rest`, and `on` says what each thing hangs on) and once without any (`walk_bare`, and `bare` standing; `held`, `holds` and `blade` are the same for the one with the sword drawn). `hung`: which carried things hang on which part, as in Figure.HUNG
static func add(made: Dictionary, drawn: String, away: String, hung: Array) -> Dictionary:
	var info: Dictionary = made.info; var old: Image = (made.moves as Texture2D).get_image(); var to := old.get_height()
	var im := Image.create_empty(old.get_width(), to + PACES.size() * 3 * (PICTURES + 1) + int(info.clips[away][1]), false, old.get_format()); im.blit_rect(old, Rect2i(Vector2i.ZERO, old.get_size()), Vector2i.ZERO)
	var rest: Array[Transform3D] = []; var held: Array[Transform3D] = []; var blade := Vector3.ZERO
	for kind: String in ["", "_calm", "_bare"]:
		var calm := kind != ""; var from: String = away if calm else drawn; var row := int(info.clips[from][0]); var base: Array[Transform3D] = []
		for q in int(info.slots): base.append(_read(old, row, q))
		if calm: rest = base
		else: held = base
		var tip := Vector3.ZERO; var hilt := Vector3.ZERO; var hand := base[P.HAND_R].affine_inverse()
		if not calm: var b: Array = info.blade[from][0]; hilt = hand * Vector3(b[0], b[1], b[2]); tip = hand * Vector3(b[3], b[4], b[5]); blade = tip - hilt
		var on := _hangs(base, hung)
		for n: String in PACES:
			var flex: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]; var points := []
			for r in PICTURES + 1:
				var now := pose(PACES[n], float(r % PICTURES) / PICTURES, base, calm, flex, tip - hilt, false, 1.0, kind == "_bare")
				for q in base.size():
					if q == P.CLOTH: _write(im, to + r, q, _wind(PACES[n], float(r) / PICTURES))
					else: _write(im, to + r, q, now[q] if q < P.CLOTH else now[on[q]] * base[on[q]].affine_inverse() * base[q])
				if not calm: var h := now[P.HAND_R] * hilt; var t := now[P.HAND_R] * tip; points.append([h.x, h.y, h.z, t.x, t.y, t.z])
			var name := n + kind; info.clips[name] = [to, PICTURES + 1, [[0, 0]], PICTURES]; to += PICTURES + 1
			if points: info.blade[name] = points
	# and how he stands with nothing in his belt: both arms hang
	var c: Array = info.clips[away]; info.clips["bare"] = [to] + c.slice(1)
	for r in int(c[1]):
		im.blit_rect(old, Rect2i(0, int(c[0]) + r, old.get_width(), 1), Vector2i(0, to + r)); var base: Array[Transform3D] = []
		for q in P.CLOTH + 1: base.append(_read(old, int(c[0]) + r, q))
		var p := LivingBody.outline(base, Vector3.ZERO); var flat: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]; var was := LivingBody.limbs(p, flat.duplicate()); var ribs := base[P.CHEST].basis.orthonormalized()
		for e in 2: var out := 1.0 - 2.0 * e; p[LivingBody.ELB_L + e] = p[LivingBody.SHO_L + e] + ribs * Vector3(out * .28, -1, -.10).normalized() * ARM; p[LivingBody.HAN_L + e] = p[LivingBody.ELB_L + e] + ribs * Vector3(out * .06, -1, .24).normalized() * ARM
		var plain := LivingBody.limbs(p, flat)
		for q: Array in HANGS.slice(3): for e in 2: _write(im, to + r, q[0] + e, Transform3D(plain[q[0] + e] * ((was[q[0] + e] as Basis).inverse() * base[q[0] + e].basis if q[0] != P.HAND_L else Basis()), p[q[1] + e]))
	return { info = info, moves = ImageTexture.create_from_image(im), rest = rest, on = _hangs(rest, hung), held = held, holds = _hangs(held, hung), blade = blade }


## The same for somebody who comes with his weapon up: `go_walk` and `go_jog`, out of his stance `drawn`. He holds the weapon in front of
## him as he does standing; `free`: from a jog on he carries it in his right hand alone and the other arm swings. Gives back too
## the stance as `rest` and how much longer his legs are than BONE as `size`
static func armed(info_: Dictionary, moves: Texture2D, drawn: String, hung: Array, free: bool) -> Dictionary:
	var info := info_.duplicate(); info.clips = info_.clips.duplicate(); info.blade = info_.blade.duplicate(); var old := moves.get_image(); var to := old.get_height(); var row := int(info.clips[drawn][0])
	var im := Image.create_empty(old.get_width(), to + 2 * (PICTURES + 1), false, old.get_format()); im.blit_rect(old, Rect2i(Vector2i.ZERO, old.get_size()), Vector2i.ZERO)
	var base: Array[Transform3D] = []
	for q in int(info.slots): base.append(_read(old, row, q))
	var on := _hangs(base, hung, P.HAND_R); var size := base[P.THIGH_L].origin.distance_to(base[P.SHIN_L].origin) / BONE; var hand := base[P.HAND_R].affine_inverse(); var line: Array = info.blade.get(drawn, []); var b: Array = line[0] if line else []
	var hilt := hand * Vector3(b[0], b[1], b[2]) if b else Vector3.ZERO; var tip := hand * Vector3(b[3], b[4], b[5]) if b else Vector3.ZERO; var back: Array[Transform3D] = []
	for q in base.size(): back.append(Transform3D() if q == P.CLOTH else base[q].affine_inverse())
	for n: String in ["walk", "jog"]:
		var flex: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]; var points := []
		for r in PICTURES + 1:
			var now := pose(PACES[n], float(r % PICTURES) / PICTURES, base, false, flex, tip - hilt, not (free and n != "walk"), size)
			for q in base.size():
				if q == P.CLOTH: _write(im, to + r, q, _wind(PACES[n], float(r) / PICTURES))
				else: _write(im, to + r, q, now[q] if q < P.CLOTH else now[on[q]] * back[on[q]] * base[q])
			if b: var h := now[P.HAND_R] * hilt; var t := now[P.HAND_R] * tip; points.append([h.x, h.y, h.z, t.x, t.y, t.z])
		info.clips["go_" + n] = [to, PICTURES + 1, [[0, 0]], PICTURES]; to += PICTURES + 1
		if points: info.blade["go_" + n] = points
	return { info = info, moves = ImageTexture.create_from_image(im), rest = base, size = size, on = on, blade = tip - hilt }


## Which pace belongs to a speed. `now`: the one he goes at; he keeps it a little longer, so as not to change to and fro
static func pace(speed: float, now := "") -> String:
	return "walk" if speed < (2.5 if now == "walk" else 2.2) else "jog" if speed < (4.1 if now == "run" else 4.5) else "run"


## How fast its pictures have to run so that no foot slides, when he goes at `speed`. His steps grow with it, and not only their number
static func rate(n: String, speed: float) -> float:
	var g: Dictionary = PACES[n]; return PICTURES / Figure.FPS / g.time * speed / g.pace


## All seventeen parts of him at `u`, 0 to 1, of the two steps. `held`: both arms stay with his chest as in `base`, and he half turned as there; `size`: of his legs
static func pose(g: Dictionary, u: float, base: Array[Transform3D], calm: bool, flex: Array[Vector3], blade: Vector3, held := false, size := 1.0, bare := false) -> Array[Transform3D]:
	var o: Array[Transform3D] = base.slice(0, P.CLOTH + 1); var bone := BONE * size; var mid: float = g.down * .5; var c := cos(TAU * u); var hang := _stiff(base[P.PELVIS]).affine_inverse(); var ribs := _stiff(base[P.CHEST]).affine_inverse()
	# walking he is lowest with both feet down, running when he comes down on one
	var low: float = (g.down - .5) * .5 if g.down > .5 else mid; var home := Vector3(g.sway * cos(TAU * (u - mid)), g.low - g.bob * cos(2.0 * TAU * (u - low)), 0) * size
	var turn := deg_to_rad(g.turn); var lean := deg_to_rad(g.lean)
	var hips := Basis(Vector3.UP, -turn * c) * Basis(Vector3.RIGHT, lean * .45) * Basis(Vector3.BACK, .05 * cos(TAU * (u - mid)))
	var chest := Basis(Vector3.UP, turn * .9 * c) * Basis(Vector3.RIGHT, lean + .02 * cos(2.0 * TAU * (u - low))) * Basis(Vector3.BACK, -.03 * cos(TAU * (u - mid)))
	if held:
		# what both hands hold stays pointed at the other man: his shoulders hardly turn, and his hips go half the way with them
		var aside := base[P.CHEST].basis.orthonormalized(); var way := atan2(aside.z.x, aside.z.z)
		chest = Basis(Vector3.UP, turn * .35 * c) * Basis(Vector3.RIGHT, lean * .6 + .02 * cos(2.0 * TAU * (u - low))) * aside; hips = Basis(Vector3.UP, way * .5) * hips
	o[P.PELVIS] = Transform3D(hips, home); o[P.CHEST] = Transform3D(chest, home)
	o[P.HEAD] = Transform3D(Basis(Vector3.RIGHT, lean * .35 + .03), home + chest * (ribs * base[P.HEAD].origin))
	var p := PackedVector3Array(); p.resize(LivingBody.COUNT); p[LivingBody.HEAD] = o[P.HEAD].origin
	for e in 2:
		var out := 1.0 - 2.0 * e; var v := fposmod(u + .5 * e, 1.0)
		# legs
		var hip := home + hips * (hang * base[P.THIGH_L + e].origin); var foot := step(g, v); var ankle := Vector3(out * .085 * (1.0 if g.pace < 3.0 else .7) * size + home.x * .3, foot[0].y * size, foot[0].z * size)
		ankle = hip + (ankle - hip).limit_length(bone * 1.992)
		p[LivingBody.HIP_L + e] = hip; p[LivingBody.ANK_L + e] = ankle; p[LivingBody.KNE_L + e] = _bend(hip, ankle, bone, Vector3(out * .12, 0, 1))
		p[LivingBody.TOE_L + e] = ankle + Basis(Vector3.UP, out * .10) * Basis(Vector3.RIGHT, foot[1]) * LivingBody.TOE
		# arms, as the chest sees them
		var sho: Vector3 = ribs * base[P.ARM_L + e].origin; var elbow: Vector3; var hand: Vector3; var back := cos(TAU * v)
		if held: elbow = ribs * base[P.FOREARM_L + e].origin; hand = ribs * base[P.HAND_L + e].origin
		elif calm and e == 0 and not bare:
			# on the scabbard, which goes with the hips
			hand = chest.inverse() * (hips * (hang * base[P.HAND_L].origin)); elbow = _bend(sho, hand, ARM, (ribs * base[P.FOREARM_L].origin - sho) - (ribs * base[P.HAND_L].origin - sho) * .5)
		elif calm or e == 0:
			# it goes back while its leg comes forward; down and a little away from him
			var k := deg_to_rad(-g.swing * back + (4.0 if g.pace < 3.0 else -6.0)); var bend := deg_to_rad(lerpf(g.bend[0], g.bend[1], .5 - .5 * back))
			var upper := Basis(Vector3.BACK, out * .20) * Basis(Vector3.RIGHT, -k - lean * .7) * Vector3.DOWN; elbow = sho + upper * ARM
			hand = elbow + Basis(Vector3.BACK, out * (.10 - .30 * smoothstep(40.0, 90.0, g.bend[1]))) * Basis(Vector3.RIGHT, -k - bend - lean * .7) * Vector3.DOWN * ARM
		else:
			# the sword hand keeps quiet: it gives a little with every step
			var near := smoothstep(2.0, 5.0, g.pace); hand = (ribs * base[P.HAND_R].origin).lerp(Vector3(-.30, .10, .19), near) + Vector3(0, .010 * cos(2.0 * TAU * (u - low)), -(.030 + .035 * near) * back)
			elbow = _bend(sho, hand, ARM, Vector3(-.55, -.25, -.8))
		p[LivingBody.SHO_L + e] = home + chest * sho; p[LivingBody.ELB_L + e] = home + chest * elbow; p[LivingBody.HAN_L + e] = home + chest * hand
	var was := LivingBody.limbs(LivingBody.outline(base, Vector3.ZERO), [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO] as Array[Vector3]); var plain := LivingBody.limbs(p, flex)
	for q: int in plain: o[q].basis = plain[q] * (was[q] as Basis).inverse() * base[q].basis.orthonormalized()
	# an arm that is only carried along is not worked out anew
	if held: for k: int in [P.ARM_L, P.FOREARM_L, P.SLEEVE_L, P.HAND_L]: for e in 2: o[k + e].basis = chest * ribs.basis * base[k + e].basis.orthonormalized()
	for q: Array in HANGS:
		for e in 2: o[q[0] + e].origin = p[q[1] + e]
	for e in 2: o[P.FOOT_L + e].basis = plain[P.FOOT_L + e]
	if held: return _sized(o, base)
	# a hand that swings hangs loose from its wrist, and is not held as it was when he stood
	for loose: int in [P.HAND_L, P.HAND_R] if bare else [P.HAND_R if calm else P.HAND_L]: o[loose].basis = Basis((o[loose].basis.orthonormalized().get_rotation_quaternion()).slerp((plain[loose] as Basis).get_rotation_quaternion(), .85))
	if not calm:
		# the point stays ahead of him, low when he walks and nearly level when he runs
		var is_ := (o[P.HAND_R].basis * blade).normalized(); var goal := Vector3(-.16, lerpf(-.50, -.16, smoothstep(1.7, 5.0, g.pace)) + .03 * cos(2.0 * TAU * (u - low)), .85).normalized()
		o[P.HAND_R].basis = Basis(Quaternion(is_, goal)) * o[P.HAND_R].basis
	return _sized(o, base)


# Somebody big has big parts
static func _sized(o: Array[Transform3D], base: Array[Transform3D]) -> Array[Transform3D]:
	for q in P.CLOTH: o[q].basis = o[q].basis.orthonormalized().scaled_local(base[q].basis.get_scale())
	return o


static func _stiff(m: Transform3D) -> Transform3D:
	return Transform3D(m.basis.orthonormalized(), m.origin)


## Where the ankle is, seen from under his hips, and how far the toes point down, at `v` of its own two steps (0: it comes down)
static func step(g: Dictionary, v: float) -> Array:
	var way: float = g.pace * g.time; var ball: float = g.ahead + ROLL.z + .03
	if v < g.down: return _down(g, v / g.down, ball - way * v)
	var k: float = (v - g.down) / (1.0 - g.down); var a := _down(g, 1.0, ball - way * g.down); var b := _down(g, 0.0, ball); var span: float = g.time * (1.0 - g.down)
	# it leaves as fast as the ground goes by, and is on its way back again before it touches
	var z := _curve(a[0].z, b[0].z, -g.pace * span * .55, -g.pace * span * .55, k); var high: Array = [[0.0, a[0].y]] + g.lift + [[1.0, b[0].y]]; var y := 0.0
	for q in high.size() - 1:
		if k <= high[q + 1][0] or q == high.size() - 2:
			var l: float = high[q + 1][0] - high[q][0]; y = _curve(high[q][1], high[q + 1][1], _slope(high, q) * l, _slope(high, q + 1) * l, (k - high[q][0]) / l); break
	return [Vector3(0, y, z), lerpf(a[1], b[1], smoothstep(.10, .92, k))]


# A foot on the ground, `k` of the way from coming down to leaving; `ball`: how far before him its ball is
static func _down(g: Dictionary, k: float, ball: float) -> Array:
	var up := deg_to_rad(g.heel) * (1.0 - smoothstep(0.0, .22, k)); var off := deg_to_rad(g.push) * pow(smoothstep(.48, 1.08, k) / smoothstep(.48, 1.08, 1.0), 1.3)
	if off > 0.0: return [Vector3(0, 0, ball) - Basis(Vector3.RIGHT, off) * ROLL, off]
	return [Vector3(0, 0, ball - ROLL.z + HEEL.z) - Basis(Vector3.RIGHT, -up) * HEEL, -up]


static func _slope(high: Array, q: int) -> float:
	if q == 0: return (high[1][1] - high[0][1]) / (high[1][0] - high[0][0]) * 1.2
	if q == high.size() - 1: return (high[q][1] - high[q - 1][1]) / (high[q][0] - high[q - 1][0]) * .6
	return (high[q + 1][1] - high[q - 1][1]) / (high[q + 1][0] - high[q - 1][0])


static func _curve(a: float, b: float, da: float, db: float, k: float) -> float:
	return a * (1.0 + 2.0 * k) * (1.0 - k) * (1.0 - k) + da * k * (1.0 - k) * (1.0 - k) + b * k * k * (3.0 - 2.0 * k) + db * k * k * (k - 1.0)


# The joint between two bones of the same length, bent towards `to`
static func _bend(a: Vector3, b: Vector3, bone: float, to: Vector3) -> Vector3:
	var d := b - a; var l := minf(d.length(), bone * 1.999); var n := d.normalized(); return a + n * l * .5 + (to - n * to.dot(n)).normalized() * sqrt(bone * bone - l * l * .25)


# The same rule as Figure._embody: what hangs on him, and the rest is the sword, in his hand or in his belt
static func _hangs(base: Array[Transform3D], hung: Array, sword := -1) -> Dictionary:
	var on := {}
	for q in range(P.CLOTH + 1, base.size()):
		for h: Array in hung: if q >= h[0] and q <= h[1]: on[q] = h[2]
		if on.has(q): continue
		if sword < 0: sword = P.HAND_R if base[q].origin.distance_to(base[P.HAND_R].origin) < .2 else P.PELVIS
		on[q] = sword
	return on


# Robe and sleeves trail behind him and flap with his steps
static func _wind(g: Dictionary, u: float) -> Transform3D:
	var much: float = g.pace / 5.5; var o := Basis(); o.x = Vector3.ZERO; o.y = Vector3.ZERO; o.z = Vector3(.02 * sin(TAU * u), .025 * much * cos(2.0 * TAU * u), -.28 * much - .03 * much * sin(2.0 * TAU * u))
	return Transform3D(o, Vector3.ZERO)


static func _read(im: Image, row: int, q: int) -> Transform3D:
	var a := im.get_pixel(q * 3, row); var b := im.get_pixel(q * 3 + 1, row); var c := im.get_pixel(q * 3 + 2, row)
	return Transform3D(Basis(Vector3(a.r, b.r, c.r), Vector3(a.g, b.g, c.g), Vector3(a.b, b.b, c.b)), Vector3(a.a, b.a, c.a))


static func _write(im: Image, row: int, q: int, m: Transform3D) -> void:
	for k in 3: im.set_pixel(q * 3 + k, row, Color(m.basis.x[k], m.basis.y[k], m.basis.z[k], m.origin[k]))
