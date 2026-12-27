# Roblox Tree Studio

Design a tree, then chop it down. Open `index.html` in a browser, on a computer or a phone. There is nothing to install and it needs no network.

This page is for trying ideas. The Roblox Studio plugin is not built yet.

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

## Known limits

- Branches do not collide with the stump, the logs or each other.
- A trunk can only be cut across, not along its length.

## Check

`node test.mjs <wood>` tries every slider at both ends and fells the tree on all three grounds. `node test.mjs page` plays the page in a browser, desktop and phone.
