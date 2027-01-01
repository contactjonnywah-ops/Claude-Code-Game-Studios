class_name LivingSense
extends RefCounted
## Something a LivingMover notices and reacts to: an obstacle, an arrow, fire, water, a lost limb.
## Put one in `mover.senses`. Each frame: `think`, then his own movement unless `leads` says no, then `shape`.

## Before he moves: look, decide, change what he wants, his wounds or his state
func think(_man: LivingMover, _dt: float) -> void: pass


## True while this sense moves him itself (swimming, rolling). Then `move` runs in place of his own movement
func leads(_man: LivingMover) -> bool: return false


## Moves him while `leads`: sets man.at, man.go and the pose he is after, man._p. `firm`: how hard each point is held, 0 to 1
func move(_man: LivingMover, _dt: float, _firm: PackedFloat32Array) -> void: pass


## After he moved, before his body follows: changes the pose he is after, man._p, for instance one arm
func shape(_man: LivingMover, _dt: float, _firm: PackedFloat32Array) -> void: pass


## Can he see that point: in front of his eyes, near enough, and not blinded by a head wound
static func sees(man: LivingMover, where: Vector3, far := 6.0, wide := 1.2) -> bool:
	var eye := man.body.points[LivingBody.HEAD]; var way := where - eye; var ahead := man.parts[LivingBody.Part.HEAD].basis.z
	return way.length() < .3 or way.length() < far * (1.0 - .5 * man.wounds[2]) and ahead.angle_to(way) < wide
