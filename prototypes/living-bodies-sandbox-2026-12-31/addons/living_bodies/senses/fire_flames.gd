class_name LivingFlames
extends RefCounted
## Fire on a body and around it. Each of his 18 parts has `heat` and `burn`, 0 to 1. What burns heats what is near it,
## upwards more than down; hot enough, that catches too. Pats, the ground and water take the fire away; left alone it
## grows. It knows nothing about what he does about it: that is LivingFire.

const B := preload("res://addons/living_bodies/living_body.gd")
const P := B.Part
## Each part: from, to (points of him; -1 middle of the shoulders, -2 of the hips, -3 of the knees), how thick, how far along
const WHERE: Array = [[-2, -1, .125, .12], [-2, -1, .13, .72], [B.HEAD, B.HEAD, .12, 0.0], [B.SHO_L, B.ELB_L, .05, .5], [B.SHO_R, B.ELB_R, .05, .5], [B.ELB_L, B.HAN_L, .045, .35], [B.ELB_R, B.HAN_R, .045, .35], [B.HIP_L, B.KNE_L, .075, .55], [B.HIP_R, B.KNE_R, .075, .55], [B.KNE_L, B.ANK_L, .055, .5], [B.KNE_R, B.ANK_R, .055, .5], [B.ELB_L, B.HAN_L, .055, .7], [B.ELB_R, B.HAN_R, .055, .7], [B.ELB_L, B.HAN_L, .04, 1.25], [B.ELB_R, B.HAN_R, .04, 1.25], [B.ANK_L, B.TOE_L, .05, .5], [B.ANK_R, B.TOE_R, .05, .5], [-2, -3, .13, .25]]
## Which of LivingMover.WOUNDS a part belongs to
const WOUND: Array[int] = [3, 3, 2, 0, 1, 0, 1, 4, 5, 4, 5, 0, 1, 0, 1, 4, 5, 3]
const LEAST := .04                      ## a smaller flame goes out
const GROWS := .45                      ## a second
const SPREADS := .75                    ## heat a second from what burns fully to what touches it
const UP := 1.6                         ## and how much more of it goes straight up
const COOLS := .16
const PAT := .06                        ## a hard blow (3 m/s) with the flat hand takes this much, a timid one next to nothing
const SMOTHERS := 2.4                   ## a second, pressed on the ground
const GASPS := 2.0                      ## seconds until a flame that was smothered grows again
const DROWNS := 9.0
const HARMS := .075                     ## what burning fully for a second does to him
const PAINS := 1.7                      ## kW/m2 bare skin bears for long; at 2.5 it hurts within half a minute

var heat := PackedFloat32Array()
var burn := PackedFloat32Array()        ## how much each part burns
var harm := PackedFloat32Array()        ## what the fire has done to it so far
var side: Array[Vector3] = []           ## where on the part it burns, as the part sees it
## Fires in the world and what looks like one: { at, size (metres), warm, glow, flicker, smoke (0 to 1), skin (how far
## a hot thing reaches that is no fire, metres) }. What is left out is 0; see fire()
var sources: Array[Dictionary] = []
## water(x, z): how high its surface is there; not set: none anywhere
var water := Callable()
var middle := PackedVector3Array()      ## of each part, in the world
var pressed := PackedFloat32Array()     ## 1: that part lies on the ground
var _dull := PackedFloat32Array()        # 1: smothered just now, 0: has all the air it wants


func _init() -> void:
	for a in [heat, burn, harm, pressed, _dull]: a.resize(18); a.fill(0.0)
	middle.resize(18); side.resize(18); side.fill(Vector3.BACK)


## A real fire, to put in `sources`
static func fire(at: Vector3, size := .4) -> Dictionary: return { at = at, size = size, warm = 1.0, glow = .9, flicker = .8, smoke = .7 }


## Sets a part alight on the side that looks to `from` (a direction in the world; ZERO: its front)
func light(man: LivingMover, part: int, much := .15, from := Vector3.ZERO) -> void:
	burn[part] = maxf(burn[part], much); heat[part] = 1.0; side[part] = man.parts[part].basis.inverse() * from.normalized() if from else Vector3.BACK


func total() -> float:
	var o := 0.0
	for q in burn: o += q
	return o


## How many parts burn more than `much`
func count(much := LEAST) -> int:
	var o := 0
	for q in burn: o += int(q > much)
	return o


## kW/m2 at a place, from every fire around
func warmth(at: Vector3) -> float:
	var o := 0.0
	for s in sources: o += from_(s, at)
	return o


static func from_(s: Dictionary, at: Vector3) -> float:
	var size: float = s.get("size", .3); var d := at - (s.at as Vector3); d.y = maxf(0.0, absf(d.y - size) - size); return 7.5 * float(s.get("warm", 0.0)) * size * size / maxf(d.length_squared(), size * size * .4)


## The way out of the part where it burns, in the world, and the place on it
func out(man: LivingMover, part: int) -> Vector3:
	var l := line(man.body.points, part); var d := (l[1] - l[0]).normalized() if part != P.HEAD else Vector3.ZERO; var n := man.parts[part].basis * side[part]; n -= d * n.dot(d)
	return n.normalized() if n.length_squared() > 1e-4 else man.parts[part].basis.z


func spot(man: LivingMover, part: int) -> Vector3: return middle[part] + out(man, part) * float(WHERE[part][2]) * man._size


