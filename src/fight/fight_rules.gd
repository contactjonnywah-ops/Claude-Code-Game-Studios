class_name FightRules
extends RefCounted
## The rules of a sword fight as plain sums: no scene, no clock, no chance. All numbers come from
## assets/data/fight.json, which carries over what was tuned in the browser version.

enum Answer { MISSED, PARRIED, PERFECT, BLOCKED, HIT }

const RING := .75          ## seconds the ring round a blow takes to close
const FILE := "res://assets/data/fight.json"

var data: Dictionary
var mode := "normal"


func _init(from: Dictionary = {}) -> void:
	data = from if from else JSON.parse_string(FileAccess.get_file_as_string(FILE))


## Seconds from the start of one of the hero's moves until the blade arrives
func contact(move: String) -> float:
	var m: Dictionary = data.hero[move]
	return (m.a + m.b * .5) / data.swing_speed


## Seconds after which the next cut may follow
func follow(move: String) -> float:
	var m: Dictionary = data.hero[move]
	return (m.a + m.b + m.c * .30) / data.swing_speed


## Seconds a move of the hero lasts
func length(move: String) -> float:
	var m: Dictionary = data.hero[move]
	return (m.a + m.b + m.c) / data.swing_speed


## The same two for the enemy
func foe_contact(cut: String) -> float:
	return (data.foe[cut].a + data.foe[cut].b * .3) / data.foe_speed


func foe_length(cut: String) -> float:
	var m: Dictionary = data.foe[cut]
	return (m.a + m.b + m.c) / data.foe_speed


## Whether something `away` metres off, `angle` radians from where he faces, is inside a move
func reaches(move: String, away: float, angle: float) -> bool:
	var m: Dictionary = data.hero[move]
	return away <= m.reach + .25 and absf(angle) <= m.arc * .5 + .35


## What becomes of the enemy's cut. `guard`: seconds since the block was raised, below zero without one.
## `dodge`: seconds since a step began, below zero without one. `front`: he faces the cut.
func answer(cut: String, away: float, guard: float, dodge: float, front: bool, stamina: float) -> Answer:
	var m: Dictionary = data.foe[cut]
	var wide: float = data.modes[mode].time
	if away > m.far or dodge >= 0.0 and dodge < data.dodge_safe * maxf(1.0, wide):
		return Answer.MISSED
	if guard < 0.0 or not front:
		return Answer.HIT
	if m.parry and guard < data.perfect_time * wide:
		return Answer.PERFECT
	if m.parry and guard < data.parry_time * wide:
		return Answer.PARRIED
	return Answer.BLOCKED if m.parry and stamina > 0.0 else Answer.HIT


## How far the closing ring still is from the circle: 1 when it appears, 0 when the blade arrives.
## Below zero there is none: too early, too late, or the mode does not show it.
func ring(cut: String, t: float) -> float:
	var due := (foe_contact(cut) - t) / RING
	return due if data.modes[mode].ring and due >= 0.0 and due <= 1.0 else -1.0


## Next in the chain of light cuts
func after(move: String) -> String:
	return { "l1": "l2", "l2": "l3", "l3": "l4" }.get(move, "l1")


## The sword held against a waiting man is let go `off` seconds after the silent fourth stroke
func on_the_fourth(off: float) -> bool:
	return off >= -data.early * data.modes[mode].time and off <= data.late
