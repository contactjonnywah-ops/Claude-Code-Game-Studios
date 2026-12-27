# Roblox Town Studio

Plans and builds whimsical fantasy villages and small towns that nobody has to lay out by hand. Open `index.html` in a browser, on a computer or a phone. There is nothing to install and it needs no network.

This page is for trying ideas. The Roblox Studio plugin in `plugin/` builds the same towns in a place.

## What it does

1. **Reads the land.** It looks for a flat, dry place for the square, and for ways in from outside.
2. **Plans the town.** Main streets climb along the slope from the ways in to the square. Lanes loop out and come back, so there are few dead ends, and more are laid until there is room for every house. Short stairs cut between levels. The town hall or temple looks over the square, with a ring of shops round it. In the middle, houses stand wall to wall in rows that bend with the street, and a house at a street corner gets a tower there. The inn is on a main street near a way in. Cottages with gardens are at the edge, the smithy off to one side, and a windmill on high ground or a lighthouse. No shop comes twice while there are other trades left. A way in or a harbour that no street can climb from moves to where one can.
3. **Handles height.** Houses are cut into the hill, raised on stone, or stand on posts. On a sloping street the floor is level with the upper corner and the door is at that end. Steps lead up to doors, and nothing may stand in front of one. Streets, lanes, steps and forecourts are one surface, so they meet without gaps or overlaps. Walls hold back the land beside streets.
4. **Designs every building from rules.** Crooked gables, floors that jut out, hanging turrets, balconies, domes, roof gardens, mushroom caps, and houses joined over a lane. No two are the same. The look follows hand-painted animated films: aged plaster with cracks and patches of bare brick, steep straight roofs in dusty clay, rose and slate with rows of tiny dormers, copper turret caps, coloured shutters, dark panes with curtains, ivy, striped banners and washing lines. Colours, exposure and sky were matched by measuring official film stills; no picture from a film is in this folder.
5. **Lays out districts.** With *Districts* on (from 36 buildings), each district has its own square, flag colour and buildings:

| District | Buildings |
|---|---|
| Market | Numbered empty places for players' own stalls, stalls of townspeople, feed store, tool store, equipment store |
| Adventurers | League of Explorers, tavern, expeditions office |
| Artisan | Great forge, crafting shop, architect, jeweller |
| Science | Observatory, creature research lab, alchemist |
| Heroes | Battle arena with its gate shut, the battlemaster's pavilion beside the gate, Hall of Heroes |

**Scale.** The arena is the largest building: 104 studs across and 80 tall. It is a modern one: a white shell on a wall of glass, ribs that carry a roof of petals open to the sky, copper domes with rotors, a garden along the rim, and an island with a glowing stone moored over the sand. The other landmarks come next (38 to 71 tall), then houses, shops and the inn (24 to 54), then cottages (15 to 34). On a slope the arena stands on a mound and is cut into the hill.

**Rooms.** Every building named in the table stands open, and so do the inn, the smithy, the town hall and the temple: an open door, a level floor, real walls with see-through windows, a ceiling with beams and a lamp. In a village without districts every shop is open too. The rooms are empty for you to decorate, with a clear spot for a keeper that faces the door (`plan.plots[i].rooms.keeper`). Only the ground floor has a room. The arena can't be entered: battles start at the battlemaster's desk, with a clear spot behind it.

| Theme | What you get |
|---|---|
| Hillside village | Timber houses on a slope by a lake, with a clock tower and a windmill |
| Cliffside town | White and pastel houses on steps of cliff, with domes, stairs, a harbour and a lighthouse |
| Treetop village | Round huts on decks in giant trees, with rope bridges and winding stairs, and cottages below |

## Using it