static func line(p: PackedVector3Array, part: int) -> Array[Vector3]:
	var o: Array[Vector3] = []
	for k in 2:
		var q: int = WHERE[part][k]; o.append(p[q] if q >= 0 else (p[B.SHO_L] + p[B.SHO_R]) * .5 if q == -1 else (p[B.HIP_L] + p[B.HIP_R]) * .5 if q == -2 else (p[B.KNE_L] + p[B.KNE_R]) * .5)
	return o


## Goes on by `dt` seconds
func tick(man: LivingMover, dt: float) -> void:
	# cold, dry and far from any fire there is nothing to work out
	if not _near(man): return
	var p := man.body.points; var any := false; var fan := 1.0 + .25 * clampf(man.go.length() - 1.5, 0.0, 1.5)
	for q in 18:
		var l := line(p, q); middle[q] = l[0].lerp(l[1], WHERE[q][3]); any = any or burn[q] > 0.0
		if q == P.HEAD: middle[q] += man.parts[q].basis.y * .05 * man._size
	var hot := PackedFloat32Array(); hot.resize(18)
	for s in sources:
		var size: float = s.get("size", .3); var warm: float = s.get("warm", 0.0)
		if warm <= 0.0 or (s.at as Vector3).distance_to(man.at) > 2.5 + size * 4.0: continue
		for q in 18:
			var d := middle[q] - (s.at as Vector3); var high := d.y; d.y = 0.0
			# in the flames; beside them it only gets warm
			if high > -.1 and high < size * 2.6 and d.length() < size * .55 * (1.0 - .25 * high / size) + float(WHERE[q][2]): hot[q] += 1.5 * warm; _towards(man, q, -d)
			elif heat[q] < .5: hot[q] += from_(s, middle[q]) * .03
	if any:
		for i in 18:
			if burn[i] <= 0.0: continue
			for j in 18:
				if i == j: continue
				var d := middle[j] - middle[i]; var far := d.length(); if far > .55 * man._size: continue
				var much := burn[i] * SPREADS * exp(-pow(far / (.24 * man._size), 2.0)) * (1.0 + UP * clampf(d.y / .25, -.5, 1.0)); hot[j] += much * (.4 if j == P.HAND_L or j == P.HAND_R else 1.0)
				if much > .05 and burn[j] <= 0.0: side[j] = side[j].lerp(man.parts[j].basis.inverse() * (man.parts[i].basis * side[i]), minf(1.0, much * dt * 4.0))
	for q in 18:
		var y := middle[q].y; var wet: bool = water.is_valid() and y < float(water.call(middle[q].x, middle[q].z)); var thick: float = float(WHERE[q][2]) * man._size
		# loose cloth hangs down from his trunk
		pressed[q] = clampf(1.0 - (y - thick - man._y(middle[q]) - .03) / (.12 if q in [P.CHEST, P.PELVIS, P.CLOTH] else .06), 0.0, 1.0)
		if wet: heat[q] = -.6; burn[q] = maxf(0.0, burn[q] - DROWNS * dt)
		heat[q] = heat[q] + (hot[q] - COOLS * heat[q]) * dt
		if burn[q] > 0.0:
			_dull[q] = maxf(pressed[q], _dull[q] - dt / GASPS); burn[q] += GROWS * fan * burn[q] * (1.0 - burn[q]) * (1.0 - _dull[q]) * dt
			if pressed[q] > 0.0: burn[q] -= SMOTHERS * pressed[q] * maxf(0.0 if q in [P.FOOT_L, P.FOOT_R] else .05 if q in [P.CHEST, P.PELVIS, P.HEAD, P.CLOTH] else .35, -out(man, q).y) * dt
			harm[q] = minf(1.0, harm[q] + HARMS * burn[q] * dt)
			if burn[q] < LEAST: burn[q] = 0.0; heat[q] = minf(heat[q], .35)
		elif heat[q] > 1.0 and not wet: burn[q] = .08


func _near(man: LivingMover) -> bool:
	for q in 18: if burn[q] > 0.0 or absf(heat[q]) > .005 or middle[q] == Vector3.ZERO: return true
	if water.is_valid() and man.at.y < float(water.call(man.at.x, man.at.z)): return true
	for s in sources: if (s.at as Vector3).distance_to(man.at) < 4.0 + float(s.get("size", .3)) * 4.0: return true
	return false


func _towards(man: LivingMover, q: int, d: Vector3) -> void: if burn[q] <= 0.0 and d.length() > .02: side[q] = man.parts[q].basis.inverse() * d.normalized()


## A flat hand came down on it at `speed` metres a second. Gives back what it took
func pat(part: int, speed: float) -> float:
	var was := burn[part]; burn[part] = maxf(0.0, was - PAT * clampf(pow(speed / 3.0, 1.5), .05, 1.4))
	if burn[part] < LEAST: burn[part] = 0.0
	heat[part] = minf(heat[part], .5); return was - burn[part]


## How badly each of LivingMover.WOUNDS is hurt by it
func wounds() -> PackedFloat32Array:
	var o := PackedFloat32Array([0, 0, 0, 0, 0, 0])
	for q in 18: o[WOUND[q]] = maxf(o[WOUND[q]], harm[q] * 1.4)
	for q in 6: o[q] = clampf(o[q], 0.0, 1.0) if o[q] > .08 else 0.0
	return o
