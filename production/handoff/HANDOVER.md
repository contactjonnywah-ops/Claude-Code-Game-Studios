# Handover, 1 January 2027

For a new Claude session on another account. Read this first, then `prototypes/living-bodies-sandbox-2026-12-31/README.md`.

## Where things stand

- All work is on branch `claude/amazing-franklin-rfjctp`. `main` is over 300 commits behind it and has none of this. No pull request, by choice.
- **Paper Crane** is the game: a mature samurai story with sword combat, for PC and console first. The browser version, `prototypes/paper-crane-black-and-white-2026-12-29/`, is the reference and must not change. The Godot 4.7.2 port of chapter 1 is at the repo root (`project.godot`, `src/`).
- **Living bodies** is the physics people engine, with a sandbox to play with it: `prototypes/living-bodies-sandbox-2026-12-31/`. This is what was being worked on. 116 of 116 tests pass (1 January 2027).
- **Roblox tools** are in `tools/`. Finished for now.

## What the user asked for last

*"You have the next five hours to improve all of the training … ensure every element of the movement system is perfected."* Done and reported on 1 January 2027, with an updated page and clips. It is much better, not perfect. **The user has not said yet what they think of it: ask before you go on tuning.** They cared most about walking, running and turning.

| 64 minutes of one person's time, random orders | Before | Now |
|---|---|---|
| Falls nobody caused | 15 | 1 to 2 |
| Jerks of the hips | 61 | about 2 |
| Stuck | 3 | 0 |

Worked on: stride, turns, leg clearance, steps and slopes, getting up, jumps, passing people, ledges, walls, ladders, pendulums, platforms, the pit, the pool, shoves, sitting, crawling, fights. Clips: `production/qa/evidence/living-bodies-sandbox/`.

Open question from before: *is the engine good enough for Paper Crane?* The answer given: not as the whole movement system. Use it for hits, stumbles, falls, wounds and deaths; use recorded movement for walking, running, turning and sword strikes; try it in one duel with the real models first. The user has not decided.

## What to do next, in this order

1. Hear what the user thinks of the page on their phone. It was only ever run in a simulated phone.
2. Brawls: people still fall near the pit and the pendulums while fighting (`MIX=1 CALM=1` below shows where). Then fight combinations.
3. Compare with the PC session's version, see "Also open".
4. One duel in Paper Crane with the Isaku and ronin models, if the user wants it.

## Where the stride comes from

`addons/living_bodies/people.json` now holds a **recorded** walk and run (PyBullet package, zlib licence; one stride each). Turning is still our own rules: the package also has walking turns (`walker/turn_*.txt`), not used yet.

