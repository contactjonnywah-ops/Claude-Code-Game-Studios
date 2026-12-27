# Roblox Tree Studio

Design a tree, then chop it down. Open `index.html` in a browser, on a computer or a phone. There is nothing to install and it needs no network.

The Roblox Studio plugin makes the same trees: see [below](#roblox-studio-plugin). A tree's code works in both.

## Design

- **Wood.** Pine, Oak, Petrified, Glowroot, Emberwood and Elder Tree are the woods of Wildbound, with the strikes to fell from the game (4, 6, 8, 7, 9, 12). Birch, Cherry blossom, Maple and Willow are extra.
- **Shape, Branches, Leaves.** Sliders for height, thickness, bend, twist, roots, stylisation, number, length, spread and droop of the branches, fullness, leaf size and leaf clouds. Crown, leaf shape and colours can be chosen too.
- **New tree** grows another one with the same settings. A tree can be copied as a code and pasted back.

Every part stays under 20,000 triangles, the most Roblox takes in one mesh. Beyond that the tree gets fewer, larger leaves.

## Chop

Tap the trunk, press **Chop** or press the space bar. Each strike cuts a notch, throws chips and shakes leaves loose. After the last one the trunk tips over its hinge, away from you, and tears off. Chop the log to split it into lengths. Tap leaves to shake them, or a branch to hit it. **Slow** shows the fall in slow motion.

- The trunk and 50 to 60 branch parts are stiff bodies joined by springs. They sway, bend and break.
- Logs rest on the ground, the stump and each other. Branches rest on the ground and sag slowly once the tree is down.
- Leaves on the tree are pressed flat where they touch the ground. Loose leaves flutter down and stay there.
- The ground can be flat, sloping or bumpy.

## Roblox Studio plugin

`plugin/TreeStudio.rbxmx`. Put the file in Studio's plugins folder (Plugins tab, Plugins Folder) and restart Studio. The button is under **Wildbound** in the Plugins tab. It works in Edit mode only.

1. Choose a wood and press **Plant it where I'm looking**. The sliders, colours and codes are the browser's.
2. **Chop it down** shows three strikes, the fall and the split. Nothing in the place changes.
3. **Upload and keep** uploads two meshes and two pictures after a yes, and the tree is saved with the place. Until then it is a preview.
4. Click a kept tree to change it again.

### Variations and the brush

1. **Make variations:** set how much each slider and colour may vary; the panel shows the range each one gets. Choose 1 to 8 trees and press **Make a set where I'm looking**. They stand in a row. The first is your design. Click one to change it, or delete it.
2. **Upload and keep these** moves the set to `ServerStorage.TreeSets`.
3. **Paint trees:** choose one or more sets and **Plant**, then drag over the ground. Brush size, spacing, smallest, largest and steepest slope are sliders; the turn is random. With several sets, each has a slider for how much of it there is. **Clumping** leaves gaps between groups of trees and keeps the trees of a set together; the gaps are in the same places every time, so painting over them keeps them. **Rub out** takes away trees that the brush planted. Each stroke is one Undo step, at most 400 trees.

Painted trees are in `Workspace.PlantedTrees`. The brush plants on the ground it is dragged over, not in water, on roofs or inside other things. In Wildbound it leaves protected land alone and asks before it plants more than 20. It doesn't know roads, and players can't chop what it plants.

### In Wildbound

- **Make this the game's Pine1** (or Oak1, glowroot and so on) puts the design in the place of that model in `ServerStorage.TreeModels`, at the same height, with pale and snowy leaves for the zones that colour them. The game's own model is kept in `TreeModels.BeforeTreeStudio`, and one button brings it back.
- **Put the falling into the game** adds `ReplicatedStorage.TreeKit` and makes small edits in `Forest` and `GameCoreClient`. They are written in the change log, and one button takes them out to the letter. Your trees then shake, shed leaves, fall and come apart with the physics of the browser version. The game still decides who strikes, when a tree falls and where the trunk ends up.
- Before publishing, switch on **Allow Mesh / Image APIs** in Experience Settings, Security. Without it, trees fall the way they did before.

Each player's device makes the moving parts of a tree when they come within 70 studs of it, once for each design, and moves up to three trees at a time.

### Plugin limits

- It has not run in real Roblox Studio yet, only in a stand-in.
- The falling is for Wildbound only. In another place a kept tree is just a model.
- The physics runs in larger steps than in the browser, for phones.
- The wood is cut at the same height wherever the axe hits, and shows no notch before the first strike has landed.
- Scenery that is already placed keeps its old look.

## Known limits

- Branches do not collide with the stump, the logs or each other.
- A trunk can only be cut across, not along its length.

## Check

`node test.mjs <wood>` tries every slider at both ends and fells the tree on all three grounds. `node test.mjs page` plays the page in a browser, desktop and phone.

For the plugin: `cd plugin`, `npm install --no-save luau-web acorn playwright`, `node build.mjs`, then `node test.mjs [trees | plugin | game | paint | paintgame | edits]`. `trees` compares the plugin's trees and falls with the browser's. `edits` needs `KIT=` with the path to the plugin kit's `reference/src`.
