# The best reactions, for any human figure

What came out of the training room: how a body stands, walks, runs, jumps, trips, is pushed, falls and gets up, and how each wound changes that, upright, sitting and crawling. Pictures: `production/qa/evidence/training-room/`.

There are three ways to use it.

| File | For | How |
|---|---|---|
| `living_rig.gd` | A figure that shall react to the ground, pushes and wounds by itself | `LivingRig.new(skeleton, ground, wall)`, see below |
| `reactions.res` | A figure that only needs animations | 67 ready-made animations for Godot's humanoid bone names |
| `reactions.json` | Other programs, other engines | The learned numbers. What each one does: `training/README.md` |

## A figure that moves by itself

```gdscript
var rig := LivingRig.new(skeleton, ground, wall)   # ground(x, z): height; wall(x, z): metres to the next wall
rig.mover.want = Vector3(0, 0, 1.3)                # where to, metres a second
rig.mover.wounds[4] = 1.0                          # 0 left arm, 1 right arm, 2 head, 3 torso, 4 left leg, 5 right leg; 0 to 1
rig.mover.push(where, push)                        # metres a second
rig.mover.jump(); rig.mover.take(LivingMover.Posture.CRAWLING)
rig.tick(delta)
```

The skeleton's rest must stand upright, look along +Z and hold its arms out. Names from Godot, Mixamo and Meshy are found by themselves; `rig.missing` tells what was not. Tried on Godot's standard skeleton, Isaku and the ronin. Legs, arms and trunk are measured, so a child takes shorter and quicker steps than a tall man.

## Animations only

Import the figure with Skeleton3D > Retarget > Bone Map (SkeletonProfileHumanoid), add `reactions.res` to its AnimationPlayer. Loops stay on the spot and say in the metadata `speed` how fast the figure must be moved; everything else carries its way in the hips.

- `upright_move`, `sitting_move`, `crawling_move` and `..._still`, each also with `_hurt_arm_l`, `_hurt_arm_r`, `_hurt_head`, `_hurt_torso`, `_hurt_leg_l`, `_hurt_leg_r`; `upright_run`
- `pushed_from_front`, `_back`, `_left`, `_right`, and the same with `walk_` before it
- `knocked_over_from_..._and_up`, `sitting_knocked_over_and_up`, `crawling_knocked_over_and_up`
- `trip_caught` (early: the foot goes over it), `trip_stumble` (late: it comes down and the other saves him), `jump`, `jump_walking`
- `upright_to_sitting`, `sitting_to_crawling` and the other four

## What works best

### Wounds

Where nobody told him how to do it, it is marked *found*: it is what hurt least while he still got where he wanted to go. Which hand goes where was given; whether he does it was found.

| | Upright | Sitting, shuffling backwards | Crawling |
|---|---|---|---|
| **Arm** | Carries it bent in front of him, the other hand below it, arms hardly swing, slower (0.9 m/s), *found* | Carries it, leans back on the good hand only | Three limbs, one after the other. The arm is held to the chest, head and shoulders low |
| **Head** | Hand to the head, sways from side to side, slower, arms still | Hand to the head, leans on the other, hardly throws his weight, *found* | Both hands are needed. Chest high, head low, slower, unsteady |
| **Torso** | Bent forward over it, hand pressed on it, head down, slowest of all (0.7 m/s), *found* | Hand on it, hardly moves his trunk, longer rounds, *found* | One hand on it, chest high, each limb longer on the ground |
| **Leg** | Limps: a much shorter time on the hurt leg, trunk over that leg, hand on the thigh, *found* | The leg stretched out and pulled along, the other pushes, *found* | The leg trails, almost straight, *found*; arms and the other knee do the work |

Left and right are learned together and tested one by one.

### Everything else

| Happens | Best answer |
|---|---|
| Walking, 1.3 m/s | Steps of about 0.43 s, trunk slightly forward, knees never quite straight |
| Running, 3 m/s | Trunk forward, elbows bent, knees drive, both feet off the ground between steps |
| A light push | No step. He presses against it with his soles |
| A harder push | One quick step (down to 0.2 s) to where his weight is going, hips low, arms out. Pushed across the standing leg: the foot in the air comes down at once, then a wide step |
| Too hard a push | If the place for the foot is out of reach, he falls. Nothing else makes him fall when pushed |
| Foot caught early in the step | Lift it over |
| Foot caught late in the step | Put it down, save himself with a high, quick step of the other |
| Uneven ground, steps, hurdles | Slows down before it, looks for a flat place within 30 cm of where the foot should go, lifts the foot over what lies between |
| Landing | Knees give, deeper the higher he comes from |
| Falling | Legs give first, hands to where he will hit, chin to the chest when he goes backwards |
| Getting up from his back | Sits up, feet under him, squats, stands |
| Getting up from his belly | All fours, the better leg forward, a hand on that knee, stands |

## How good it is

On courses never used in training, before | after learning. Hurt: pain for each metre, in the units of `trial.gd`.

| | Wound | m/s | Hurt | m/s | Hurt |
|---|---|---|---|---|---|
| Upright | arm | 1.10 | 0.81 | 0.86 | 0.52 |
| | head | 1.01 | 0.61 | 0.79 | 0.22 |
| | torso | 1.10 | 1.26 | 0.70 | 0.67 |
| | leg | 1.10 | 1.47 | 0.77 | 1.12 |
| Sitting | arm | 0.27 | 1.75 | 0.28 | 0.89 |
| | head | 0.27 | 1.92 | 0.25 | 0.35 |
| | torso | 0.27 | 3.79 | 0.26 | 1.80 |
| | leg | 0.27 | 1.70 | 0.27 | 0.90 |
| Crawling | arm | 0.52 | 1.13 | 0.42 | 0.71 |
| | head | 0.52 | 0.73 | 0.45 | 0.80 |
| | torso | 0.51 | 1.81 | 0.44 | 0.83 |
| | leg | 0.51 | 0.58 | 0.46 | 0.30 |

Crawling with a head wound is the one where learning gained next to nothing: both hands are busy, and going slower makes it last longer.

Eighteen courses, 1.45 km each time: walking, no falls; walking and pushed at 2 m/s every few seconds, 3 falls; walking and jumping, 4; running at 3.2 m/s, 10, all between the pillars. 121 random knocks in all three postures with up to two wounds: he came back up every time.

## Limits

- Pain is a model of ours, not a measurement of people. It was corrected twice after looking at the pictures: a loaded leg, a stretched belly and a bent hurt knee counted too little.
- The training is short, about 20 to 30 rounds for each wound. More rounds would still improve the numbers a little.
- One body costs about 1.9 ms a picture on an i7-1185G7. Use `reactions.res` for crowds.
- Learned with nothing in his hands. A figure with a sword needs its sword arm led by its fight.
- Sudden turns while running and ladders, water and climbing are not in the course.
