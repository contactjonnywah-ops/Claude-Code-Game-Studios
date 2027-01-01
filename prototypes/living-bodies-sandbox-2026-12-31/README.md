# Living bodies sandbox

PROTOTYPE - NOT FOR PRODUCTION

**Question:** do the trained people hold up when you play with them freely, and which movements are good enough for Paper Crane?

**Status:** built and checked with 100 automatic tests, pictures and clips. Played by its owner on an Android phone; the latest version is not yet. Not tried on a Windows PC or with a controller. Fresh machine: `source tests/tools/setup.sh`.

A yard with steps, hurdles, a balance beam, posts, low walls, a pool, a camp fire, a tower with ladder and climbing wall, a hill, strips of grass, sand, mud, ice and gravel, and an assault course: hurdles, low bars, moving platforms, pendulums, a wall, a beam over a ditch, branches. The people walk, run, crawl, climb, balance, swim and fight by themselves; nothing is a recorded animation.

## Run it

Open `project.godot` in this folder with Godot 4.7.2 and press F5. The game project at the root of the repository does not see this folder.

```
godot --headless --path . --export-release Windows build/windows/LivingBodiesSandbox.exe
godot --headless --path . --export-release Web build/web/index.html && bash web/pack.sh /some/new/folder
GD=godot bash tests/tools/all.sh                    # every test, about a minute and a half
J=crowd godot --headless --path . -s tests/tools/room_try.gd   # also: tools orders mix input
godot --headless --path . -s tests/tools/touch_try.gd           # fingers
```

## Play

| | Mouse and keys | Controller | Touch |
|---|---|---|---|
| Use the tool, choose, go there | left click (Shift: choose more) | X, at the middle of the screen | tap |
| Turn, nearer, move the view | drag, wheel, W A S D or middle button | right stick, D-pad up and down | one finger turns; two fingers move, pinch, twist; thumb stick; + and -; Yard shows everything |
| Tool | 1 to 9, 0, or the buttons at the left | D-pad left and right | buttons |
| Lead somebody yourself | arrow keys, Shift: run | left stick, left trigger: run | tap them twice, then the thumb stick; all the way: run |
| Jump, climb | J, C | A, Y | buttons |
| Pause, slow motion, follow, run | Space, T, F, R | Start, Back, right stick, left stick | buttons |
| Next one, new one, remove | Tab, N, Delete | shoulder buttons | buttons |
| Help, hide the buttons | H, U | | button |

Orders go to those who are chosen, or to everybody if nobody is. "Limbs off" and "Deadly" change what swords can do; both are off at first. Above about 11 ms for all people together each one is worked out every other picture; the line at the top says so.

## Where things are

| Path | What |
|---|---|
| `sandbox/yard.gd` | The yard in numbers: heights, solids, water, fires, what moves, the way through the course |
| `sandbox/yard_man.gd` | One person: orders, finding the way, the course, platforms, being dragged |
| `sandbox/yard_draw.gd`, `sandbox.gd` | What you see; tools, buttons, camera |
| `addons/living_bodies/` | The body and all trained skills joined. New here: `senses/climb.gd`, `balance.gd`, `fight.gd`, stones in `arrows.gd`, heights in `loose_points.gd` |

## What I learned

- Speed: about 1 ms a frame for each person, 1.5 to 2 ms in a fight, on the cloud machine. Ten people fighting took 12 to 16 ms.
- Hard turns at a run right after the start: 16 falls in 480 tries (61 before the new stride), nearly all at 2.6 m/s or more.
- A stored stride (`addons/living_bodies/gait.json`) and physics go together: undisturbed, his weight follows a planned path and the feet are placed to suit it; shoved, near an edge or in water he balances as he learned. A wound changes the stride
- The yard goes on by whole ticks of 1/60 s and the picture is blended between them, so a slow phone does not change how people move (below 15 pictures a second it all goes slower). `tests/tools/tap_try.gd` prints how he answers to taps, `phone_try.gd` how rough it looks at a phone's frame rates. At 1.3 m/s the hips rise 3.6 cm (0.3 before), 120 steps a minute (140), the thigh goes 12 degrees back (0), the knee bends 61 (48). `tests/tools/gait_try.gd` measures it, `steady_try.gd` counts falls.
- Climbing, balancing and fighting are set by hand and tested, not trained. The older skills are trained.

## Measured on 1 January 2027

`tests/tools/soak_try.gd` gives eight people random orders all over the yard (`SEED`, `MINUTES`; `HURT=1` wounded, `MIX=1` every button and shoves, `CALM=1` no shoves). In 64 minutes of one person's time:

| | before | now |
|---|---|---|
| Falls nobody caused | 15 | about 2 |
| Jerks of the hips | 61 | about 2 |
| Stuck | 3 | 0 |

Also: shoves of 5 m/s fell 1 of 192 (18 before), 72 ways past the pendulums 0 hits (54), 54 drops off ledges 0 falls (21), the whole course 12 times 0 falls, platforms 56 rides 0 falls.

Other tools: `drop_try.gd` ledges, `ride_try.gd` platforms, `course_try.gd`, `stations_try.gd`, `shove_try.gd`, `meet_try.gd` passing somebody, `step_up_try.gd`, `rise_try.gd` getting up.

## Not good enough yet

- In a brawl all over the yard somebody still loses his balance by himself about once in ten minutes; most often on landing or near a wall.
- Wounded or crawling people are slow over long ways; the course is not made for them.
- The platforms pass through whoever wades under them in the pit: he goes out of their way, they do not push him.
- Legs still touch in 3 of 7,200 ticks when running, a few more on the course and when shoved.
- Fights: no combinations; a group fight takes minutes.
- A stone at the hand usually misses when the hand moves.
- Arrows: only 4 to 11% better than untrained; he cannot reach one in the foot.
- Lost foot or lower leg: a push usually fells him.
- Reeds and curtain: not better than just walking through.
- Not tried on a real phone.

## Stride from joint angles

`addons/living_bodies/people.json` holds thigh, knee, foot, arm and elbow angles of one recorded walk (0.98 m/s)
and one recorded run (3.6 m/s): the motion files of the PyBullet package (`pybullet_data/data/motions`, zlib
licence), read with `tests/tools/people_stride.py`. The recorded run leans 30 degrees, which he does not copy.
`tests/tools/make_gait.py` turns them into the hip height and foot path in `gait.json`;
`tests/tools/people_try.gd` measures how far he is from them. `tests/tools/shove_try.gd` shoves him 768 times.

`tests/tools/legs_try.gd` turns him 90 times (standing, walking, running) and measures the smallest gap between his legs as drawn.