- **Look**: drag to turn, two fingers or the wheel to zoom, right drag or two fingers to slide. Tap a house for *Another design*, *Keep*, *Open inside* (tap to close it, or to open an ordinary house), *Remove* and a *Move* pin. Tap a street to change all its houses.
- **Move**: drag the pin. A ghost shows the building in its new place: blue is what comes, red is what goes, and the card says what changes. *Place here* does it, *Cancel* leaves the town as it was. Where nothing can stand, the ghost is red and the card says why.
- **Lock buildings**: every other building and street stays where it is while you move one. Only a path to the new door may be added. Without the lock the town plans itself again round the building. *New town* and the other planning controls are off while it is locked.
- **Plan**: drag the square, the districts and the ways in. The rest of the town follows. Arrow keys move a pin too.
- **Walk**: W A S D and drag, or the left and right halves of a touch screen.
- **Whimsy** goes from tidy to wild. **Slopes** goes from gentle to steep.
- **New town** keeps the land and the houses you kept. **New land** and another theme start clean.
- **Menu, Textures**: import your own picture for walls, roof tiles, thatch, wood, stone blocks, smooth stone, paving, lanes, tree trunks, grass or cliff rock. Set how many studs one picture covers, keep the town's colours or use the picture's own, or reset it. Pictures are cut to a square of 512 pixels, and should be seamless.
- **Menu** saves a town to a file and opens it again, textures included. The last town also comes back by itself.

The same settings always give the same town.

## The Roblox Studio plugin

Copy `plugin/TownStudio.rbxmx` to Studio's plugins folder (Plugins tab, Plugins Folder) and restart Studio. The button is in the Wildbound toolbar. It works in Edit mode only.

1. **Place**: look at the land and press *Put it where I'm looking*. *Use my land* fits the town to the terrain that is there and changes it only under and beside the town. *Its own land* replaces all terrain in the 448-stud square. In Wildbound only the first one is offered, and a town that would touch protected land is refused.
2. **Town**: style, districts, number of houses, whimsy. *Preview town* builds it. Nothing is uploaded, and the buildings of a preview are not saved with the place.
3. **Buildings**: click a building in the place for *Another design*, *Open it* or *Close it*, *Keep it*, *Move* and *Remove*. Move shows ghosts of what goes (red) and comes (blue) before anything happens.
4. **Keep**: *Upload and keep* says how many files it uploads and asks again. A big town is about 100 meshes and one picture. Each file is uploaded once and remembered on this computer.

*Remove town* puts the old terrain back. *Open a town from the browser version* reads its files; the pictures in them must be uploaded to Roblox by hand, and their ids entered under **More**.

In the place a town is one folder with a model for each building and one for the streets. Players walk on hidden boxes (`Walls`): slopes in place of steps, and open doorways. `KeeperSpot` parts mark where an NPC can stand and `PlayerStall1`, `PlayerStall2` and so on mark the places for player stalls. The plan and the old terrain are kept in `ServerStorage.TownStudio`; both can go when a town is finished, but then it can no longer be edited or removed with the plugin.

Not in the plugin: plants (use World Studio), dragging the square or the districts, and the settings for how large your own pictures are.

## Limits

- One empty room to a building, on the ground floor. No stairs inside, no furniture, no town walls or towns above 60 buildings yet.
- The town fits in a square of 448 studs.
- Player stall places are drawn only. The game has to make them work.
- A new town holds up the page while it is worked out: one to four seconds on a computer, longer on a phone.
- A building has 2,000 to 18,000 triangles, split by surface. The arena has 22,000, at most 19,000 of them in one surface.
- Towns saved before the battlemaster came open with the same land and settings, but without the single buildings that were moved, kept, removed or redesigned.
- Moss and the painted wear are colours on the corners of the shapes. The big clouds belong to this page only.

## For developers

`index.html` holds everything. The planner (`makePlan`), the shapes (`Kit`, `drawTown`) and the walking rules (`floorsAt`, `solidAt`, `stroll`) use nothing from the browser, so that they can move to Luau. Plants, the renderer and the shape kit were copied from `../roblox-build-studio`.

`node test.mjs` walks through 36 towns on foot and checks that every door, open room, deck, district and way in is reached, that you can walk straight from the street into every building even a little off centre, that the arena is shut and the battlemaster is by its gate, that nothing overlaps or is buried, that the town is nearly as big as asked, that a locked move leaves everything else in place, that a ghost shows what you get, and that the page's controls work. It needs Playwright.

`plugin/` holds the plugin. `build.mjs` cuts the generator out of `index.html`, translates it to Luau (`luau.mjs`), paints and packs the surfaces and writes `TownStudio.rbxmx`: run `npm install --no-save acorn playwright` first. `test.mjs` needs `luau-web` and `acorn`. It compares the plugin's towns with the browser's, walks into every open building through the hidden boxes, and presses the plugin's buttons in a stand-in for Studio, in Wildbound and elsewhere. After a change to the generator in `index.html`, build again.
