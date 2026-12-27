# Rock Studio

Designs the game's breakable rocks. One file: open `index.html` in a browser (a phone works too). Nothing is loaded or sent.

The Roblox Studio plugin makes the same rocks: see [below](#roblox-studio-plugin). A rock's code works in both.

- **Rock**: the ten kinds and five hidden finds of `Data/MineNodes`, with their tiers and toughness. "New rock" makes another of the same kind.
- **Shape, Ore, Surface**: sliders for size, boulders, roundness, layers, veins, clusters, glow, growth, and nine bodies and seven ore forms that can be mixed freely. Veins are wavy sheets of ore through the whole rock, so they also show on broken pieces.
- **Breaking**: tap the rock or press Strike (Space). The strikes needed are toughness divided by the pickaxe's damage, as in the game; a pickaxe of a lower tier does nothing. The rock is really cut into pieces, which fall, roll and come to rest.
- **Brush**: up to eight sets of one to six different rocks, painted over the ground with a share for each set, spacing, sizes, steepest slope, clumping and leaning. "Use a mine's mix" sets up the first floor of a mine from `Data/MineZones`.
- A rock is kept as a code that starts with `ROCK1:`. Painted rocks are not kept; the brush here is for trying out sets.

## Checks

`node test.mjs` (all but the page), or by part: `shape`, `limits`, `break`, `veins`, `brush`, `page`. `half=1` and `half=2` split the kinds so that two can run at once. `page` needs Playwright.

For the plugin: `cd plugin`, `npm install --no-save luau-web acorn`, `node build.mjs`, then `node test.mjs [rocks | limits | plugin | game | paint | paintgame | edits]`. Run the parts side by side: `rocks 1` and `rocks 2`, and `limits 1` to `limits 8`, split the kinds. `edits` needs `KIT=` with the path to the plugin kit's `reference/src`.

The part between `@core` and `@page` uses no browser features: the plugin and the game get it translated to Luau.

## Roblox Studio plugin

`plugin/RockStudio.rbxmx`. Put the file in Studio's plugins folder (Plugins tab, Plugins Folder) and restart Studio. The button is under **Wildbound** in the Plugins tab. It works in Edit mode only.

1. Choose a rock and press **Put it where I'm looking**. The sliders, colours and codes are the browser's.
2. **Strike it until it breaks** shows the strikes and the pieces falling. Nothing in the place changes.
3. **Upload and keep** uploads three to five files after a yes, and the rock is saved with the place. Until then it is a preview, with a coarser picture.
4. **Make variations:** set how much shape, ore, surface and colours may vary, make a row of 1 to 8 rocks, delete or change the ones you don't like, and keep the set (`ServerStorage.RockSets`).
5. **Paint rocks:** choose one or more sets and drag over the ground. Brush size, spacing, sizes, steepest slope, clumping and leaning are sliders; each set has a share. A mine's name sets the shares as in `Data/MineZones`, for the sets of its kinds that you have. Painted rocks are in `Workspace.PaintedRocks`; each stroke is one Undo step.

### In Wildbound

- **Make this the game's Gold Vein** (or any other of the 15) puts the design into `ReplicatedStorage.GameAssets.Nodes`, as wide as the rock that was there. The game's own one is kept in `ServerStorage.BeforeRockStudio`, and one button brings it back.
- **Put the breaking into the game** adds `ReplicatedStorage.RockKit` and makes one small edit in `GameCoreClient`. It is written in the change log, and one button takes it out to the letter. Your rocks then come apart in their own pieces, from the top, as they are worn down. The game still decides who strikes, what drops and when a rock breaks, and it moves the pieces.
- Before publishing, switch on **Allow Mesh / Image APIs** in Experience Settings, Security. Without it, rocks burst the way they did before.

Each player's device makes the pieces of a kind when they come within 70 studs of such a rock, once for each kind.

### Plugin limits

- It has not run in real Roblox Studio yet, only in a stand-in.
- Painted rocks are scenery: players can't mine them.
- In the game, ore stays on its piece of stone, and there are no flying chips of the browser's kind.
- Every rock has pictures of its own, so large sets take more of a phone's memory.
- Roblox takes 20,000 triangles a mesh. Larger designs are drawn with less detail, and with every slider at its most the last ores are left out.