- 100STYLE (https://zenodo.org/records/8127870) has more speeds and turns, but Zenodo answers "429 too many requests". Check its licence before using it.
- An attempt to attach the GitHub copy of the CMU recordings (`una-dinosauria/cmu-mocap`) was refused by the permission check. Do not work around that.

## Weak spots to know about

- The full list is in the sandbox README, "Not good enough yet".
- Moving platforms pass through whoever wades under them in the pit.
- Legs still touch in 3 of 7,200 ticks at a run.
- One test limit was relaxed: other builds may touch a twig with .3 N instead of .1 (`test_branches.gd`). The user was told.
- Tried and worse, do not repeat: dodging the balls in several directions, wider margins round them, platforms that push people in the pit, pushing him out of a wall in small steps everywhere (falls off the platforms), dropping off ledges slower than 1.7 m/s, the recorded stride near edges at low speed.
- Fighting is rough: no combinations, much circling, group fights take minutes.
- An about-turn at a walk takes 0.8 s to get going (0.55 before the leg fix).
- One person costs about 1.2 ms a tick on the cloud machine. The latest version is untested on a real phone.

## Also open

- A local session named "Paper Crane Godot port" on the user's Windows PC, under the old account, trained its own version of these bodies. It stopped when the PC went to sleep on 30 December. The plan was to compare both and keep the best movements. A new account cannot see that session: ask the user to have it commit and push its work, or to copy its folder over.
- After that, the real Isaku and ronin models on the living bodies.

## How the user wants it

- Direct and short, plain words, few tokens. Use the ponytail skill for coding if the account has it.
- They are often on an Android phone. Show moving clips, not stills: stills made poor movement look good once and cost their trust. Say plainly what was not checked. Never call something natural because a number improved.
- They have been having each finished change committed and pushed to the branch without being asked again. No pull request, no force push, nothing on `main`, unless they ask.
- Agents only when they ask for them.

**Rules for the game:** original art only. No style rank, no healing sips. The game never explains the link between fighting and music. Faces stay covered or dark. Chapter 1 is black and white with only blood in red, at night, ground not too bright. Little text on screen, no depth-of-field blur, no horse riding before chapter 2. The family's deaths are not shown.

**Leave unchanged:** the browser Paper Crane, `prototypes/grey-room-spike-2026-12-28/`, `prototypes/atmosphere-demo-2026-12-28/`, `prototypes/storm-directors-cut-2026-12-29/`, and the `tools/` studios unless the user asks.

**Roblox, Wildbound:** never work on the live place, never publish, save or upload without a clear yes each time, never change `Engine/IslandGen` or `reference/src`.

## Commands

```bash
cd prototypes/living-bodies-sandbox-2026-12-31
source tests/tools/setup.sh             # gets Godot 4.7.2 and sets $GD; tried on a fresh clone
bash tests/tools/all.sh                 # every test, about a minute: 116, and nothing listed below it
bash tests/tools/soak.sh                # random orders, under two minutes. HURT=1 wounded, MIX=1 every button and shoves, CALM=1 no shoves
$GD --headless --path . -s tests/tools/ball_try.gd                     # the pendulums
PART=walk SHOW=1 $GD --headless --path . -s tests/tools/legs_try.gd    # also: run, "stand walk", "stand run"
PART=0 $GD --headless --path . -s tests/tools/steady_try.gd            # falls; PART 0 to 3, run them side by side
FULL=1 $GD --headless --path . -s tests/tools/people_try.gd            # his stride against people.json
SIZE=300x380 bash tests/tools/shot.sh /tmp/new-folder 'w|t.taps(r, Vector3(-4,0,3), [[.1,{"do":"go","at":Vector3(6,0,3)}]])|.2,.2,3.4|.5|.0667|20'
```

Run the soak as well as the tests after **every** change: on the last night it caught two faults the tests did not. `TRACE=minute.person` prints what one person did. More checks: `course_try.gd`, `ride_try.gd`, `drop_try.gd`, `shove_try.gd`, `stations_try.gd`.

Clip: use step `.03334` and about 190 pictures, then `ffmpeg -framerate 30 -pattern_type glob -i '/tmp/new-folder/*.png' -pix_fmt yuv420p out.mp4`.

The playable page:

```bash
source tests/tools/setup.sh templates   # 1.2 GB more, once
$GD --headless --path . --export-release Web build/web/index.html
bash web/pack.sh /tmp/page
node tests/tools/phone.js /tmp/page /tmp/phone 412 915 8931    # must print "done"; look at the pictures
```

Then make a **new** private artifact from every file in `/tmp/page`. The old page (https://claude.ai/artifact/2myADrQ7qdU5JEnCodihAh, private) belongs to the old account: a new one cannot update it. In the old account, update it with the changed files only, `index.html` and `game.bin`.

The code that matters: `addons/living_bodies/living_mover.gd` (`_walk` steps, `_swing` foot in the air, `_beside` keeps feet apart, `_upright` pose, `_turn_to` turning), `gait.json` (numbers), `sandbox/yard_man.gd` (where he goes).

GDScript traps: a multi-line block cannot follow two `for`s on one line; `:=` cannot infer from Dictionary or untyped Array values; run `--check-only -s <file>` when a tool reports odd parse errors.
