# Handover, 31 December 2026

For a new Claude session on another account. Read this first, then `prototypes/living-bodies-sandbox-2026-12-31/README.md`.

## Where things stand

- All work is on branch `claude/amazing-franklin-rfjctp`. `main` is 286 commits behind it and has none of this. No pull request, by choice.
- **Paper Crane** is the game: a mature samurai story with sword combat, for PC and console first. The browser version, `prototypes/paper-crane-black-and-white-2026-12-29/`, is the reference and must not change. The Godot 4.7.2 port of chapter 1 is at the repo root (`project.godot`, `src/`).
- **Living bodies** is the physics people engine, with a sandbox to play with it: `prototypes/living-bodies-sandbox-2026-12-31/`. This is what was being worked on. 100 of 100 tests pass.
- **Roblox tools** are in `tools/`. Finished for now.

## What the user asked for last

1. *Make walking, running and turning more fluid and natural.* Partly done: legs straighten and push off, people turn along a curve, and no longer circle a spot they overshot.
2. *The legs should never clip into each other when turning. Drive with the knees and hips, follow with the feet.* Done for healthy people on open, flat ground: 0 of 90 test turns touch. Not measured when hurt, fighting, shoved or on steps. The user has not yet said what they think of it.
3. *Search for a reliable source of motion capture.* Found, not downloaded. This is the next step, below.
4. *Is the engine good enough for Paper Crane?* The answer given: not as the whole movement system. Use it for hits, stumbles, falls, wounds and deaths; use recorded movement for walking, running, turning and sword strikes; try it in one duel with the real models first. The user has not decided.

## Next step: replace the made-up curves with recorded ones

`addons/living_bodies/people.json` holds the joint angles that shape the stride. **They were written from memory, not measured.** The user knows this.

- Source: 100STYLE, https://zenodo.org/records/8127870. One actor walking, running and turning, BVH files. A search result says CC BY 4.0 (credit needed): **check the licence on the page before using it.**
- Zenodo answered "429 too many requests" to about six tries from the old session. It may work from yours. One request at a time. Otherwise ask the user to download it and attach it.
- An attempt to attach the GitHub copy of the CMU recordings (`una-dinosauria/cmu-mocap`) was refused by the permission check. Do not work around that.
- Then: read the neutral walk, run and turn clips with `tests/tools/bvh.py`; put 20 values a stride for thigh, knee and foot, and the ranges, into `people.json`; run `python3 -I tests/tools/make_gait.py`; compare with `tests/tools/people_try.gd` (sum of errors now 48.3). Arms are furthest off, and the run bounces 5.6 cm where 8.5 was aimed for.

## Weak spots to know about

- 4 of 48 shoves at walking pace end in a fall.
- Near steps, ledges, the beam and water people still use an older, more careful walk.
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
bash tests/tools/all.sh                 # every test, about a minute: 100, and nothing listed below it
PART=walk SHOW=1 $GD --headless --path . -s tests/tools/legs_try.gd    # also: run, "stand walk", "stand run"
PART=0 $GD --headless --path . -s tests/tools/steady_try.gd            # falls; PART 0 to 3, run them side by side
FULL=1 $GD --headless --path . -s tests/tools/people_try.gd            # his stride against people.json
SIZE=300x380 bash tests/tools/shot.sh /tmp/new-folder 'w|t.taps(r, Vector3(-4,0,3), [[.1,{"do":"go","at":Vector3(6,0,3)}]])|.2,.2,3.4|.5|.0667|20'
```

Clip: use step `.03334` and about 190 pictures, then `ffmpeg -framerate 30 -pattern_type glob -i '/tmp/new-folder/*.png' -pix_fmt yuv420p out.mp4`.

The playable page:

```bash
source tests/tools/setup.sh templates   # 1.2 GB more, once
$GD --headless --path . --export-release Web build/web/index.html
bash web/pack.sh /tmp/page
node tests/tools/phone.js /tmp/page /tmp/phone 412 915 8931    # must print "done"; look at the pictures
```

Then make a **new** private artifact from every file in `/tmp/page`. The old page belongs to the old account: a new one cannot update it.

The code that matters: `addons/living_bodies/living_mover.gd` (`_walk` steps, `_swing` foot in the air, `_beside` keeps feet apart, `_upright` pose, `_turn_to` turning), `gait.json` (numbers), `sandbox/yard_man.gd` (where he goes).

GDScript traps: a multi-line block cannot follow two `for`s on one line; `:=` cannot infer from Dictionary or untyped Array values; run `--check-only -s <file>` when a tool reports odd parse errors.
