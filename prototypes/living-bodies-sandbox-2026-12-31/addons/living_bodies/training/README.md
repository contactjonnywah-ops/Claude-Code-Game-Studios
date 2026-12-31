# The training room

A plain hall where a body learns to move, and where you can watch it. Open `room.tscn` and press F6.

| Key | What |
|---|---|
| 1 to 6 | Wound: left arm, right arm, head, torso, left leg, right leg (again: healed) |
| U, S, C | Upright, sitting, crawling |
| W, Q | Faster, slower |
| Space, P, T, K | Jump, push, trip, knock over |
| N, R | Another course, from the start again |
| M | The doll, Isaku or the ronin (`figures` in the scene) |
| B, F | Another build, slow motion |

## The files

| File | What |
|---|---|
| `course.gd` | The obstacle course: flat, ramp, stairs, rubble, hurdles, side slope, ditch, pillars, ledge, bars he does not see, ice, waves. The same seed gives the same course |
| `trial.gd` | One try through a course, with everything measured |
| `train.gd` | Learns: many tries, keeps what works |
| `merge.gd` | Puts the best results into `../reactions.json`, if they beat what was there on courses never seen in training |
| `log.json` | Every lesson: rounds, score before, score after |
| `dummy.gd`, `room.gd` | The doll and the room you look at |
| `water_course.gd`, `water_trial.gd`, `water_room.tscn`, `water_train.gd` | The same for water: a pool, a tank of any depth, a stream, a ford, a ledge. `water_train.gd -- stroke 90 out/a.json 1` learns one lesson, `-- merge <folder>` writes `../senses/water.json` |

## Training again

One process learns one thing, so several can run side by side (one for each processor core, less two):

```
godot --headless --path . -s addons/living_bodies/training/train.gd -- upright whole 900 out/a.json 1
godot --headless --path . -s addons/living_bodies/training/train.gd -- crawling leg 600 out/b.json 1
godot --headless --path . -s addons/living_bodies/training/merge.gd -- out
```

First `whole` for each posture and `fall`, merge, then `arm`, `leg`, `head`, `torso`, merge again: wounds are learned on top of how he moves when nothing hurts. Give `merge.gd` a folder with nothing else in it.

## What counts as good

He gets where he wants to go, at the speed he wants; he falls seldom; what hurts is not loaded, shaken or stretched; little effort; no jerks; feet that bear him do not slide; nothing goes into the ground; knees fold the right way. The weights are in `train.gd`, `score()`. A limp is never described there. It is what is left when a leg hurts under load and he still wants to get there.

## The numbers he learns

Lengths are metres for a leg of 0.86 m and grow with the body. Seconds grow with the square root of it.

| Number | What it does |
|---|---|
| `pace` | The fastest he goes when hurt, metres a second |
| `time` | One step (upright) or one round of all limbs (sitting, crawling), seconds |
| `both` | Upright: share of a step on both feet. Crawling: share of the round each limb is on the ground |
| `width` | How far feet, knees or hands are apart |
| `bend` | How much the knees stay bent |
| `lift` | How high a foot, hand or seat is lifted |
| `lean`, `tilt` | Trunk forward, and towards the hurt side |
| `bow` | Head down |
| `swing` | Arms swinging |
| `limp` | How much shorter he stands on the hurt leg |
| `lurch` | Trunk thrown over the hurt leg while it bears him |
| `sway` | Unsteady, as after a knock on the head. Given, not learned |
| `hold` | A hand goes to what hurts, or carries the hurt arm |
| `drag` | The hurt leg is pulled along instead of lifted |
| `push`, `tuck` | Sitting: how far he throws his weight, how near he pulls his feet |
| `dip`, `reach` | Crawling: chest low, and how late the hand follows the knee |
| `flail`, `crouch` | Arms out and hips low when he loses his balance |
| `reach`, `quick`, `hurry` | Upright: longest step, quickest step, how much sooner he steps when pushed |
| `care` | How much he slows down before uneven ground |
| `land` | How deep he goes into his knees after a jump |
| `brace`, `rise` | How hard his arms break a fall, how long getting up takes |
