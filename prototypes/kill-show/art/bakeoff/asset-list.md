<!-- PROTOTYPE - NOT FOR PRODUCTION -->
# Big Chopper's Cookoff: asset list

The Cookoff is laid out in zones by `tools/layout-cookoff.cjs`:

- **North:** the oven wall.
- **South:** the butchery.
- **East:** the prep line.
- **West:** the studio side.
- **Centre:** the cake.

Plain blocks stand in the set where a model is still wanted. Part A lists those blocks, part B lists clutter to scatter with the editor's scatter brush, and part C lists floor decals.

Every prompt starts with the shared style line below. Generate the image in Seedream, then the model in Meshy as before.

> **Style line:** *single game prop, centred, three-quarter view from slightly above, plain neutral grey background, no floor, no text, grimy 1990s horror game-show kitchen, gory slapstick, chunky readable shapes, hand-painted texture look, soft even lighting*

## A. Replaces a placeholder block

| # | Asset | Where (x, z) | Size in set | Seedream prompt (after the style line) |
|---|---|---|---|---|
| 1 | Coal bin | north, (±11, -23) | 2.2 × 2.2 × 1 m | a squat riveted iron coal bin overflowing with glowing coals and charred bones, a soot-black shovel stuck in it |
| 2 | Chopping block | south, (±8.5, 18.5) | 1.8 × 1.8 × 1 m | a huge butcher's chopping block cut from a tree stump, deep cleaver gouges, soaked dark red, a meat cleaver buried in the top |
| 3 | Stove range | east, (22.5, ±17) | 2.6 × 2.8 × 1.1 m | an industrial six-burner gas range, dented steel, bubbling stock pots on two burners, blue flames, grease-caked knobs |
| 4 | Judges' desk | west, (-23, -10) | 2.2 × 8 × 1.1 m | a long game-show judges' desk with three scorecard paddles and a buzzer, glitter trim, bloody napkins, a half-eaten cake slice |
| 5 | Ingredient shelf | west, (-23.6, 10) | 1.2 × 8 × 2.6 m | a tall steel pantry shelf against a wall, jars of eyeballs, sacks of flour, bottles of red sauce, a pickled hand in a jar |

## B. Clutter for the scatter brush (small, no collision)

| # | Asset | Seedream prompt (after the style line) |
|---|---|---|
| 6 | Pots and pans pile | a heap of dented pots, pans and ladles, one pan with a burnt handprint |
| 7 | Flour sacks | three burlap flour sacks slumped together, one split open spilling white flour |
| 8 | Condiment crate | a wooden crate of squeeze bottles of ketchup, mustard and something suspicious and green |
| 9 | Hanging carcass | a whole pig carcass hanging from a steel hook, split down the middle, cartoonish not realistic |
| 10 | Knife wall rack | a magnetic wall rack of oversized kitchen knives and cleavers, one missing |
| 11 | Walk-in fridge door | a heavy stainless walk-in freezer door with frost, a bloody handprint and a 'KEEP OUT' sticker |
| 12 | Giant mixing bowl | an enormous copper mixing bowl full of pink batter with a whisk the size of a broom |
| 13 | Gas canisters | a cluster of red propane canisters chained together, hazard stickers |
| 14 | Extractor hood | a big sheet-metal extractor hood with a rattling fan, for above the ovens |

## C. Floor decals (flat, top-down, seamless edges, transparent PNG)

These replace or extend the built-in generated decals.

| # | Decal | Seedream prompt |
|---|---|---|
| 15 | Frosting smear | top-down view of pink and white cake frosting smeared across a floor, transparent background |
| 16 | Flour spill | top-down view of spilled white flour with footprints through it, transparent background |
| 17 | Sauce splatter | top-down view of thick red tomato sauce splattered in a burst, transparent background |
| 18 | Grease puddle | top-down view of a dark glossy grease puddle with a rainbow sheen, transparent background |
| 19 | Floor drain | top-down view of a round iron floor drain grate, rusty, clogged with something red |

## D. Wall dressing (images for the editor's image piece)

| # | Asset | Seedream prompt |
|---|---|---|
| 20 | Menu board | a chalkboard kitchen menu, 'TODAY: CONTESTANT STEW', crude chalk drawings, front view |
| 21 | Inspection poster | a torn health-inspection notice stamped 'FAILED' in red, front view |
| 22 | Show poster | a garish 90s game-show poster of a giant chef with a flamethrower, 'BIG CHOPPER'S COOKOFF', front view |

When a model arrives, swap its block in `tools/layout-cookoff.cjs` for a `model` piece and rerun the script, or move it by hand in the set editor.
