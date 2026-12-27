# Rock Studio

Designs the game's breakable rocks. One file: open `index.html` in a browser (a phone works too). Nothing is loaded or sent.

- **Rock**: the ten kinds and five hidden finds of `Data/MineNodes`, with their tiers and toughness. "New rock" makes another of the same kind.
- **Shape, Ore, Surface**: sliders for size, boulders, roundness, layers, veins, clusters, glow, growth, and nine bodies and seven ore forms that can be mixed freely. Veins are wavy sheets of ore through the whole rock, so they also show on broken pieces.
- **Breaking**: tap the rock or press Strike (Space). The strikes needed are toughness divided by the pickaxe's damage, as in the game; a pickaxe of a lower tier does nothing. The rock is really cut into pieces, which fall, roll and come to rest.
- **Brush**: up to eight sets of one to six different rocks, painted over the ground with a share for each set, spacing, sizes, steepest slope, clumping and leaning. "Use a mine's mix" sets up the first floor of a mine from `Data/MineZones`.
- A rock is kept as a code that starts with `ROCK1:`. Painted rocks are not kept; the brush here is for trying out sets.

## Checks

`node test.mjs` (all but the page), or by part: `shape`, `limits`, `break`, `veins`, `brush`, `page`. `half=1` and `half=2` split the kinds so that two can run at once. `page` needs Playwright.

The part between `@core` and `@page` uses no browser features, so that a Roblox plugin can be made from it.
