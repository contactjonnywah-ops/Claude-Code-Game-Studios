# Wildbound plugins

Roblox Studio plugins made for one game, Wildbound. They follow its production document. So far: **Map Doctor** and **Ground Painter**.

Install both the same way: see Map Doctor below.

## Map Doctor

It looks over the land and lists what's wrong. It never changes anything in the place.

**Install**

1. In Studio, open a practice copy of the game: **File**, **Save to File As**, then open that file.
2. Open the **Plugins** tab, choose **Plugins Folder**, copy `MapDoctor.rbxmx` and `GroundPainter.rbxmx` into it and restart Studio.
3. In the **Plugins** tab, under **Wildbound**, press **Map Doctor** or **Ground Painter**.

**Use**

1. Choose **This view** (about 1,000 studs round the middle of your view), **This zone** or **The whole map**.
2. Press **Check**. You can cancel at any time.
3. Click a line to go there. A pink ball marks the spot.
4. If a line is how you want it, press **This is fine**. It stays hidden next time.

**What it looks for:** lost ground pictures, ground of one zone inside another, floating or buried things, spikes, pits, leaning rock, bad creature grounds, trees, bushes and posts you can't reach, bad battle spots, blocked or open caves, and travel posts that don't work.

**Good to know**

- Pits and "no way found to walk" are estimates: a step of 4 studs or less counts as walkable. Try the spot yourself before changing it.
- **This view** and **This zone** can't know what lies outside them, so they assume you can walk in from their edges. Only **The whole map** checks walking from the roads.
- Paths and floors of the town, the quarry and the outposts are never called out of place.
- 40 lines are shown of each kind. Check a smaller area to see the rest.
- It has been tested in a stand-in for Studio, with the game's own data, not in Studio itself. How long the whole map takes there is not known yet.

## Ground Painter

It paints and gently shapes the land with the game's own grounds. Every stroke is one undo step.

1. Choose a zone, or press **The zone I'm looking at**, then a ground. **Show town, paths and other zones** lists the rest.
2. Press **Paint** and drag over the land. Press **Put away** when you're done.
3. **Raise**, **Lower**, **Flatten** and **Smooth** shape the land and keep its ground.
4. To mend ground that lost its picture, look at it, press **Look for lost ground**, check the pink outlines, then press **Repair**.

**Good to know**

- **Rock where it's steep** puts the zone's cliff on slopes over 30 degrees and on the edge of a drop.
- Beside rock it keeps to one kind of grass, so grass just outside the brush can change too.
- The brush turns red on protected land and says why. You can switch on painting there, but never shaping. The switch goes off when you close the panel.
- Water, and land touching it, is never shaped.
- Painting over a path only gives a warning.
- Repair looks about 280 studs around the middle of your view, and only near the surface. It picks the ground most common around each spot.
- Tested in a stand-in for Studio, not in Studio itself.

## For whoever changes this

- `src/Core` is the shared code. `build.mjs` puts a copy in each plugin: `Place`, `Data`, `Source`, `ChangeLog`, `Slots`, `Protect`, `Ground`, `Record` (one undo step), `Land` (a survey of the surface), `Zones` (which ground belongs where) and `Ui`. World Studio's build uses some of them too, and Ground Painter uses World Studio's `Generator` for shaping.
- What is only true of Wildbound is in `Place`, `Data`, `Slots`, `Protect` and `Zones`. A version for other games would replace those.
- Run `node build.mjs` after a change, then `node test.mjs` (needs `npm install --no-save luau-web`). Set `KIT` to the plugin kit's `reference/src` to check against the game's real data.
- The game's own code and data are not in this folder, on purpose.
