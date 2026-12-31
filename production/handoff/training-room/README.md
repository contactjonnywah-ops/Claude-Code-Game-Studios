# Training room: cloud results

Trained separately in the cloud on 30 and 31 December 2026, from untrained, with the same body and the same course as the PC session. For the "Paper Crane Godot port" chat on the PC. Nothing here is used by the game yet.

**Newer:** all trainings (wounds, branches, arrows, fire, water, lost limbs) are joined with climbing, balancing and fighting in `prototypes/living-bodies-sandbox-2026-12-31/`. Take the addon and its numbers (`addons/living_bodies/`) from there for the comparison; the files here are the first state, before the joining.

## For the PC chat

1. Commit your own training room first. Do not copy `addon/` over it: `worn_hat.gd`, `plugin.gd` and the models exist only on the PC.
2. Let your wound training finish and merge as you planned.
3. Look at `changes.patch` (`git apply --check` first). It is made against the version you had at 23:28 UTC on 30 December.
4. Compare: run `report.gd`, `tests/rig.gd` and your course, shove and body-shape scripts once with your `reactions.json` and once with `reactions_cloud.json` in its place, both on the same mover code. Keep your own file.
5. Show the user both side by side. The user chooses, per movement.

## What is here

| File | What |
|---|---|
| `reactions_cloud.json` | Everything learned, for every posture and wound. Works for any humanoid rig through `LivingRig` |
| `moves_cloud.res` | The same as 67 ready animations (`AnimationLibrary`), listed in `animations.md` |
| `changes.patch`, `addon/`, `tests/` | The code changes, and the full files they lead to |
| `pictures/` | PC beside cloud where the PC had finished; cloud only for wounds, falls, jump and trip |

## Code changes

- `living_mover.gd`: after falling forward his legs slide out behind him (`_sprawl`); before, he rested with his hips in the air. He lies still for 0.8 s before getting up, was 0.45.
- `train.gd`: upright training also counts how many hard shoves knock him over. Crawling lean is limited to 0.15: with a hurt arm he scored best with his chest on the floor, which looked wrong. 36 tries in the final check, was 12.
- `report.gd`: 15 tries per row, was 5.
- `test_other_skeletons_follow` moved from the unit tests to `tests/rig.gd`: outside a scene a `Skeleton3D` does not work out its bones, so there it always failed.

## PC against cloud, unhurt

Both on the cloud version of the mover code. Lower is better.

| Test | PC | Cloud |
|---|---|---|
| Falls walking 1.2 m/s, 1449 m of course | 0 | 0 |
| Falls running 3.2 m/s, 1449 m of course | 10 | 2 |
| Falls walking the courses while pushed | 4 | 0 |
| Falls walking the courses with jumps (all in the ditch) | 2 | 4 |
| Falls from 324 shoves | 8 | 3 |
| Falls running 2.8 m/s, one run for each of 5 body shapes | 0 | 3 |
| Training score crawling | .119 | .112 |
| Training score sitting | .348 | .332 |

The cloud walk was picked from several candidates partly on the course tests above, which favours it. Running with other body shapes and jumping near ditches are better with the PC's numbers.

## Wounds, untrained against cloud

`report.gd`, courses never used in training. Hurt per metre, lower is better. The PC had not finished its wounds.

| Wound | Upright | Sitting | Crawling |
|---|---|---|---|
| Left arm | .84 to .51 | 1.72 to .80 | 1.13 to .84 |
| Right arm | .85 to .51 | 1.72 to .80 | 1.13 to .84 |
| Head | .56 to .24 | 1.89 to .33 | **.70 to .77, worse** |
| Torso | .89 to .60 | 3.74 to 1.74 | 1.80 to 1.02 |
| Left leg | .98 to .77 | .51 to .49 | **.26 to .27, no better** |
| Right leg | .98 to .76 | .50 to .49 | **.25 to .27, no better** |

He is slower when hurt: upright .67 to .81 m/s, untrained 1.06. Falls per 100 m, upright: arm .2, head .2, left leg .5, others 0; untrained 0.

## Not good enough yet

- `test_what_he_learned_is_better_than_how_he_began` **fails** on crawling with a head wound (.83 against .83). Four more trainings (seeds 61 to 64) did not help. The test is unchanged.
- Falls in the ditch when he jumps there, and running with other body shapes.
- Shoved from his right while walking, he stays crouched longer than the PC's version.
- Not tested here: Isaku and ronin models, and the game itself.
